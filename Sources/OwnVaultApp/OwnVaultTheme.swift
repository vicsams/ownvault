import AppKit
import SwiftUI
import VaultCrypto

/// Custom crafted light design system for OwnVault — clean, architectural, low-glare light theme
/// that feels like a bespoke modern workspace rather than a stock macOS system utility.
enum OVTheme {
    // Surfaces
    static let canvas = Color(red: 0.965, green: 0.970, blue: 0.982)        // #F6F7FA
    static let sidebar = Color(red: 0.935, green: 0.945, blue: 0.965)       // #EEF1F6
    static let surface = Color.white                                        // #FFFFFF
    static let surfaceMuted = Color(red: 0.955, green: 0.962, blue: 0.978)  // #F4F5F9
    static let inputFill = Color(red: 0.976, green: 0.980, blue: 0.988)     // #F9FAFC

    // Borders
    static let border = Color(red: 0.885, green: 0.902, blue: 0.932)        // #E2E6EE
    static let borderStrong = Color(red: 0.795, green: 0.825, blue: 0.875)  // #CBD2DF

    // Typography Ink
    static let inkPrimary = Color(red: 0.059, green: 0.090, blue: 0.165)    // #0F172A
    static let inkSecondary = Color(red: 0.278, green: 0.333, blue: 0.412)  // #475569
    static let inkMuted = Color(red: 0.545, green: 0.595, blue: 0.675)      // #8B98AC

    // Brand & Semantic Accents
    static let accent = Color(red: 0.145, green: 0.388, blue: 0.922)        // #2563EB
    static let accentDark = Color(red: 0.114, green: 0.306, blue: 0.847)    // #1D4ED8
    static let accentSoft = Color(red: 0.933, green: 0.957, blue: 1.000)    // #EEF4FF

    static let obsidian = Color(red: 0.075, green: 0.105, blue: 0.180)      // #131B2E

    static let emerald = Color(red: 0.020, green: 0.588, blue: 0.412)       // #059669
    static let emeraldSoft = Color(red: 0.925, green: 0.992, blue: 0.961)   // #ECFDF5

    static let amber = Color(red: 0.851, green: 0.467, blue: 0.024)         // #D97706
    static let amberSoft = Color(red: 1.000, green: 0.984, blue: 0.922)     // #FFFBEB

    static let rose = Color(red: 0.863, green: 0.149, blue: 0.149)          // #DC2626
    static let roseSoft = Color(red: 0.996, green: 0.949, blue: 0.949)      // #FEF2F2
}

// MARK: - Brand Logo View (loads generated PNG from Resources if bundled, else vector mark)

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
                .shadow(color: OVTheme.accent.opacity(0.22), radius: size * 0.14, y: size * 0.06)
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
                colors: [OVTheme.accent.opacity(0.08), Color.clear],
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
            .shadow(color: color.opacity(0.18), radius: 6, y: 2)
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
            .shadow(color: Color.black.opacity(0.03), radius: 2, y: 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct OVPillIconButtonStyle: ButtonStyle {
    var tint: Color = OVTheme.inkSecondary
    var background: Color = OVTheme.surfaceMuted

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(configuration.isPressed ? background.opacity(0.7) : background)
            )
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
            .shadow(color: OVTheme.inkPrimary.opacity(0.04), radius: 10, y: 3)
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
