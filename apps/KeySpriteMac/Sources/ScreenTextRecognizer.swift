import ApplicationServices
import Foundation
import Vision

struct ScreenTextRecognizer: Sendable {
    private let displayCaptureProvider: DisplayCaptureProvider

    init(displayCaptureProvider: DisplayCaptureProvider = DisplayCaptureProvider()) {
        self.displayCaptureProvider = displayCaptureProvider
    }

    func recognizeCurrentScreenText() throws -> [String] {
        try displayCaptureProvider
            .captureActiveDisplays()
            .flatMap { capture in
                try recognizeText(in: capture.image)
            }
    }

    private func recognizeText(in image: CGImage) throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])

        return (request.results ?? []).compactMap { observation in
            observation.topCandidates(1).first?.string
        }
    }
}

enum ScreenTextRecognizerError: LocalizedError {
    case screenCaptureFailed

    var errorDescription: String? {
        switch self {
        case .screenCaptureFailed:
            return "无法抓取屏幕。请检查屏幕录制权限。"
        }
    }
}
