import ApplicationServices
import CoreGraphics
import Foundation
import ImageIO

struct ImageMatcher: Sendable {
    private let displayCaptureProvider: DisplayCaptureProvider

    init(displayCaptureProvider: DisplayCaptureProvider = DisplayCaptureProvider()) {
        self.displayCaptureProvider = displayCaptureProvider
    }

    func locate(templateAt templateURL: URL, tolerance: UInt8 = 12) throws -> CGPoint? {
        guard
            let templateSource = CGImageSourceCreateWithURL(templateURL as CFURL, nil),
            let templateImage = CGImageSourceCreateImageAtIndex(templateSource, 0, nil)
        else {
            throw ImageMatcherError.imageLoadFailed
        }

        for capture in try displayCaptureProvider.captureActiveDisplays() {
            let normalizedCapture = try normalize(capture)
            let normalizedTemplate = try resizeTemplateIfNeeded(templateImage, for: capture)

            let templateBuffer = try PixelBuffer(cgImage: normalizedTemplate)
            let screenBuffer = try PixelBuffer(cgImage: normalizedCapture.image)

            guard templateBuffer.width <= screenBuffer.width, templateBuffer.height <= screenBuffer.height else {
                continue
            }

            if let pixelPoint = screenBuffer.locate(templateBuffer, tolerance: tolerance) {
                return normalizedCapture.point(forPixelPoint: pixelPoint)
            }
        }

        return nil
    }

    private func normalize(_ capture: DisplayCapture) throws -> DisplayCapture {
        let normalizedSize = capture.bounds.pixelAlignedSize
        let normalizedImage = try capture.image.resized(to: normalizedSize)
        return DisplayCapture(displayID: capture.displayID, bounds: capture.bounds, image: normalizedImage)
    }

    private func resizeTemplateIfNeeded(_ templateImage: CGImage, for capture: DisplayCapture) throws -> CGImage {
        let scaleX = max(CGFloat(capture.image.width) / max(capture.bounds.width, 1), 1)
        let scaleY = max(CGFloat(capture.image.height) / max(capture.bounds.height, 1), 1)

        let normalizedSize = CGSize(
            width: max(CGFloat(templateImage.width) / scaleX, 1),
            height: max(CGFloat(templateImage.height) / scaleY, 1)
        ).pixelAlignedSize

        return try templateImage.resized(to: normalizedSize)
    }
}

private struct PixelBuffer {
    let width: Int
    let height: Int
    let bytesPerRow: Int
    let data: [UInt8]

    init(cgImage: CGImage) throws {
        self.width = cgImage.width
        self.height = cgImage.height
        self.bytesPerRow = width * 4

        var raw = [UInt8](repeating: 0, count: height * bytesPerRow)
        guard
            let context = CGContext(
                data: &raw,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else {
            throw ImageMatcherError.contextCreationFailed
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        self.data = raw
    }

    func anchorSamples() -> [(x: Int, y: Int, rgba: (UInt8, UInt8, UInt8, UInt8))] {
        let candidates = [
            (x: 0, y: 0),
            (x: max(0, width / 2), y: max(0, height / 2)),
            (x: max(0, width - 1), y: max(0, height - 1)),
        ]

        return candidates.map { point in
            let pixel = pixelAt(x: point.x, y: point.y)
            return (x: point.x, y: point.y, rgba: pixel)
        }
    }

    func matchesAnchors(
        _ anchors: [(x: Int, y: Int, rgba: (UInt8, UInt8, UInt8, UInt8))],
        atX x: Int,
        y: Int,
        tolerance: UInt8,
        templateWidth _: Int
    ) -> Bool {
        anchors.allSatisfy { anchor in
            matchesPixel(pixelAt(x: x + anchor.x, y: y + anchor.y), anchor.rgba, tolerance: tolerance)
        }
    }

    func matches(_ template: PixelBuffer, atX x: Int, y: Int, tolerance: UInt8) -> Bool {
        for row in 0..<template.height {
            for column in 0..<template.width {
                let templatePixel = template.pixelAt(x: column, y: row)

                if templatePixel.3 == 0 {
                    continue
                }

                let screenPixel = pixelAt(x: x + column, y: y + row)
                if !matchesPixel(screenPixel, templatePixel, tolerance: tolerance) {
                    return false
                }
            }
        }
        return true
    }

    func locate(_ template: PixelBuffer, tolerance: UInt8) -> CGPoint? {
        let anchor = template.anchorSamples()
        let maxY = height - template.height
        let maxX = width - template.width

        for y in 0...maxY {
            for x in 0...maxX {
                guard matchesAnchors(anchor, atX: x, y: y, tolerance: tolerance, templateWidth: template.width) else {
                    continue
                }

                if matches(template, atX: x, y: y, tolerance: tolerance) {
                    return CGPoint(
                        x: CGFloat(x + template.width / 2),
                        y: CGFloat(height - (y + template.height / 2))
                    )
                }
            }
        }

        return nil
    }

    private func pixelAt(x: Int, y: Int) -> (UInt8, UInt8, UInt8, UInt8) {
        let offset = y * bytesPerRow + x * 4
        return (data[offset], data[offset + 1], data[offset + 2], data[offset + 3])
    }

    private func matchesPixel(_ lhs: (UInt8, UInt8, UInt8, UInt8), _ rhs: (UInt8, UInt8, UInt8, UInt8), tolerance: UInt8) -> Bool {
        abs(Int(lhs.0) - Int(rhs.0)) <= Int(tolerance) &&
            abs(Int(lhs.1) - Int(rhs.1)) <= Int(tolerance) &&
            abs(Int(lhs.2) - Int(rhs.2)) <= Int(tolerance) &&
            abs(Int(lhs.3) - Int(rhs.3)) <= Int(tolerance)
    }
}

private extension CGRect {
    var pixelAlignedSize: CGSize {
        CGSize(width: max(width.rounded(), 1), height: max(height.rounded(), 1))
    }
}

private extension CGSize {
    var pixelAlignedSize: CGSize {
        CGSize(width: max(width.rounded(), 1), height: max(height.rounded(), 1))
    }
}

private extension CGImage {
    func resized(to size: CGSize) throws -> CGImage {
        let width = Int(size.width)
        let height = Int(size.height)

        guard width > 0, height > 0 else {
            throw ImageMatcherError.invalidImageSize
        }

        if self.width == width, self.height == height {
            return self
        }

        guard
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else {
            throw ImageMatcherError.contextCreationFailed
        }

        context.interpolationQuality = .medium
        context.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard let resizedImage = context.makeImage() else {
            throw ImageMatcherError.imageResizeFailed
        }

        return resizedImage
    }
}

enum ImageMatcherError: LocalizedError {
    case imageLoadFailed
    case contextCreationFailed
    case invalidImageSize
    case imageResizeFailed

    var errorDescription: String? {
        switch self {
        case .imageLoadFailed:
            return "无法读取模板图片或当前屏幕截图。"
        case .contextCreationFailed:
            return "无法创建图片匹配上下文。"
        case .invalidImageSize:
            return "图片尺寸无效，无法进行匹配。"
        case .imageResizeFailed:
            return "图片缩放失败，无法进行匹配。"
        }
    }
}
