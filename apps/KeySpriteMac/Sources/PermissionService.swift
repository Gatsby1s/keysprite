@preconcurrency import ApplicationServices
import AppKit
import Foundation

final class PermissionService {
    func refreshSnapshot(inputMonitoringStateOverride: PermissionState? = nil) -> PermissionSnapshot {
        PermissionSnapshot(
            accessibility: accessibilityState(),
            screenRecording: screenRecordingState(),
            inputMonitoring: inputMonitoringState(previous: inputMonitoringStateOverride),
            automation: .onDemand("只有在第一次控制某个目标应用时，系统才会弹 Automation 授权。")
        )
    }

    func requestAccessibilityPrompt() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func requestScreenRecordingPrompt() {
        _ = CGRequestScreenCaptureAccess()
    }

    func requestInputMonitoringPrompt() {
        _ = CGRequestListenEventAccess()
    }

    func requestFinderAutomationPrompt() -> Bool {
        let script = """
        tell application "Finder"
            get name of startup disk
        end tell
        """

        var errorInfo: NSDictionary?
        let result = NSAppleScript(source: script)?.executeAndReturnError(&errorInfo)
        return result != nil && errorInfo == nil
    }

    func openPrivacyPane(anchor: String? = nil) {
        let urlString: String
        if let anchor, !anchor.isEmpty {
            urlString = "x-apple.systempreferences:com.apple.preference.security?\(anchor)"
        } else {
            urlString = "x-apple.systempreferences:com.apple.preference.security"
        }

        guard let url = URL(string: urlString) else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    func resetPermissionCache(bundleIdentifier: String) throws {
        try reset(service: "Accessibility", bundleIdentifier: bundleIdentifier)
        try reset(service: "ScreenCapture", bundleIdentifier: bundleIdentifier)
        try reset(service: "ListenEvent", bundleIdentifier: bundleIdentifier)
    }

    private func accessibilityState() -> PermissionState {
        if AXIsProcessTrusted() {
            return .ready("可发送输入事件，并可读取大部分 Accessibility 控件。")
        }

        return .needsUserAction("当前未生效，无法稳定点击、输入和驱动窗口。如果系统设置里已经勾上但这里仍未就绪，说明系统里可能残留了旧权限记录，可用“修复权限缓存”后重新授权。")
    }

    private func screenRecordingState() -> PermissionState {
        if CGPreflightScreenCaptureAccess() {
            return .ready("可进行截图、找图和 OCR。")
        }

        return .needsUserAction("当前未生效，无法进行找图、OCR 和运行截图。如果系统设置里已经勾上但这里仍未就绪，说明系统里可能残留了旧权限记录，可用“修复权限缓存”后重新授权。")
    }

    private func inputMonitoringState(previous: PermissionState?) -> PermissionState {
        if CGPreflightListenEventAccess() {
            return .ready("可监听全局键鼠事件，用于录制器和热键诊断。")
        }

        if case let .needsUserAction(detail) = previous {
            return .needsUserAction(detail)
        }

        return .needsUserAction("当前未生效，录制全局键鼠需要输入监控。可点击“申请输入监控”触发系统授权；如果系统设置里已经勾上但这里仍未就绪，可能是旧权限记录未匹配当前应用签名，可先用“修复权限缓存”再重新授权。")
    }

    private func reset(service: String, bundleIdentifier: String) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", service, bundleIdentifier]

        let errorPipe = Pipe()
        process.standardError = errorPipe

        try process.run()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let message = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw PermissionRepairError.resetFailed(service: service, message: message)
        }
    }
}

private enum PermissionRepairError: LocalizedError {
    case resetFailed(service: String, message: String?)

    var errorDescription: String? {
        switch self {
        case let .resetFailed(service, message):
            if let message, !message.isEmpty {
                return "重置 \(service) 权限缓存失败：\(message)"
            }

            return "重置 \(service) 权限缓存失败。"
        }
    }
}
