import AppKit

final class NoteTabView: NSView, NSTextFieldDelegate {
    let id: UUID
    let nameButton: NSButton
    let closeButton = NSButton()
    let showsSeparator: Bool
    private let separator = CALayer()
    private let nameField = NSTextField()
    private let onSelect: () -> Bool
    private let onRename: (String) -> Bool
    private let onClose: () -> Void
    private var isRenaming = false
    private var tracking: NSTrackingArea?
    private(set) var isHovered = false

    init(id: UUID, name: String, selected: Bool, showsSeparator: Bool = false, onSelect: @escaping () -> Bool,
         onRename: @escaping (String) -> Bool, onClose: @escaping () -> Void) {
        self.id = id
        self.showsSeparator = showsSeparator
        self.onSelect = onSelect
        self.onRename = onRename
        self.onClose = onClose
        nameButton = NSButton(title: name, target: nil, action: nil)
        super.init(frame: .zero)
        let theme = EditorTheme.solarizedLight
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.cornerRadius = 4
        nameButton.target = self
        nameButton.action = #selector(editName)
        nameButton.isBordered = false
        let font = NSFont.systemFont(ofSize: 12, weight: selected ? .bold : .regular)
        nameButton.font = font
        nameButton.alignment = .center
        nameButton.cell?.lineBreakMode = .byTruncatingTail
        nameButton.contentTintColor = theme.text
        nameButton.toolTip = "点击名称编辑；点击 tab 空白处切换"
        nameButton.setAccessibilityLabel("Tab 名称：\(name)")
        nameField.stringValue = name
        nameField.font = .systemFont(ofSize: 12)
        nameField.delegate = self
        nameField.isHidden = true
        nameField.focusRingType = .none
        nameField.setAccessibilityLabel("编辑 tab 名称")
        closeButton.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "关闭 tab")?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 9, weight: .regular))
        closeButton.isHidden = true
        closeButton.target = self
        closeButton.action = #selector(closeTab)
        closeButton.isBordered = false
        closeButton.contentTintColor = theme.secondary
        closeButton.toolTip = "关闭 \(name)"
        for view in [nameButton, nameField, closeButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        let nameWidth = min(160, max(24, ceil((name as NSString).size(withAttributes: [.font: font]).width) + 4))
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 26),
            // Reserve the X and its gap on both sides to keep the name centered.
            widthAnchor.constraint(equalToConstant: nameWidth + 52),
            nameButton.widthAnchor.constraint(equalToConstant: nameWidth),
            nameButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            nameButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            nameField.leadingAnchor.constraint(equalTo: nameButton.leadingAnchor),
            nameField.trailingAnchor.constraint(equalTo: nameButton.trailingAnchor),
            nameField.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 14),
            closeButton.heightAnchor.constraint(equalToConstant: 14)
        ])
        if showsSeparator {
            separator.backgroundColor = theme.muted.withAlphaComponent(0.4).cgColor
            layer?.addSublayer(separator)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        if showsSeparator {
            let pixel = 1 / (window?.backingScaleFactor ?? 2)
            separator.frame = NSRect(x: 0, y: (bounds.height - 12) / 2, width: pixel, height: 12)
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
        // Rebuilding the strip must preserve hover under a stationary pointer.
        if let window, window.isVisible {
            let point = convert(window.mouseLocationOutsideOfEventStream, from: nil)
            updateHover(visibleRect.contains(point))
        } else {
            updateHover(false)
        }
    }

    override func mouseEntered(with event: NSEvent) { updateHover(true) }
    override func mouseExited(with event: NSEvent) { updateHover(false) }

    private func updateHover(_ hovered: Bool) {
        isHovered = hovered
        layer?.backgroundColor = (hovered ? EditorTheme.solarizedLight.chrome : .clear).cgColor
        closeButton.isHidden = !hovered
    }

    override func mouseDown(with event: NSEvent) { _ = onSelect() }

    @objc func editName() {
        // Selection can rebuild the strip; begin editing on the replacement view.
        let strip = superview
        guard onSelect() else { return }
        let current = strip?.subviews.compactMap { $0 as? NoteTabView }.first { $0.id == id } ?? self
        current.beginRenaming()
    }

    func beginRenaming() {
        isRenaming = true
        nameButton.isHidden = true
        nameField.isHidden = false
        window?.contentView?.layoutSubtreeIfNeeded()
        nameField.selectText(nil)
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard isRenaming else { return }
        isRenaming = false
        let name = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        nameField.isHidden = true
        nameButton.isHidden = false
        if !name.isEmpty, name != nameButton.title { _ = onRename(name) }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        guard commandSelector == #selector(NSResponder.cancelOperation(_:)) else { return false }
        isRenaming = false
        nameField.stringValue = nameButton.title
        nameField.isHidden = true
        nameButton.isHidden = false
        window?.makeFirstResponder(nil)
        return true
    }

    @objc private func closeTab() { onClose() }
}
