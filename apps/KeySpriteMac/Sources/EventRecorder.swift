@preconcurrency import ApplicationServices
import Carbon
import Foundation

final class EventRecorder {
    var onStepRecorded: ((AutomationStep) -> Void)?
    var onStatusChanged: ((String) -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var recordedSteps: [AutomationStep] = []
    private var lastEventTime: Date?
    private var ignoreLocalEventsBefore: Date = .distantPast
    private let currentProcessID = ProcessInfo.processInfo.processIdentifier

    func start() throws {
        guard eventTap == nil else {
            throw RecorderError.alreadyRecording
        }

        recordedSteps = []
        lastEventTime = nil
        ignoreLocalEventsBefore = Date().addingTimeInterval(0.35)

        let eventMask =
            (CGEventMask(1 << CGEventType.leftMouseDown.rawValue)) |
            (CGEventMask(1 << CGEventType.rightMouseDown.rawValue)) |
            (CGEventMask(1 << CGEventType.keyDown.rawValue))

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: recorderTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            throw RecorderError.tapCreationFailed
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source

        onStatusChanged?("录制器事件监听已启动。请切到目标应用操作，按 F9 结束录制。")
    }

    func stop() -> [AutomationStep] {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }

        if let eventTap {
            CFMachPortInvalidate(eventTap)
        }

        runLoopSource = nil
        eventTap = nil

        lastEventTime = nil
        ignoreLocalEventsBefore = .distantPast

        return recordedSteps
    }

    fileprivate func handle(eventType: CGEventType, event: CGEvent) {
        if shouldIgnoreBootstrapEvent(eventType: eventType, event: event) {
            return
        }

        switch eventType {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
                onStatusChanged?("录制器监听被系统暂时关闭，已自动恢复。")
            }
            return

        default:
            break
        }

        let now = Date()
        if let lastEventTime {
            let delta = now.timeIntervalSince(lastEventTime)
            let milliseconds = Int((delta * 1000).rounded())
            if milliseconds >= 120 {
                append(step: AutomationStep(kind: .wait(milliseconds: milliseconds)))
            }
        }
        lastEventTime = now

        switch eventType {
        case .leftMouseDown:
            append(step: AutomationStep(kind: .leftClick(point: Point2D(event.location))))

        case .rightMouseDown:
            append(step: AutomationStep(kind: .rightClick(point: Point2D(event.location))))

        case .keyDown:
            let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
            guard !reservedKeyCodes.contains(keyCode) else {
                return
            }

            let modifiers = KeyModifiers(flags: event.flags)
            append(step: AutomationStep(kind: .keyPress(keyCode: keyCode, modifiers: modifiers)))

        default:
            break
        }
    }

    private func append(step: AutomationStep) {
        recordedSteps.append(step)
        onStepRecorded?(step)
    }

    private func shouldIgnoreBootstrapEvent(eventType: CGEventType, event: CGEvent) -> Bool {
        guard Date() < ignoreLocalEventsBefore else {
            return false
        }

        let targetProcessID = pid_t(event.getIntegerValueField(.eventTargetUnixProcessID))
        guard targetProcessID == currentProcessID else {
            return false
        }

        switch eventType {
        case .leftMouseDown, .rightMouseDown:
            return true
        case .keyDown:
            let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
            return reservedKeyCodes.contains(keyCode)
        default:
            return false
        }
    }

    private var reservedKeyCodes: Set<Int> {
        [Int(kVK_F8), Int(kVK_F9), Int(kVK_F10)]
    }
}

private let recorderTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else {
        return nil
    }

    let recorder = Unmanaged<EventRecorder>.fromOpaque(userInfo).takeUnretainedValue()
    recorder.handle(eventType: type, event: event)
    return Unmanaged.passUnretained(event)
}

private enum RecorderError: LocalizedError {
    case alreadyRecording
    case tapCreationFailed

    var errorDescription: String? {
        switch self {
        case .alreadyRecording:
            return "录制器已经在运行。"
        case .tapCreationFailed:
            return "无法创建全局事件监听。请检查输入监控和辅助功能权限；如果系统里已经开启但仍失败，可用“修复权限缓存”后重新授权。"
        }
    }
}
