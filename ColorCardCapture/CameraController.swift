import AVFoundation
import Combine
import Photos
import UIKit

/// 相机与拍摄状态机控制器。
///
/// 两条拍摄路径（与安卓版一致）：
/// 1. 自动：识别到色卡关键词 + 画面清晰 → 自动拍；
/// 2. 手动：点「手动拍一张」→ 100% 触发，绕过检测（自动识别不准时的保底）。
/// 两条路径都走同一条落盘链路：裁剪 → OCR → 存相册 → CSV。
final class CameraController: NSObject, ObservableObject {
    @Published var status = "未启动"
    @Published var lastText = ""
    @Published var captureCount = 0
    @Published var lastImage: UIImage?
    @Published var autoEnabled = true      // 自动检测开关
    @Published var whiteRatio: Float = 0   // 当前帧白卡占比（调试/参考）
    @Published var isRunning = false

    /// 预览层由 SwiftUI 的 UIViewRepresentable 挂载。
    let previewLayer = AVCaptureVideoPreviewLayer()

    private let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private let workQueue = DispatchQueue(label: "com.daiya.colorcard.camera", qos: .userInitiated)
    private let ocrQueue = DispatchQueue(label: "com.daiya.colorcard.ocr", qos: .utility)

    private var isConfigured = false
    private var isAnalyzing = false
    private var frameCounter = 0
    private var stableCount = 0
    private var absentCount = 0
    private var locked = false
    private var currentText = ""
    private var lastCaptureTime: TimeInterval = 0

    // MARK: - 权限与生命周期

    /// 请求相机与相册权限，授权后启动采集。
    func start() {
        requestPermissions { [weak self] granted in
            guard let self = self else { return }
            guard granted else {
                DispatchQueue.main.async { self.status = "权限被拒绝，请在设置中开启" }
                return
            }
            self.configureIfNeeded()
            self.workQueue.async {
                if !self.session.isRunning {
                    self.session.startRunning()
                }
            }
            DispatchQueue.main.async {
                self.isRunning = true
                self.status = self.autoEnabled ? "运行中：放好色卡自动拍，或点手动拍" : "运行中：点手动拍一张"
            }
        }
    }

    /// 停止采集。
    func stop() {
        workQueue.async { [weak self] in
            guard let self = self, self.session.isRunning else { return }
            self.session.stopRunning()
        }
        DispatchQueue.main.async {
            self.isRunning = false
            self.status = "已停止"
        }
    }

    /// 手动拍一张：绕过自动检测，100% 触发。
    /// 这是实测下来最可靠的路径——自动检测受光照影响，手动永不失手。
    func manualCapture() {
        guard isRunning else {
            status = "请先点「启动」"
            return
        }
        triggerCapture()
    }

    /// 切换自动检测开关。
    func setAutoEnabled(_ enabled: Bool) {
        autoEnabled = enabled
        if isRunning {
            status = enabled ? "自动检测已开：放好色卡自动拍" : "自动检测已关：点手动拍摄"
        }
    }

    private func requestPermissions(completion: @escaping (Bool) -> Void) {
        let cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        switch cameraStatus {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in completion(granted) }
        default:
            completion(false)
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { _ in }
    }

    // MARK: - 采集配置

    private func configureIfNeeded() {
        guard !isConfigured else { return }
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .high

        // 对焦：拍色卡标签需在近距清晰成像
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera) else {
            DispatchQueue.main.async { self.status = "找不到后置摄像头" }
            return
        }

        if session.canAddInput(input) {
            session.addInput(input)
            do {
                try camera.lockForConfiguration()
                if camera.isFocusModeSupported(.continuousAutoFocus) {
                    camera.focusMode = .continuousAutoFocus
                }
                camera.unlockForConfiguration()
            } catch {}
        }

        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: workQueue)
        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
        }
        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }

        if let connection = videoOutput.connection(with: .video),
           connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
        if let connection = photoOutput.connection(with: .video),
           connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }

        DispatchQueue.main.async {
            self.previewLayer.session = self.session
            self.previewLayer.videoGravity = .resizeAspectFill
            if let connection = self.previewLayer.connection,
               connection.isVideoOrientationSupported {
                connection.videoOrientation = .portrait
            }
        }

        isConfigured = true
    }
}

// MARK: - 逐帧分析（自动检测）

