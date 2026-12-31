import Foundation
import CoreGraphics
import ImageIO
import UIKit

// 对应 entry/src/main/ets/common/ImageDecodeUtils.ets

enum ImageScramble {
    static func segmentationNum(scrambleId: Int, photoId: Int, filename: String) -> Int {
        if photoId < scrambleId { return 0 }
        if photoId < SCRAMBLE_268850 { return 10 }
        let x = photoId < SCRAMBLE_421926 ? 10 : 8
        let hex = CryptoUtils.md5Hex("\(photoId)\(filename)")
        guard let last = hex.last, let ascii = last.asciiValue else { return 10 }
        return (Int(ascii) % x) * 2 + 2
    }

    /// 按水平条带倒序重排还原图片，返回 PNG 数据
    static func descramble(_ data: Data, num: Int) -> Data? {
        if num <= 1 { return data }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let w = cg.width
        let h = cg.height
        guard w > 0, h > 0 else { return nil }
        let rowBytes = w * 4
        let total = rowBytes * h
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: rowBytes, space: colorSpace, bitmapInfo: bitmapInfo),
              let src = ctx.data else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

        var dst = [UInt8](repeating: 0, count: total)
        let copyHeight = h / num
        let rem = h % num
        var blockStart = [Int](repeating: 0, count: num)
        var blockEnd = [Int](repeating: 0, count: num)
        var acc = 0
        for i in 0..<num {
            var bh = copyHeight * (i + 1)
            if i == num - 1 { bh += rem }
            blockStart[i] = acc
            blockEnd[i] = bh
            acc = bh
        }
        var dstY = 0
        for i in stride(from: num - 1, through: 0, by: -1) {
            let start = blockStart[i]
            let end = blockEnd[i]
            let strip = (end - start) * rowBytes
            let srcOff = start * rowBytes
            let dstOff = dstY * rowBytes
            if srcOff >= 0, srcOff + strip <= total, dstOff >= 0, dstOff + strip <= total {
                for j in 0..<strip {
                    dst[dstOff + j] = src.load(fromByteOffset: srcOff + j, as: UInt8.self)
                }
            }
            dstY += end - start
        }

        let outCG: CGImage? = dst.withUnsafeMutableBytes { ptr -> CGImage? in
            guard let outCtx = CGContext(data: ptr.baseAddress, width: w, height: h,
                                         bitsPerComponent: 8, bytesPerRow: rowBytes,
                                         space: colorSpace, bitmapInfo: bitmapInfo) else { return nil }
            return outCtx.makeImage()
        }
        guard let image = outCG else { return nil }
        return UIImage(cgImage: image).pngData()
    }
}
