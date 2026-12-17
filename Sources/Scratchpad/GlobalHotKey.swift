import Carbon
import ScratchpadCore

final class GlobalHotKey {
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let onPress: () -> Void
    private(set) var shortcut: KeyboardShortcut
    private let identifier = EventHotKeyID(signature: 0x53504144, id: 1) // SPAD

    init(shortcut: KeyboardShortcut = .defaultValue, onPress: @escaping () -> Void) throws {
        self.onPress = onPress
        self.shortcut = shortcut
        var event = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, context in
                guard let event, let context else { return OSStatus(eventNotHandledErr) }
                let owner = Unmanaged<GlobalHotKey>.fromOpaque(context).takeUnretainedValue()
                var received = EventHotKeyID()
                let status = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &received
                )
                guard status == noErr,
                      received.signature == owner.identifier.signature,
                      received.id == owner.identifier.id else {
                    return OSStatus(eventNotHandledErr)
                }
                owner.onPress()
                return noErr
            },
            1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler
        )
        guard installStatus == noErr else {
            throw RegistrationError(status: installStatus, shortcut: shortcut)
        }

        let status = RegisterEventHotKey(
            shortcut.keyCode, shortcut.modifiers, identifier,
            GetApplicationEventTarget(), 0, &hotKey
        )
        guard status == noErr else {
            if let handler { RemoveEventHandler(handler) }
            handler = nil
            throw RegistrationError(status: status, shortcut: shortcut)
        }
    }

    /// Register the replacement first so a conflict never disables the old shortcut.
    func update(to replacement: KeyboardShortcut) throws {
        guard replacement.isValid else { throw KeyboardShortcut.CaptureError.missingModifier }
        if replacement.keyCode == shortcut.keyCode && replacement.modifiers == shortcut.modifiers {
            try resume()
            shortcut = replacement
            return
        }
        let newKey = try register(replacement)
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = newKey
        shortcut = replacement
    }

    func suspend() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }

    func resume() throws {
        guard hotKey == nil else { return }
        hotKey = try register(shortcut)
    }

    private func register(_ shortcut: KeyboardShortcut) throws -> EventHotKeyRef {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, identifier,
                                         GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { throw RegistrationError(status: status, shortcut: shortcut) }
        return ref
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let handler { RemoveEventHandler(handler) }
    }

    struct RegistrationError: LocalizedError {
        let status: OSStatus
        let shortcut: KeyboardShortcut
        var errorDescription: String? {
            "无法注册 \(shortcut.display)（系统错误 \(status)）。请检查其他应用是否占用了这个快捷键。"
        }
    }
}
