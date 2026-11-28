import AVFoundation
import CoreVideo
import Foundation

/// 一帧画面的质量指标。
struct QualityMetrics {
    let sharpness: Float
    let contrast: Float
    let darkRatio: Float
    let brightRatio: Float
    let ok: Bool
    let reason: String
}

/// 纯 CPU 质量门禁：从 BGRA 像素计算清晰度、对比度、暗/亮像素占比。
enum ImageQuality {
    /// 采样步长。隔像素采样可显著降低 CPU 占用，阈值按步长 2 校准。
    private static let step = 2

    static func evaluate(pixelBuffer: CVPixelBuffer) -> QualityMetrics {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard CVPixelBufferGetPixelFormatType(pixelBuffer) == kCVPixelFormatType_32BGRA,
              let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            return QualityMetrics(sharpness: 0, contrast: 0, darkRatio: 0,
                                  brightRatio: 1, ok: false, reason: "像素格式不支持")
        }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        // 不能叫 stride：会遮蔽系统 stride(from:to:by:) 函数，导致下面 for 循环编译失败
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let pointer = baseAddress.assumingMemoryBound(to: UInt8.self)

        var luminances: [Float] = []
        var edges: [Float] = []
        var darkCount = 0
        var brightCount = 0

        for y in stride(from: 0, to: height, by: step) {
            var previousLuma: Float?
            for x in stride(from: 0, to: width, by: step) {
                let offset = y * bytesPerRow + x * 4
                let blue = Float(pointer[offset])
                let green = Float(pointer[offset + 1])
                let red = Float(pointer[offset + 2])
                let luma = 0.299 * red + 0.587 * green + 0.114 * blue

                luminances.append(luma)
                if let previous = previousLuma {
                    edges.append(abs(luma - previous))
                }
                previousLuma = luma

                if luma < 64 { darkCount += 1 }
                if luma >= 192 { brightCount += 1 }
            }
        }

        guard !luminances.isEmpty else {
            return QualityMetrics(sharpness: 0, contrast: 0, darkRatio: 0,
                                  brightRatio: 1, ok: false, reason: "空画面")
        }

        let count = Float(luminances.count)
        let mean = luminances.reduce(0, +) / count
        let variance = luminances.reduce(0) { $0 + pow($1 - mean, 2) } / count
        let contrast = sqrt(variance)

        let edgeMean = edges.isEmpty ? 0 : edges.reduce(0, +) / Float(edges.count)
        let edgeVariance = edges.isEmpty ? 0 : edges.reduce(0) { $0 + pow($1 - edgeMean, 2) } / Float(edges.count)
        let sharpness = sqrt(edgeVariance)

        let darkRatio = Float(darkCount) / count
        let brightRatio = Float(brightCount) / count

        var reasons: [String] = []
        if sharpness < 5 { reasons.append("模糊") }
        if contrast < 18 { reasons.append("对比度低") }
        if darkRatio < 0.01 { reasons.append("内容过少") }
        if brightRatio > 0.98 { reasons.append("过曝") }

        return QualityMetrics(
            sharpness: sharpness,
            contrast: contrast,
            darkRatio: darkRatio,
            brightRatio: brightRatio,
            ok: reasons.isEmpty,
            reason: reasons.isEmpty ? "通过" : reasons.joined(separator: "/")
        )
    }
}
