import XCTest
@testable import ScratchpadCore

final class ThemePreferencesTests: XCTestCase {
    func testDefaultsToDefaultAndPersistsMode() throws {
        let suite = "ThemePreferencesTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ThemePreferences(defaults: defaults)
        XCTAssertEqual(preferences.mode, .default)
        preferences.mode = .dark
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .dark)
        preferences.mode = .light
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .light)
        preferences.mode = .system
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .system)
        XCTAssertEqual(ThemeMode.allCases.map(\.title), ["暗黑", "明亮", "默认", "跟随系统"])
    }
}
