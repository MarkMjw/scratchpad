import AppKit
import XCTest
@testable import Scratchpad

final class MarkdownHighlighterTests: XCTestCase {
    private var editor: NoteTextView!
    private let theme = EditorTheme.solarizedLight

    override func setUp() {
        _ = NSApplication.shared
        editor = NoteTextView(frame: NSRect(x: 0, y: 0, width: 500, height: 400))
    }

    func testHighlighterColorsMarkdownAndKeepsTextAndSelection() throws {
        let source = "# 标题 🙂\n**bold** _emphasis_ [link](https://example.com)\n- [ ] todo"
        editor.string = source
        editor.normalizeTextStyle()
        editor.setSelectedRange(NSRange(location: 5, length: 2))
        let before = NSAttributedString(attributedString: try XCTUnwrap(editor.textStorage))
        editor.refreshHighlighting()
        XCTAssertEqual(editor.string, source)
        XCTAssertEqual(editor.selectedRange(), NSRange(location: 5, length: 2))
        XCTAssertEqual(editor.textStorage, before)
        XCTAssertEqual(color(of: "# 标题"), theme.blue)
        XCTAssertEqual(color(of: "**bold**"), theme.orange)
        XCTAssertEqual(color(of: "_emphasis_"), theme.violet)
        XCTAssertEqual(color(of: "[link]"), theme.blue)
        XCTAssertEqual(color(of: "- [ ]"), theme.secondary)
    }

    func testCodePreventsMarkdownTokensInsideItFromBeingHighlighted() {
        editor.string = "`**inline**`\n```markdown\n# literal\n**literal**\n```\n# heading"
        editor.refreshHighlighting()
        XCTAssertEqual(color(of: "**inline**"), theme.cyan)
        XCTAssertEqual(color(of: "# literal"), theme.cyan)
        XCTAssertEqual(color(of: "**literal**"), theme.cyan)
        XCTAssertEqual(color(of: "# heading"), theme.blue)
    }

    func testFencedBackgroundHasPaddingAroundWrappedLines() throws {
        editor.textContainerInset = NSSize(width: 12, height: 8)
        editor.textContainer?.lineFragmentPadding = 0
        editor.textContainer?.containerSize = NSSize(width: 188, height: 400)
        editor.setFrameSize(NSSize(width: 212, height: 400))
        let block = "```swift\n" + String(repeating: "line wraps ", count: 12) + "\n```"
        editor.string = "before\n" + block + "\nafter"
        editor.normalizeTextStyle()
        let layout = try XCTUnwrap(editor.layoutManager)
        let container = try XCTUnwrap(editor.textContainer)
        let text = editor.string as NSString
        func rect(of token: String) -> NSRect {
            let glyphs = layout.glyphRange(forCharacterRange: text.range(of: token), actualCharacterRange: nil)
            return layout.boundingRect(forGlyphRange: glyphs, in: container)
                .offsetBy(dx: editor.textContainerOrigin.x, dy: editor.textContainerOrigin.y)
        }
        let tight = rect(of: block)
        let padded = try XCTUnwrap(editor.codeBlockBackgroundRects().first)
        XCTAssertEqual(editor.codeBlockBackgroundRects().count, 1)
        XCTAssertEqual(padded.minX, editor.bounds.minX)
        XCTAssertEqual(padded.maxX, editor.bounds.maxX)
        XCTAssertEqual(padded.minY, tight.minY - 2, accuracy: 0.5)
        XCTAssertEqual(padded.maxY, tight.maxY + 2, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(padded.minY - rect(of: "before").maxY, 4)
        XCTAssertGreaterThanOrEqual(rect(of: "after").minY - padded.maxY, 4)
        XCTAssertNil(layout.temporaryAttributes(atCharacterIndex: text.range(of: block).location, effectiveRange: nil)[.backgroundColor])
    }

    func testUnfinishedFenceHighlightsToEndAndRemovalClearsOldColor() throws {
        editor.string = "~~~\n**literal**"
        editor.refreshHighlighting()
        XCTAssertEqual(color(of: "**literal**"), theme.cyan)
        editor.string = "plain text"
        editor.refreshHighlighting()
        let layout = try XCTUnwrap(editor.layoutManager)
        XCTAssertNil(layout.temporaryAttributes(atCharacterIndex: 0, effectiveRange: nil)[.foregroundColor])
        editor.string = #"\**escaped**"#
        editor.refreshHighlighting()
        XCTAssertNil(editor.layoutManager?.temporaryAttributes(atCharacterIndex: 3, effectiveRange: nil)[.foregroundColor])
    }

    func testHighlightingKeepsImageAttachmentAndUndoHistory() throws {
        let note = NSMutableAttributedString(string: "# title\n")
        let attachment = NSTextAttachment(fileWrapper: FileWrapper(regularFileWithContents: Data()))
        note.append(NSAttributedString(attachment: attachment))
        editor.textStorage?.setAttributedString(note)
        let window = NSWindow(contentRect: editor.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = editor
        editor.allowsUndo = true
        editor.normalizeTextStyle()
        editor.refreshHighlighting()
        XCTAssertTrue(editor.textStorage?.attribute(.attachment, at: 8, effectiveRange: nil) as? NSTextAttachment === attachment)
        XCTAssertFalse(try XCTUnwrap(editor.undoManager).canUndo)
        window.contentView = nil
    }

    func testCppFenceRecognizesCodeSyntaxAndKeepsSource() {
        let source = "# C++ 🙂\n```c++\n#include <iostream>\nint main() {\n  const char* url = \"https://example.com\";\n  /* multiline\n     return 99; **text** */\n  return 42; // comment\n}\n```\n"
        editor.string = source
        editor.refreshHighlighting()
        XCTAssertEqual(editor.string, source)
        XCTAssertEqual(color(of: "#include"), theme.orange)
        XCTAssertEqual(color(of: "int main"), theme.violet)
        XCTAssertEqual(color(of: "const char"), theme.blue)
        XCTAssertEqual(color(of: "\"https://example.com\""), theme.green)
        XCTAssertEqual(color(of: "return 99"), theme.muted)
        XCTAssertEqual(color(of: "return 42"), theme.blue)
        XCTAssertEqual(color(of: "42"), theme.orange)
        XCTAssertEqual(color(of: "// comment"), theme.muted)
        XCTAssertEqual(color(of: "```c++"), theme.cyan)
    }

    func testUnclosedCppFenceSupportsMultilineRawStrings() {
        editor.string = "~~~cpp\nauto message = R\"tag(first line\n// literal, not a comment\nreturn 10;)tag\";\nreturn 1;"
        editor.refreshHighlighting()
        XCTAssertEqual(color(of: "auto message"), theme.blue)
        XCTAssertEqual(color(of: "// literal"), theme.green)
        XCTAssertEqual(color(of: "return 10"), theme.green)
        XCTAssertEqual(color(of: "return 1;"), theme.blue)
    }

    func testChangingFenceLanguageRefreshesCodeColors() {
        editor.string = "```c++\nreturn 12;\n```"
        editor.refreshHighlighting()
        XCTAssertEqual(color(of: "return"), theme.blue)
        editor.string = "```unknown\nreturn 12;\n```"
        editor.refreshHighlighting()
        XCTAssertEqual(color(of: "return"), theme.cyan)
    }

    private func color(of token: String) -> NSColor? {
        let range = (editor.string as NSString).range(of: token)
        guard range.location != NSNotFound else { XCTFail("Token not present"); return nil }
        return editor.layoutManager?.temporaryAttributes(atCharacterIndex: range.location, effectiveRange: nil)[.foregroundColor] as? NSColor
    }
}
