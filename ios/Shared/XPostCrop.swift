import CoreGraphics
import Foundation

enum XPostCrop {
    static func automatic(_ image: CGImage) -> CGImage? {
        guard image.width >= 300, image.height > image.width, image.height < image.width * 3 else { return nil }
        // Measure the layout at a common width, then render only the crop at source resolution.
        let scale = CGFloat(image.width) / CGFloat(PostLayout.width)
        let height = Int(CGFloat(image.height) / scale)
        guard let sample = CGContext(data: nil, width: PostLayout.width, height: height,
                                     bitsPerComponent: 8, bytesPerRow: PostLayout.width,
                                     space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0),
              let data = sample.data else { return nil }
        sample.draw(image, in: CGRect(x: 0, y: 0, width: PostLayout.width, height: height))
        return withExtendedLifetime(sample) {
            let layout = PostLayout(pixels: data.assumingMemoryBound(to: UInt8.self), height: height)
            guard let (rows, badge) = layout.detect() else { return nil }
            let bounds = CGRect(x: 0, y: CGFloat(rows.lowerBound) * scale,
                                width: CGFloat(image.width), height: CGFloat(rows.count) * scale).integral
            guard let post = image.cropping(to: bounds) else { return nil }
            return removingBadge(badge, from: post, scale: scale, top: bounds.minY)
        }
    }

    private static func removingBadge(_ badge: CGRect, from post: CGImage, scale: CGFloat, top: CGFloat) -> CGImage? {
        let rect = badge.applying(CGAffineTransform(scaleX: scale, y: scale)).offsetBy(dx: 0, dy: -top).integral
        let size = CGRect(x: 0, y: 0, width: post.width, height: post.height)
        // Stretch a strip of the adjacent blank margin to match light, dim and dark themes.
        guard let strip = post.cropping(to: CGRect(x: rect.maxX, y: rect.minY, width: 2, height: rect.height)),
              let context = CGContext(data: nil, width: post.width, height: post.height, bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(post, in: size)
        context.draw(strip, in: CGRect(x: rect.minX, y: size.height - rect.maxY, width: rect.width, height: rect.height))
        return context.makeImage()
    }
}

private struct PostLayout {
    static let width = 660
    let pixels: UnsafePointer<UInt8>
    let height: Int

    private func ink(_ x: Int, _ y: Int, contrast: Int = 40) -> Bool {
        let row = pixels + y * Self.width
        return abs(Int(row[x]) - Int(row[4])) > contrast
    }

    private func bands(in range: Range<Int>, occupied: (Int) -> Bool) -> [Range<Int>] {
        var result: [Range<Int>] = []
        var start: Int?
        for index in range {
            if occupied(index) {
                if start == nil { start = index }
            } else if let first = start {
                result.append(first..<index)
                start = nil
            }
        }
        if let start { result.append(start..<range.upperBound) }
        return result
    }

    func detect() -> (Range<Int>, CGRect)? {
        let rows = bands(in: 0..<height) { y in
            (10..<650).contains { ink($0, y) }
        }
        // The author row contains the avatar, two lines of text and the X.com badge.
        guard let header = rows.first(where: { (100...280).contains($0.lowerBound) && (48...84).contains($0.count) }),
              header.contains(where: { ink(40, $0) }),
              let badge = badgeRect(in: header),
              let actions = rows.first(where: { $0.lowerBound > header.upperBound + 60 && isActionBar($0) })
        else { return nil }
        let top = header.lowerBound - 14
        let bottom = actions.upperBound + 14
        guard bottom <= height, !rows.contains(where: {
            $0.overlaps(top..<header.lowerBound) || $0.overlaps(actions.upperBound..<bottom)
        }) else { return nil }
        return (top..<bottom, badge)
    }

    private func isActionBar(_ rows: Range<Int>) -> Bool {
        guard (21...36).contains(rows.count) else { return false }
        let columns = bands(in: 10..<650) { x in rows.contains { ink(x, $0) } }
        // Reply, repost, like, bookmark and share. Counts between icons vary in width.
        return [28, 178, 328, 478, 628].allSatisfy { center in
            columns.contains { abs($0.lowerBound + $0.count / 2 - center) <= 13 && (17...39).contains($0.count) }
        }
    }

    private func badgeRect(in header: Range<Int>) -> CGRect? {
        // Isolate the tall X, low period and shorter “com” in the upper-right margin.
        let lines = bands(in: header) { y in (540..<650).contains { ink($0, y, contrast: 115) } }
        guard lines.count == 1, let line = lines.first, (15...24).contains(line.count),
              abs(line.lowerBound + line.count / 2 - header.lowerBound - header.count / 2) < 6 else { return nil }
        let letters = bands(in: 530..<650) { x in line.contains { ink(x, $0, contrast: 115) } }
        guard letters.count >= 3, let first = letters.first, let last = letters.last,
              (535...555).contains(first.lowerBound), (14...23).contains(first.count),
              (65...83).contains(last.upperBound - first.lowerBound),
              (2...7).contains(letters[1].count),
              !line.prefix(line.count / 2).contains(where: { y in letters[1].contains { ink($0, y, contrast: 115) } })
        else { return nil }
        return CGRect(x: first.lowerBound - 3, y: line.lowerBound - 3,
                      width: last.upperBound - first.lowerBound + 6, height: line.count + 6)
    }
}
