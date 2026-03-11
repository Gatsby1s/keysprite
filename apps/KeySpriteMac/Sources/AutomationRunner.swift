import ApplicationServices
import AppKit
import Foundation

@MainActor
final class AutomationRunner {
    private let logStore: LogStore
    private let screenTextRecognizer: ScreenTextRecognizer
    private let imageTemplateStore: ImageTemplateStore
    private let imageMatcher: ImageMatcher
    private var task: Task<Void, Never>?

    var onStateChange: ((RunnerState) -> Void)?

    init(
        logStore: LogStore,
        screenTextRecognizer: ScreenTextRecognizer = ScreenTextRecognizer(),
        imageTemplateStore: ImageTemplateStore = ImageTemplateStore(),
        imageMatcher: ImageMatcher = ImageMatcher()
    ) {
        self.logStore = logStore
        self.screenTextRecognizer = screenTextRecognizer
        self.imageTemplateStore = imageTemplateStore
        self.imageMatcher = imageMatcher
    }

    func run(script: AutomationScript) {
        stop()

        task = Task { [weak self] in
            await self?.perform(script: script)
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func perform(script: AutomationScript) async {
        let enabledSteps = script.steps.filter(\.isEnabled)
        onStateChange?(.running(scriptName: script.name, currentStep: 0, totalSteps: max(enabledSteps.count, 1)))
        logStore.beginRun(named: script.name)

        guard !enabledSteps.isEmpty else {
            logStore.append(level: .warning, message: "脚本没有可执行步骤。")
            onStateChange?(.failed("脚本没有可执行步骤。"))
            return
        }

        do {
            for (index, step) in enabledSteps.enumerated() {
                try Task.checkCancellation()
                onStateChange?(.running(scriptName: script.name, currentStep: index + 1, totalSteps: enabledSteps.count))
                logStore.append(level: .info, message: "执行：\(step.title) - \(step.detail)")
                try await execute(step)
            }

            logStore.append(level: .info, message: "脚本执行完成。")
            onStateChange?(.finished)
        } catch is CancellationError {
            logStore.append(level: .warning, message: "脚本已停止。")
            onStateChange?(.cancelled)
        } catch {
            logStore.append(level: .error, message: error.localizedDescription)
            onStateChange?(.failed(error.localizedDescription))
        }
    }

    private func execute(_ step: AutomationStep) async throws {
        switch step.kind {
        case let .wait(milliseconds):
            try await Task.sleep(nanoseconds: UInt64(milliseconds) * 1_000_000)

        case let .waitForText(text, timeoutMilliseconds):
            try await waitForText(text, timeoutMilliseconds: timeoutMilliseconds)

        case let .waitForImage(template, timeoutMilliseconds):
            try await waitForImage(template, timeoutMilliseconds: timeoutMilliseconds)

        case let .leftClick(point):
            try postMouseClick(at: point.cgPoint, button: .left)

        case let .rightClick(point):
            try postMouseClick(at: point.cgPoint, button: .right)

        case let .clickImage(template):
            try await clickImage(template)

        case let .keyPress(keyCode, modifiers):
            try postKeyPress(keyCode: keyCode, modifiers: modifiers)

        case let .typeText(text):
            try postText(text)

        case let .launchApplication(bundleIdentifier):
            try await launchApplication(bundleIdentifier: bundleIdentifier)

        case let .openURL(urlString):
            try openURL(urlString)

        case let .runAppleScript(script):
            try runAppleScript(script)
        }
    }

    private func postMouseClick(at point: CGPoint, button: CGMouseButton) throws {
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            throw RunnerError.eventSourceUnavailable
        }

        let moved = CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: button)
        let downType: CGEventType = button == .right ? .rightMouseDown : .leftMouseDown
        let upType: CGEventType = button == .right ? .rightMouseUp : .leftMouseUp

        guard
            let down = CGEvent(mouseEventSource: source, mouseType: downType, mouseCursorPosition: point, mouseButton: button),
            let up = CGEvent(mouseEventSource: source, mouseType: upType, mouseCursorPosition: point, mouseButton: button)
        else {
            throw RunnerError.eventCreationFailed
        }

        moved?.post(tap: .cghidEventTap)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func postKeyPress(keyCode: Int, modifiers: KeyModifiers) throws {
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            throw RunnerError.eventSourceUnavailable
        }

        guard
            let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: true),
            let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: false)
        else {
            throw RunnerError.eventCreationFailed
        }

        down.flags = modifiers.cgEventFlags
        up.flags = modifiers.cgEventFlags
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private func postText(_ text: String) throws {
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            throw RunnerError.eventSourceUnavailable
        }

        for scalar in text.unicodeScalars {
            guard
                let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else {
                throw RunnerError.eventCreationFailed
            }

            var buffer = [UniChar(scalar.value)]
            down.keyboardSetUnicodeString(stringLength: 1, unicodeString: &buffer)
            up.keyboardSetUnicodeString(stringLength: 1, unicodeString: &buffer)
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
    }

    private func launchApplication(bundleIdentifier: String) async throws {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            throw RunnerError.applicationNotFound(bundleIdentifier)
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private func openURL(_ urlString: String) throws {
        guard let url = URL(string: urlString), NSWorkspace.shared.open(url) else {
            throw RunnerError.invalidURL(urlString)
        }
    }

    private func runAppleScript(_ script: String) throws {
        var errorInfo: NSDictionary?
        let result = NSAppleScript(source: script)?.executeAndReturnError(&errorInfo)

        if result == nil, let errorInfo {
            throw RunnerError.appleScriptFailed(errorInfo.description)
        }
    }

    private func waitForText(_ text: String, timeoutMilliseconds: Int) async throws {
        let deadline = Date().addingTimeInterval(Double(timeoutMilliseconds) / 1000.0)
        let normalizedQuery = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard !normalizedQuery.isEmpty else {
            throw RunnerError.ocrQueryEmpty
        }

        while Date() < deadline {
            try Task.checkCancellation()

            if try await currentScreenText().contains(where: { $0.localizedCaseInsensitiveContains(normalizedQuery) }) {
                return
            }

            try await Task.sleep(nanoseconds: 500_000_000)
        }

        throw RunnerError.ocrTimeout(text)
    }

    private func currentScreenText() async throws -> [String] {
        let recognizer = screenTextRecognizer
        return try await Task.detached(priority: .userInitiated) {
            try recognizer.recognizeCurrentScreenText()
        }.value
    }

    private func waitForImage(_ template: TemplateReference, timeoutMilliseconds: Int) async throws {
        let deadline = Date().addingTimeInterval(Double(timeoutMilliseconds) / 1000.0)

        while Date() < deadline {
            try Task.checkCancellation()
            if try await locateTemplate(template) != nil {
                return
            }
            try await Task.sleep(nanoseconds: 500_000_000)
        }

        throw RunnerError.imageNotFound(template.name)
    }

    private func clickImage(_ template: TemplateReference) async throws {
        guard let point = try await locateTemplate(template) else {
            throw RunnerError.imageNotFound(template.name)
        }

        try postMouseClick(at: point, button: .left)
    }

    private func locateTemplate(_ template: TemplateReference) async throws -> CGPoint? {
        guard let asset = imageTemplateStore.asset(withID: template.id) else {
            throw RunnerError.templateMissing(template.name)
        }

        let matcher = imageMatcher
        let fileURL = asset.fileURL
        return try await Task.detached(priority: .userInitiated) {
            try matcher.locate(templateAt: fileURL)
        }.value
    }
}

private enum RunnerError: LocalizedError {
    case eventSourceUnavailable
    case eventCreationFailed
    case applicationNotFound(String)
    case invalidURL(String)
    case appleScriptFailed(String)
    case screenCaptureFailed
    case ocrTimeout(String)
    case ocrQueryEmpty
    case templateMissing(String)
    case imageNotFound(String)

    var errorDescription: String? {
        switch self {
        case .eventSourceUnavailable:
            return "无法创建系统事件源。请检查辅助功能权限。"
        case .eventCreationFailed:
            return "无法创建输入事件。"
        case let .applicationNotFound(bundleIdentifier):
            return "找不到应用：\(bundleIdentifier)"
        case let .invalidURL(url):
            return "无效链接：\(url)"
        case let .appleScriptFailed(message):
            return "AppleScript 执行失败：\(message)"
        case .screenCaptureFailed:
            return "无法抓取屏幕。请检查屏幕录制权限。"
        case let .ocrTimeout(text):
            return "等待文字超时：\(text)"
        case .ocrQueryEmpty:
            return "等待文字步骤不能为空。"
        case let .templateMissing(name):
            return "找不到图片模板：\(name)"
        case let .imageNotFound(name):
            return "屏幕上未找到图片模板：\(name)"
        }
    }
}
