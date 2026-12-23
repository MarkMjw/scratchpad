import AppKit
import XCTest
@testable import Scratchpad

final class MermaidPreviewTests: XCTestCase {
    func testExtractsTheMermaidBlockAtTheCursorAndExcludesFences() {
        let closed = "before\n````Mermaid\r\nflowchart LR\r\n  A --> B\r\n````\r\nafter"
        let source = closed + "\n~~~mermaid\nsequenceDiagram\nA->>B: Hello"
        let text = source as NSString
        func sourceAt(_ cursor: Int) -> String? {
            MarkdownHighlighter.mermaidBlock(in: text, at: cursor).map { text.substring(with: $0.contentRange) }
        }
        XCTAssertEqual(sourceAt(text.range(of: "A --> B").location),
                       "flowchart LR\r\n  A --> B\r\n")
        XCTAssertNil(sourceAt(text.range(of: "after").location))
        XCTAssertEqual(sourceAt(text.length), "sequenceDiagram\nA->>B: Hello")
        let literal = "````markdown\n```mermaid\nA --> B\n```\n````" as NSString
        XCTAssertNil(MarkdownHighlighter.mermaidBlock(in: literal, at: literal.range(of: "A --> B").location))
    }

    func testRendersFlowchartAndSequenceWithBundledScript() throws {
        _ = NSApplication.shared
        for source in ["flowchart LR\nA[开始] --> B[完成]", "sequenceDiagram\nA->>B: Hello"] {
            let preview = MermaidPreview(source: source)
            let content = try XCTUnwrap(preview.window.contentView)
            content.layoutSubtreeIfNeeded()
            XCTAssertEqual(preview.webView.frame, content.bounds)
            let status = try awaitRender(preview)
            XCTAssertTrue(status.isHidden, status.stringValue)
            let rendered = expectation(description: "Rendered SVG is in the document")
            let usesViewport = """
            (() => {
              const svg = document.querySelector('#diagram > svg');
              const bounds = svg.getBoundingClientRect();
              return bounds.width === window.innerWidth && bounds.height === window.innerHeight
                && svg.getAttribute('preserveAspectRatio') === 'xMidYMid meet';
            })()
            """
            preview.webView.evaluateJavaScript(usesViewport) { value, error in
                XCTAssertNil(error)
                XCTAssertEqual(value as? Bool, true)
                rendered.fulfill()
            }
            wait(for: [rendered], timeout: 5)
        }
    }

    func testInvalidDiagramShowsErrorInPreview() throws {
        _ = NSApplication.shared
        let preview = MermaidPreview(source: "this is not a diagram")
        let status = try awaitRender(preview)
        XCTAssertFalse(status.isHidden)
        XCTAssertTrue(status.stringValue.contains("Mermaid 无法渲染"), status.stringValue)
    }

    func testCanvasZoomsAroundCursorPansAndResets() throws {
        _ = NSApplication.shared
        let preview = MermaidPreview(source: "flowchart LR\nA --> B")
        let status = try awaitRender(preview)
        XCTAssertTrue(status.isHidden, status.stringValue)
        let verified = expectation(description: "Wheel and drag transform the preview")
        preview.webView.callAsyncJavaScript("""
            const viewport = document.querySelector("#viewport");
            const diagram = document.querySelector("#diagram");
            const matrix = () => new DOMMatrixReadOnly(getComputedStyle(diagram).transform);
            const wheel = new WheelEvent("wheel", {
                clientX: 100, clientY: 120, deltaY: -100, cancelable: true
            });
            viewport.dispatchEvent(wheel);
            const zoomed = matrix();
            const close = (a, b) => Math.abs(a - b) < 0.001;
            const anchored = zoomed.a > 1 && close(100 * zoomed.a + zoomed.e, 100)
                && close(120 * zoomed.d + zoomed.f, 120);
            function pointer(type, x, y) {
                viewport.dispatchEvent(new PointerEvent(type, { pointerId: 1, button: 0, clientX: x, clientY: y }));
            }
            pointer("pointerdown", 100, 120);
            const grabbed = getComputedStyle(viewport).cursor === "grabbing";
            pointer("pointermove", 135, 100);
            pointer("pointerup", 135, 100);
            pointer("pointermove", 170, 20);
            const panned = matrix();
            const dragged = close(panned.e, zoomed.e + 35) && close(panned.f, zoomed.f - 20)
                && close(panned.a, zoomed.a) && getComputedStyle(viewport).cursor === "grab";
            viewport.dispatchEvent(new MouseEvent("dblclick"));
            const reset = getComputedStyle(diagram).transform === "none";
            return [wheel.defaultPrevented, anchored, grabbed, dragged, reset];
            """, in: nil, in: .page) { result in
                XCTAssertEqual(try? result.get() as? [Bool], [true, true, true, true, true])
                verified.fulfill()
            }
        wait(for: [verified], timeout: 5)
    }

    func testRemovingPinnedFenceDoesNotMovePreviewToNextBlock() throws {
        _ = NSApplication.shared
        let first = "```mermaid\nflowchart LR\nA[First] --> B\n```\n"
        let storage = NSTextStorage(string: first + "```mermaid\nflowchart LR\nA[Second] --> B\n```")
        let block = try XCTUnwrap(MarkdownHighlighter.mermaidBlock(in: storage.string as NSString, at: 0))
        let preview = MermaidPreview()
        preview.follow(block, in: storage)
        let status = try awaitRender(preview)
        XCTAssertTrue(status.isHidden, status.stringValue)
        storage.replaceCharacters(in: NSRange(location: 0, length: first.utf16.count), with: "")
        XCTAssertTrue(status.stringValue.contains("找不到原来的 Mermaid 代码块"))
        let retained = expectation(description: "Preview keeps the original diagram")
        preview.webView.evaluateJavaScript("document.querySelector('#diagram').textContent") { value, _ in
            XCTAssertEqual((value as? String)?.contains("First"), true)
            XCTAssertEqual((value as? String)?.contains("Second"), false)
            retained.fulfill()
        }
        wait(for: [retained], timeout: 5)
    }

    private func awaitRender(_ preview: MermaidPreview) throws -> NSTextField {
        let status = try XCTUnwrap(preview.window.contentView?.subviews.compactMap { $0 as? NSTextField }.first)
        let loading = "正在渲染…"
        let finished = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            status.isHidden || status.stringValue != loading
        }, object: nil)
        wait(for: [finished], timeout: 10)
        return status
    }
}
