import SwiftUI
import VaultCrypto
import VaultStorage

struct MainVaultView: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        NavigationSplitView {
            SidebarView(vm: vm)
                .navigationSplitViewColumnWidth(min: 190, ideal: 215, max: 260)
        } content: {
            ItemListView(vm: vm)
                .navigationSplitViewColumnWidth(min: 240, ideal: 290, max: 360)
        } detail: {
            if let record = vm.selectedRecord {
                ItemDetailView(record: record, vm: vm)
            } else {
                EmptyDetailPlaceholder(vm: vm)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    vm.showingGeneratorSheet = true
                } label: {
                    Label("Generador", systemImage: "wand.and.stars")
                }
                .help("Abrir generador de contraseñas (⇧⌘G)")

                Button {
                    vm.showingNewItemSheet = true
                } label: {
                    Label("Nuevo", systemImage: "plus")
                }
                .help("Añadir nuevo elemento (⌘N)")

                Button {
                    vm.lock(reason: "Bloqueado manualmente")
                } label: {
                    Label("Bloquear", systemImage: "lock.fill")
                }
                .help("Bloquear bóveda ahora (⌘L)")
            }
        }
        .sheet(isPresented: $vm.showingNewItemSheet) {
            ItemEditorSheet(vm: vm, existing: nil)
        }
        .sheet(item: $vm.editingRecord) { record in
            ItemEditorSheet(vm: vm, existing: record)
        }
    }
}

private struct SidebarView: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        List(selection: Binding(
            get: { vm.selectedFilter },
            set: { newValue in
                vm.selectedFilter = newValue
            }
        )) {
            Section("Biblioteca") {
                sidebarRow(.all, tint: .accentColor)
                sidebarRow(.favorites, tint: .yellow)
                sidebarRow(.totp, tint: .green)
            }

            Section("Categorías") {
                ForEach(VaultCategory.allCases) { category in
                    sidebarRow(.category(category), tint: color(for: category))
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 6) {
                Circle()
                    .fill(.green)
                    .frame(width: 7, height: 7)
                Text("100% Local · Offline")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(vm.summaries.count)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)
        }
    }

    @ViewBuilder
    private func sidebarRow(_ filter: SidebarFilter, tint: Color) -> some View {
        HStack {
            Label {
                Text(filter.title)
            } icon: {
                Image(systemName: filter.symbolName)
                    .foregroundStyle(tint)
            }
            Spacer()
            let count = vm.count(for: filter)
            if count > 0 {
                Text("\(count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .tag(filter)
    }

    private func color(for category: VaultCategory) -> Color {
        switch category {
        case .login: return .blue
        case .secureNote: return .orange
        case .card: return .purple
        case .apiKey: return .teal
        }
    }
}

private struct ItemListView: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        Group {
            if vm.filteredSummaries.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: vm.searchQuery.isEmpty ? "tray" : "magnifyingglass")
                        .font(.system(size: 32))
                        .foregroundStyle(.tertiary)
                    Text(vm.searchQuery.isEmpty ? "Sin elementos" : "Sin resultados")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    if vm.searchQuery.isEmpty {
                        Button("Crear primer elemento") {
                            vm.showingNewItemSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(vm.filteredSummaries, selection: Binding(
                    get: { vm.selectedItemID },
                    set: { newID in
                        Task { await vm.selectItem(newID) }
                    }
                )) { item in
                    ItemRowView(item: item)
                        .tag(item.id)
                        .contextMenu {
                            Button("Copiar usuario") {
                                Task { await vm.copyField(.username, for: item.id) }
                            }
                            Button("Copiar contraseña (oculta)") {
                                Task { await vm.copyField(.password, for: item.id) }
                            }
                            if item.hasTOTP {
                                Button("Copiar código 2FA") {
                                    Task { await vm.copyField(.totp, for: item.id) }
                                }
                            }
                            Divider()
                            Button(item.isFavorite ? "Quitar de favoritos" : "Marcar como favorito") {
                                Task { await vm.toggleFavorite(id: item.id) }
                            }
                            Button("Eliminar", role: .destructive) {
                                Task { await vm.deleteItem(id: item.id) }
                            }
                        }
                }
                .listStyle(.inset)
            }
        }
        .searchable(text: $vm.searchQuery, placement: .toolbar, prompt: "Buscar credenciales")
        .navigationTitle(vm.selectedFilter.title)
    }
}

struct ItemRowView: View {
    let item: VaultItemSummary

    var body: some View {
        HStack(spacing: 10) {
            MonogramAvatar(title: item.title, initials: item.initials, category: item.category, size: 32)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(item.title)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    if item.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.yellow)
                    }
                }
                Text(item.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if item.hasTOTP {
                Image(systemName: "clock.badge.checkmark")
                    .font(.caption)
                    .foregroundStyle(.green)
                    .help("Tiene código 2FA TOTP")
            }
        }
        .padding(.vertical, 3)
    }
}

struct MonogramAvatar: View {
    let title: String
    let initials: String
    let category: VaultCategory
    let size: CGFloat

    private var tint: Color {
        let palette: [Color] = [.blue, .indigo, .teal, .green, .orange, .pink, .purple, .mint]
        let hash = abs(title.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) })
        return palette[hash % palette.count]
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(tint.gradient.opacity(0.85))
            if category == .login {
                Text(initials)
                    .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: category.symbolName)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

private struct ItemDetailView: View {
    let record: VaultRecord
    @Bindable var vm: VaultViewModel
    @State private var revealPassword = false
    @State private var confirmDelete = false

