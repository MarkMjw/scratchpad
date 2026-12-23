import AppKit
import UniformTypeIdentifiers

final class NoteTextView: NSTextView {
    private let tabUndoManager = UndoManager()
    override var undoManager: UndoManager? { tabUndoManager }
    static let bodyFont = NSFont.monospacedSystemFont(ofSize: 15, weight: .regular)
    var onPasteError: ((Error) -> Void)?
    private let highlighter = MarkdownHighlighter()
    private var highlightWork: DispatchWorkItem?

    static var bodyAttributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 5
        return [.font: bodyFont, .foregroundColor: EditorTheme.solarizedLight.text, .paragraphStyle: paragraph]
    }

    override func didChangeText() {
        super.didChangeText()
        highlightWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refreshHighlighting() }
        highlightWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: work)
    }

    func refreshHighlighting() {
        guard !hasMarkedText() else { return }
        highlighter.apply(to: self)
        typingAttributes = Self.bodyAttributes
    }

    override func insertNewline(_ sender: Any?) {
        let selection = selectedRange()
        guard isEditable, !hasMarkedText(), selectedRanges.count == 1, selection.length == 0,
              let edit = MarkdownListEdit.forReturn(in: string as NSString, at: selection.location),
              let storage = textStorage, let first = edit.replacements.first, let last = edit.replacements.last else {
            super.insertNewline(sender)
            return
        }

        let range = NSRange(location: first.range.location, length: NSMaxRange(last.range) - first.range.location)
        let replacement = NSMutableAttributedString(attributedString: storage.attributedSubstring(from: range))
        for (part, text) in edit.replacements.reversed() {
            let local = NSRange(location: part.location - range.location, length: part.length)
            replacement.replaceCharacters(in: local, with: NSAttributedString(string: text, attributes: Self.bodyAttributes))
        }

        breakUndoCoalescing()
        guard shouldChangeText(in: range, replacementString: replacement.string) else { return }
        storage.replaceCharacters(in: range, with: replacement)
        setSelectedRange(NSRange(location: edit.cursor, length: 0))
        didChangeText()
        breakUndoCoalescing()
        scrollRangeToVisible(selectedRange())
    }

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        let images = [UTType.jpeg, .heic, .gif, .bmp, .webP].map { NSPasteboard.PasteboardType($0.identifier) }
        var seen = Set<NSPasteboard.PasteboardType>()
        return ([.rtfd, .png, .tiff, .fileURL, .string] + images + super.readablePasteboardTypes).filter {
            seen.insert($0).inserted
        }
    }

    override func paste(_ sender: Any?) {
        pasteContent(from: .general)
    }

    func pasteContent(from pasteboard: NSPasteboard) {
        guard isEditable else { return }
        do {
            // Preserve image attachments when copying a selection from this editor.
            if let data = pasteboard.data(forType: .rtfd),
               let source = try? NSAttributedString(
                   data: data, options: [.documentType: NSAttributedString.DocumentType.rtfd],
                   documentAttributes: nil
               ) {
                let content = NSMutableAttributedString(string: source.string, attributes: Self.bodyAttributes)
                var hasImage = false
                source.enumerateAttribute(.attachment, in: NSRange(location: 0, length: source.length)) {
                    value, range, _ in
                    guard let attachment = value as? NSTextAttachment,
                          let bytes = attachment.fileWrapper?.regularFileContents,
                          NSImage(data: bytes) != nil else { return }
                    content.addAttribute(.attachment, value: attachment, range: range)
                    hasImage = true
                }
                if hasImage {
                    replaceSelection(with: content)
                    fitImagesToWidth()
                    return
                }
            }
            if let png = pasteboard.data(forType: .png), let image = NSImage(data: png) {
                try insertImage(image, originalPNG: png)
                return
            }
            if let tiff = pasteboard.data(forType: .tiff), let image = NSImage(data: tiff) {
                try insertImage(image)
                return
            }
            // Some apps expose JPEG/HEIC or other image UTIs instead of PNG/TIFF.
            for type in pasteboard.types ?? [] {
                if let contentType = UTType(type.rawValue), contentType.conforms(to: .image),
                   let data = pasteboard.data(forType: type), let image = NSImage(data: data) {
                    try insertImage(image)
                    return
                }
            }
            // Finder's “Copy” puts an image file URL on the clipboard.
            if let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
               let url = urls.first, url.isFileURL,
               let type = try url.resourceValues(forKeys: [.contentTypeKey]).contentType,
               type.conforms(to: .image), let image = NSImage(contentsOf: url) {
                try insertImage(image)
                return
            }
            // Pasting formatted text always becomes literal text.
            if let text = pasteboard.string(forType: .string) {
                insertText(text, replacementRange: selectedRange())
            }
        } catch {
            onPasteError?(error)
        }
    }

    override func pasteAsPlainText(_ sender: Any?) { paste(sender) }
    override func pasteAsRichText(_ sender: Any?) { paste(sender) }

    private func insertImage(_ image: NSImage, originalPNG: Data? = nil) throws {
        let png: Data
        if let originalPNG {
            png = originalPNG
        } else {
            guard let tiff = image.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: tiff),
                  let encoded = bitmap.representation(using: .png, properties: [:]) else {
                throw ImageError.encodingFailed
            }
            png = encoded
        }
        let wrapper = FileWrapper(regularFileWithContents: png)
        wrapper.preferredFilename = "image-\(UUID().uuidString).png"
        let attachment = NSTextAttachment(fileWrapper: wrapper)
        let size = image.size
        let maxWidth = max(120, (textContainer?.containerSize.width ?? 480) - 10)
        let scale = min(1, maxWidth / max(1, size.width))
        attachment.bounds = NSRect(x: 0, y: 0, width: size.width * scale, height: size.height * scale)
        let content = NSMutableAttributedString(attachment: attachment)
        content.addAttributes(Self.bodyAttributes, range: NSRange(location: 0, length: content.length))
        replaceSelection(with: content)
    }

    private func replaceSelection(with content: NSAttributedString) {
        let range = selectedRange()
        guard shouldChangeText(in: range, replacementString: content.string) else { return }
        textStorage?.replaceCharacters(in: range, with: content)
        setSelectedRange(NSRange(location: range.location + content.length, length: 0))
        didChangeText()
        typingAttributes = Self.bodyAttributes
        refreshHighlighting()
        scrollRangeToVisible(selectedRange())
    }

    func normalizeTextStyle() {
        guard let textStorage else { return }
        textStorage.addAttributes(Self.bodyAttributes, range: NSRange(location: 0, length: textStorage.length))
        typingAttributes = Self.bodyAttributes
        refreshHighlighting()
    }

    func fitImagesToWidth() {
        guard let textStorage else { return }
        let width = max(120, (textContainer?.containerSize.width ?? 480) - 10)
        var boundsChanged = false
        textStorage.enumerateAttribute(.attachment, in: NSRange(location: 0, length: textStorage.length)) {
            value, _, _ in
            guard let attachment = value as? NSTextAttachment,
                  let data = attachment.fileWrapper?.regularFileContents,
                  let image = NSImage(data: data) else { return }
            let scale = min(1, width / max(1, image.size.width))
            let bounds = NSRect(
                x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale
            )
            if attachment.bounds != bounds {
                attachment.bounds = bounds
                boundsChanged = true
            }
        }
        if boundsChanged {
            layoutManager?.invalidateLayout(forCharacterRange: NSRange(location: 0, length: textStorage.length), actualCharacterRange: nil)
        }
    }

    private enum ImageError: LocalizedError {
        case encodingFailed
        var errorDescription: String? { "图片无法转换为 PNG，请重新复制后粘贴。" }
    }
}
