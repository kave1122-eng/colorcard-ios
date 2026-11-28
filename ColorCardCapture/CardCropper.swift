import CoreGraphics
import UIKit

/// 色卡裁剪：检测画面中的中性白卡纸矩形，裁掉桌面/手等背景。
///
/// 算法与安卓版一致（已实拍验证）：
/// 1. 下采样到 320 宽，降低 iPhone 6s 的 CPU 压力；
/// 2. 亮度窗口 [160,235] + 中性色(max-min<=45) 排除过曝反光与暗肤色；
/// 3. 行/列投影找最长连续区间作为白卡边界；
/// 4. 找不到白卡时返回原图兜底（绝不返回空图）。
enum CardCropper {
    private static let sampleWidth = 320
    private static let brightLow = 160
    private static let brightHigh = 235
    private static let neutralMaxDiff = 45
    /// 白卡至少占检测区 8%，低于此值视为没拍到卡。
    private static let minRatio: CGFloat = 0.08
    private static let detectMargin: CGFloat = 0.08

    /// 裁剪入口。永远返回可用图片：检测失败返回原图。
    /// - Parameter image: 相机原始照片
    /// - Returns: 裁剪后的色卡图，或原图（兜底）
    static func crop(_ image: UIImage) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let w = cg.width
        let h = cg.height
        let scale = CGFloat(sampleWidth) / CGFloat(w)
        let sw = sampleWidth
        let sh = max(1, Int(CGFloat(h) * scale))

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: sw, height: sh, bitsPerComponent: 8,
            bytesPerRow: sw * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return image }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: sw, height: sh))
        guard let data = ctx.data else { return image }
        let ptr = data.assumingMemoryBound(to: UInt8.self)

        // 检测区：排除画面边缘的手/阴影
        let x0 = Int(CGFloat(sw) * detectMargin)
        let x1 = Int(CGFloat(sw) * (1 - detectMargin))
        let y0 = Int(CGFloat(sh) * detectMargin)
        let y1 = Int(CGFloat(sh) * (1 - detectMargin))
        let dw = x1 - x0
        let dh = y1 - y0
        guard dw > 8, dh > 8 else { return image }

        var colHits = [Int](repeating: 0, count: dw)
        var rowHits = [Int](repeating: 0, count: dh)
        var whiteCount = 0

        for y in y0..<y1 {
            for x in x0..<x1 {
                let off = (y * sw + x) * 4
                let r = Int(ptr[off])
                let g = Int(ptr[off + 1])
                let b = Int(ptr[off + 2])
                let lum = (r + g + b) / 3
                let mx = max(r, g, b)
                let mn = min(r, g, b)
                if lum >= brightLow && lum <= brightHigh && (mx - mn) <= neutralMaxDiff {
                    colHits[x - x0] += 1
                    rowHits[y - y0] += 1
                    whiteCount += 1
                }
            }
        }

        let ratio = CGFloat(whiteCount) / CGFloat(dw * dh)
        guard ratio >= minRatio else { return image }

        // 投影阈值：列方向用高度的 25%，行方向用宽度的 25%
        let colThreshold = Int(CGFloat(dh) * 0.25)
        let rowThreshold = Int(CGFloat(dw) * 0.25)
        guard let (cx0, cx1) = longestRun(colHits, threshold: colThreshold),
              let (ry0, ry1) = longestRun(rowHits, threshold: rowThreshold) else {
            return image
        }
        guard cx1 > cx0, ry1 > ry0 else { return image }

        // 采样坐标映射回原图（CGImage 左下原点，与采样上下文一致）
        let rx0 = CGFloat(x0 + cx0) / CGFloat(sw) * CGFloat(w)
        let rx1 = CGFloat(x0 + cx1) / CGFloat(sw) * CGFloat(w)
        // 改名避免与 guard let 解构出的 ry0/ry1 (Int) 冲突 —— Swift 不允许同作用域重复声明
        let outY0 = CGFloat(y0 + ry0) / CGFloat(sh) * CGFloat(h)
        let outY1 = CGFloat(y0 + ry1) / CGFloat(sh) * CGFloat(h)
        let rect = CGRect(x: rx0, y: outY0, width: rx1 - rx0, height: outY1 - outY0)

        guard let cropped = cg.cropping(to: rect) else { return image }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }

    /// 找数组里连续 >= threshold 的最长区间，返回半开区间 [start, end)。
    private static func longestRun(_ values: [Int], threshold: Int) -> (Int, Int)? {
        var bestStart = -1
        var bestLen = 0
        var curStart = -1
        for i in values.indices {
            if values[i] >= threshold {
                if curStart < 0 { curStart = i }
                let len = i - curStart + 1
                if len > bestLen {
                    bestLen = len
                    bestStart = curStart
                }
            } else {
                curStart = -1
            }
        }
        guard bestStart >= 0, bestLen > 0 else { return nil }
        return (bestStart, bestStart + bestLen)
    }
}
