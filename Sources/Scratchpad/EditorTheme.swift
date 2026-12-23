import AppKit

/// All UI and syntax colors live here so a future theme can replace one value.
struct EditorTheme {
    let name: String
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
        name: "Solarized Light",
        background: color(0xfdf6e3), chrome: color(0xeee8d5), text: color(0x657b83),
        secondary: color(0x839496), muted: color(0x93a1a1), blue: color(0x268bd2),
        selectedTabText: color(0x155b80),
        cyan: color(0x2aa198), green: color(0x859900), violet: color(0x6c71c4),
        orange: color(0xcb4b16), red: color(0xdc322f)
    )

    private static func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}
