import AppKit
import SwiftUI
import VaultCrypto

public enum AppThemeMode: String, CaseIterable, Sendable {
    case light
    case dark

    public var colorScheme: ColorScheme {
        switch self {
        case .light: return .light
        case .dark: return .dark
        }
    }

    public var label: String {
        switch self {
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    public var iconName: String {
        switch self {
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        }
    }
}

/// Custom crafted dual Light & Dark design system for OwnVault.
/// Uses dynamic NSColor providers so switching Light <-> Dark updates every surface instantaneously.
enum OVTheme {
    private static func dynamic(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let c = isDark ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1.0)
        })
    }

    // Surfaces
    static let canvas = dynamic(light: (0.965, 0.970, 0.982), dark: (0.055, 0.070, 0.098))        // #F6F7FA / #0E1219
    static let sidebar = dynamic(light: (0.935, 0.945, 0.965), dark: (0.075, 0.094, 0.129))       // #EEF1F6 / #131821
    static let surface = dynamic(light: (1.000, 1.000, 1.000), dark: (0.102, 0.125, 0.169))       // #FFFFFF / #1A202B
    static let surfaceMuted = dynamic(light: (0.950, 0.958, 0.975), dark: (0.137, 0.169, 0.224))  // #F2F4F9 / #232B39
    static let inputFill = dynamic(light: (0.976, 0.980, 0.988), dark: (0.078, 0.098, 0.137))     // #F9FAFC / #141923

    // Borders
    static let border = dynamic(light: (0.885, 0.902, 0.932), dark: (0.175, 0.215, 0.285))        // #E2E6EE / #2D3749
    static let borderStrong = dynamic(light: (0.795, 0.825, 0.875), dark: (0.245, 0.295, 0.385))  // #CBD2DF / #3E4B62

    // Typography Ink
    static let inkPrimary = dynamic(light: (0.059, 0.090, 0.165), dark: (0.945, 0.961, 0.984))    // #0F172A / #F1F5FB
    static let inkSecondary = dynamic(light: (0.278, 0.333, 0.412), dark: (0.680, 0.735, 0.820))  // #475569 / #ADBBCE
    static let inkMuted = dynamic(light: (0.525, 0.578, 0.660), dark: (0.475, 0.535, 0.630))      // #8693A8 / #7988A1

    // Brand & Semantic Accents
    static let accent = dynamic(light: (0.145, 0.388, 0.922), dark: (0.231, 0.510, 0.965))        // #2563EB / #3B82F6
    static let accentDark = dynamic(light: (0.114, 0.306, 0.847), dark: (0.145, 0.388, 0.922))
    static let accentSoft = dynamic(light: (0.933, 0.957, 1.000), dark: (0.115, 0.195, 0.345))

    // Primary high-contrast CTA (dark ink in light mode, bright cobalt in dark mode)
    static let obsidian = dynamic(light: (0.075, 0.105, 0.180), dark: (0.231, 0.510, 0.965))

    static let emerald = dynamic(light: (0.020, 0.588, 0.412), dark: (0.133, 0.773, 0.569))       // #059669 / #22C591
    static let emeraldSoft = dynamic(light: (0.925, 0.992, 0.961), dark: (0.075, 0.215, 0.175))

    static let amber = dynamic(light: (0.851, 0.467, 0.024), dark: (0.961, 0.620, 0.043))         // #D97706 / #F59E0B
    static let amberSoft = dynamic(light: (1.000, 0.984, 0.922), dark: (0.255, 0.185, 0.065))

    static let rose = dynamic(light: (0.863, 0.149, 0.149), dark: (0.973, 0.443, 0.443))          // #DC2626 / #F87171
    static let roseSoft = dynamic(light: (0.996, 0.949, 0.949), dark: (0.265, 0.105, 0.125))
}

// MARK: - Brand Logo View

struct OwnVaultLogoView: View {
    let size: CGFloat

    private var bundledIcon: NSImage? {
        if let url = Bundle.main.url(forResource: "AppIconPreview", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let icnsURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: icnsURL) {
            return img
        }
        return nil
    }

