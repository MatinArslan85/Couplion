import SwiftUI
import CoreText

// MARK: - Colors (DESIGN.md › Colors)

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum AppColor {
    static let surface = Color(hex: 0xFBF9F7)
    static let surfaceLowest = Color(hex: 0xFFFFFF)
    static let surfaceLow = Color(hex: 0xF5F3F1)
    static let surfaceContainer = Color(hex: 0xEFEDEC)
    static let surfaceHigh = Color(hex: 0xEAE8E6)
    static let onSurface = Color(hex: 0x1B1C1B)
    static let onSurfaceVariant = Color(hex: 0x524346)
    static let inverseSurface = Color(hex: 0x30302F)
    static let outline = Color(hex: 0x847376)
    static let outlineVariant = Color(hex: 0xD6C1C5)

    static let primary = Color(hex: 0x541E32)
    static let primaryContainer = Color(hex: 0x6F3448)
    static let onPrimaryContainer = Color(hex: 0xEE9FB6)
    static let secondary = Color(hex: 0x874D5C)
    static let secondaryFixed = Color(hex: 0xFFD9E0)
    static let error = Color(hex: 0xBA1A1A)
    static let errorContainer = Color(hex: 0xFFDAD6)

    // Named brand accents
    static let deepBurgundy = Color(hex: 0x6F3448)
    static let mutedRose = Color(hex: 0xB97888)
    static let softBlush = Color(hex: 0xF5E9EC)
    static let warmIvory = Color(hex: 0xFAF8F6)
    static let softBeige = Color(hex: 0xF0EBE7)
    static let charcoal = Color(hex: 0x252326)
    static let warmGray = Color(hex: 0xA39B98)
    static let mutedSage = Color(hex: 0x9EAA9A)
    static let softGold = Color(hex: 0xC8AA79)

    static let ghostBorder = Color(hex: 0x6F3448, opacity: 0.08)
    static let inputBorder = Color(hex: 0x6F3448, opacity: 0.12)
}

// MARK: - Spacing / radius

enum AppSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let margin: CGFloat = 20
}

enum AppRadius {
    static let input: CGFloat = 12
    static let button: CGFloat = 14
    static let card: CGFloat = 18
    static let sheet: CGFloat = 24
}

// MARK: - Typography (Manrope, scales with Dynamic Type)

enum FontRegistrar {
    /// Registers the bundled Manrope variable font once at launch.
    static func registerBundledFonts() {
        guard let url = Bundle.main.url(forResource: "Manrope", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

struct AppTextStyle {
    let size: CGFloat
    let weight: Font.Weight
    let lineHeight: CGFloat
    let tracking: CGFloat // em
    let relativeTo: Font.TextStyle

    static let displayLg = AppTextStyle(size: 32, weight: .semibold, lineHeight: 40, tracking: -0.02, relativeTo: .largeTitle)
    static let headlineLg = AppTextStyle(size: 28, weight: .semibold, lineHeight: 36, tracking: -0.015, relativeTo: .title)
    static let headlineMd = AppTextStyle(size: 22, weight: .semibold, lineHeight: 30, tracking: -0.01, relativeTo: .title2)
    static let headlineSm = AppTextStyle(size: 18, weight: .semibold, lineHeight: 26, tracking: -0.005, relativeTo: .title3)
    static let bodyLg = AppTextStyle(size: 17, weight: .regular, lineHeight: 26, tracking: -0.005, relativeTo: .body)
    static let bodyMd = AppTextStyle(size: 15, weight: .regular, lineHeight: 22, tracking: 0, relativeTo: .subheadline)
    static let bodySm = AppTextStyle(size: 13, weight: .regular, lineHeight: 18, tracking: 0.005, relativeTo: .footnote)
    static let labelLg = AppTextStyle(size: 14, weight: .semibold, lineHeight: 20, tracking: 0.01, relativeTo: .subheadline)
    static let labelMd = AppTextStyle(size: 12, weight: .medium, lineHeight: 16, tracking: 0.02, relativeTo: .caption)
    static let labelSm = AppTextStyle(size: 11, weight: .medium, lineHeight: 14, tracking: 0.03, relativeTo: .caption2)
}

private struct AppTextModifier: ViewModifier {
    let style: AppTextStyle
    @ScaledMetric private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        let size = style.size * scale
        content
            .font(.custom("Manrope", size: style.size, relativeTo: style.relativeTo).weight(style.weight))
            .tracking(size * style.tracking)
            .lineSpacing(max(0, (style.lineHeight - style.size) * scale))
    }
}

extension View {
    func appText(_ style: AppTextStyle, color: Color = AppColor.onSurface) -> some View {
        modifier(AppTextModifier(style: style)).foregroundStyle(color)
    }
}

// MARK: - Shadows (candle-light, burgundy tinted)

extension View {
    func shadowLevel1() -> some View {
        shadow(color: AppColor.deepBurgundy.opacity(0.04), radius: 4, x: 0, y: 2)
            .shadow(color: AppColor.deepBurgundy.opacity(0.02), radius: 1.5, x: 0, y: 1)
    }
    func shadowLevel2() -> some View {
        shadow(color: AppColor.deepBurgundy.opacity(0.07), radius: 12, x: 0, y: 8)
            .shadow(color: AppColor.deepBurgundy.opacity(0.03), radius: 3, x: 0, y: 2)
    }
    func shadowLevel3() -> some View {
        shadow(color: AppColor.deepBurgundy.opacity(0.12), radius: 20, x: 0, y: 16)
    }
    func primaryGlow() -> some View {
        shadow(color: AppColor.deepBurgundy.opacity(0.18), radius: 8, x: 0, y: 4)
    }
}
