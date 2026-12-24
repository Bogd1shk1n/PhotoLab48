import SwiftUI

enum PLColor {
    static let background = Color(red: 0.027, green: 0.027, blue: 0.031)
    static let surface = Color(red: 0.075, green: 0.078, blue: 0.090)
    static let surfaceRaised = Color(red: 0.110, green: 0.115, blue: 0.132)
    static let stroke = Color.white.opacity(0.14)
    static let strokeStrong = Color.white.opacity(0.26)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.64)
    static let textTertiary = Color.white.opacity(0.38)
    static let accent = Color(red: 1.0, green: 0.690, blue: 0.125)
    static let accentSoft = Color(red: 1.0, green: 0.690, blue: 0.125).opacity(0.18)
    static let onAccent = Color(red: 0.070, green: 0.050, blue: 0.012)
    static let positive = Color(red: 0.32, green: 0.84, blue: 0.58)
    static let negative = Color(red: 1.0, green: 0.42, blue: 0.36)
}

enum PLFont {
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }

    static func body(_ size: CGFloat = 15) -> Font {
        .system(size: size, weight: .regular, design: .default)
    }

    static func caption(_ size: CGFloat = 12) -> Font {
        .system(size: size, weight: .medium, design: .default)
    }

    static func label(_ size: CGFloat = 11) -> Font {
        .system(size: size, weight: .semibold, design: .default)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct PLGlassSurface: ViewModifier {
    var cornerRadius: CGFloat = 22
    var tint: Color = PLColor.surface.opacity(0.55)

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.10),
                                        Color.white.opacity(0.02),
                                        Color.black.opacity(0.18)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(tint)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.34),
                                        Color.white.opacity(0.06),
                                        Color.white.opacity(0.14)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.8
                            )
                    }
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
            }
    }
}

extension View {
    func plGlass(cornerRadius: CGFloat = 22, tint: Color = PLColor.surface.opacity(0.55)) -> some View {
        modifier(PLGlassSurface(cornerRadius: cornerRadius, tint: tint))
    }
}

struct PLPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.86 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct PLSheetHeader: View {
    let title: String
    let subtitle: String?
    let onClose: () -> Void

    init(_ title: String, subtitle: String? = nil, onClose: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.onClose = onClose
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(PLFont.title(22))
                    .foregroundStyle(PLColor.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(PLFont.caption(12))
                        .foregroundStyle(PLColor.textSecondary)
                }
            }

            Spacer(minLength: 8)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PLColor.textPrimary)
                    .frame(width: 36, height: 36)
                    .plGlass(cornerRadius: 18)
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel("Закрыть")
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }
}

struct PLSectionCard<Content: View>: View {
    let title: String?
    let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title.uppercased())
                    .font(PLFont.label(11))
                    .tracking(1.2)
                    .foregroundStyle(PLColor.textTertiary)
                    .padding(.leading, 4)
            }

            VStack(spacing: 0) {
                content
            }
            .plGlass(cornerRadius: 22, tint: PLColor.surface.opacity(0.72))
        }
    }
}
