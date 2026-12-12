import SwiftUI
import VaultCrypto

struct PasswordGeneratorView: View {
    enum Mode: String, CaseIterable {
        case characters = "Random Password"
        case passphrase = "Passphrase"
    }

    var onUsePassword: ((String) -> Void)?
    var onCopyPassword: ((String) -> Void)?

    @State private var mode: Mode = .characters
    @State private var charOptions = PasswordGenerator.CharacterOptions()
    @State private var phraseOptions = PasswordGenerator.PassphraseOptions()
    @State private var generated: String = ""

    private var strength: PasswordGenerator.StrengthReport {
        PasswordGenerator.evaluateStrength(generated)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Custom Segmented Pill
            HStack(spacing: 4) {
                ForEach(Mode.allCases, id: \.self) { m in
                    let active = mode == m
                    Button {
                        mode = m
                    } label: {
                        Text(m.rawValue)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(active ? .white : OVTheme.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(active ? OVTheme.obsidian : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(OVTheme.surfaceMuted, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            // Generated Output Box
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Text(generated)
                        .font(.system(size: 16, weight: .semibold, design: .monospaced))
                        .foregroundStyle(OVTheme.inkPrimary)
                        .textSelection(.enabled)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        regenerate()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.accent, background: OVTheme.accentSoft))
                    .help("Regenerate")
                }
                .padding(14)
                .background(OVTheme.inputFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))

                StrengthMeterView(report: strength)
            }

            if mode == .characters {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Length")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(OVTheme.inkPrimary)
                        Spacer()
                        Text("\(charOptions.length) chars")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(OVTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(OVTheme.accentSoft, in: Capsule())
                    }

                    Slider(
                        value: Binding(
                            get: { Double(charOptions.length) },
                            set: { charOptions.length = Int($0) }
                        ),
                        in: 8...64,
                        step: 1
                    )
                    .tint(OVTheme.accent)

                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                        GridRow {
                            Toggle("Uppercase (A-Z)", isOn: $charOptions.includeUppercase)
                            Toggle("Lowercase (a-z)", isOn: $charOptions.includeLowercase)
                        }
                        GridRow {
                            Toggle("Numbers (0-9)", isOn: $charOptions.includeDigits)
                            Toggle("Symbols (!@#$)", isOn: $charOptions.includeSymbols)
                        }
                    }
                    .font(.system(size: 12.5))
                    .foregroundStyle(OVTheme.inkPrimary)

                    Toggle("Exclude ambiguous characters (0, O, 1, l, I)", isOn: $charOptions.excludeAmbiguous)
                        .font(.system(size: 12.5))
                        .foregroundStyle(OVTheme.inkSecondary)
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Words")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(OVTheme.inkPrimary)
                        Spacer()
                        Text("\(phraseOptions.wordCount) words")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(OVTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(OVTheme.accentSoft, in: Capsule())
                    }

                    Slider(
                        value: Binding(
                            get: { Double(phraseOptions.wordCount) },
                            set: { phraseOptions.wordCount = Int($0) }
                        ),
                        in: 4...10,
                        step: 1
                    )
                    .tint(OVTheme.accent)

                    HStack {
                        Text("Separator")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(OVTheme.inkSecondary)
                        Spacer()
                        Picker("", selection: $phraseOptions.separator) {
                            Text("Dash (-)").tag("-")
                            Text("Dot (.)").tag(".")
                            Text("Under (_)").tag("_")
                            Text("Space").tag(" ")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 240)
                    }

                    HStack(spacing: 18) {
                        Toggle("Capitalize", isOn: $phraseOptions.capitalize)
                        Toggle("Include number", isOn: $phraseOptions.appendNumber)
                    }
                    .font(.system(size: 12.5))
                    .foregroundStyle(OVTheme.inkPrimary)
                }
            }

            HStack {
                if let onCopyPassword {
                    Button {
                        onCopyPassword(generated)
                    } label: {
                        Label("Copy Concealed", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(OVSecondaryButtonStyle())
                }

                Spacer()

                if let onUsePassword {
                    Button("Use Password") {
                        onUsePassword(generated)
                    }
                    .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                }
            }
        }
        .onAppear { regenerate() }
        .onChange(of: mode) { _, _ in regenerate() }
        .onChange(of: charOptions) { _, _ in regenerate() }
        .onChange(of: phraseOptions) { _, _ in regenerate() }
    }

    private func regenerate() {
        switch mode {
        case .characters:
            generated = (try? PasswordGenerator.generatePassword(options: charOptions)) ?? ""
        case .passphrase:
            generated = (try? PasswordGenerator.generatePassphrase(options: phraseOptions)) ?? ""
        }
    }
}

struct PasswordGeneratorSheet: View {
    @Bindable var vm: VaultViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "wand.and.stars")
                        .foregroundStyle(OVTheme.accent)
                    Text("Cryptographic Generator")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(OVTheme.inkPrimary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(OVSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }

            PasswordGeneratorView(
                onCopyPassword: { secret in
                    vm.copyGeneratedSecret(secret)
                }
            )
        }
        .padding(24)
        .frame(width: 470)
        .background(OVTheme.surface)
    }
}
