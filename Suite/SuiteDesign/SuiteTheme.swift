import AppKit
import SwiftUI

public struct ThemeColor: Codable, Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(_ hex: UInt32) {
        red = Double((hex >> 16) & 255) / 255
        green = Double((hex >> 8) & 255) / 255
        blue = Double(hex & 255) / 255
    }

    public init?(_ color: Color) {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        red = min(1, max(0, rgb.redComponent))
        green = min(1, max(0, rgb.greenComponent))
        blue = min(1, max(0, rgb.blueComponent))
    }

    public var color: Color { Color(red: red, green: green, blue: blue) }
}

public struct BluebirdTheme: Codable, Equatable, Identifiable, Sendable {
    public enum Appearance: String, Codable, CaseIterable, Sendable {
        case system = "System"
        case light = "Hell"
        case dark = "Dunkel"

        public var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    public let id: String
    public var name: String
    public var appearance: Appearance
    public var canvas: ThemeColor
    public var sidebar: ThemeColor
    public var chrome: ThemeColor
    public var accent: ThemeColor

    public init(id: String, name: String, appearance: Appearance, canvas: ThemeColor,
                sidebar: ThemeColor, chrome: ThemeColor, accent: ThemeColor) {
        self.id = id
        self.name = name
        self.appearance = appearance
        self.canvas = canvas
        self.sidebar = sidebar
        self.chrome = chrome
        self.accent = accent
    }

    public var customSurfaces: Bool { id != Self.system.id }

    public static let system = BluebirdTheme(id: "system", name: "System", appearance: .system,
                                     canvas: ThemeColor(0xFFFFFF), sidebar: ThemeColor(0xE9EEF4),
                                     chrome: ThemeColor(0xF5F7FA), accent: ThemeColor(0x2161BD))
    public static let presets = [
        system,
        BluebirdTheme(id: "slate", name: "Schiefer", appearance: .dark, canvas: ThemeColor(0x303743),
                      sidebar: ThemeColor(0x252A35), chrome: ThemeColor(0x292F3B), accent: ThemeColor(0x8ACEFF)),
        BluebirdTheme(id: "mist", name: "Küstennebel", appearance: .light, canvas: ThemeColor(0xF7FAFA),
                      sidebar: ThemeColor(0xDFEDEB), chrome: ThemeColor(0xEAF3F0), accent: ThemeColor(0x006D65)),
        BluebirdTheme(id: "night", name: "Polarnacht", appearance: .dark, canvas: ThemeColor(0x151D2B),
                      sidebar: ThemeColor(0x1C2839), chrome: ThemeColor(0x233349), accent: ThemeColor(0x79B8FF)),
        BluebirdTheme(id: "copper", name: "Kupferabend", appearance: .dark, canvas: ThemeColor(0x242026),
                      sidebar: ThemeColor(0x30252D), chrome: ThemeColor(0x3B2A31), accent: ThemeColor(0xFFA887))
    ]
}

public struct BluebirdThemeArchive: Codable, Equatable, Sendable {
    public var selected: String
    public var custom: [BluebirdTheme]

    public init(selected: String = BluebirdTheme.system.id, custom: [BluebirdTheme] = []) {
        self.selected = selected
        self.custom = custom
    }
}

private struct BluebirdThemeKey: EnvironmentKey {
    static let defaultValue = BluebirdTheme.system
}

public extension EnvironmentValues {
    var bluebirdTheme: BluebirdTheme {
        get { self[BluebirdThemeKey.self] }
        set { self[BluebirdThemeKey.self] = newValue }
    }
}

public extension View {
    func bluebirdSurface(_ theme: BluebirdTheme, _ color: ThemeColor) -> some View {
        background {
            if theme.customSurfaces { color.color }
            else { Rectangle().fill(.bar) }
        }
    }
}
