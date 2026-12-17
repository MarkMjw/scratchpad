import AppKit
import XCTest
@testable import ScratchpadCore

final class NoteStoreTests: XCTestCase {
    private var directory: URL!
    private var store: NoteStore!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = NoteStore(directory: directory)
    }

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    func testNewNoteIsEmpty() throws {
        XCTAssertEqual(try store.load().string, "")
    }

    func testMarkdownIsPreservedLiterallyAfterSaveAndReload() throws {
        let markdown = "# 标题\n**加粗** _斜体_\n- [ ] 待办\n> 引用\n```swift\nlet x = 1\n```\nhttps://example.com\n![原文](image.png)\n\"quotes\" -- 🙂\n"
        try store.save(NSAttributedString(string: markdown))
        XCTAssertEqual(try store.load().string, markdown)
    }

    func testImageAndSurroundingTextSurviveReload() throws {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 2,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 8, bitsPerPixel: 32
        ))
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let wrapper = FileWrapper(regularFileWithContents: data)
        wrapper.preferredFilename = "test.png"
        let note = NSMutableAttributedString(string: "# before\n")
        note.append(NSAttributedString(attachment: NSTextAttachment(fileWrapper: wrapper)))
        note.append(NSAttributedString(string: "\n**after**"))
        try store.save(note)

        let loaded = try store.load()
        XCTAssertEqual(loaded.string, note.string)
        let attachment = try XCTUnwrap(loaded.attribute(.attachment, at: 9, effectiveRange: nil) as? NSTextAttachment)
        XCTAssertEqual(attachment.fileWrapper?.regularFileContents, data)
    }

    func testSavingAgainReplacesPreviousNote() throws {
        try store.save(NSAttributedString(string: "old"))
        try store.save(NSAttributedString(string: "new"))
        XCTAssertEqual(try store.load().string, "new")
    }

    func testCorruptNoteReportsReadFailureAndKeepsOriginalFile() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let original = Data("not an RTFD document".utf8)
        try original.write(to: store.fileURL)
        XCTAssertThrowsError(try store.load())
        XCTAssertEqual(try Data(contentsOf: store.fileURL), original)
    }
}
