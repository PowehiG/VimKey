import SwiftUI
import VimKeyCore

public enum AppleTheme {
    public static func color(for category: HintCategory) -> Color {
        switch category {
        case .motion: return Color(nsColor: .systemBlue)
        case .operatorEdit: return Color(nsColor: .systemRed)
        case .textObject: return Color(nsColor: .systemPurple)
        case .modeSwitch: return Color(nsColor: .systemGreen)
        case .count: return Color(nsColor: .systemOrange)
        case .prefix: return Color(nsColor: .systemIndigo)
        case .action: return Color(nsColor: .systemTeal)
        case .window: return Color(nsColor: .systemCyan)
        }
    }

    public static func color(for mode: VimMode) -> Color {
        switch mode {
        case .normal: return Color(nsColor: .systemBlue)
        case .insert: return Color(nsColor: .systemGreen)
        case .visual, .visualLine, .visualBlock: return Color(nsColor: .systemPurple)
        case .command: return Color(nsColor: .systemOrange)
        case .searchForward, .searchBackward: return Color(nsColor: .systemTeal)
        case .replace: return Color(nsColor: .systemPink)
        }
    }

    public static func surfaceCardFill(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.065)
            : Color.white.opacity(0.68)
    }

    public static func surfaceCardStroke(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.11)
            : Color.black.opacity(0.08)
    }

    public static func keyboardDeckFill(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.black.opacity(0.32)
            : Color.black.opacity(0.055)
    }

    public static func keycapBaseFill(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(white: 0.17).opacity(0.92)
            : Color.white.opacity(0.94)
    }

    public static func keycapModifierFill(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(white: 0.135).opacity(0.92)
            : Color(white: 0.93).opacity(0.95)
    }

    public static func keycapBorder(colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.12)
            : Color.black.opacity(0.11)
    }
}

public struct AmbientGlassBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    public let accentColor: Color
    public let topCornerRadius: CGFloat
    public let bottomCornerRadius: CGFloat

    public init(accentColor: Color, cornerRadius: CGFloat) {
        self.accentColor = accentColor
        self.topCornerRadius = cornerRadius
        self.bottomCornerRadius = cornerRadius
    }

    public init(accentColor: Color, topCornerRadius: CGFloat, bottomCornerRadius: CGFloat) {
        self.accentColor = accentColor
        self.topCornerRadius = topCornerRadius
        self.bottomCornerRadius = bottomCornerRadius
    }

    public var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: topCornerRadius,
            bottomLeadingRadius: bottomCornerRadius,
            bottomTrailingRadius: bottomCornerRadius,
            topTrailingRadius: topCornerRadius,
            style: .continuous
        )

        ZStack {
            VisualEffectView(
                material: colorScheme == .dark ? .hudWindow : .underWindowBackground,
                blendingMode: .behindWindow
            )

            // Subtle adaptive depth tint
            LinearGradient(
                colors: colorScheme == .dark
                    ? [
                        Color(red: 0.08, green: 0.09, blue: 0.12).opacity(0.76),
                        Color(red: 0.05, green: 0.06, blue: 0.08).opacity(0.84)
                    ]
                    : [
                        Color(red: 0.96, green: 0.97, blue: 0.99).opacity(0.76),
                        Color(red: 0.91, green: 0.93, blue: 0.96).opacity(0.82)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Soft mode-reactive ambient radial glow
            RadialGradient(
                colors: [
                    accentColor.opacity(colorScheme == .dark ? 0.16 : 0.11),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 680
            )
            .animation(.easeInOut(duration: 0.45), value: accentColor)

            RadialGradient(
                colors: [
                    Color(nsColor: .systemIndigo).opacity(colorScheme == .dark ? 0.10 : 0.06),
                    .clear
                ],
                center: .bottomLeading,
                startRadius: 20,
                endRadius: 540
            )
        }
        .clipShape(shape)
        .overlay {
            if topCornerRadius > 0 || bottomCornerRadius > 0 {
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.24), Color.white.opacity(0.06)]
                                : [Color.white.opacity(0.90), Color.black.opacity(0.10)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
        }
    }
}
