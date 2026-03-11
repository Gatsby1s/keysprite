import Carbon
import Foundation

final class HotkeyManager {
    var onAction: ((HotkeyAction) -> Void)?

    private var handlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef?] = []

    func install() {
        guard handlerRef == nil else {
            return
        }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetApplicationEventTarget(),
            hotkeyEventHandler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &handlerRef
        )

        register(action: .toggleRun, keyCode: UInt32(kVK_F8))
        register(action: .toggleRecord, keyCode: UInt32(kVK_F9))
        register(action: .emergencyStop, keyCode: UInt32(kVK_F10))
    }

    private func register(action: HotkeyAction, keyCode: UInt32) {
        let hotKeyID = EventHotKeyID(signature: OSType(0x4B595350), id: action.rawValue)
        var reference: EventHotKeyRef?
        RegisterEventHotKey(keyCode, 0, hotKeyID, GetApplicationEventTarget(), 0, &reference)
        hotKeyRefs.append(reference)
    }

    fileprivate func handle(event: EventRef?) -> OSStatus {
        guard let event else {
            return noErr
        }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )

        guard status == noErr, let action = HotkeyAction(rawValue: hotKeyID.id) else {
            return status
        }

        onAction?(action)
        return noErr
    }
}

private let hotkeyEventHandler: EventHandlerUPP = { _, event, userData in
    guard let userData else {
        return noErr
    }

    let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
    return manager.handle(event: event)
}
