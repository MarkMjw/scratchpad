import AppKit
import ScratchpadCore
import XCTest
@testable import Scratchpad

final class ThemeSettingsTests: XCTestCase {
    private var directory: URL!
    private var store: NoteStore!
    private var frameNames: Set<String> = []

    override func setUpWithError() throws {
        _ = NSApplication.shared
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = NoteStore(directory: directory)
    }

    override func tearDownWithError() throws {
        frameNames.forEach { NSWindow.removeFrame(usingName: $0) }
        if let directory, FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    func testDarkModeColorsEditorChromeAndSwitchesLive() throws {
        let controller = makeController(themeMode: .dark)
        controller.showAndFocus()
        let window = try XCTUnwrap(controller.window)
        let root = try XCTUnwrap(window.contentView)
        root.layoutSubtreeIfNeeded()
        let editor = try XCTUnwrap(descendants(of: root).compactMap { $0 as? NoteTextView }.first)
        XCTAssertEqual(window.appearance?.name, .darkAqua)
        XCTAssertEqual(window.backgroundColor, EditorTheme.solarizedDark.background)
        XCTAssertEqual(editor.backgroundColor, EditorTheme.solarizedDark.background)
        XCTAssertEqual(editor.textColor, EditorTheme.solarizedDark.text)
        XCTAssertEqual(root.layer?.backgroundColor, EditorTheme.solarizedDark.background.cgColor)

        editor.string = "# 标题"
        editor.normalizeTextStyle()
        editor.refreshHighlighting()
        let darkHeading = try XCTUnwrap(editor.layoutManager?.temporaryAttributes(
            atCharacterIndex: 0, effectiveRange: nil)[.foregroundColor] as? NSColor)
        XCTAssertEqual(darkHeading, EditorTheme.solarizedDark.blue)

        controller.updateTheme(mode: .light)
        root.layoutSubtreeIfNeeded()
        let updated = try XCTUnwrap(descendants(of: root).compactMap { $0 as? NoteTextView }.first)
        XCTAssertTrue(updated === editor)
        XCTAssertEqual(window.appearance?.name, .aqua)
        XCTAssertEqual(window.backgroundColor, EditorTheme.solarizedLight.background)
        XCTAssertEqual(updated.backgroundColor, EditorTheme.solarizedLight.background)
        XCTAssertEqual(updated.textColor, EditorTheme.solarizedLight.text)
        XCTAssertEqual(root.layer?.backgroundColor, EditorTheme.solarizedLight.background.cgColor)
        let lightHeading = try XCTUnwrap(updated.layoutManager?.temporaryAttributes(
            atCharacterIndex: 0, effectiveRange: nil)[.foregroundColor] as? NSColor)
        XCTAssertEqual(lightHeading, EditorTheme.solarizedLight.blue)
    }

    func testSettingsThemePickerNotifiesAndRefreshesWindow() throws {
        var selected: [ThemeMode] = []
        let controller = SettingsWindowController(
            themeMode: .light,
            onRecordingChange: { _ in },
            onSave: { _ in },
            onThemeChange: { selected.append($0) }
        )
        let window = try XCTUnwrap(controller.window)
        XCTAssertEqual(controller.themePicker.numberOfItems, ThemeMode.allCases.count)
        XCTAssertEqual(controller.themePicker.titleOfSelectedItem, ThemeMode.light.title)
        controller.themePicker.selectItem(at: 0)
        controller.themePicker.sendAction(controller.themePicker.action, to: controller.themePicker.target)
        XCTAssertEqual(selected, [.dark])
        XCTAssertEqual(window.appearance?.name, .darkAqua)
        XCTAssertEqual(window.backgroundColor, EditorTheme.solarizedDark.background)
        controller.updateTheme(mode: .eyeCare)
        XCTAssertEqual(window.appearance?.name, .aqua)
        XCTAssertEqual(window.backgroundColor, EditorTheme.eyeCare.background)
        controller.updateTheme(mode: .system)
        XCTAssertNil(window.appearance)
    }

    func testSettingsAndStatusMenusProvideFourThemeModes() throws {
        let delegate = AppDelegate()
        let appMenu = delegate.makeApplicationMenu()
        let settingsMenu = try XCTUnwrap(appMenu.items.compactMap(\.submenu).first { $0.title == "设置" })
        let themeItem = try XCTUnwrap(settingsMenu.items.first { $0.title == "主题模式" })
        let appThemeItems = try XCTUnwrap(themeItem.submenu?.items)
        XCTAssertEqual(appThemeItems.map(\.title), ["深色", "浅色", "护眼", "跟随系统"])
        XCTAssertTrue(appThemeItems.allSatisfy { $0.target === delegate })
        XCTAssertEqual(appThemeItems.filter { $0.state == .on }.count, 1)

        let statusMenu = delegate.makeStatusMenu()
        let statusTheme = try XCTUnwrap(statusMenu.items.first { $0.title == "主题模式" })
        XCTAssertEqual(statusTheme.submenu?.items.map(\.title), ["深色", "浅色", "护眼", "跟随系统"])
        let darkItem = try XCTUnwrap(statusTheme.submenu?.items.first)
        delegate.selectThemeFromMenu(darkItem)
        XCTAssertEqual(statusTheme.submenu?.items.filter { $0.state == .on }.map(\.title), ["深色"])
    }

    func testNoteWindowFooterProvidesSettingsEntryAndEyeCareTheme() throws {
        let controller = makeController(themeMode: .eyeCare)
        controller.showAndFocus()
        var opened = 0
        controller.onOpenSettings = { opened += 1 }
        let root = try XCTUnwrap(controller.window?.contentView)
        root.layoutSubtreeIfNeeded()
        let button = try XCTUnwrap(descendants(of: root).compactMap { $0 as? NSButton }
            .first { $0.title == "设置" })
        XCTAssertFalse(button.isHidden)
        XCTAssertEqual(button.accessibilityLabel(), "设置")
        button.performClick(nil)
        XCTAssertEqual(opened, 1)
        XCTAssertEqual(controller.window?.appearance?.name, .aqua)
        XCTAssertEqual(controller.window?.backgroundColor, EditorTheme.eyeCare.background)
    }

    func testFileMenuProvidesCommandTNewTabShortcut() throws {
        let delegate = AppDelegate()
        let menu = delegate.makeApplicationMenu()
        let fileMenu = try XCTUnwrap(menu.items.compactMap(\.submenu).first { $0.title == "文件" })
        let item = try XCTUnwrap(fileMenu.items.first { $0.title == "新建标签页" })
        XCTAssertEqual(item.keyEquivalent, "t")
        XCTAssertEqual(item.keyEquivalentModifierMask, [.command])
        XCTAssertTrue(item.target === delegate)
        XCTAssertEqual(item.action, #selector(AppDelegate.newTabFromMenu))
    }

    private func makeController(themeMode: ThemeMode) -> NoteWindowController {
        let frameName = "ScratchpadThemeTests-\(UUID().uuidString)"
        frameNames.insert(frameName)
        return NoteWindowController(store: store, themeMode: themeMode, frameAutosaveName: frameName)
    }

    private func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
