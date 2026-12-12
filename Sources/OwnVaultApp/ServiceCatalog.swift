import AppKit
import SwiftUI
import VaultStorage

/// Built-in offline catalog of preset services with local bundled icons (zero network calls).
public struct PresetService: Identifiable, Hashable, Sendable {
    public let id: String            // matches Config/ServiceIcons/<id>.png
    public let name: String
    public let defaultURL: String
    public let defaultCategory: VaultCategory
    public let brandRGB: (Double, Double, Double)
    public let isMonochromeTemplate: Bool
    public let isFullBleedBadge: Bool
    public let isPixelArt: Bool
    public let keywords: [String]

    public var brandColor: Color {
        Color(red: brandRGB.0, green: brandRGB.1, blue: brandRGB.2)
    }

    public static func == (lhs: PresetService, rhs: PresetService) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

public enum ServiceCatalog {
    public static let presets: [PresetService] = [
        PresetService(
            id: "github",
            name: "GitHub",
            defaultURL: "https://github.com/login",
            defaultCategory: .login,
            brandRGB: (0.14, 0.16, 0.20),
            isMonochromeTemplate: true,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["github"]
        ),
        PresetService(
            id: "cloudflare",
            name: "Cloudflare",
            defaultURL: "https://dash.cloudflare.com",
            defaultCategory: .login,
            brandRGB: (0.95, 0.36, 0.08),
            isMonochromeTemplate: false,
            isFullBleedBadge: true,
            isPixelArt: false,
            keywords: ["cloudflare"]
        ),
        PresetService(
            id: "google",
            name: "Google",
            defaultURL: "https://accounts.google.com",
            defaultCategory: .login,
            brandRGB: (0.26, 0.52, 0.96),
            isMonochromeTemplate: false,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["google", "gmail", "youtube", "gcp"]
        ),
        PresetService(
            id: "vercel",
            name: "Vercel",
            defaultURL: "https://vercel.com/login",
            defaultCategory: .login,
            brandRGB: (0.08, 0.08, 0.10),
            isMonochromeTemplate: false,
            isFullBleedBadge: true,
            isPixelArt: false,
            keywords: ["vercel"]
        ),
        PresetService(
            id: "bancamiga",
            name: "Bancamiga",
            defaultURL: "https://www.bancamiga.com",
            defaultCategory: .login,
            brandRGB: (0.00, 0.32, 0.65),
            isMonochromeTemplate: false,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["bancamiga"]
        ),
        PresetService(
            id: "supabase",
            name: "Supabase",
            defaultURL: "https://supabase.com/dashboard",
            defaultCategory: .login,
            brandRGB: (0.24, 0.81, 0.56),
            isMonochromeTemplate: false,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["supabase"]
        ),
        PresetService(
            id: "upwork",
            name: "Upwork",
            defaultURL: "https://www.upwork.com/ab/account-security/login",
            defaultCategory: .login,
            brandRGB: (0.37, 0.82, 0.20),
            isMonochromeTemplate: false,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["upwork"]
        ),
        PresetService(
            id: "payoneer",
            name: "Payoneer",
            defaultURL: "https://login.payoneer.com",
            defaultCategory: .login,
            brandRGB: (1.00, 0.34, 0.13),
            isMonochromeTemplate: false,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["payoneer"]
        ),
        PresetService(
            id: "airtm",
            name: "AirTM",
            defaultURL: "https://app.airtm.com",
            defaultCategory: .login,
            brandRGB: (0.08, 0.54, 0.90),
            isMonochromeTemplate: true,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["airtm"]
        ),
        PresetService(
            id: "binance",
            name: "Binance",
            defaultURL: "https://accounts.binance.com",
            defaultCategory: .login,
            brandRGB: (0.94, 0.72, 0.04),
            isMonochromeTemplate: false,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["binance"]
        ),
        PresetService(
            id: "apple",
            name: "Apple",
            defaultURL: "https://account.apple.com",
            defaultCategory: .login,
            brandRGB: (0.12, 0.14, 0.18),
            isMonochromeTemplate: true,
            isFullBleedBadge: false,
            isPixelArt: false,
            keywords: ["apple", "icloud"]
        ),
        PresetService(
            id: "nintendo",
            name: "Nintendo",
            defaultURL: "https://accounts.nintendo.com",
            defaultCategory: .login,
            brandRGB: (0.90, 0.00, 0.07),
            isMonochromeTemplate: false,
            isFullBleedBadge: false,
            isPixelArt: true,
            keywords: ["nintendo"]
        )
    ]

    public static func match(title: String, url: String = "") -> PresetService? {
        let haystack = (title + " " + url).lowercased()
        guard !haystack.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return presets.first { service in
            service.keywords.contains(where: { haystack.contains($0) })
        }
    }

    @MainActor
    private static var iconCache: [String: NSImage] = [:]

    @MainActor
    public static func iconImage(for serviceID: String) -> NSImage? {
        if let cached = iconCache[serviceID] {
            return cached
        }

        // 1. Look inside bundled OwnVault.app/Contents/Resources/ServiceIcons/
        if let bundleURL = Bundle.main.url(forResource: serviceID, withExtension: "png", subdirectory: "ServiceIcons"),
           let image = NSImage(contentsOf: bundleURL) {
            iconCache[serviceID] = image
            return image
        }

        // 2. Fallback for local `swift run` development outside .app bundle
        let cwdURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Config/ServiceIcons/\(serviceID).png")
        if let image = NSImage(contentsOf: cwdURL) {
            iconCache[serviceID] = image
            return image
        }

        return nil
    }
}

/// Renders the official local service icon when matched, or falls back cleanly to a tinted monogram.
struct ServiceAvatarView: View {
    let title: String
    let initials: String
    var url: String = ""
    let category: VaultCategory
    let size: CGFloat

    private var matchedService: PresetService? {
        ServiceCatalog.match(title: title, url: url)
    }

    var body: some View {
        if let service = matchedService, let nsImage = ServiceCatalog.iconImage(for: service.id) {
            let cornerRadius = size * 0.26
            if service.isFullBleedBadge {
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(OVTheme.border, lineWidth: 0.8)
                    )
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(OVTheme.surfaceMuted)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(OVTheme.border, lineWidth: 1)

                    if service.isMonochromeTemplate {
                        Image(nsImage: nsImage)
                            .renderingMode(.template)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .foregroundStyle(OVTheme.inkPrimary)
                            .padding(size * 0.18)
                    } else {
                        Image(nsImage: nsImage)
                            .resizable()
                            .interpolation(service.isPixelArt ? .none : .high)
                            .aspectRatio(contentMode: .fit)
                            .padding(size * 0.16)
                    }
                }
                .frame(width: size, height: size)
            }
        } else {
            MonogramAvatar(
                title: title,
                initials: initials,
                category: category,
                size: size,
                overrideTint: matchedService?.brandColor
            )
        }
    }
}
