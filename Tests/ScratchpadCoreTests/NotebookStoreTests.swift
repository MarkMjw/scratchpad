import AppKit
import XCTest
@testable import ScratchpadCore

final class NotebookStoreTests: XCTestCase {
    private var directory: URL!
    private var legacy: NoteStore!
    private var store: NotebookStore!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        legacy = NoteStore(directory: directory)
        store = NotebookStore(legacyStore: legacy)
    }

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    func testLegacyNoteMigratesToDefaultWithoutChangingOriginal() throws {
        try legacy.save(NSAttributedString(string: "# 原有笔记 🙂"))
        let original = try Data(contentsOf: legacy.fileURL)
        var notebook = try store.load()
        XCTAssertEqual(notebook.tabs.count, 1)
        XCTAssertEqual(notebook.tabs[0].name, "default")
        XCTAssertEqual(notebook.tabs[0].content.string, "# 原有笔记 🙂")
        notebook.addTab()
        try store.save(notebook)
        XCTAssertEqual(try store.load().tabs[0].content.string, "# 原有笔记 🙂")
        XCTAssertEqual(try Data(contentsOf: legacy.fileURL), original)
    }

    func testTabsNamesSelectionAndImageSurviveReloadIndependently() throws {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 2, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 8, bitsPerPixel: 32
        ))
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let wrapper = FileWrapper(regularFileWithContents: png)
        wrapper.preferredFilename = "test.png"
        let content = NSMutableAttributedString(string: "# 图片\n")
        content.append(NSAttributedString(attachment: NSTextAttachment(fileWrapper: wrapper)))
        var notebook = Notebook(tab: NoteTab(name: "中文 tab", content: content))
        let second = notebook.addTab()
        notebook.tabs[1].name = "第二页"
        notebook.tabs[1].content = NSAttributedString(string: "**独立内容**")
        try store.save(notebook)
        let loaded = try store.load()
        XCTAssertEqual(loaded.selectedID, second)
        XCTAssertEqual(loaded.tabs.map(\.name), ["中文 tab", "第二页"])
        XCTAssertEqual(loaded.tabs.map { $0.content.string }, [content.string, "**独立内容**"])
        let attachment = try XCTUnwrap(loaded.tabs[0].content.attribute(
            .attachment, at: content.length - 1, effectiveRange: nil
        ) as? NSTextAttachment)
        XCTAssertEqual(attachment.fileWrapper?.regularFileContents, png)
    }

    func testClosingSelectedAndLastTabsPersistsEmptyDefault() throws {
        var notebook = Notebook(tab: NoteTab(content: NSAttributedString(string: "要删除的内容")))
        let first = notebook.selectedID
        let second = notebook.addTab()
        notebook.removeTab(id: first)
        XCTAssertEqual(notebook.selectedID, second)
        notebook.removeTab(id: second)
        XCTAssertEqual(notebook.tabs.count, 1)
        XCTAssertEqual(notebook.tabs[0].name, "default")
        XCTAssertEqual(notebook.tabs[0].content.string, "")
        XCTAssertNotEqual(notebook.selectedID, second)
        try store.save(notebook)
        XCTAssertEqual(try store.load().tabs[0].content.string, "")
    }

    func testFailedWriteKeepsPreviousNotebook() throws {
        let original = Notebook(tab: NoteTab(content: NSAttributedString(string: "已保存")))
        try store.save(original)
        let data = try Data(contentsOf: store.fileURL)
        var invalid = original
        invalid.selectedID = UUID()
        XCTAssertThrowsError(try store.save(invalid))
        XCTAssertEqual(try Data(contentsOf: store.fileURL), data)
        let blocked = directory.appendingPathComponent("file-instead-of-directory")
        try Data("blocked".utf8).write(to: blocked)
        let blockedStore = NotebookStore(legacyStore: NoteStore(directory: blocked))
        XCTAssertThrowsError(try blockedStore.save(original))
        XCTAssertEqual(try Data(contentsOf: store.fileURL), data)
    }

    func testCorruptNotebookDoesNotFallBackToLegacyAndKeepsFile() throws {
        try legacy.save(NSAttributedString(string: "旧笔记"))
        let corrupt = Data("corrupt notebook".utf8)
        try corrupt.write(to: store.fileURL)
        XCTAssertThrowsError(try store.load())
        XCTAssertEqual(try Data(contentsOf: store.fileURL), corrupt)
    }
}
