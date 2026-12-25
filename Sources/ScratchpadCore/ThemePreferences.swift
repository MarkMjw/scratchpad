import Foundation

public enum ThemeMode: String, Codable, CaseIterable {
    case dark
    case light
    case `default`
    case system

    public var title: String {
        switch self {
        case .dark: return "暗黑"
        case .light: return "明亮"
        case .default: return "默认"
        case .system: return "跟随系统"
        }
    }
}

public final class ThemePreferences {
    private let defaults: UserDefaults
    private let key = "themeMode"

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var mode: ThemeMode {
        get { defaults.string(forKey: key).flatMap(ThemeMode.init(rawValue:)) ?? .default }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }
}
