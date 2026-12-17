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
    private let message = NSTextField(wrappingLabelWithString: "点击快捷键后录入新的组合，按 Esc 取消录入。")
    private let theme: EditorTheme
    private let onSave: (KeyboardShortcut) throws -> Void
    private let onRecordingChange: (Bool) -> Void
    private var savedShortcut: KeyboardShortcut = .defaultValue

    init(theme: EditorTheme = .solarizedLight,
         onRecordingChange: @escaping (Bool) -> Void,
         onSave: @escaping (KeyboardShortcut) throws -> Void) {
        self.theme = theme
        self.onSave = onSave
        self.onRecordingChange = onRecordingChange
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 220),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "scratchpad 设置"
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.backgroundColor = theme.background
        window.titlebarAppearsTransparent = true
        window.center()
        super.init(window: window)
        window.delegate = self
        buildContent(in: window)
        recorder.onCapture = { [weak self] _ in
            self?.message.stringValue = "点击“保存”使新的全局快捷键生效。"
            self?.message.textColor = self?.theme.secondary
        }
        recorder.onRecordingChange = { [weak self] recording in self?.onRecordingChange(recording) }
        recorder.onError = { [weak self] error in self?.showError(error) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(shortcut: KeyboardShortcut) {
        recorder.stopRecording()
        savedShortcut = shortcut
        recorder.shortcut = shortcut
        message.stringValue = "点击快捷键后录入新的组合，按 Esc 取消录入。"
        message.textColor = theme.secondary
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func showError(_ error: Error) {
        message.stringValue = error.localizedDescription
        message.textColor = theme.red
    }

    @objc func saveSettings() {
        recorder.stopRecording()
        do {
            try onSave(recorder.shortcut)
            savedShortcut = recorder.shortcut
            message.stringValue = "已保存，新快捷键 \(savedShortcut.display) 已生效。"
            message.textColor = theme.green
        } catch { showError(error) }
    }

    @objc private func restoreDefault() {
        recorder.stopRecording()
        recorder.shortcut = .defaultValue
        message.stringValue = "默认快捷键为 ⇧⌘D，点击“保存”生效。"
        message.textColor = theme.secondary
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        recorder.stopRecording()
        recorder.shortcut = savedShortcut
        sender.orderOut(nil)
        return false
    }

    func windowDidResignKey(_ notification: Notification) { recorder.stopRecording() }

    private func buildContent(in window: NSWindow) {
        let root = NSView()
        root.wantsLayer = true
        root.layer?.backgroundColor = theme.background.cgColor
        window.contentView = root
        let label = NSTextField(labelWithString: "全局快捷键")
        label.font = .systemFont(ofSize: 14, weight: .medium)
        label.textColor = theme.text
        let row = NSStackView(views: [label, NSView(), recorder])
        row.orientation = .horizontal
        recorder.translatesAutoresizingMaskIntoConstraints = false
        recorder.widthAnchor.constraint(equalToConstant: 180).isActive = true
        recorder.heightAnchor.constraint(equalToConstant: 36).isActive = true
        message.font = .systemFont(ofSize: 12)
        message.textColor = theme.secondary
        let reset = NSButton(title: "恢复默认", target: self, action: #selector(restoreDefault))
        reset.bezelStyle = .rounded
        let save = NSButton(title: "保存", target: self, action: #selector(saveSettings))
        save.bezelStyle = .rounded
        save.keyEquivalent = "\r"
        let actions = NSStackView(views: [reset, NSView(), save])
        actions.orientation = .horizontal
        for view in [row, message, actions] {
            view.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(view)
        }
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: root.topAnchor, constant: 24),
            row.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            row.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
            message.topAnchor.constraint(equalTo: row.bottomAnchor, constant: 18),
            message.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            message.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            actions.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            actions.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            actions.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -20)
        ])
    }
}
