import AppKit
import Carbon
import ScratchpadCore
import XCTest
@testable import Scratchpad

final class ShortcutSettingsTests: XCTestCase {
    override func setUp() { _ = NSApplication.shared }

    func testRecorderSuspendsHotKeyAndCapturesCurrentDefault() throws {
        let button = ShortcutRecorderButton()
        var recordingStates: [Bool] = []
        var captured: KeyboardShortcut?
        button.onRecordingChange = { recordingStates.append($0) }
        button.onCapture = { captured = $0 }
        button.beginRecording()
        button.capture(try keyEvent(code: 2, flags: [.command, .shift], characters: "D"))
        XCTAssertEqual(recordingStates, [true, false])
        XCTAssertEqual(captured, .defaultValue)
        XCTAssertFalse(button.isRecording)
    }

    func testEscapeCancelsCaptureWithoutChangingShortcut() throws {
        let button = ShortcutRecorderButton()
        button.beginRecording()
        button.capture(try keyEvent(code: 53, flags: [], characters: "\u{1b}"))
        XCTAssertEqual(button.shortcut, .defaultValue)
        XCTAssertFalse(button.isRecording)
    }

    func testSettingsSavesOnlyWhenSaveIsPressedAndCancelsRecordingOnClose() throws {
        var saved: KeyboardShortcut?
        var states: [Bool] = []
        let controller = SettingsWindowController(onRecordingChange: { states.append($0) }, onSave: { saved = $0 })
        controller.recorder.beginRecording()
        controller.recorder.capture(try keyEvent(code: 14, flags: [.command, .option], characters: "e"))
        XCTAssertNil(saved)
        controller.saveSettings()
        XCTAssertEqual(saved?.display, "⌥⌘E")
        controller.recorder.beginRecording()
        XCTAssertFalse(controller.windowShouldClose(try XCTUnwrap(controller.window)))
        XCTAssertEqual(states, [true, false, true, false])
        XCTAssertFalse(controller.recorder.isRecording)
    }

    func testHotKeyConflictKeepsOriginalRegistration() throws {
        let original = KeyboardShortcut(keyCode: 80, modifiers: UInt32(controlKey | optionKey | shiftKey), keyLabel: "F19")
        let occupied = KeyboardShortcut(keyCode: 90, modifiers: original.modifiers, keyLabel: "F20")
        let hotKey: GlobalHotKey
        let blocker: GlobalHotKey
        do {
            hotKey = try GlobalHotKey(shortcut: original, onPress: {})
            blocker = try GlobalHotKey(shortcut: occupied, onPress: {})
        } catch { throw XCTSkip("Host owns test shortcut: \(error)") }
        try withExtendedLifetime(blocker) {
            XCTAssertThrowsError(try hotKey.update(to: occupied))
            XCTAssertEqual(hotKey.shortcut, original)
            XCTAssertThrowsError(try GlobalHotKey(shortcut: original, onPress: {}))
        }
        hotKey.suspend()
        try hotKey.resume()
    }

    func testSuccessfulHotKeyChangeReleasesOldAndOwnsNewCombination() throws {
        let original = KeyboardShortcut(keyCode: 80, modifiers: UInt32(controlKey | optionKey | shiftKey), keyLabel: "F19")
        let replacement = KeyboardShortcut(keyCode: 90, modifiers: original.modifiers, keyLabel: "F20")
        let hotKey: GlobalHotKey
        do { hotKey = try GlobalHotKey(shortcut: original, onPress: {}) }
        catch { throw XCTSkip("Host owns test shortcut: \(error)") }
        try hotKey.update(to: replacement)
        XCTAssertEqual(hotKey.shortcut, replacement)
        XCTAssertThrowsError(try GlobalHotKey(shortcut: replacement, onPress: {}))
        let oldKeyCanBeUsedAgain = try GlobalHotKey(shortcut: original, onPress: {})
        withExtendedLifetime(oldKeyCanBeUsedAgain) {}
    }

    private func keyEvent(code: UInt16, flags: NSEvent.ModifierFlags, characters: String) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                                      timestamp: 0, windowNumber: 0, context: nil, characters: characters,
                                      charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
    }
}
