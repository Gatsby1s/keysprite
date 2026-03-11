import CoreGraphics
@testable import KeySpriteMac
import XCTest

final class DisplayCaptureTests: XCTestCase {
    func testRetinaPixelCoordinatesMapBackToDisplayCoordinates() throws {
        let image = try makeImage(width: 3840, height: 2160)
        let capture = DisplayCapture(
            displayID: 1,
            bounds: CGRect(x: 0, y: 0, width: 1920, height: 1080),
            image: image
        )

        let mappedPoint = capture.point(forPixelPoint: CGPoint(x: 1920, y: 1080))

        XCTAssertEqual(mappedPoint.x, 960, accuracy: 0.5)
        XCTAssertEqual(mappedPoint.y, 540, accuracy: 0.5)
    }

    func testDisplayOffsetIsPreservedWhenMappingPixels() throws {
        let image = try makeImage(width: 2880, height: 1800)
        let capture = DisplayCapture(
            displayID: 2,
            bounds: CGRect(x: -1440, y: 180, width: 1440, height: 900),
            image: image
        )

        let mappedPoint = capture.point(forPixelPoint: CGPoint(x: 1440, y: 900))

        XCTAssertEqual(mappedPoint.x, -720, accuracy: 0.5)
        XCTAssertEqual(mappedPoint.y, 630, accuracy: 0.5)
    }

    private func makeImage(width: Int, height: Int) throws -> CGImage {
        guard
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ),
            let image = context.makeImage()
        else {
            throw XCTSkip("无法创建测试图片。")
        }

        return image
    }
}
