import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Run on macOS with swiftc ios/Shared/StickerCrop.swift ios/Tests/StickerCropTests.swift -o /tmp/test-crop && /tmp/test-crop
@main
struct StickerCropTests {
    static func panel(dark: Bool = false, button: Bool = true, sticker: CGRect? = nil) throws -> CGImage? {
        let context = CGContext(data: nil, width: 600, height: 1300, bitsPerComponent: 8,
                                bytesPerRow: 2400, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(gray: dark ? 0.08 : 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 600, height: 1300))
        if button {
            context.setFillColor(red: 1, green: 0.15, blue: 0.3, alpha: 1)
            context.fill(CGRect(x: 310, y: 200, width: 265, height: 60))
        }
        if let sticker {
            context.setFillColor(red: 0.2, green: 0.6, blue: 0.5, alpha: 1)
            context.fill(sticker)
        }
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        precondition(CGImageDestinationFinalize(destination))
        return try StickerCrop(data: data as Data).automatic()
    }

    static func main() throws {
        let square = CGRect(x: 180, y: 305, width: 240, height: 240)
        let light = try panel(sticker: square)
        precondition(light?.width == 240 && light?.height == 240)
        let dark = try panel(dark: true, sticker: CGRect(x: 140, y: 305, width: 320, height: 190))
        precondition(dark?.width == 320 && dark?.height == 190)
        let empty = try panel()
        let missingButton = try panel(button: false, sticker: square)
        let offCenter = try panel(sticker: square.offsetBy(dx: 65, dy: 0))
        precondition(empty == nil && missingButton == nil && offCenter == nil)
        let invalid = try? StickerCrop(data: Data())
        precondition(invalid == nil)
        print("Sticker crop tests passed")
    }
}
