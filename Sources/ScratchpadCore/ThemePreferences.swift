import Foundation

public enum ThemeMode: String, Codable, CaseIterable {
    case system
    case light
    case dark

    public var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
}

public final class ThemePreferences {
    private let defaults: UserDefaults
    private let key = "themeMode"

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var mode: ThemeMode {
        get { defaults.string(forKey: key).flatMap(ThemeMode.init(rawValue:)) ?? .system }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }
}
