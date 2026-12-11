import SwiftUI
import VaultCrypto
import VaultStorage

struct ItemEditorSheet: View {
    @Bindable var vm: VaultViewModel
    let existing: VaultRecord?
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var category: VaultCategory
    @State private var username: String
    @State private var password: String
    @State private var url: String
    @State private var totpSecret: String
    @State private var notes: String
    @State private var tagsText: String
    @State private var isFavorite: Bool
    @State private var showInlineGenerator = false
    @State private var revealPassword = false

    init(vm: VaultViewModel, existing: VaultRecord?) {
        self.vm = vm
        self.existing = existing
        let p = existing?.payload ?? VaultItemPayload()
        _title = State(initialValue: p.title)
        _category = State(initialValue: p.category)
        _username = State(initialValue: p.username)
        _password = State(initialValue: p.password)
        _url = State(initialValue: p.url)
        _totpSecret = State(initialValue: p.totpSecret)
        _notes = State(initialValue: p.notes)
        _tagsText = State(initialValue: p.tags.joined(separator: ", "))
        _isFavorite = State(initialValue: p.isFavorite)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(existing == nil ? "Nuevo elemento" : "Editar elemento")
                    .font(.title3.bold())
                Spacer()
                Toggle("Favorito", isOn: $isFavorite)
                    .toggleStyle(.checkbox)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)

            Divider()

            Form {
                Picker("Categoría", selection: $category) {
                    ForEach(VaultCategory.allCases) { cat in
                        Label(cat.singularName, systemImage: cat.symbolName).tag(cat)
                    }
                }

                TextField("Título (ej. GitHub, Banco, Servidor)", text: $title)

                TextField(category == .card ? "Titular / Número" : "Usuario / Email", text: $username)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        if revealPassword {
                            TextField(category == .apiKey ? "Secreto / Clave API" : "Contraseña", text: $password)
                                .font(.system(.body, design: .monospaced))
                        } else {
                            SecureField(category == .apiKey ? "Secreto / Clave API" : "Contraseña", text: $password)
                        }

                        Button {
                            revealPassword.toggle()
                        } label: {
                            Image(systemName: revealPassword ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)

                        Button {
                            showInlineGenerator.toggle()
                        } label: {
                            Label("Generar", systemImage: "wand.and.stars")
                        }
                        .popover(isPresented: $showInlineGenerator, arrowEdge: .trailing) {
                            PasswordGeneratorView(
                                onUsePassword: { generated in
                                    password = generated
                                    showInlineGenerator = false
                                }
                            )
                            .padding(16)
                            .frame(width: 400)
                        }
                    }

                    if !password.isEmpty {
                        StrengthMeterView(report: PasswordGenerator.evaluateStrength(password))
                    }
                }

                TextField("Sitio web / URL (ej. https://github.com)", text: $url)

                VStack(alignment: .leading, spacing: 4) {
                    TextField("Semilla 2FA TOTP (Base32 o otpauth://)", text: $totpSecret)
                        .font(.system(.body, design: .monospaced))
                    if !totpSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        if let cfg = TOTPGenerator.Configuration.parse(totpSecret),
                           let snap = try? TOTPGenerator.generate(config: cfg) {
                            Label("Válido · Código actual: \(snap.formattedCode)", systemImage: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                        } else {
                            Label("Formato Base32 / otpauth inválido", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }

                TextField("Etiquetas (separadas por coma)", text: $tagsText)

                Section("Notas seguras") {
                    TextEditor(text: $notes)
                        .font(.body)
                        .frame(minHeight: 80)
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator, lineWidth: 0.6))
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Button("Cancelar") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Guardar cifrado") {
                    let parsedTags = tagsText
                        .split(separator: ",")
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }

                    let payload = VaultItemPayload(
                        title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        category: category,
                        username: username.trimmingCharacters(in: .whitespacesAndNewlines),
                        password: password,
                        url: url.trimmingCharacters(in: .whitespacesAndNewlines),
                        notes: notes,
                        totpSecret: totpSecret.trimmingCharacters(in: .whitespacesAndNewlines),
                        isFavorite: isFavorite,
                        tags: parsedTags
                    )

                    let record = VaultRecord(
                        id: existing?.id ?? UUID(),
                        createdAt: existing?.createdAt ?? Date(),
                        updatedAt: Date(),
                        payload: payload
                    )

                    Task {
                        await vm.saveItem(record)
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
        }
        .frame(width: 540, height: 590)
    }
}
