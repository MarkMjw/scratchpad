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
        preferences.mode = .light
        XCTAssertEqual(ThemePreferences(defaults: defaults).mode, .light)
        XCTAssertEqual(ThemeMode.allCases.map(\.title), ["跟随系统", "浅色", "深色"])
    }
}
