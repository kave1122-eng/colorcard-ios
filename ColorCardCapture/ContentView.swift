import AVFoundation
import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var camera = CameraController()
    @State private var showExport = false

    var body: some View {
        ZStack(alignment: .bottom) {
            CameraPreview(layer: camera.previewLayer)
                .ignoresSafeArea()

            VStack(spacing: 10) {
                // 顶部状态 + 计数
                HStack {
                    Text(camera.status)
                        .font(.headline)
                        .foregroundColor(.white)
                        .lineLimit(2)
                    Spacer()
                    Text("已拍 \(camera.captureCount) 张")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.85))
                }

                // 识别文字
                if !camera.lastText.isEmpty {
                    Text(camera.lastText)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.9))
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                // 最近一张缩略图
                if let image = camera.lastImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 90)
                        .cornerRadius(8)
                }

                // 手动拍照（保底，最醒目）
                Button {
                    camera.manualCapture()
                } label: {
                    Label("手动拍一张", systemImage: "camera.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)

                // 自动检测开关
                Toggle("自动检测放卡拍摄", isOn: Binding(
                    get: { camera.autoEnabled },
                    set: { camera.setAutoEnabled($0) }
                ))
                .font(.subheadline)
                .foregroundColor(.white)
                .toggleStyle(SwitchToggleStyle(tint: .green))

                // 控制按钮
                HStack(spacing: 10) {
                    Button("启动") { camera.start() }
                        .buttonStyle(.borderedProminent)
                    Button("停止") { camera.stop() }
                        .buttonStyle(.bordered)
                    Button("导出CSV") { showExport = true }
                        .buttonStyle(.bordered)
                        .disabled(CameraController.csvURL() == nil)
                }

                // 用法说明
                Text("用法：① 点启动 → ② 放好卡后点「手动拍一张」必拍；"
                   + "或开自动检测，放卡松手自动拍。照片在相册，OCR在CSV。")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(12)
            .background(Color.black.opacity(0.55))
            .cornerRadius(14)
            .padding()
        }
        .sheet(isPresented: $showExport) {
            ExportView()
        }
    }
}

/// 导出 CSV：用系统分享面板，可存到「文件」/微信/网盘。
struct ExportView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIActivityViewController {
        var items: [Any] = []
        if let url = CameraController.csvURL(),
           FileManager.default.fileExists(atPath: url.path) {
            items.append(url)
        } else {
            items.append("还没有识别记录")
        }
        return UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// 把 AVCaptureVideoPreviewLayer 包装成 SwiftUI 视图。
struct CameraPreview: UIViewRepresentable {
    let layer: AVCaptureVideoPreviewLayer

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        view.layer.addSublayer(layer)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        layer.frame = uiView.bounds
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
