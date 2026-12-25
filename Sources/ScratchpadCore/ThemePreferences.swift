import Foundation

public enum ThemeMode: String, Codable, CaseIterable {
    case dark
    case light
    case eyeCare
    case system

    public var title: String {
        switch self {
        case .dark: return "深色"
        case .light: return "浅色"
        case .eyeCare: return "护眼"
        case .system: return "跟随系统"
        }
    }
}

public final class ThemePreferences {
    private let defaults: UserDefaults
    private let key = "themeMode"

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var mode: ThemeMode {
        get {
            guard let raw = defaults.string(forKey: key) else { return .system }
            if raw == "default" { return .light }
            return ThemeMode(rawValue: raw) ?? .system
        }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }
}
