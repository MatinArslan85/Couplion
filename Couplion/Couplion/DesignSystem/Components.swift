import SwiftUI

// MARK: - Press-to-shrink style

struct PressableScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.98
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

// MARK: - Buttons

enum CouplionButtonVariant { case primary, secondary, soft, ghost, dark, light }

struct CouplionButton: View {
    let title: LocalizedStringKey
    var variant: CouplionButtonVariant = .primary
    var systemImage: String? = nil
    var trailingSystemImage: String? = nil
    var height: CGFloat = 48
    var isLoading = false
    var expand = true
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    private var colors: (bg: Color, fg: Color, border: Color?) {
        switch variant {
        case .primary: (AppColor.primaryContainer, .white, nil)
        case .secondary: (AppColor.softBlush, AppColor.primaryContainer, AppColor.ghostBorder)
        case .soft: (AppColor.secondaryFixed.opacity(0.5), AppColor.primary, nil)
        case .ghost: (.clear, AppColor.secondary, nil)
        case .dark: (AppColor.inverseSurface, AppColor.surface, nil)
        case .light: (AppColor.surfaceLowest, AppColor.onSurface, AppColor.ghostBorder)
        }
    }

    var body: some View {
        let c = colors
        Button {
            guard !isLoading else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView().tint(c.fg)
                } else {
                    if let systemImage { Image(systemName: systemImage) }
                    Text(title).appText(.labelLg, color: c.fg).lineLimit(1)
                    if let trailingSystemImage { Image(systemName: trailingSystemImage) }
                }
            }
            .foregroundStyle(c.fg)
            .padding(.horizontal, AppSpacing.md)
            .frame(maxWidth: expand ? .infinity : nil, minHeight: height)
            .background(c.bg, in: RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous))
            .overlay {
                if let border = c.border {
                    RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous).stroke(border, lineWidth: 1)
                }
            }
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(PressableScaleStyle())
        .modifier(GlowIfPrimary(enabled: variant == .primary))
        .accessibilityLabel(title)
    }
}

private struct GlowIfPrimary: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled { content.primaryGlow() } else { content }
    }
}

// MARK: - Card

struct CouplionCard<Content: View>: View {
    var background: Color = AppColor.surfaceLowest
    var padding: CGFloat = 20
    var elevated = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).stroke(AppColor.ghostBorder, lineWidth: 1))
            .modifier(CardShadow(elevated: elevated))
    }
}

private struct CardShadow: ViewModifier {
    let elevated: Bool
    func body(content: Content) -> some View {
        if elevated { content.shadowLevel2() } else { content.shadowLevel1() }
    }
}

// MARK: - Text field

struct CouplionTextField: View {
    let title: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var systemImage: String? = nil
    var isSecure = false
    var errorMessage: String? = nil
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil

    @FocusState private var focused: Bool
    @State private var reveal = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).appText(.labelMd, color: AppColor.onSurfaceVariant)
            HStack(spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage).foregroundStyle(AppColor.warmGray).accessibilityHidden(true)
                }
                Group {
                    if isSecure && !reveal {
                        SecureField(placeholder, text: $text)
                    } else {
                        TextField(placeholder, text: $text)
                            .keyboardType(keyboard)
                            .textInputAutocapitalization(keyboard == .emailAddress ? .never : .sentences)
                            .autocorrectionDisabled(keyboard == .emailAddress)
                    }
                }
                .textContentType(contentType)
                .focused($focused)
                .appText(.bodyMd, color: AppColor.charcoal)
                if isSecure {
                    Button { reveal.toggle() } label: {
                        Image(systemName: reveal ? "eye.slash" : "eye").foregroundStyle(AppColor.warmGray)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(reveal ? L("Hide password") : L("Show password"))
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 52)
            .background(AppColor.surfaceLowest, in: RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.input, style: .continuous)
                    .stroke(errorMessage != nil ? AppColor.error : (focused ? AppColor.deepBurgundy : AppColor.inputBorder), lineWidth: 1)
            )
            .background(
                RoundedRectangle(cornerRadius: AppRadius.input + 3, style: .continuous)
                    .stroke(AppColor.deepBurgundy.opacity(focused ? 0.08 : 0), lineWidth: 3)
            )
            if let errorMessage {
                Text(errorMessage).appText(.bodySm, color: AppColor.error)
            }
        }
    }
}

// MARK: - Brand mark (two linked rings)

struct CouplionMark: View {
    var size: CGFloat = 40
    var color: Color = AppColor.deepBurgundy

    var body: some View {
        ZStack {
            Circle().stroke(color, lineWidth: size * 0.075).frame(width: size * 0.62, height: size * 0.62).offset(x: -size * 0.14)
            Circle().stroke(AppColor.mutedRose, lineWidth: size * 0.075).frame(width: size * 0.62, height: size * 0.62).offset(x: size * 0.14)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct CouplionWordmark: View {
    var body: some View {
        HStack(spacing: 8) {
            CouplionMark(size: 28)
            Text("Couplion").appText(.headlineSm, color: AppColor.deepBurgundy)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Couplion")
    }
}

// MARK: - Ambient background glow

struct AmbientBackground: View {
    var body: some View {
        ZStack {
            AppColor.surface
            RadialGradient(colors: [AppColor.softBlush.opacity(0.9), .clear], center: .topLeading, startRadius: 0, endRadius: 380)
            RadialGradient(colors: [AppColor.softBlush.opacity(0.7), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 360)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Avatar

struct AvatarView: View {
    let initials: String
    var size: CGFloat = 44
    var tint: Color = AppColor.mutedRose
    var image: Image? = nil

    var body: some View {
        ZStack {
            Circle().fill(tint.opacity(0.25))
            if let image {
                image.resizable().scaledToFill().clipShape(Circle())
            } else {
                Text(initials).appText(AppTextStyle(size: size * 0.38, weight: .semibold, lineHeight: size * 0.5, tracking: 0, relativeTo: .body), color: AppColor.primary)
            }
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(AppColor.surfaceLowest, lineWidth: 2))
        .accessibilityHidden(true)
    }
}

// MARK: - Empty / error states

struct StateMessageView: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var actionTitle: LocalizedStringKey? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            Image(systemName: systemImage).font(.system(size: 36)).foregroundStyle(AppColor.mutedRose).accessibilityHidden(true)
            Text(title).appText(.headlineSm).multilineTextAlignment(.center)
            Text(message).appText(.bodyMd, color: AppColor.onSurfaceVariant).multilineTextAlignment(.center)
            if let actionTitle, let action {
                CouplionButton(title: actionTitle, variant: .secondary, expand: false, action: action)
            }
        }
        .padding(AppSpacing.lg)
        .frame(maxWidth: .infinity)
    }
}
