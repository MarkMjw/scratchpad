import AppKit
import ScratchpadCore

final class ShortcutRecorderButton: NSButton {
    var shortcut: KeyboardShortcut = .defaultValue { didSet { updateTitle() } }
    var onCapture: ((KeyboardShortcut) -> Void)?
    var onRecordingChange: ((Bool) -> Void)?
    var onError: ((Error) -> Void)?
    private(set) var isRecording = false
    private var monitor: Any?

    override var acceptsFirstResponder: Bool { true }

    init() {
        super.init(frame: .zero)
        bezelStyle = .rounded
        font = .monospacedSystemFont(ofSize: 15, weight: .medium)
        target = self
        action = #selector(beginRecording)
        setAccessibilityLabel("全局快捷键")
        updateTitle()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc func beginRecording() {
        guard !isRecording else { return }
        isRecording = true
        updateTitle()
        window?.makeFirstResponder(self)
        onRecordingChange?(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isRecording, self.window?.isKeyWindow == true else { return event }
            self.capture(event)
            return nil
        }
    }

    func capture(_ event: NSEvent) {
        if event.keyCode == 53 { stopRecording(); return }
        do {
            let value = try KeyboardShortcut(event: event)
            shortcut = value
            stopRecording()
            onCapture?(value)
        } catch { onError?(error) }
    }

    func stopRecording() {
        guard isRecording else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
        updateTitle()
        onRecordingChange?(false)
    }

    private func updateTitle() { title = isRecording ? "按下快捷键…" : shortcut.display }

    deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
}

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    let recorder = ShortcutRecorderButton()
    let themePicker = NSPopUpButton(frame: .zero, pullsDown: false)
    private let message = NSTextField(wrappingLabelWithString: "点击快捷键后录入新的组合，按 Esc 取消录入。")
    private let shortcutLabel = NSTextField(labelWithString: "全局快捷键")
    private let appearanceLabel = NSTextField(labelWithString: "主题模式")
    private let rootView = NSView()
    private var theme: EditorTheme
    private var mode: ThemeMode
    private let onSave: (KeyboardShortcut) throws -> Void
    private let onThemeChange: ((ThemeMode) -> Void)?
    private let onRecordingChange: (Bool) -> Void
    private var savedShortcut: KeyboardShortcut = .defaultValue
    private var messageRole: MessageRole = .hint

    private enum MessageRole { case hint, error, success }

