import SwiftUI
import BrowsifyKernel

struct BrowsifyPalette: Equatable {
    var bg: Color
    var bgSecondary: Color
    var bgTertiary: Color
    var panel: Color
    var panelStrong: Color
    var surface: Color
    var surfaceHover: Color
    var surfaceActive: Color
    var border: Color
    var borderStrong: Color
    var text: Color
    var muted: Color
    var accent: Color
    var accentStrong: Color
    var accentContrast: Color
    var warning: Color
    var danger: Color
    var isDark: Bool

    static func palette(for theme: ThemePreset) -> BrowsifyPalette {
        switch theme {
        case .graphite:
            return BrowsifyPalette(
                bg: Color(hex: 0x061018),
                bgSecondary: Color(hex: 0x0C1A24),
                bgTertiary: Color(hex: 0x122637),
                panel: Color(hex: 0x0A1823).opacity(0.86),
                panelStrong: Color(hex: 0x0E1E2B).opacity(0.94),
                surface: Color.white.opacity(0.07),
                surfaceHover: Color.white.opacity(0.11),
                surfaceActive: Color(hex: 0x71D9C0).opacity(0.18),
                border: Color(hex: 0x96C1D8).opacity(0.18),
                borderStrong: Color(hex: 0x71D9C0).opacity(0.4),
                text: Color(hex: 0xECF7FB),
                muted: Color(hex: 0x9FB8C9),
                accent: Color(hex: 0x71D9C0),
                accentStrong: Color(hex: 0xB4F2CF),
                accentContrast: Color(hex: 0x052019),
                warning: Color(hex: 0xF2B56A),
                danger: Color(hex: 0xEF8B7A),
                isDark: true
            )
        case .paper:
            return BrowsifyPalette(
                bg: Color(hex: 0xF4ECDF),
                bgSecondary: Color(hex: 0xFAF5EA),
                bgTertiary: Color(hex: 0xFFFDF8),
                panel: Color(hex: 0xFFFCF6).opacity(0.92),
                panelStrong: Color(hex: 0xFFFAF2).opacity(0.98),
                surface: Color(hex: 0x5D452B).opacity(0.07),
                surfaceHover: Color(hex: 0x5D452B).opacity(0.11),
                surfaceActive: Color(hex: 0xC2843F).opacity(0.16),
                border: Color(hex: 0x715435).opacity(0.18),
                borderStrong: Color(hex: 0xC2843F).opacity(0.36),
                text: Color(hex: 0x2F241A),
                muted: Color(hex: 0x7B6652),
                accent: Color(hex: 0xC2843F),
                accentStrong: Color(hex: 0xE4B367),
                accentContrast: Color(hex: 0xFFF8EF),
                warning: Color(hex: 0xB97D32),
                danger: Color(hex: 0xC85B52),
                isDark: false
            )
        case .forest:
            return BrowsifyPalette(
                bg: Color(hex: 0x08130F),
                bgSecondary: Color(hex: 0x10211B),
                bgTertiary: Color(hex: 0x183429),
                panel: Color(hex: 0x0B1D17).opacity(0.86),
                panelStrong: Color(hex: 0x0E251C).opacity(0.94),
                surface: Color(hex: 0xECFFF5).opacity(0.06),
                surfaceHover: Color(hex: 0xECFFF5).opacity(0.1),
                surfaceActive: Color(hex: 0x78E1A6).opacity(0.17),
                border: Color(hex: 0x9AE9BD).opacity(0.18),
                borderStrong: Color(hex: 0x78E1A6).opacity(0.42),
                text: Color(hex: 0xECFFF4),
                muted: Color(hex: 0x9BBCA9),
                accent: Color(hex: 0x78E1A6),
                accentStrong: Color(hex: 0xB8F1C7),
                accentContrast: Color(hex: 0x082114),
                warning: Color(hex: 0xE0BE72),
                danger: Color(hex: 0xEF917D),
                isDark: true
            )
        case .sunset:
            return BrowsifyPalette(
                bg: Color(hex: 0x190F12),
                bgSecondary: Color(hex: 0x27161B),
                bgTertiary: Color(hex: 0x402127),
                panel: Color(hex: 0x211318).opacity(0.86),
                panelStrong: Color(hex: 0x2A161C).opacity(0.94),
                surface: Color(hex: 0xFFF1E9).opacity(0.07),
                surfaceHover: Color(hex: 0xFFF1E9).opacity(0.11),
                surfaceActive: Color(hex: 0xF49D63).opacity(0.18),
                border: Color(hex: 0xF6B87C).opacity(0.18),
                borderStrong: Color(hex: 0xF49D63).opacity(0.42),
                text: Color(hex: 0xFFF1E8),
                muted: Color(hex: 0xDCB8A8),
                accent: Color(hex: 0xF49D63),
                accentStrong: Color(hex: 0xFFD28E),
                accentContrast: Color(hex: 0x301307),
                warning: Color(hex: 0xFFD28E),
                danger: Color(hex: 0xF28D7E),
                isDark: true
            )
        }
    }
}

struct BrowsifyMetrics {
    var controlHeight: CGFloat
    var buttonHeight: CGFloat
    var toolbarButton: CGFloat
    var addressHeight: CGFloat
    var tabHeight: CGFloat
    var tabMinWidth: CGFloat
    var padding: CGFloat
    var radiusLG: CGFloat
    var radiusMD: CGFloat
    var trafficLightSpace: CGFloat

    static func metrics(for density: ChromeDensity) -> BrowsifyMetrics {
        switch density {
        case .cozy:
            return BrowsifyMetrics(
                controlHeight: 48, buttonHeight: 44, toolbarButton: 40, addressHeight: 58,
                tabHeight: 54, tabMinWidth: 220, padding: 16, radiusLG: 22, radiusMD: 16, trafficLightSpace: 86
            )
        case .compact:
            return BrowsifyMetrics(
                controlHeight: 42, buttonHeight: 38, toolbarButton: 36, addressHeight: 52,
                tabHeight: 48, tabMinWidth: 200, padding: 12, radiusLG: 18, radiusMD: 14, trafficLightSpace: 80
            )
        }
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = BrowsifyPalette.palette(for: .graphite)
}

private struct MetricsKey: EnvironmentKey {
    static let defaultValue = BrowsifyMetrics.metrics(for: .cozy)
}

extension EnvironmentValues {
    var browsifyPalette: BrowsifyPalette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }

    var browsifyMetrics: BrowsifyMetrics {
        get { self[MetricsKey.self] }
        set { self[MetricsKey.self] = newValue }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
