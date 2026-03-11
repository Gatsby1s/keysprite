import ApplicationServices
import Foundation
import SwiftUI

struct AutomationScript: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var tags: [String]
    let createdAt: Date
    var updatedAt: Date
    var steps: [AutomationStep]

    init(
        id: UUID = UUID(),
        name: String,
        tags: [String] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        steps: [AutomationStep] = []
    ) {
        self.id = id
        self.name = name
        self.tags = tags
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.steps = steps
    }
}

struct AutomationStep: Identifiable, Codable, Hashable {
    let id: UUID
    var kind: StepKind
    var isEnabled: Bool

    init(id: UUID = UUID(), kind: StepKind, isEnabled: Bool = true) {
        self.id = id
        self.kind = kind
        self.isEnabled = isEnabled
    }

    var title: String {
        kind.title
    }

    var detail: String {
        kind.detail
    }
}

struct ImageTemplateAsset: Identifiable, Hashable {
    let id: UUID
    var name: String
    let fileURL: URL
}

struct TemplateReference: Codable, Hashable {
    let id: UUID
    var name: String
}

enum StepKind: Codable, Hashable {
    case wait(milliseconds: Int)
    case waitForText(text: String, timeoutMilliseconds: Int)
    case waitForImage(template: TemplateReference, timeoutMilliseconds: Int)
    case leftClick(point: Point2D)
    case rightClick(point: Point2D)
    case clickImage(template: TemplateReference)
    case keyPress(keyCode: Int, modifiers: KeyModifiers)
    case typeText(String)
    case launchApplication(bundleIdentifier: String)
    case openURL(String)
    case runAppleScript(String)
}

extension StepKind {
    var title: String {
        switch self {
        case .wait:
            return "等待"
        case .waitForText:
            return "等待文字"
        case .waitForImage:
            return "等待图片"
        case .leftClick:
            return "左键点击"
        case .rightClick:
            return "右键点击"
        case .clickImage:
            return "图片点击"
        case .keyPress:
            return "按键"
        case .typeText:
            return "输入文本"
        case .launchApplication:
            return "启动应用"
        case .openURL:
            return "打开链接"
        case .runAppleScript:
            return "运行 AppleScript"
        }
    }

    var detail: String {
        switch self {
        case let .wait(milliseconds):
            return "\(milliseconds) ms"
        case let .waitForText(text, timeoutMilliseconds):
            return "\"\(text)\" · 超时 \(timeoutMilliseconds) ms"
        case let .waitForImage(template, timeoutMilliseconds):
            return "\(template.name) · 超时 \(timeoutMilliseconds) ms"
        case let .leftClick(point):
            return "(\(point.xString), \(point.yString))"
        case let .rightClick(point):
            return "(\(point.xString), \(point.yString))"
        case let .clickImage(template):
            return template.name
        case let .keyPress(keyCode, modifiers):
            let modifierText = modifiers.displayText
            let keyText = KeyCodeNames.displayName(for: keyCode)
            return modifierText.isEmpty ? keyText : "\(modifierText) + \(keyText)"
        case let .typeText(text):
            return text
        case let .launchApplication(bundleIdentifier):
            return bundleIdentifier
        case let .openURL(url):
            return url
        case let .runAppleScript(script):
            let firstLine = script.split(separator: "\n").first.map(String.init) ?? ""
            return firstLine.isEmpty ? "空脚本" : firstLine
        }
    }
}

struct Point2D: Codable, Hashable {
    var x: Double
    var y: Double

    init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    init(_ point: CGPoint) {
        self.x = point.x
        self.y = point.y
    }

    var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }

    var xString: String {
        String(format: "%.0f", x)
    }

    var yString: String {
        String(format: "%.0f", y)
    }
}

struct KeyModifiers: Codable, Hashable {
    var command: Bool
    var option: Bool
    var control: Bool
    var shift: Bool

    init(command: Bool = false, option: Bool = false, control: Bool = false, shift: Bool = false) {
        self.command = command
        self.option = option
        self.control = control
        self.shift = shift
    }

    init(flags: CGEventFlags) {
        self.command = flags.contains(.maskCommand)
        self.option = flags.contains(.maskAlternate)
        self.control = flags.contains(.maskControl)
        self.shift = flags.contains(.maskShift)
    }

