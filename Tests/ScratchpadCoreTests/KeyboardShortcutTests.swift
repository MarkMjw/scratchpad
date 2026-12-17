import AppKit
import Carbon
import XCTest
@testable import ScratchpadCore

final class KeyboardShortcutTests: XCTestCase {
    func testDefaultIsShiftCommandD() {
        XCTAssertEqual(KeyboardShortcut.defaultValue.keyCode, UInt32(kVK_ANSI_D))
        XCTAssertEqual(KeyboardShortcut.defaultValue.modifiers, UInt32(shiftKey | cmdKey))
        XCTAssertEqual(KeyboardShortcut.defaultValue.display, "⇧⌘D")
    }

    func testRecordingMapsModifiersToTheSystemHotKey() throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.control, .option, .shift],
            timestamp: 0, windowNumber: 0, context: nil, characters: "D",
            charactersIgnoringModifiers: "D", isARepeat: false, keyCode: UInt16(kVK_ANSI_D)
        ))
        let shortcut = try KeyboardShortcut(event: event)
        XCTAssertEqual(shortcut.modifiers, UInt32(controlKey | optionKey | shiftKey))
        XCTAssertEqual(shortcut.display, "⌃⌥⇧D")
    }

    func testTypingKeyCannotBecomeGlobalShortcut() throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [.shift], timestamp: 0,
            windowNumber: 0, context: nil, characters: "D", charactersIgnoringModifiers: "D",
            isARepeat: false, keyCode: UInt16(kVK_ANSI_D)
        ))
        XCTAssertThrowsError(try KeyboardShortcut(event: event))
    }

    func testSavedShortcutSurvivesNewPreferencesInstance() throws {
        let suite = "dev.scratchpad.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preference = ShortcutPreferences(defaults: defaults)
        XCTAssertEqual(preference.shortcut, .defaultValue)
        let replacement = KeyboardShortcut(keyCode: 14, modifiers: UInt32(controlKey | optionKey), keyLabel: "E")
        try preference.save(replacement)
        XCTAssertEqual(ShortcutPreferences(defaults: defaults).shortcut, replacement)
        defaults.set(Data("invalid".utf8), forKey: "globalKeyboardShortcut")
        XCTAssertEqual(preference.shortcut, .defaultValue)
    }
}
