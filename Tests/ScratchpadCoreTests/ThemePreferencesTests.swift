import XCTest
@testable import ScratchpadCore

final class ThemePreferencesTests: XCTestCase {
    func testDefaultsToSystemAndPersistsMode() throws {
        let suite = "ThemePreferencesTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = ThemePreferences(defaults: defaults)
        XCTAssertEqual(preferences.mode, .system)
        preferences.mode = .dark
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .dark)
        preferences.mode = .eyeCare
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .eyeCare)
        preferences.mode = .light
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .light)
        preferences.mode = .system
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .system)
        defaults.set("default", forKey: "themeMode")
        XCTAssertEqual(preferences.mode, .light)
        XCTAssertEqual(ThemeMode.allCases.map(\.title), ["深色", "浅色", "护眼", "跟随系统"])
    }
}
