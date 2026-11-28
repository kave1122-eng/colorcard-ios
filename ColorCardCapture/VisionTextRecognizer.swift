import AVFoundation
import CoreImage
import ImageIO
import Foundation
import UIKit
import Vision

/// 基于 Apple Vision 的离线色卡文字识别。
/// iOS 自带 Vision，中文识别准确率高、无需下载语言包（这是 iOS 优于安卓 Tesseract 的地方）。
enum VisionTextRecognizer {
    /// 命中任一关键词即视为色卡标签。
    static let cardKeywords = [
        "编号", "品名", "成份", "成分", "克重", "门幅", "幅宽",
        "色号", "TEXTILE", "纺织", "面料", "g/m", "gsm", "cm", "货号",
    ]

    /// 命中这些词说明拍到的是背景或快递面单，必须拒绝。
    static let backgroundKeywords = [
        "知识产权", "保护中心", "净化市场", "申通", "圆通", "中通",
        "韵达", "顺丰", "极兔", "postal", "SF EXPRESS",
    ]

    /// 判定 OCR 文本是否来自色卡标签。
    static func isCardText(_ text: String) -> Bool {
        let lowered = text.lowercased()
        if backgroundKeywords.contains(where: { lowered.contains($0.lowercased()) }) {
            return false
        }
        return cardKeywords.contains { lowered.contains($0.lowercased()) }
    }

    /// 关键词优先、文字长度兜底的评分，避免背景文字抢过色卡标签。
    static func score(_ text: String) -> Int {
        let lowered = text.lowercased()
        let hits = cardKeywords.filter { lowered.contains($0.lowercased()) }.count
        let chars = text.replacingOccurrences(of: " | ", with: "").count
        return hits * 1000 + chars
    }

    /// 识别视频帧中的文字（自动检测用）。
    static func recognize(sampleBuffer: CMSampleBuffer) -> String {
        // CIImage 没有 sampleBuffer 初始化器，必须先从 sampleBuffer 取出 CVImageBuffer
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return "" }
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        return recognize(ciImage: image)
    }

    /// 从静态图片识别文字（拍后 OCR 用）。
    static func recognize(uiImage: UIImage) -> String {
        guard let ci = CIImage(image: uiImage) else { return "" }
        return recognize(ciImage: ci)
    }

    /// 核心识别：四方向取最佳，避免标签方向不确定导致漏识。
    private static func recognize(ciImage image: CIImage) -> String {
        var bestText = ""
        var bestScore = 0

        // CIImage.Orientation 不存在；Vision 的 oriented(_:) 接受 CGImagePropertyOrientation
        let orientations: [CGImagePropertyOrientation] = [.up, .right, .down, .left]
        for orientation in orientations {
            let oriented = image.oriented(orientation)
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            request.recognitionLanguages = ["zh-Hans", "en-US"]

            let handler = VNImageRequestHandler(ciImage: oriented, options: [:])
            try? handler.perform([request])

            let text = (request.results as? [VNRecognizedTextObservation])?
                .compactMap { $0.topCandidates(1).first?.string }
                .joined(separator: " | ") ?? ""

            let currentScore = score(text)
            if currentScore > bestScore {
                bestScore = currentScore
                bestText = text
            }
        }

        return bestText
    }
}
