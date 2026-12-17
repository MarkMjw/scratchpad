import AppKit
import ScratchpadCore
import XCTest
@testable import Scratchpad

final class NoteWindowTests: XCTestCase {
    func testThemedWindowRestoresAndDisplaysMarkdownAndImage() throws {
        _ = NSApplication.shared
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = NoteStore(directory: directory)
        let image = NSImage(size: NSSize(width: 360, height: 120), flipped: false) { rect in
            EditorTheme.solarizedLight.chrome.setFill()
            rect.fill()
            NSAttributedString(string: "image paste works", attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 18, weight: .medium),
                .foregroundColor: EditorTheme.solarizedLight.blue
            ]).draw(at: NSPoint(x: 24, y: 50))
            return true
        }
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(image.tiffRepresentation)))
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let wrapper = FileWrapper(regularFileWithContents: png)
        wrapper.preferredFilename = "preview.png"
        let note = NSMutableAttributedString(string: "# scratchpad\n\n**Markdown** _highlighting_\n\n- [ ] Write a note\n- [x] Paste an image\n\n`inline code` and [a link](https://example.com)\n\n```swift\nlet theme = \"solarized light\"\n```\n\n")
        note.append(NSAttributedString(attachment: NSTextAttachment(fileWrapper: wrapper)))
        try store.save(note)
        let frameName = "ScratchpadPreview-\(UUID().uuidString)"
        let controller = NoteWindowController(store: store, frameAutosaveName: frameName)
        let window = try XCTUnwrap(controller.window)
        defer {
            controller.hide()
            window.setFrameAutosaveName("")
            NSWindow.removeFrame(usingName: frameName)
        }
        controller.showAndFocus()
        let root = try XCTUnwrap(window.contentView)
        root.layoutSubtreeIfNeeded()
        let editor = try XCTUnwrap(descendants(of: root).compactMap { $0 as? NoteTextView }.first)
        XCTAssertEqual(editor.string, note.string)
        XCTAssertTrue(editor.importsGraphics)
        XCTAssertEqual(editor.backgroundColor, EditorTheme.solarizedLight.background)
        XCTAssertEqual(window.title, "scratchpad")
        XCTAssertGreaterThan(editor.frame.width, 400)
        XCTAssertEqual(editor.textContainerInset, NSSize(width: 12, height: 8))
        XCTAssertEqual(editor.textContainer?.lineFragmentPadding, 0)
        let attachment = try XCTUnwrap(editor.textStorage?.attribute(.attachment, at: note.length - 1, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertEqual(attachment.fileWrapper?.regularFileContents, png)
        let rep = try XCTUnwrap(root.bitmapImageRepForCachingDisplay(in: root.bounds))
        root.cacheDisplay(in: root.bounds, to: rep)
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(
            to: URL(fileURLWithPath: "/private/tmp/scratchpad-v032-preview.png")
        )
        let tab = try XCTUnwrap(descendants(of: root).compactMap { $0 as? NoteTabView }.first)
        let entered = try XCTUnwrap(NSEvent.enterExitEvent(with: .mouseEntered, location: .zero,
            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, trackingNumber: 0, userData: nil))
        tab.mouseEntered(with: entered)
        root.cacheDisplay(in: root.bounds, to: rep)
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(
            to: URL(fileURLWithPath: "/private/tmp/scratchpad-tabs-hover.png")
        )
    }

    private func descendants(of view: NSView) -> [NSView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
