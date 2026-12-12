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
    @State private var selectedPresetID: String?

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
            // Top Bar
            HStack {
                Text(existing == nil ? "New Vault Item" : "Edit Vault Item")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(OVTheme.inkPrimary)

                Spacer()

                Button {
                    isFavorite.toggle()
                } label: {
                    Label(
                        isFavorite ? "Favorited" : "Favorite",
                        systemImage: isFavorite ? "star.fill" : "star"
                    )
                }
                .buttonStyle(OVPillIconButtonStyle(
                    tint: isFavorite ? OVTheme.amber : OVTheme.inkSecondary,
                    background: isFavorite ? OVTheme.amberSoft : OVTheme.surfaceMuted
                ))
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .background(OVTheme.surface)

            Divider().overlay(OVTheme.border)

            // Scrollable Custom Form Body
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // Quick Preset App Picker (shown when creating a new item)
                    if existing == nil {
                        VStack(alignment: .leading, spacing: 8) {
                            fieldLabel("QUICK APP TEMPLATES")
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 112, maximum: 140), spacing: 8)],
                                spacing: 8
                            ) {
                                ForEach(ServiceCatalog.presets) { preset in
                                    let isChosen = selectedPresetID == preset.id
                                    Button {
                                        selectedPresetID = preset.id
                                        title = preset.name
                                        url = preset.defaultURL
                                        category = preset.defaultCategory
                                    } label: {
                                        HStack(spacing: 8) {
                                            ServiceAvatarView(
                                                title: preset.name,
                                                initials: String(preset.name.prefix(2)).uppercased(),
                                                url: preset.defaultURL,
                                                category: preset.defaultCategory,
                                                size: 24
                                            )
                                            Text(preset.name)
                                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                                .foregroundStyle(OVTheme.inkPrimary)
                                                .lineLimit(1)
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 6)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(isChosen ? OVTheme.accentSoft : OVTheme.surface)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(isChosen ? OVTheme.accent : OVTheme.border, lineWidth: isChosen ? 1.4 : 1)
                                        )
                                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    // Category Selector Pills
                    VStack(alignment: .leading, spacing: 7) {
                        fieldLabel("CATEGORY")
                        HStack(spacing: 8) {
                            ForEach(VaultCategory.allCases) { cat in
                                let active = category == cat
                                Button {
                                    category = cat
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: cat.symbolName)
                                            .font(.system(size: 11.5, weight: .semibold))
                                        Text(cat.singularName)
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    }
                                    .foregroundStyle(active ? .white : OVTheme.inkSecondary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(active ? OVTheme.obsidian : OVTheme.surface)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(active ? Color.clear : OVTheme.border, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel("TITLE")
                        OVInputContainer(icon: "tag.fill") {
                            TextField("e.g. GitHub, AWS Production, Bank", text: $title)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel(category == .card ? "CARDHOLDER / NUMBER" : "USERNAME / EMAIL")
                        OVInputContainer(icon: "person.fill") {
                            TextField("e.g. alex@domain.com", text: $username)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            fieldLabel(category == .apiKey ? "SECRET / API TOKEN" : "PASSWORD")
                            Spacer()
                            Button {
                                showInlineGenerator.toggle()
                            } label: {
                                Label("Generate Strong", systemImage: "wand.and.stars")
                            }
                            .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.accent, background: OVTheme.accentSoft))
                            .popover(isPresented: $showInlineGenerator, arrowEdge: .trailing) {
                                PasswordGeneratorView(
                                    onUsePassword: { generated in
                                        password = generated
                                        showInlineGenerator = false
                                    }
                                )
                                .padding(18)
                                .frame(width: 410)
                                .background(OVTheme.surface)
                                .preferredColorScheme(vm.themeMode.colorScheme)
                            }
                        }

                        OVInputContainer(icon: "key.fill") {
                            HStack {
                                if revealPassword {
                                    TextField("Enter secret", text: $password)
                                        .font(.system(size: 13.5, design: .monospaced))
                                } else {
                                    SecureField("Enter secret", text: $password)
                                }
                                Button {
                                    revealPassword.toggle()
                                } label: {
                                    Image(systemName: revealPassword ? "eye.slash" : "eye")
                                        .foregroundStyle(OVTheme.inkMuted)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        if !password.isEmpty {
                            StrengthMeterView(report: PasswordGenerator.evaluateStrength(password))
                                .padding(.top, 2)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel("WEBSITE / ENDPOINT")
                        OVInputContainer(icon: "globe") {
                            TextField("https://example.com", text: $url)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel("2FA TOTP SECRET (BASE32 OR OTPAUTH://)")
                        OVInputContainer(icon: "clock.badge.checkmark") {
                            TextField("JBSWY3DPEHPK3PXP or otpauth://totp/...", text: $totpSecret)
                                .font(.system(size: 13, design: .monospaced))
                        }
                        if !totpSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            if let cfg = TOTPGenerator.Configuration.parse(totpSecret),
                               let snap = try? TOTPGenerator.generate(config: cfg) {
                                Label("Valid · Live code: \(snap.formattedCode)", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(OVTheme.emerald)
                            } else {
                                Label("Invalid Base32 / otpauth format", systemImage: "exclamationmark.triangle.fill")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(OVTheme.amber)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel("TAGS (COMMA SEPARATED)")
                        OVInputContainer(icon: "number") {
                            TextField("work, personal, infra", text: $tagsText)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        fieldLabel("SECURE NOTES")
                        TextEditor(text: $notes)
                            .font(.system(size: 13))
                            .foregroundStyle(OVTheme.inkPrimary)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                            .frame(minHeight: 84)
                            .background(OVTheme.inputFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))
                    }
                }
                .padding(24)
            }
            .background(OVTheme.canvas)

            Divider().overlay(OVTheme.border)

            // Footer Actions
            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(OVSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Save Encrypted") {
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
                .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.5)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 15)
            .background(OVTheme.surface)
        }
        .frame(width: 560, height: 630)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .tracking(0.8)
            .foregroundStyle(OVTheme.inkSecondary)
    }
}
