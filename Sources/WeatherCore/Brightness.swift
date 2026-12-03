import CoreGraphics
import Foundation
import ImageIO

/// How bright a background is, 0 (black) … 1 (white), so text on it can be dark or light.
public enum Brightness {
    /// Above this, a background counts as light → dark text.
    public static let lightThreshold = 0.58

    /// Mean perceived brightness (Rec. 601) of `region` (unit rect, origin top-left) of an image,
    /// read from a 16×16 thumbnail — cheap enough to do once per picture.
    public static func of(_ image: CGImage, region: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> Double {
        let n = 16
        var px = [UInt8](repeating: 0, count: n * n * 4)
        guard let ctx = CGContext(data: &px, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0.5 }
        ctx.interpolationQuality = .medium
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: n, height: n))
        // Bitmap rows run bottom-up in CG; region is top-down.
        let x0 = Int((region.minX * CGFloat(n)).rounded(.down)), x1 = max(x0 + 1, Int((region.maxX * CGFloat(n)).rounded(.up)))
        let y0 = Int((region.minY * CGFloat(n)).rounded(.down)), y1 = max(y0 + 1, Int((region.maxY * CGFloat(n)).rounded(.up)))
        var sum = 0.0, count = 0
        for row in y0..<min(y1, n) {
            for col in x0..<min(x1, n) {
                let i = (row * n + col) * 4        // CGContext memory starts at the top row
                sum += (0.299 * Double(px[i]) + 0.587 * Double(px[i + 1]) + 0.114 * Double(px[i + 2])) / 255
                count += 1
            }
        }
        return count == 0 ? 0.5 : sum / Double(count)
    }

    public static func of(file url: URL, region: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> Double? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                       kCGImageSourceThumbnailMaxPixelSize: 64] as CFDictionary)
        else { return nil }
        return of(img, region: region)
    }

    /// Brightness of a set of colours (e.g. a sky gradient), each 0xRRGGBB.
    public static func of(colors: [UInt32]) -> Double {
        guard !colors.isEmpty else { return 0.5 }
        return colors.map { c in
            (0.299 * Double((c >> 16) & 0xFF) + 0.587 * Double((c >> 8) & 0xFF) + 0.114 * Double(c & 0xFF)) / 255
        }.reduce(0, +) / Double(colors.count)
    }

    public static func isLight(_ b: Double) -> Bool { b > lightThreshold }
}
