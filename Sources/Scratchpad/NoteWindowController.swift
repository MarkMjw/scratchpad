import AppKit
import ScratchpadCore

private final class NotePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class NoteWindowController: NSWindowController, NSWindowDelegate, NSTextViewDelegate {
    private let store: NoteStore
    private let editor = NoteTextView(frame: .zero)
    private let saveLabel = NSTextField(labelWithString: "已保存")
    private let hideButton = NSButton()
    private let theme = EditorTheme.solarizedLight
    private var shortcut: KeyboardShortcut
    private var saveTimer: Timer?
    private var isDirty = false
    private var loadError: Error?

    init(store: NoteStore, shortcut: KeyboardShortcut = .defaultValue) {
        self.store = store
        self.shortcut = shortcut
        let panel = NotePanel(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 700),
            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false
        )
        panel.title = "scratchpad"
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 480, height: 300)
        panel.appearance = NSAppearance(named: .aqua)
        panel.backgroundColor = theme.background
        panel.titlebarAppearsTransparent = true
        panel.center()
        panel.setFrameAutosaveName("ScratchpadNoteWindow")
        super.init(window: panel)
        panel.delegate = self
        buildEditor(in: panel)
        loadNote()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func updateShortcut(_ shortcut: KeyboardShortcut) {
        self.shortcut = shortcut
        hideButton.title = "隐藏 \(shortcut.display)"
    }

    func handleShortcut() {
        guard let window else { return }
        switch WindowAction.forShortcut(isVisible: window.isVisible, isKeyWindow: NSApp.isActive && window.isKeyWindow) {
        case .hide: hide()
        case .showAndFocus: showAndFocus()
        }
    }

    func showAndFocus() {
        guard let window else { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(editor)
        editor.fitImagesToWidth()
        if let loadError {
            self.loadError = nil
            showError("笔记读取失败", error: loadError)
        }
    }

    @objc func hide() {
        flushSave()
        window?.orderOut(nil)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hide()
        return false
    }

    func windowDidResize(_ notification: Notification) { editor.fitImagesToWidth() }

    func textDidChange(_ notification: Notification) {
        isDirty = true
        saveLabel.stringValue = "保存中…"
        saveLabel.textColor = theme.secondary
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            self?.flushSave()
        }
    }

    @discardableResult
    func flushSave() -> Bool {
        saveTimer?.invalidate()
        saveTimer = nil
        guard isDirty, let storage = editor.textStorage else { return true }
        do {
            try store.save(storage)
            isDirty = false
            saveLabel.stringValue = "已保存"
            saveLabel.textColor = theme.secondary
            saveLabel.toolTip = store.fileURL.path
            return true
        } catch {
            saveLabel.stringValue = "保存失败 · ⌘S 重试"
            saveLabel.textColor = theme.red
            saveLabel.toolTip = error.localizedDescription
            return false
        }
    }

    @objc func saveDocument(_ sender: Any?) { flushSave() }

    func confirmQuit() -> Bool {
        guard !flushSave() else { return true }
        showAndFocus()
        let alert = NSAlert()
        alert.messageText = "笔记尚未保存"
        alert.informativeText = "本机写入失败。你可以返回笔记复制内容，或者放弃未保存的修改并退出。"
        alert.addButton(withTitle: "返回笔记")
        alert.addButton(withTitle: "放弃修改并退出")
        return alert.runModal() == .alertSecondButtonReturn
    }

    private func loadNote() {
        do {
            editor.textStorage?.setAttributedString(try store.load())
            editor.normalizeTextStyle()
            editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
            saveLabel.toolTip = store.fileURL.path
        } catch {
            // A read failure must never replace the previous file with an empty note.
            editor.isEditable = false
            saveLabel.stringValue = "读取失败 · 原文件已保留"
            saveLabel.textColor = theme.red
            loadError = error
        }
    }

    private func buildEditor(in panel: NSPanel) {
        let root = NSView()
        root.wantsLayer = true
        root.layer?.backgroundColor = theme.background.cgColor
        panel.contentView = root

        hideButton.title = "隐藏 \(shortcut.display)"
        hideButton.target = self
        hideButton.action = #selector(hide)
        hideButton.bezelStyle = .inline
        hideButton.isBordered = false
        hideButton.font = .systemFont(ofSize: 11)
        hideButton.contentTintColor = theme.secondary
        hideButton.toolTip = "隐藏窗口，笔记会自动保存"

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.backgroundColor = theme.background

        editor.delegate = self
        editor.isRichText = true // Required for image attachments; all text uses one style.
        editor.importsGraphics = true
        editor.allowsImageEditing = false
        editor.allowsUndo = true
        editor.usesFontPanel = false
        editor.smartInsertDeleteEnabled = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isAutomaticLinkDetectionEnabled = false
        editor.isAutomaticDataDetectionEnabled = false
        editor.isAutomaticTextCompletionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isGrammarCheckingEnabled = false
        editor.isHorizontallyResizable = false
        editor.isVerticallyResizable = true
        editor.autoresizingMask = [.width]
        editor.minSize = NSSize(width: 0, height: 0)
        editor.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.textContainerInset = NSSize(width: 20, height: 20)
        editor.textContainer?.widthTracksTextView = true
        editor.textContainer?.containerSize = NSSize(width: 580, height: CGFloat.greatestFiniteMagnitude)
        editor.font = NoteTextView.bodyFont
        editor.backgroundColor = theme.background
        editor.textColor = theme.text
        editor.insertionPointColor = theme.text
        editor.selectedTextAttributes = [.backgroundColor: theme.chrome, .foregroundColor: theme.text]
        editor.typingAttributes = NoteTextView.bodyAttributes
        editor.onPasteError = { [weak self] error in self?.showError("粘贴图片失败", error: error) }
        scroll.documentView = editor

        saveLabel.font = .systemFont(ofSize: 11)
        saveLabel.textColor = theme.secondary
        let hint = NSTextField(labelWithString: "⌘V 贴图 · 始终置顶")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = theme.secondary
        let dot = NSTextField(labelWithString: "·")
        dot.textColor = theme.muted
        let footer = NSStackView(views: [saveLabel, NSView(), hideButton, dot, hint])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.spacing = 8
        let divider = NSView()
        divider.wantsLayer = true
        divider.layer?.backgroundColor = theme.chrome.cgColor

        for view in [scroll, divider, footer] {
            view.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(view)
        }
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: root.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: divider.topAnchor),
            divider.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            divider.heightAnchor.constraint(equalToConstant: 1),
            divider.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -8),
            footer.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            footer.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            footer.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -10),
            footer.heightAnchor.constraint(equalToConstant: 16)
        ])
    }

    private func showError(_ title: String, error: Error) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = "\(error.localizedDescription)\n\n笔记路径：\(store.fileURL.path)"
        alert.addButton(withTitle: "知道了")
        if let window { alert.beginSheetModal(for: window) }
    }
}
