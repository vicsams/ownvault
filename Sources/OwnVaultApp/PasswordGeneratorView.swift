import SwiftUI
import VaultCrypto

struct PasswordGeneratorView: View {
    enum Mode: String, CaseIterable {
        case characters = "Caracteres"
        case passphrase = "Frase (Passphrase)"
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
            Picker("Modo", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Salida generada
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(generated)
                        .font(.system(.title3, design: .monospaced).weight(.semibold))
                        .textSelection(.enabled)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        regenerate()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .help("Generar nueva")
                }
                .padding(12)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))

                StrengthMeterView(report: strength)
            }

            // Opciones según modo
            if mode == .characters {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Longitud: \(charOptions.length)")
                            .font(.callout.weight(.medium))
                        Slider(
                            value: Binding(
                                get: { Double(charOptions.length) },
                                set: { charOptions.length = Int($0) }
                            ),
                            in: 8...64,
                            step: 1
                        )
                    }

                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                        GridRow {
                            Toggle("Mayúsculas (A-Z)", isOn: $charOptions.includeUppercase)
                            Toggle("Minúsculas (a-z)", isOn: $charOptions.includeLowercase)
                        }
                        GridRow {
                            Toggle("Números (0-9)", isOn: $charOptions.includeDigits)
                            Toggle("Símbolos (!@#$)", isOn: $charOptions.includeSymbols)
                        }
                    }

                    Toggle("Evitar caracteres ambiguos (0, O, 1, l, I)", isOn: $charOptions.excludeAmbiguous)
                        .font(.callout)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Palabras: \(phraseOptions.wordCount)")
                            .font(.callout.weight(.medium))
                        Slider(
                            value: Binding(
                                get: { Double(phraseOptions.wordCount) },
                                set: { phraseOptions.wordCount = Int($0) }
                            ),
                            in: 4...10,
                            step: 1
                        )
                    }

                    HStack {
                        Text("Separador:")
                        Picker("", selection: $phraseOptions.separator) {
                            Text("Guion (-)").tag("-")
                            Text("Punto (.)").tag(".")
                            Text("Guion bajo (_)").tag("_")
                            Text("Espacio").tag(" ")
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }

                    HStack(spacing: 18) {
                        Toggle("Capitalizar", isOn: $phraseOptions.capitalize)
                        Toggle("Incluir número", isOn: $phraseOptions.appendNumber)
                    }
                }
            }

            HStack {
                if let onCopyPassword {
                    Button {
                        onCopyPassword(generated)
                    } label: {
                        Label("Copiar segura", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                if let onUsePassword {
                    Button("Usar contraseña") {
                        onUsePassword(generated)
                    }
                    .buttonStyle(.borderedProminent)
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
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Generador Criptográfico", systemImage: "wand.and.stars")
                    .font(.title3.bold())
                Spacer()
                Button("Cerrar") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            PasswordGeneratorView(
                onCopyPassword: { secret in
                    vm.copyGeneratedSecret(secret)
                }
            )
        }
        .padding(22)
        .frame(width: 460)
    }
}
