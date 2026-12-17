import XCTest
@testable import ScratchpadCore

final class WindowActionTests: XCTestCase {
    func testShortcutShowsHiddenWindow() {
        XCTAssertEqual(WindowAction.forShortcut(isVisible: false, isKeyWindow: false), .showAndFocus)
    }

    func testShortcutFocusesVisibleWindowWithoutFocus() {
        XCTAssertEqual(WindowAction.forShortcut(isVisible: true, isKeyWindow: false), .showAndFocus)
    }

    func testShortcutHidesFocusedWindow() {
        XCTAssertEqual(WindowAction.forShortcut(isVisible: true, isKeyWindow: true), .hide)
    }
}
