import AppKit
import XCTest
@testable import Scratchpad

final class NoteTextViewTests: XCTestCase {
    private var pasteboard: NSPasteboard!
    private var editor: NoteTextView!

    override func setUp() {
        _ = NSApplication.shared
        pasteboard = NSPasteboard.withUniqueName()
        editor = NoteTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 400))
        editor.isRichText = true
        editor.importsGraphics = true
        editor.allowsUndo = true
        editor.normalizeTextStyle()
    }

    override func tearDown() {
        pasteboard.releaseGlobally()
        editor = nil
    }

    func testFormattedMarkdownPasteBecomesLiteralMonospacedText() throws {
        let markdown = "# 标题\n**bold**\n```swift\nlet x = \"hi\"\n```"
        let rich = NSAttributedString(string: markdown, attributes: [.font: NSFont.boldSystemFont(ofSize: 30)])
        let rtf = try rich.data(from: NSRange(location: 0, length: rich.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        pasteboard.setData(rtf, forType: .rtf)
        pasteboard.setString(markdown, forType: .string)
        editor.pasteContent(from: pasteboard)

        XCTAssertEqual(editor.string, markdown)
        let font = try XCTUnwrap(editor.textStorage?.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        XCTAssertEqual(font, NoteTextView.bodyFont)
    }

    func testPNGIsInsertedAtSelectionAndKeepsOriginalBytes() throws {
        let png = try makePNG()
        editor.string = "before after"
        editor.setSelectedRange(NSRange(location: 7, length: 0))
        pasteboard.setData(png, forType: .png)
        editor.pasteContent(from: pasteboard)

        XCTAssertEqual(editor.string, "before \u{FFFC}after")
        let attachment = try XCTUnwrap(editor.textStorage?.attribute(.attachment, at: 7, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertEqual(attachment.fileWrapper?.regularFileContents, png)
        XCTAssertEqual(editor.selectedRange().location, 8)
    }

    func testNativePasteMenuAcceptsImageOnlyClipboard() throws {
        let general = NSPasteboard.general
        let snapshot = (general.pasteboardItems ?? []).map { original -> NSPasteboardItem in
            let copy = NSPasteboardItem()
            for type in original.types {
                if let data = original.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
        defer {
            general.clearContents()
            if !snapshot.isEmpty { general.writeObjects(snapshot) }
        }
        general.clearContents()
        general.setData(try makePNG(), forType: .png)
        let paste = NSMenuItem(title: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        XCTAssertTrue(editor.validateUserInterfaceItem(paste))
        editor.paste(paste)
        XCTAssertEqual(editor.string, "\u{FFFC}")
        XCTAssertNotNil(editor.textStorage?.attribute(.attachment, at: 0, effectiveRange: nil))
    }

    func testCopiedTextAndImagePasteRetainsBoth() throws {
        let wrapper = FileWrapper(regularFileWithContents: try makePNG())
        wrapper.preferredFilename = "copied.png"
        let source = NSMutableAttributedString(string: "**before**")
        source.append(NSAttributedString(attachment: NSTextAttachment(fileWrapper: wrapper)))
        source.append(NSAttributedString(string: " after"))
        let rtfd = try source.data(from: NSRange(location: 0, length: source.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd])
        pasteboard.setData(rtfd, forType: .rtfd)
        pasteboard.setString(source.string, forType: .string)
        editor.pasteContent(from: pasteboard)

        XCTAssertEqual(editor.string, source.string)
        XCTAssertNotNil(editor.textStorage?.attribute(.attachment, at: 10, effectiveRange: nil))
    }

    func testImagePasteCanBeUndoneWithoutLosingSurroundingText() throws {
        let window = NSWindow(contentRect: editor.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = editor
        editor.string = "keep me"
        editor.setSelectedRange(NSRange(location: 7, length: 0))
        pasteboard.setData(try makePNG(), forType: .png)
        editor.pasteContent(from: pasteboard)
        let undo = try XCTUnwrap(editor.undoManager)
        XCTAssertTrue(undo.canUndo)
        undo.undo()
        XCTAssertEqual(editor.string, "keep me")
        window.contentView = nil
    }

    func testFinderImageFileCanBePasted() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("scratchpad-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        let data = try makePNG()
        try data.write(to: file)
        XCTAssertTrue(pasteboard.writeObjects([file as NSURL]))
        pasteboard.setString(file.path, forType: .string)
        editor.pasteContent(from: pasteboard)
        XCTAssertEqual(editor.string, "\u{FFFC}")
        XCTAssertNotNil(editor.textStorage?.attribute(.attachment, at: 0, effectiveRange: nil))
    }

    func testLargeImageFitsTextLayoutAfterWindowWidthChanges() throws {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 1200, pixelsHigh: 400,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 4800, bitsPerPixel: 32
        ))
        bitmap.bitmapData?.initialize(repeating: 255, count: bitmap.bytesPerRow * bitmap.pixelsHigh)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let container = try XCTUnwrap(editor.textContainer)
        container.widthTracksTextView = false
        container.containerSize = NSSize(width: 300, height: 10000)
        pasteboard.setData(png, forType: .png)
        editor.pasteContent(from: pasteboard)
        container.containerSize = NSSize(width: 180, height: 10000)
        editor.fitImagesToWidth()

        let layout = try XCTUnwrap(editor.layoutManager)
        layout.ensureLayout(for: container)
        let rect = layout.boundingRect(forGlyphRange: NSRange(location: 0, length: 1), in: container)
        XCTAssertLessThanOrEqual(rect.width, 180)
        XCTAssertGreaterThan(rect.height, 0)
        let attachment = try XCTUnwrap(editor.textStorage?.attribute(.attachment, at: 0, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertEqual(attachment.fileWrapper?.regularFileContents, png)
    }

    private func makePNG() throws -> Data {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 2,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 8, bitsPerPixel: 32
        ))
        for x in 0..<2 {
            for y in 0..<2 { bitmap.setColor(NSColor(deviceRed: 0.2, green: 0.4, blue: 0.8, alpha: 1), atX: x, y: y) }
        }
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }
}
