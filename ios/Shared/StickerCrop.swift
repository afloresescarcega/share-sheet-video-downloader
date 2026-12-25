import CoreGraphics
import Foundation
import ImageIO

struct StickerCrop {
    let image: CGImage

    init(data: Data) throws {
        // Apply orientation and cap decoded memory for large images shared from Photos.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3200
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw CropError.unreadable }
        image = decoded
    }

    enum CropError: LocalizedError {
        case unreadable, uncertain
        var errorDescription: String? {
            switch self {
            case .unreadable: "Couldn't read the image."
            case .uncertain: "No clear sticker found. Open the sticker in TikTok or share a screenshot to ShareDL to crop manually."
            }
        }
    }

    func automatic() -> CGImage? {
        let w = image.width
        let h = image.height
        guard w >= 300, h > w, h < 3 * w,
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let panel = StickerPanel(width: w, height: h, pixels: data.assumingMemoryBound(to: UInt8.self))
        return withExtendedLifetime(context) {
            guard let bounds = panel.bounds() else { return nil }
            return image.cropping(to: bounds)
        }
    }
}

private struct StickerPanel {
    let width: Int
    let height: Int
    let pixels: UnsafePointer<UInt8>

    private func pinkButton(_ y: Int) -> Bool {
        // Sample both sides of the label on the right-hand Save button.
        [57, 61, 65, 85, 89, 92].allSatisfy { percent in
            let p = (y * width + width * percent / 100) * 4
            return pixels[p] > 190 && pixels[p+1] < 105 && pixels[p+2] < 155
        }
    }

    func bounds() -> CGRect? {
        let rows = (height / 2)..<height
        guard let button = rows.first(where: { $0 + width / 18 < height && pinkButton($0) && pinkButton($0 + width / 18) }),
              button > width / 2 else { return nil }
        let gap = button - width / 25
        let background = Int(pixels[(gap * width + width / 2) * 4])
        guard background > 225 || background < 55 else { return nil }

        // Walk upward through the gap, then through the centered image.
        var bottom = gap
        while bottom > button - width / 5 && span(bottom, background) == nil { bottom -= 1 }
        guard bottom > button - width / 5, bottom < gap else { return nil }
        var top = bottom
        var left = width
        var right = 0
        while top > 0, bottom - top < width, let row = span(top, background) {
            left = min(left, row.lowerBound)
            right = max(right, row.upperBound)
            top -= 1
        }
        let w = right - left
        let h = bottom - top
        guard w >= width / 6, w < width * 4 / 5, h >= width / 7, h < width,
              abs(left + right - width) < width / 40,
              top > width / 30, span(top - width / 30, background) == nil else { return nil }
        return CGRect(x: left, y: top + 1, width: w, height: h)
    }

    private func span(_ y: Int, _ background: Int) -> Range<Int>? {
        let row = pixels + y * width * 4
        func foreground(_ x: Int) -> Bool {
            let p = x * 4
            return abs(Int(row[p]) - background) > 32 ||
                abs(Int(row[p+1]) - background) > 32 ||
                abs(Int(row[p+2]) - background) > 32
        }
        let columns = (width / 12)..<(width - width / 12)
        guard let first = columns.first(where: foreground),
              let last = columns.last(where: foreground), last - first >= 4 else { return nil }
        return first..<(last + 1)
    }
}
