import CoreGraphics
import Foundation

// swiftc ios/Shared/XPostCrop.swift ios/Tests/XPostCropTests.swift -o /tmp/test-post && /tmp/test-post
@main
struct XPostCropTests {
    static func screenshot(dark: Bool, extra: Int = 0, badge: Bool = true, actions: Bool = true) -> CGImage {
        let context = CGContext(data: nil, width: 660, height: 1434, bitsPerComponent: 8, bytesPerRow: 660,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        context.translateBy(x: 0, y: 1434)
        context.scaleBy(x: 1, y: -1)
        context.setFillColor(gray: dark ? 0 : 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 660, height: 1434))
        context.setFillColor(gray: dark ? 1 : 0, alpha: 1)
        func mark(_ x: Int, _ y: Int, _ width: Int, _ height: Int) {
            context.fill(CGRect(x: x, y: y, width: width, height: height))
        }
        mark(300, 110, 60, 30)
        mark(14, 192, 62, 62)
        mark(89, 201, 140, 18)
        mark(89, 228, 170, 16)
        if badge {
            mark(545, 214, 18, 18)
            mark(565, 228, 4, 4)
            mark(571, 219, 46, 13)
        }
        mark(14, 295, 540, 24 + extra)
        mark(14, 364 + extra, 274, 17)
        if actions {
            for x in [14, 162, 314, 467, 616] { mark(x, 408 + extra, 26, 27) }
        }
        mark(14, 472 + extra, 110, 20)
        return context.makeImage()!
    }

    static func main() {
        for dark in [false, true] {
            for extra in [0, 450] {
                guard let post = XPostCrop.automatic(screenshot(dark: dark, extra: extra)) else {
                    fatalError("Expected a post")
                }
                precondition(post.width == 660 && post.height == 271 + extra)
                let context = CGContext(data: nil, width: post.width, height: post.height, bitsPerComponent: 8,
                                        bytesPerRow: 660, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
                context.draw(post, in: CGRect(x: 0, y: 0, width: post.width, height: post.height))
                let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
                withExtendedLifetime(context) {
                    precondition(pixels[45 * 660 + 550] == pixels[0])
                    precondition(pixels[45 * 660 + 40] != pixels[0])
                    precondition(pixels[(post.height - 24) * 660 + 30] != pixels[0])
                }
            }
        }
        precondition(XPostCrop.automatic(screenshot(dark: true, badge: false)) == nil)
        precondition(XPostCrop.automatic(screenshot(dark: false, actions: false)) == nil)
        print("X post crop tests passed")
    }
}