    var cgEventFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if command {
            flags.insert(.maskCommand)
        }
        if option {
            flags.insert(.maskAlternate)
        }
        if control {
            flags.insert(.maskControl)
        }
        if shift {
            flags.insert(.maskShift)
        }
        return flags
    }

    var displayText: String {
        let items = [
            command ? "Cmd" : nil,
            option ? "Opt" : nil,
            control ? "Ctrl" : nil,
            shift ? "Shift" : nil,
        ].compactMap { $0 }

        return items.joined(separator: " + ")
    }
}

struct PermissionSnapshot {
    var accessibility: PermissionState
    var screenRecording: PermissionState
    var inputMonitoring: PermissionState
    var automation: PermissionState

    static let unknown = PermissionSnapshot(
        accessibility: .unknown("尚未检测"),
        screenRecording: .unknown("尚未检测"),
        inputMonitoring: .unknown("尚未检测"),
        automation: .onDemand("按需触发授权")
    )
}

enum PermissionState: Equatable {
    case ready(String)
    case needsUserAction(String)
    case verificationRequired(String)
    case onDemand(String)
    case unknown(String)

    var title: String {
        switch self {
        case .ready:
            return "已就绪"
        case .needsUserAction:
            return "需处理"
        case .verificationRequired:
            return "待验证"
        case .onDemand:
            return "按需授权"
        case .unknown:
            return "待检测"
        }
    }

    var detail: String {
        switch self {
        case let .ready(detail),
            let .needsUserAction(detail),
            let .verificationRequired(detail),
            let .onDemand(detail),
            let .unknown(detail):
            return detail
        }
    }

    var color: Color {
        switch self {
        case .ready:
            return .green
        case .needsUserAction:
            return .orange
        case .verificationRequired:
            return .blue
        case .onDemand:
            return .blue
        case .unknown:
            return .gray
        }
    }
}

enum RecorderState: Equatable {
    case idle
    case recording(stepCount: Int)

    var title: String {
        switch self {
        case .idle:
            return "未录制"
        case let .recording(stepCount):
            return "录制中 · \(stepCount) 步"
        }
    }
}

enum RunnerState: Equatable {
    case idle
    case running(scriptName: String, currentStep: Int, totalSteps: Int)
    case finished
    case cancelled
    case failed(String)

    var title: String {
        switch self {
        case .idle:
            return "空闲"
        case let .running(scriptName, currentStep, totalSteps):
            return "运行中 · \(scriptName) (\(currentStep)/\(totalSteps))"
        case .finished:
            return "运行完成"
        case .cancelled:
            return "已停止"
        case .failed:
            return "运行失败"
        }
    }

    var detail: String {
        switch self {
        case .idle:
            return "等待运行脚本。"
        case let .running(scriptName, currentStep, totalSteps):
            return "\(scriptName) 正在执行第 \(currentStep) / \(totalSteps) 步。"
        case .finished:
            return "脚本已执行完毕。"
        case .cancelled:
            return "脚本被用户中断。"
        case let .failed(message):
            return message
        }
    }

    var color: Color {
        switch self {
        case .idle:
            return .blue
        case .running:
            return .green
        case .finished:
            return .green
        case .cancelled:
            return .orange
        case .failed:
            return .red
        }
    }
}

struct LogEntry: Identifiable, Hashable {
    enum Level: String {
        case info = "INFO"
        case warning = "WARN"
        case error = "ERROR"

        var color: Color {
            switch self {
            case .info:
                return .secondary
            case .warning:
                return .orange
            case .error:
                return .red
            }
        }
    }

    let id: UUID
    let timestamp: Date
    let level: Level
    let message: String

    init(id: UUID = UUID(), timestamp: Date = Date(), level: Level, message: String) {
        self.id = id
        self.timestamp = timestamp
        self.level = level
        self.message = message
    }
}

enum HotkeyAction: UInt32 {
    case toggleRun = 1
    case toggleRecord = 2
    case emergencyStop = 3
}

struct DiagnosticItem: Identifiable, Hashable {
    let id: String
    let title: String
    let value: String
    let detail: String
}

enum KeyCodeNames {
    static func displayName(for keyCode: Int) -> String {
        switch keyCode {
        case 36:
            return "Return"
        case 48:
            return "Tab"
        case 49:
            return "Space"
        case 51:
            return "Delete"
        case 53:
            return "Escape"
        case 96:
            return "F5"
        case 97:
            return "F6"
        case 98:
            return "F7"
        case 100:
            return "F8"
        case 101:
            return "F9"
        case 109:
            return "F10"
        case 123:
            return "Left Arrow"
        case 124:
            return "Right Arrow"
        case 125:
            return "Down Arrow"
        case 126:
            return "Up Arrow"
        default:
            return "KeyCode \(keyCode)"
        }
    }
}
