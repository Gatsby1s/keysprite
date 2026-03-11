@preconcurrency import ApplicationServices
import CoreGraphics
import Foundation

struct DisplayCapture {
    let displayID: CGDirectDisplayID
    let bounds: CGRect
    let image: CGImage

    func point(forPixelPoint pixelPoint: CGPoint) -> CGPoint {
        let scaleX = bounds.width / CGFloat(image.width)
        let scaleY = bounds.height / CGFloat(image.height)

        return CGPoint(
            x: bounds.minX + pixelPoint.x * scaleX,
            y: bounds.minY + pixelPoint.y * scaleY
        )
    }
}

struct DisplayCaptureProvider: Sendable {
    func captureActiveDisplays() throws -> [DisplayCapture] {
        let displayIDs = try activeDisplayIDs()
        let captures = displayIDs.compactMap { displayID -> DisplayCapture? in
            guard let image = CGDisplayCreateImage(displayID) else {
                return nil
            }

            return DisplayCapture(
                displayID: displayID,
                bounds: CGDisplayBounds(displayID),
                image: image
            )
        }

        guard !captures.isEmpty else {
            throw DisplayCaptureError.captureFailed
        }

        return captures.sorted { lhs, rhs in
            let lhsIsMain = CGDisplayIsMain(lhs.displayID) != 0
            let rhsIsMain = CGDisplayIsMain(rhs.displayID) != 0

            if lhsIsMain != rhsIsMain {
                return lhsIsMain && !rhsIsMain
            }

            if lhs.bounds.minX != rhs.bounds.minX {
                return lhs.bounds.minX < rhs.bounds.minX
            }

            return lhs.bounds.minY < rhs.bounds.minY
        }
    }

    private func activeDisplayIDs(maxDisplays: Int = 32) throws -> [CGDirectDisplayID] {
        var activeCount: UInt32 = 0
        var displayIDs = [CGDirectDisplayID](repeating: 0, count: maxDisplays)
        let error = CGGetActiveDisplayList(UInt32(maxDisplays), &displayIDs, &activeCount)

        guard error == .success else {
            throw DisplayCaptureError.displayEnumerationFailed(error.rawValue)
        }

        return Array(displayIDs.prefix(Int(activeCount)))
    }
}

enum DisplayCaptureError: LocalizedError {
    case displayEnumerationFailed(Int32)
    case captureFailed

    var errorDescription: String? {
        switch self {
        case let .displayEnumerationFailed(code):
            return "无法枚举显示器：\(code)"
        case .captureFailed:
            return "无法抓取任何显示器画面。请检查屏幕录制权限。"
        }
    }
}