    private var payload: VaultItemPayload { record.payload }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Cabecera
                HStack(spacing: 14) {
                    MonogramAvatar(
                        title: payload.title,
                        initials: record.summary.initials,
                        category: payload.category,
                        size: 52
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        Text(payload.title.isEmpty ? "Sin título" : payload.title)
                            .font(.title2.bold())
                        Label(payload.category.singularName, systemImage: payload.category.symbolName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button {
                        Task { await vm.toggleFavorite(id: record.id) }
                    } label: {
                        Image(systemName: payload.isFavorite ? "star.fill" : "star")
                            .foregroundStyle(payload.isFavorite ? .yellow : .secondary)
                    }
                    .buttonStyle(.bordered)
                    .help("Favorito")

                    Button("Editar") {
                        vm.editingRecord = record
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut("e", modifiers: .command)

                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.bordered)
                    .help("Eliminar elemento")
                }

                // Tarjeta de Credenciales
                VStack(spacing: 0) {
                    if !payload.username.isEmpty {
                        DetailFieldRow(
                            label: payload.category == .card ? "Titular / Número" : "Usuario / Email",
                            value: payload.username,
                            isMonospaced: payload.category == .card,
                            onCopy: { vm.copyField(.username, from: record) }
                        )
                        Divider().padding(.leading, 14)
                    }

                    if !payload.password.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(payload.category == .apiKey ? "Secreto / Token" : "Contraseña")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)

                                    Text(revealPassword ? payload.password : String(repeating: "•", count: min(max(payload.password.count, 10), 22)))
                                        .font(.system(.body, design: .monospaced))
                                        .textSelection(.enabled)
                                }

                                Spacer()

                                Button {
                                    revealPassword.toggle()
                                } label: {
                                    Image(systemName: revealPassword ? "eye.slash" : "eye")
                                }
                                .buttonStyle(.borderless)
                                .help(revealPassword ? "Ocultar" : "Mostrar")

                                Button {
                                    vm.copyField(.password, from: record)
                                } label: {
                                    Label("Copiar", systemImage: "doc.on.doc")
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            StrengthMeterView(report: PasswordGenerator.evaluateStrength(payload.password))
                        }
                        .padding(14)

                        if !payload.url.isEmpty {
                            Divider().padding(.leading, 14)
                        }
                    }

                    if !payload.url.isEmpty {
                        DetailFieldRow(
                            label: "Sitio web / Endpoint",
                            value: payload.url,
                            isMonospaced: false,
                            onCopy: { vm.copyField(.url, from: record) }
                        )
                    }
                }
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.7))

                // Tarjeta 2FA TOTP en vivo (solo corre TimelineView si este ítem tiene TOTP)
                if let totpConfig = TOTPGenerator.Configuration.parse(payload.totpSecret) {
                    LiveTOTPCard(config: totpConfig) {
                        vm.copyField(.totp, from: record)
                    }
                }

                // Notas seguras
                if !payload.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Notas seguras")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button {
                                vm.copyField(.notes, from: record)
                            } label: {
                                Label("Copiar", systemImage: "doc.on.doc")
                                    .font(.caption)
                            }
                            .buttonStyle(.borderless)
                        }

                        Text(payload.notes)
                            .font(.body)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(14)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.7))
                }

                // Etiquetas
                if !payload.tags.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(payload.tags, id: \.self) { tag in
                            Text("#\(tag)")
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.accentColor.opacity(0.12), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }

                // Metadatos
                HStack {
                    Label("AES-256-GCM + AAD", systemImage: "checkmark.shield.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Actualizado: \(record.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding(.top, 4)
            }
            .padding(24)
        }
        .onChange(of: record.id) { _, _ in
            revealPassword = false
        }
        .confirmationDialog(
            "¿Eliminar \"\(payload.title)\" de forma permanente?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Eliminar", role: .destructive) {
                Task { await vm.deleteItem(id: record.id) }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }
}

private struct DetailFieldRow: View {
    let label: String
    let value: String
    let isMonospaced: Bool
    let onCopy: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(isMonospaced ? .system(.body, design: .monospaced) : .body)
                    .textSelection(.enabled)
            }
            Spacer()
            Button {
                onCopy()
            } label: {
                Label("Copiar", systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(14)
    }
}

struct LiveTOTPCard: View {
    let config: TOTPGenerator.Configuration
    let onCopy: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let snapshot = try? TOTPGenerator.generate(config: config, at: context.date)
            HStack(spacing: 14) {
                if let snapshot {
                    let progress = Double(snapshot.secondsRemaining) / Double(snapshot.period)
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(0.2), lineWidth: 3.5)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(
                                snapshot.secondsRemaining <= 5 ? Color.red : Color.green,
                                style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        Text("\(snapshot.secondsRemaining)")
                            .font(.caption2.monospacedDigit().bold())
                    }
                    .frame(width: 34, height: 34)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Código 2FA (TOTP Offline)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(snapshot.formattedCode)
                            .font(.system(.title2, design: .monospaced).bold())
                            .foregroundStyle(snapshot.secondsRemaining <= 5 ? .red : .primary)
                    }

                    Spacer()

                    Button {
                        onCopy()
                    } label: {
                        Label("Copiar 2FA", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                } else {
                    Label("Semilla TOTP inválida (verifica el formato Base32)", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .font(.callout)
                }
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.separator, lineWidth: 0.7))
        }
    }
}

private struct EmptyDetailPlaceholder: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.shield")
                .font(.system(size: 46))
                .foregroundStyle(.tertiary)
            Text("Selecciona un elemento o crea uno nuevo")
                .font(.title3.weight(.medium))
                .foregroundStyle(.secondary)
            Button {
                vm.showingNewItemSheet = true
            } label: {
                Label("Nuevo elemento (⌘N)", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