    var body: some View {
        if let image = bundledIcon {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
                .shadow(color: OVTheme.accent.opacity(0.24), radius: size * 0.14, y: size * 0.06)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [OVTheme.accent, OVTheme.obsidian],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: size * 0.48, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .shadow(color: OVTheme.accent.opacity(0.25), radius: size * 0.14, y: size * 0.06)
        }
    }
}

// MARK: - Subtle Architectural Dot Grid Background

struct DotGridBackground: View {
    var body: some View {
        ZStack {
            OVTheme.canvas.ignoresSafeArea()
            Canvas { context, size in
                let step: CGFloat = 24
                let dotColor = OVTheme.border.opacity(0.75)
                var y: CGFloat = 12
                while y < size.height {
                    var x: CGFloat = 12
                    while x < size.width {
                        context.fill(
                            Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)),
                            with: .color(dotColor)
                        )
                        x += step
                    }
                    y += step
                }
            }
            .ignoresSafeArea()

            RadialGradient(
                colors: [OVTheme.accent.opacity(0.10), Color.clear],
                center: .top,
                startRadius: 20,
                endRadius: 480
            )
            .ignoresSafeArea()
        }
    }
}

// MARK: - Custom Buttons

struct OVPrimaryButtonStyle: ButtonStyle {
    var color: Color = OVTheme.obsidian
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(configuration.isPressed ? color.opacity(0.84) : color)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .shadow(color: color.opacity(0.20), radius: 6, y: 2)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct OVSecondaryButtonStyle: ButtonStyle {
    var fullWidth: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium, design: .rounded))
            .foregroundStyle(OVTheme.inkPrimary)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(configuration.isPressed ? OVTheme.surfaceMuted : OVTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(OVTheme.border, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .shadow(color: Color.black.opacity(0.04), radius: 2, y: 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct OVPillIconButtonStyle: ButtonStyle {
    var tint: Color = OVTheme.inkSecondary
    var background: Color = OVTheme.surfaceMuted

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(configuration.isPressed ? background.opacity(0.7) : background)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Custom Card & Input Modifiers

struct OVCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(OVTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(OVTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 10, y: 3)
    }
}

extension View {
    func ovCard(cornerRadius: CGFloat = 16, padding: CGFloat = 18) -> some View {
        modifier(OVCardModifier(cornerRadius: cornerRadius, padding: padding))
    }
}

struct OVInputContainer<Content: View>: View {
    let icon: String?
    @ViewBuilder let content: () -> Content

    init(icon: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.icon = icon
        self.content = content
    }

    var body: some View {
        HStack(spacing: 9) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(OVTheme.inkMuted)
                    .frame(width: 16)
            }
            content()
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .foregroundStyle(OVTheme.inkPrimary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(OVTheme.inputFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(OVTheme.border, lineWidth: 1)
        )
    }
}

// MARK: - Segmented Password Strength Meter

struct StrengthMeterView: View {
    let report: PasswordGenerator.StrengthReport

    private var filledSegments: Int {
        switch report.level {
        case .weak: return 1
        case .fair: return 2
        case .strong: return 3
        case .veryStrong: return 4
        }
    }

    private var tint: Color {
        switch report.level {
        case .weak: return OVTheme.rose
        case .fair: return OVTheme.amber
        case .strong: return OVTheme.accent
        case .veryStrong: return OVTheme.emerald
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                ForEach(1...4, id: \.self) { idx in
                    Capsule()
                        .fill(idx <= filledSegments ? tint : OVTheme.border)
                        .frame(height: 5)
                }
            }
            HStack {
                Text(report.level.rawValue)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
                Spacer()
                Text("\(Int(report.entropyBits.rounded())) bits entropy")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(OVTheme.inkMuted)
            }
        }
    }
}

// MARK: - Light / Dark Theme Switcher Pill

struct ThemeTogglePill: View {
    @Binding var mode: AppThemeMode

    var body: some View {
        HStack(spacing: 3) {
            ForEach(AppThemeMode.allCases, id: \.self) { option in
                let active = mode == option
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        mode = option
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: option.iconName)
                            .font(.system(size: 11, weight: .semibold))
                        Text(option.label)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(active ? .white : OVTheme.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(active ? OVTheme.accent : Color.clear)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(OVTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))
    }
}