    init(themeMode: ThemeMode = .system,
         onRecordingChange: @escaping (Bool) -> Void,
         onSave: @escaping (KeyboardShortcut) throws -> Void,
         onThemeChange: ((ThemeMode) -> Void)? = nil) {
        mode = themeMode
        theme = EditorTheme.resolve(mode: themeMode)
        self.onSave = onSave
        self.onThemeChange = onThemeChange
        self.onRecordingChange = onRecordingChange
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 300),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "scratchpad 设置"
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.appearance = themeMode.windowAppearance
        window.backgroundColor = theme.background
        window.titlebarAppearsTransparent = true
        window.center()
        super.init(window: window)
        window.delegate = self
        buildContent(in: window)
        recorder.onCapture = { [weak self] _ in
            self?.setMessage("点击“保存”使新的全局快捷键生效。", role: .hint)
        }
        recorder.onRecordingChange = { [weak self] recording in self?.onRecordingChange(recording) }
        recorder.onError = { [weak self] error in self?.showError(error) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(shortcut: KeyboardShortcut, themeMode: ThemeMode? = nil) {
        recorder.stopRecording()
        if let themeMode { updateTheme(mode: themeMode) }
        savedShortcut = shortcut
        recorder.shortcut = shortcut
        setMessage("点击快捷键后录入新的组合，按 Esc 取消录入。", role: .hint)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func updateTheme(mode: ThemeMode) {
        self.mode = mode
        theme = EditorTheme.resolve(mode: mode)
        window?.appearance = mode.windowAppearance
        window?.backgroundColor = theme.background
        rootView.layer?.backgroundColor = theme.background.cgColor
        shortcutLabel.textColor = theme.text
        appearanceLabel.textColor = theme.text
        message.textColor = color(for: messageRole)
        if let index = ThemeMode.allCases.firstIndex(of: mode), themePicker.numberOfItems > index {
            themePicker.selectItem(at: index)
        }
    }

    func showError(_ error: Error) {
        setMessage(error.localizedDescription, role: .error)
    }

    @objc func saveSettings() {
        recorder.stopRecording()
        do {
            try onSave(recorder.shortcut)
            savedShortcut = recorder.shortcut
            setMessage("已保存，新快捷键 \(savedShortcut.display) 已生效。", role: .success)
        } catch { showError(error) }
    }

    @objc private func restoreDefault() {
        recorder.stopRecording()
        recorder.shortcut = .defaultValue
        setMessage("默认快捷键为 ⇧⌘D，点击“保存”生效。", role: .hint)
    }

    @objc private func themeChanged() {
        let index = themePicker.indexOfSelectedItem
        guard ThemeMode.allCases.indices.contains(index) else { return }
        let selected = ThemeMode.allCases[index]
        updateTheme(mode: selected)
        onThemeChange?(selected)
    }

    private func setMessage(_ text: String, role: MessageRole) {
        message.stringValue = text
        messageRole = role
        message.textColor = color(for: role)
    }

    private func color(for role: MessageRole) -> NSColor {
        switch role {
        case .hint: return theme.secondary
        case .error: return theme.red
        case .success: return theme.green
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        recorder.stopRecording()
        recorder.shortcut = savedShortcut
        sender.orderOut(nil)
        return false
    }

    func windowDidResignKey(_ notification: Notification) { recorder.stopRecording() }

    private func buildContent(in window: NSWindow) {
        rootView.wantsLayer = true
        rootView.layer?.backgroundColor = theme.background.cgColor
        window.contentView = rootView
        shortcutLabel.font = .systemFont(ofSize: 14, weight: .medium)
        shortcutLabel.textColor = theme.text
        let shortcutRow = NSStackView(views: [shortcutLabel, NSView(), recorder])
        shortcutRow.orientation = .horizontal
        shortcutRow.alignment = .centerY
        recorder.translatesAutoresizingMaskIntoConstraints = false
        recorder.widthAnchor.constraint(equalToConstant: 180).isActive = true
        recorder.heightAnchor.constraint(equalToConstant: 36).isActive = true

        appearanceLabel.font = .systemFont(ofSize: 14, weight: .medium)
        appearanceLabel.textColor = theme.text
        let appearanceRow = NSStackView(views: [appearanceLabel, NSView(), themePicker])
        appearanceRow.orientation = .horizontal
        appearanceRow.alignment = .centerY
        themePicker.removeAllItems()
        themePicker.addItems(withTitles: ThemeMode.allCases.map(\.title))
        if let index = ThemeMode.allCases.firstIndex(of: mode) { themePicker.selectItem(at: index) }
        themePicker.target = self
        themePicker.action = #selector(themeChanged)
        themePicker.setAccessibilityLabel("主题模式")
        themePicker.translatesAutoresizingMaskIntoConstraints = false
        themePicker.widthAnchor.constraint(equalToConstant: 180).isActive = true

        message.font = .systemFont(ofSize: 12)
        message.textColor = color(for: messageRole)
        let reset = NSButton(title: "恢复默认", target: self, action: #selector(restoreDefault))
        reset.bezelStyle = .rounded
        let save = NSButton(title: "保存", target: self, action: #selector(saveSettings))
        save.bezelStyle = .rounded
        save.keyEquivalent = "\r"
        let actions = NSStackView(views: [reset, NSView(), save])
        actions.orientation = .horizontal
        for view in [shortcutRow, appearanceRow, message, actions] {
            view.translatesAutoresizingMaskIntoConstraints = false
            rootView.addSubview(view)
        }
        NSLayoutConstraint.activate([
            shortcutRow.topAnchor.constraint(equalTo: rootView.topAnchor, constant: 24),
            shortcutRow.leadingAnchor.constraint(equalTo: rootView.leadingAnchor, constant: 24),
            shortcutRow.trailingAnchor.constraint(equalTo: rootView.trailingAnchor, constant: -24),
            appearanceRow.topAnchor.constraint(equalTo: shortcutRow.bottomAnchor, constant: 18),
            appearanceRow.leadingAnchor.constraint(equalTo: shortcutRow.leadingAnchor),
            appearanceRow.trailingAnchor.constraint(equalTo: shortcutRow.trailingAnchor),
            message.topAnchor.constraint(equalTo: appearanceRow.bottomAnchor, constant: 18),
            message.leadingAnchor.constraint(equalTo: shortcutRow.leadingAnchor),
            message.trailingAnchor.constraint(equalTo: shortcutRow.trailingAnchor),
            actions.leadingAnchor.constraint(equalTo: shortcutRow.leadingAnchor),
            actions.trailingAnchor.constraint(equalTo: shortcutRow.trailingAnchor),
            actions.bottomAnchor.constraint(equalTo: rootView.bottomAnchor, constant: -20)
        ])
    }
}
