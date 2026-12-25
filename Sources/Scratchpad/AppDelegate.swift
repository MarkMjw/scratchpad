import AppKit
import ScratchpadCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var hotKey: GlobalHotKey?
    private var noteWindow: NoteWindowController?
    private var settingsWindow: SettingsWindowController?
    private let preferences = ShortcutPreferences()
    private let themePreferences = ThemePreferences()
    private var showMenuItem: NSMenuItem?
    private var themeMenuItems: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = themePreferences.mode.windowAppearance
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(systemThemeDidChange),
            name: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil
        )
        setupApplicationMenu()
        setupStatusItem()
        let controller = NoteWindowController(
            store: NoteStore(), shortcut: preferences.shortcut, themeMode: themePreferences.mode
        )
        noteWindow = controller
        controller.onOpenSettings = { [weak self] in self?.showSettings() }
        controller.showAndFocus()
        do {
            hotKey = try GlobalHotKey(shortcut: preferences.shortcut) { [weak self] in self?.noteWindow?.handleShortcut() }
        } catch {
            let alert = NSAlert()
            alert.messageText = "全局快捷键不可用"
            alert.informativeText = "\(error.localizedDescription)\n仍可使用菜单栏图标打开笔记。"
            alert.addButton(withTitle: "知道了")
            if let window = controller.window { alert.beginSheetModal(for: window) }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        noteWindow?.confirmQuit() == false ? .terminateCancel : .terminateNow
    }

    func applicationWillResignActive(_ notification: Notification) { noteWindow?.flushSave() }

    @objc private func showNote() { noteWindow?.showAndFocus() }

    @objc func newTabFromMenu() {
        guard let noteWindow else { return }
        _ = noteWindow.addTab()
        noteWindow.showAndFocus()
    }

    @objc private func systemThemeDidChange() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.themePreferences.mode == .system else { return }
            self.applyThemeMode(.system, save: false)
        }
    }

    private func applyThemeMode(_ mode: ThemeMode, save: Bool = true) {
        if save { themePreferences.mode = mode }
        NSApp.appearance = mode.windowAppearance
        noteWindow?.updateTheme(mode: mode)
        settingsWindow?.updateTheme(mode: mode)
        syncThemeMenuStates(mode)
    }

    @objc func selectThemeFromMenu(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = ThemeMode(rawValue: raw) else { return }
        applyThemeMode(mode)
    }

    private func syncThemeMenuStates(_ mode: ThemeMode) {
        for item in themeMenuItems {
            item.state = item.representedObject as? String == mode.rawValue ? .on : .off
        }
    }

    func makeThemeMenu() -> NSMenu {
        let menu = NSMenu(title: "主题模式")
        for mode in ThemeMode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(selectThemeFromMenu(_:)), keyEquivalent: "")
            item.representedObject = mode.rawValue
            item.target = self
            themeMenuItems.append(item)
            menu.addItem(item)
        }
        syncThemeMenuStates(themePreferences.mode)
        return menu
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(
                themeMode: themePreferences.mode,
                onRecordingChange: { [weak self] recording in
                    guard let self else { return }
                    if recording { self.hotKey?.suspend() }
                    else {
                        do { try self.hotKey?.resume() }
                        catch { self.settingsWindow?.showError(error) }
                    }
                },
                onSave: { [weak self] shortcut in try self?.applyShortcut(shortcut) },
                onThemeChange: { [weak self] mode in self?.applyThemeMode(mode) }
            )
        }
        settingsWindow?.show(shortcut: preferences.shortcut, themeMode: themePreferences.mode)
    }

    private func applyShortcut(_ shortcut: KeyboardShortcut) throws {
        if let hotKey { try hotKey.update(to: shortcut) }
        else {
            hotKey = try GlobalHotKey(shortcut: shortcut) { [weak self] in self?.noteWindow?.handleShortcut() }
        }
        try preferences.save(shortcut)
        noteWindow?.updateShortcut(shortcut)
        showMenuItem?.title = "显示笔记   \(shortcut.display)"
        statusItem?.button?.toolTip = "scratchpad · \(shortcut.display)"
    }

    func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        let show = NSMenuItem(title: "显示笔记   \(preferences.shortcut.display)", action: #selector(showNote), keyEquivalent: "")
        show.target = self
        showMenuItem = show
        menu.addItem(show)
        let theme = NSMenuItem(title: "主题模式", action: nil, keyEquivalent: "")
        theme.submenu = makeThemeMenu()
        menu.addItem(theme)
        let settings = NSMenuItem(title: "设置…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 scratchpad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "square.and.pencil", accessibilityDescription: "scratchpad")
        item.button?.toolTip = "scratchpad · \(preferences.shortcut.display)"
        item.menu = makeStatusMenu()
        statusItem = item
    }

    private func setupApplicationMenu() {
        NSApp.mainMenu = makeApplicationMenu()
    }

    func makeApplicationMenu() -> NSMenu {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "scratchpad")
        appMenu.addItem(NSMenuItem(title: "退出 scratchpad", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        menu.addItem(appItem)

        let settingsItem = NSMenuItem()
        let settingsMenu = NSMenu(title: "设置")
        let themeItem = NSMenuItem(title: "主题模式", action: nil, keyEquivalent: "")
        themeItem.submenu = makeThemeMenu()
        settingsMenu.addItem(themeItem)
        settingsMenu.addItem(.separator())
        let settings = NSMenuItem(title: "快捷键与外观…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        settingsMenu.addItem(settings)
        settingsItem.submenu = settingsMenu
        menu.addItem(settingsItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "文件")
        let newTab = NSMenuItem(title: "新建标签页", action: #selector(newTabFromMenu), keyEquivalent: "t")
        newTab.keyEquivalentModifierMask = [.command]
        newTab.target = self
        fileMenu.addItem(newTab)
        fileMenu.addItem(NSMenuItem(title: "保存", action: #selector(NoteWindowController.saveDocument(_:)), keyEquivalent: "s"))
        fileMenu.addItem(NSMenuItem(title: "隐藏窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        fileItem.submenu = fileMenu
        menu.addItem(fileItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        for (title, action, key) in [
            ("撤销", Selector(("undo:")), "z"),
            ("重做", Selector(("redo:")), "Z"),
            ("剪切", #selector(NSText.cut(_:)), "x"),
            ("复制", #selector(NSText.copy(_:)), "c"),
            ("粘贴", #selector(NSText.paste(_:)), "v"),
            ("全选", #selector(NSText.selectAll(_:)), "a")
        ] {
            editMenu.addItem(NSMenuItem(title: title, action: action, keyEquivalent: key))
        }
        editItem.submenu = editMenu
        menu.addItem(editItem)
        return menu
    }
}
