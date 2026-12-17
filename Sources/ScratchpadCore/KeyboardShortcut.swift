import AppKit
import Carbon

public struct KeyboardShortcut: Codable, Equatable {
    public let keyCode: UInt32
    public let modifiers: UInt32
    public let keyLabel: String

    public static let defaultValue = KeyboardShortcut(
        keyCode: UInt32(kVK_ANSI_D), modifiers: UInt32(shiftKey | cmdKey), keyLabel: "D"
    )

    public init(keyCode: UInt32, modifiers: UInt32, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    public init(event: NSEvent) throws {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard !flags.intersection([.command, .option, .control]).isEmpty else {
            throw CaptureError.missingModifier
        }
        var mask: UInt32 = 0
        if flags.contains(.control) { mask |= UInt32(controlKey) }
        if flags.contains(.option) { mask |= UInt32(optionKey) }
        if flags.contains(.shift) { mask |= UInt32(shiftKey) }
        if flags.contains(.command) { mask |= UInt32(cmdKey) }
        let specialKeys: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 117: "⌦",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
            98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
            105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
            79: "F18", 80: "F19", 90: "F20"
        ]
        let characters = event.charactersIgnoringModifiers ?? ""
        let label = specialKeys[event.keyCode] ?? characters.uppercased()
        guard !label.isEmpty, !label.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
            throw CaptureError.unsupportedKey
        }
        self.init(keyCode: UInt32(event.keyCode), modifiers: mask, keyLabel: label)
    }

    public var display: String {
        var value = ""
        for (mask, symbol) in [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")] {
            if modifiers & UInt32(mask) != 0 { value += symbol }
        }
        return value + keyLabel
    }

    public var isValid: Bool {
        let allowed = UInt32(controlKey | optionKey | shiftKey | cmdKey)
        return keyCode <= 127 && !keyLabel.isEmpty &&
            modifiers & UInt32(controlKey | optionKey | cmdKey) != 0 &&
            modifiers & ~allowed == 0
    }

    public enum CaptureError: LocalizedError {
        case missingModifier, unsupportedKey
        public var errorDescription: String? {
            switch self {
            case .missingModifier: return "请至少包含 Command、Option 或 Control 中的一个修饰键。"
            case .unsupportedKey: return "无法识别这个按键，请选择另一个快捷键。"
            }
        }
    }
}

public final class ShortcutPreferences {
    private let defaults: UserDefaults
    private let key = "globalKeyboardShortcut"

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var shortcut: KeyboardShortcut {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(KeyboardShortcut.self, from: data),
              value.isValid else { return .defaultValue }
        return value
    }

    public func save(_ shortcut: KeyboardShortcut) throws {
        guard shortcut.isValid else { throw KeyboardShortcut.CaptureError.missingModifier }
        defaults.set(try JSONEncoder().encode(shortcut), forKey: key)
    }
}
