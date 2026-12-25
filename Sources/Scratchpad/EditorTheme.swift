import AppKit
import ScratchpadCore

/// All UI and syntax colors live here so themes can replace one value.
struct EditorTheme {
    let name: String
    let isDark: Bool
    let background: NSColor
    let chrome: NSColor
    let text: NSColor
    let secondary: NSColor
    let muted: NSColor
    let blue: NSColor
    let selectedTabText: NSColor
    let cyan: NSColor
    let green: NSColor
    let violet: NSColor
    let orange: NSColor
    let red: NSColor

    static let solarizedLight = EditorTheme(
        name: "Solarized Light", isDark: false,
        background: color(0xfdf6e3), chrome: color(0xeee8d5), text: color(0x657b83),
        secondary: color(0x839496), muted: color(0x93a1a1), blue: color(0x268bd2),
        selectedTabText: color(0x155b80),
        cyan: color(0x2aa198), green: color(0x859900), violet: color(0x6c71c4),
        orange: color(0xcb4b16), red: color(0xdc322f)
    )

    static let solarizedDark = EditorTheme(
        name: "Solarized Dark", isDark: true,
        background: color(0x002b36), chrome: color(0x073642), text: color(0x93a1a1),
        secondary: color(0x839496), muted: color(0x657b83), blue: color(0x4fb3e8),
        selectedTabText: color(0x7cc7f2),
        cyan: color(0x2aa198), green: color(0x97b52a), violet: color(0x8b8fe8),
        orange: color(0xd8794d), red: color(0xe05a56)
    )

    static let eyeCare = EditorTheme(
        name: "Eye Care", isDark: false,
        background: color(0xc7edcc), chrome: color(0xb5e0bd), text: color(0x2d3e32),
        secondary: color(0x4f6656), muted: color(0x6e8675), blue: color(0x1f6e8c),
        selectedTabText: color(0x1b5e20),
        cyan: color(0x1a7f7f), green: color(0x2e7d32), violet: color(0x6a4c93),
        orange: color(0xa85a00), red: color(0xb3261e)
    )

    static func resolve(mode: ThemeMode, effectiveAppearance: NSAppearance? = NSApp?.effectiveAppearance) -> EditorTheme {
        switch mode {
        case .light: return .solarizedLight
        case .eyeCare: return .eyeCare
        case .dark: return .solarizedDark
        case .system:
            return effectiveAppearance?.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? .solarizedDark : .solarizedLight
        }
    }

    var backgroundHex: String {
        guard let rgb = background.usingColorSpace(.sRGB) else { return "#000000" }
        return String(format: "#%02x%02x%02x",
                      Int(round(rgb.redComponent * 255)),
                      Int(round(rgb.greenComponent * 255)),
                      Int(round(rgb.blueComponent * 255)))
    }

    private static func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

extension ThemeMode {
    var windowAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light, .eyeCare: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}
