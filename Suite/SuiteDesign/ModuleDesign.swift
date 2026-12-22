import SuiteCore
import SwiftUI

public extension ModuleIdentity {
    var tint: Color {
        Color(red: Double((accent >> 16) & 255) / 255, green: Double((accent >> 8) & 255) / 255,
              blue: Double(accent & 255) / 255)
    }
}

public struct ModuleMark: View {
    @Environment(\.bluebirdTheme) private var theme
    private let identity: ModuleIdentity
    private let size: CGFloat

    public init(_ identity: ModuleIdentity, size: CGFloat = 40) {
        self.identity = identity
        self.size = size
    }

    public var body: some View {
        let accent = theme.customSurfaces ? theme.accent.color : identity.tint
        Image(systemName: identity.symbol)
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: size, height: size)
            .background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: size * 0.25))
            .accessibilityHidden(true)
    }
}

public struct ModulePanel<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content.padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 16))
    }
}