extension CameraController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        frameCounter += 1
        // 每 5 帧分析一次，并跳过上一次尚未完成的识别，避免 Vision 堆积拖慢 iPhone 6s。
        guard frameCounter % 5 == 0, !isAnalyzing else { return }
        guard autoEnabled else { return }
        isAnalyzing = true
        defer { isAnalyzing = false }

        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let quality = ImageQuality.evaluate(pixelBuffer: pixelBuffer)
        let text = VisionTextRecognizer.recognize(sampleBuffer: sampleBuffer)
        currentText = text
        let hasCard = VisionTextRecognizer.isCardText(text) && quality.ok

        DispatchQueue.main.async {
            self.lastText = text
            self.whiteRatio = quality.brightRatio
            if !self.locked {
                self.status = hasCard
                    ? "检测到色卡 \(self.stableCount)/2 · \(quality.reason)"
                    : "等待色卡 · \(quality.reason)"
            }
        }

        // 冷却：拍完 2 秒内不再自动拍，防连拍
        let now = Date().timeIntervalSince1970
        if now - lastCaptureTime < 2.0 { return }

        if locked {
            if hasCard {
                absentCount = 0
            } else {
                absentCount += 1
                if absentCount >= 2 {
                    locked = false
                    absentCount = 0
                    stableCount = 0
                    DispatchQueue.main.async { self.status = "已解锁，可放下一张" }
                }
            }
        } else {
            if hasCard {
                stableCount += 1
                if stableCount >= 2 {
                    stableCount = 0
                    locked = true
                    lastCaptureTime = now
                    triggerCapture()
                }
            } else {
                stableCount = 0
            }
        }
    }

    private func triggerCapture() {
        let settings = AVCapturePhotoSettings()
        photoOutput.capturePhoto(with: settings, delegate: self)
        DispatchQueue.main.async { self.status = "正在保存..." }
    }
}

// MARK: - 照片落盘：裁剪 → OCR → 存相册 → CSV

extension CameraController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let original = UIImage(data: data) else {
            DispatchQueue.main.async { self.status = "拍照失败" }
            return
        }

        // 1. 裁剪色卡区域（找不到白卡时 CardCropper 返回原图兜底）
        let cropped = CardCropper.crop(original)

        // 2. 立即存相册并反馈（不阻塞后续拍照）
        saveToPhotos(cropped)
        let seq = captureCount + 1
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let fileName = String(format: "色卡_%02d%02d_%@.jpg",
                              Calendar.current.component(.month, from: Date()),
                              Calendar.current.component(.day, from: Date()),
                              timestamp.replacingOccurrences(of: ":", with: ""))
        lastCaptureTime = Date().timeIntervalSince1970

        DispatchQueue.main.async {
            self.captureCount = seq
            self.lastImage = cropped
            self.status = "已拍第 \(seq) 张 · 识别中…"
        }

        // 3. OCR 放到独立队列（Vision 约 1-2 秒，不能卡住相机帧分析）
        ocrQueue.async { [weak self] in
            guard let self = self else { return }
            let text = VisionTextRecognizer.recognize(uiImage: cropped)
            self.saveRecord(seq: seq, fileName: fileName, time: timestamp, text: text)
            DispatchQueue.main.async {
                self.lastText = text
                let preview = text.isEmpty ? "未识别到文字" : String(text.prefix(20))
                self.status = "已拍第 \(seq) 张 · \(preview)"
            }
        }
    }

    private func saveToPhotos(_ image: UIImage) {
        PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.creationRequestForAsset(from: image)
        }
    }

    /// CSV 存到 App 的 Documents（可用「文件」App 导出）。
    /// 列结构与安卓版对齐：序号/时间/照片/OCR文字。
    private func saveRecord(seq: Int, fileName: String, time: String, text: String) {
        let fileManager = FileManager.default
        guard let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        let url = documents.appendingPathComponent("色卡自动拍摄.csv")
        if !fileManager.fileExists(atPath: url.path) {
            try? "序号\t时间\t照片\tOCR文字\n".write(to: url, atomically: true, encoding: .utf8)
        }
        let escaped = text.replacingOccurrences(of: "\"", with: "\"\"")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
        let line = "\(seq)\t\(time)\t\(fileName)\t\"\(escaped)\"\n"
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        }
    }

    /// CSV 文件 URL，供界面「导出」用。
    static func csvURL() -> URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("色卡自动拍摄.csv")
    }
}
