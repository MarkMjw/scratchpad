import AppKit
import XCTest
@testable import Scratchpad

final class OverlayScrollViewTests: XCTestCase {
    override func setUp() { _ = NSApplication.shared }

    func testIndicatorDisappearsAfterScrollingAndStaysVisibleWhileHovered() throws {
        let scroll = makeScroll(orientation: .vertical)
        scroll.fadeDelay = 0.04
        XCTAssertEqual(scroll.indicator.alphaValue, 0)
        scroll.scroll(to: 100)
        XCTAssertEqual(scroll.indicator.alphaValue, 1)
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        XCTAssertEqual(scroll.indicator.alphaValue, 0)
        let entered = try event(type: .mouseEntered)
        let exited = try event(type: .mouseExited)
        scroll.indicator.mouseEntered(with: entered)
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        XCTAssertEqual(scroll.indicator.alphaValue, 1)
        scroll.indicator.mouseExited(with: exited)
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        XCTAssertEqual(scroll.indicator.alphaValue, 0)
    }

    func testVerticalWheelScrollsWithoutNativeScroller() throws {
        let scroll = makeScroll(orientation: .vertical)
        let cgEvent = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
            wheelCount: 1, wheel1: -80, wheel2: 0, wheel3: 0))
        scroll.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: cgEvent)))
        XCTAssertGreaterThan(scroll.offset, 0)
        XCTAssertEqual(scroll.indicator.alphaValue, 1)
        XCTAssertFalse(scroll.hasVerticalScroller)
        XCTAssertEqual(scroll.contentView.bounds.width, scroll.bounds.width)
    }

    func testTabWheelScrollsHorizontallyAndGutterNeverChangesHeight() throws {
        let scroll = makeScroll(orientation: .horizontal)
        let viewport = scroll.contentView.frame
        let cgEvent = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
            wheelCount: 1, wheel1: -80, wheel2: 0, wheel3: 0))
        scroll.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: cgEvent)))
        XCTAssertGreaterThan(scroll.offset, 0)
        XCTAssertEqual(scroll.indicator.alphaValue, 1)
        XCTAssertEqual(scroll.contentView.frame, viewport)
        XCTAssertEqual(viewport.height, scroll.bounds.height - 6)
        if scroll.isFlipped {
            XCTAssertGreaterThan(scroll.indicator.frame.minY, viewport.maxY)
        } else {
            XCTAssertLessThan(scroll.indicator.frame.maxY, viewport.minY)
        }
        XCTAssertFalse(scroll.hasHorizontalScroller)
        scroll.scroll(to: scroll.scrollableDistance)
        XCTAssertEqual(scroll.indicator.knobRect.maxX, scroll.indicator.bounds.maxX, accuracy: 0.5)
    }

    func testIndicatorDraggingMovesContentAndIdleHidesIt() throws {
        let scroll = makeScroll(orientation: .horizontal)
        scroll.fadeDelay = 0.04
        let indicator = scroll.indicator
        let knob = indicator.knobRect
        indicator.mouseDown(with: try mouseEvent(type: .leftMouseDown,
            point: indicator.convert(NSPoint(x: knob.midX, y: knob.midY), to: nil)))
        indicator.mouseDragged(with: try mouseEvent(type: .leftMouseDragged,
            point: indicator.convert(NSPoint(x: indicator.bounds.maxX - knob.width / 2, y: knob.midY), to: nil)))
        XCTAssertEqual(scroll.offset, scroll.scrollableDistance, accuracy: 1)
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        XCTAssertEqual(indicator.alphaValue, 1)
        indicator.mouseUp(with: try mouseEvent(type: .leftMouseUp, point: .zero))
        RunLoop.main.run(until: Date().addingTimeInterval(0.08))
        XCTAssertEqual(indicator.alphaValue, 0)
    }

    private func makeScroll(orientation: NSLayoutConstraint.Orientation) -> OverlayScrollView {
        let scroll = OverlayScrollView(orientation: orientation)
        scroll.frame = NSRect(x: 0, y: 0, width: 320, height: orientation == .horizontal ? 32 : 240)
        scroll.documentView = FlippedDocument(frame: NSRect(x: 0, y: 0, width: orientation == .horizontal ? 1200 : 320,
                                                          height: orientation == .horizontal ? 26 : 2000))
        scroll.tile()
        return scroll
    }

    private func event(type: NSEvent.EventType) throws -> NSEvent {
        try XCTUnwrap(NSEvent.enterExitEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: 0, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil))
    }

    private func mouseEvent(type: NSEvent.EventType, point: NSPoint) throws -> NSEvent {
        try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0,
            windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
    }
}

private final class FlippedDocument: NSView {
    override var isFlipped: Bool { true }
}
