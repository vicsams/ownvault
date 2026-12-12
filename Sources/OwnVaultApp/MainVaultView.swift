import SwiftUI
import VaultCrypto
import VaultStorage

/// Custom 3-pane modern light workspace (replaces stock macOS NavigationSplitView chrome).
struct MainVaultView: View {
    @Bindable var vm: VaultViewModel
    @FocusState private var searchFocused: Bool

    var body: some View {
        HStack(spacing: 0) {
            // Pane 1: Custom Left Rail
            CustomSidebarRail(vm: vm)
                .frame(width: 226)

            Rectangle()
                .fill(OVTheme.border)
                .frame(width: 1)

            // Pane 2: Searchable Card List Column
            CustomItemListPane(vm: vm, searchFocused: $searchFocused)
                .frame(width: 296)

            Rectangle()
                .fill(OVTheme.border)
                .frame(width: 1)

            // Pane 3: Editorial Detail Canvas
            ZStack {
                OVTheme.canvas.ignoresSafeArea()
                if let record = vm.selectedRecord {
                    CustomItemDetailPane(record: record, vm: vm)
                } else {
                    EmptyDetailCanvas(vm: vm)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(OVTheme.canvas)
        .background {
            // Hidden Cmd+F shortcut hook for custom search bar
            Button("") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .opacity(0)
        }
        .sheet(isPresented: $vm.showingNewItemSheet) {
            ItemEditorSheet(vm: vm, existing: nil)
                .preferredColorScheme(.light)
        }
        .sheet(item: $vm.editingRecord) { record in
            ItemEditorSheet(vm: vm, existing: record)
                .preferredColorScheme(.light)
        }
    }
}

// MARK: - Pane 1: Custom Sidebar Rail

private struct CustomSidebarRail: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top Brand Header (clears macOS traffic-light window controls cleanly)
            HStack(spacing: 10) {
                OwnVaultLogoView(size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("OwnVault")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(OVTheme.inkPrimary)
                    Text("Local Vault")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(OVTheme.inkMuted)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 36)
            .padding(.bottom, 18)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        railSectionLabel("LIBRARY")
                        railButton(.all, accentTint: OVTheme.accent)
                        railButton(.favorites, accentTint: OVTheme.amber)
                        railButton(.totp, accentTint: OVTheme.emerald)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        railSectionLabel("CATEGORIES")
                        ForEach(VaultCategory.allCases) { category in
                            railButton(.category(category), accentTint: categoryColor(category))
                        }
                    }
                }
                .padding(.horizontal, 12)
            }

            Spacer(minLength: 8)

            // Bottom Quick Tools + Offline Indicator
            VStack(spacing: 8) {
                Divider().overlay(OVTheme.border)

                HStack(spacing: 6) {
                    Button {
                        vm.showingGeneratorSheet = true
                    } label: {
                        Image(systemName: "wand.and.stars")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkPrimary, background: OVTheme.surface))
                    .help("Password Generator (⇧⌘G)")

                    Button {
                        vm.showingSettingsSheet = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkPrimary, background: OVTheme.surface))
                    .help("Settings (⌘,)")

                    Button {
                        vm.lock(reason: "Locked manually")
                    } label: {
                        Image(systemName: "lock.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.rose, background: OVTheme.roseSoft))
                    .help("Lock Vault (⌘L)")
                }
                .padding(.horizontal, 12)

                HStack(spacing: 6) {
                    Circle()
                        .fill(OVTheme.emerald)
                        .frame(width: 7, height: 7)
                    Text("100% Local · Offline")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(OVTheme.emerald)
                    Spacer()
                    Text("\(vm.summaries.count)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(OVTheme.inkMuted)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(OVTheme.emeraldSoft, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .background(OVTheme.sidebar)
    }

    private func railSectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .tracking(0.9)
            .foregroundStyle(OVTheme.inkMuted)
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
    }

    private func railButton(_ filter: SidebarFilter, accentTint: Color) -> some View {
        let isSelected = vm.selectedFilter == filter
        let count = vm.count(for: filter)

        return Button {
            vm.selectedFilter = filter
        } label: {
            HStack(spacing: 10) {
                Image(systemName: filter.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : accentTint)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isSelected ? accentTint : accentTint.opacity(0.12))
                    )

                Text(filter.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? OVTheme.inkPrimary : OVTheme.inkSecondary)

                Spacer()

                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(isSelected ? OVTheme.accent : OVTheme.inkMuted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(isSelected ? OVTheme.accentSoft : OVTheme.border.opacity(0.6))
                        )
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? OVTheme.surface : Color.clear)
            )
            .shadow(color: isSelected ? OVTheme.inkPrimary.opacity(0.06) : .clear, radius: 4, y: 1)
        }
        .buttonStyle(.plain)
    }

    private func categoryColor(_ category: VaultCategory) -> Color {
        switch category {
        case .login: return OVTheme.accent
        case .secureNote: return OVTheme.amber
        case .card: return Color(red: 0.486, green: 0.227, blue: 0.929)
        case .apiKey: return Color(red: 0.055, green: 0.525, blue: 0.565)
        }
    }
}

// MARK: - Pane 2: Searchable Item Cards List

private struct CustomItemListPane: View {
    @Bindable var vm: VaultViewModel
    var searchFocused: FocusState<Bool>.Binding

    var body: some View {
        VStack(spacing: 0) {
            // Header + Search Bar + Add Button
            VStack(spacing: 12) {
                HStack {
                    Text(vm.selectedFilter.title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(OVTheme.inkPrimary)
                    Spacer()
                    Button {
                        vm.showingNewItemSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                            Text("New")
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(OVTheme.accent, in: Capsule())
                        .shadow(color: OVTheme.accent.opacity(0.25), radius: 5, y: 2)
                    }
                    .buttonStyle(.plain)
                    .help("New Item (⌘N)")
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(OVTheme.inkMuted)

                    TextField("Search vault...", text: $vm.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(OVTheme.inkPrimary)
                        .focused(searchFocused)

                    if !vm.searchQuery.isEmpty {
                        Button {
                            vm.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(OVTheme.inkMuted)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("⌘F")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(OVTheme.inkMuted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(OVTheme.surfaceMuted, in: RoundedRectangle(cornerRadius: 4))
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(OVTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))
            }
            .padding(.horizontal, 14)
            .padding(.top, 26)
            .padding(.bottom, 12)

            if vm.filteredSummaries.isEmpty {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(OVTheme.surface)
                            .frame(width: 52, height: 52)
                            .overlay(Circle().strokeBorder(OVTheme.border, lineWidth: 1))
                        Image(systemName: vm.searchQuery.isEmpty ? "tray" : "magnifyingglass")
                            .font(.system(size: 20))
                            .foregroundStyle(OVTheme.inkMuted)
                    }
                    Text(vm.searchQuery.isEmpty ? "No items yet" : "No matching items")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(OVTheme.inkSecondary)

                    if vm.searchQuery.isEmpty {
                        Button("Add First Item") {
                            vm.showingNewItemSheet = true
                        }
                        .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 7) {
                        ForEach(vm.filteredSummaries) { item in
                            let isSelected = vm.selectedItemID == item.id
                            ItemCardRow(item: item, isSelected: isSelected)
                                .onTapGesture {
                                    Task { await vm.selectItem(item.id) }
                                }
                                .contextMenu {
                                    Button("Copy Username") {
                                        Task { await vm.copyField(.username, for: item.id) }
                                    }
                                    Button("Copy Password (Concealed)") {
                                        Task { await vm.copyField(.password, for: item.id) }
                                    }
                                    if item.hasTOTP {
                                        Button("Copy 2FA Code") {
                                            Task { await vm.copyField(.totp, for: item.id) }
                                        }
                                    }
                                    Divider()
                                    Button(item.isFavorite ? "Remove Favorite" : "Add to Favorites") {
                                        Task { await vm.toggleFavorite(id: item.id) }
                                    }
                                    Button("Delete", role: .destructive) {
                                        Task { await vm.deleteItem(id: item.id) }
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }
        }
        .background(OVTheme.canvas)
    }
}

struct ItemCardRow: View {
    let item: VaultItemSummary
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 11) {
            MonogramAvatar(title: item.title, initials: item.initials, category: item.category, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(item.title)
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(OVTheme.inkPrimary)
                        .lineLimit(1)
                    if item.isFavorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(OVTheme.amber)
                    }
                }
                Text(item.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(OVTheme.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if item.hasTOTP {
                Text("2FA")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .foregroundStyle(OVTheme.emerald)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(OVTheme.emeraldSoft, in: Capsule())
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isSelected ? OVTheme.surface : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? OVTheme.accent.opacity(0.45) : Color.clear, lineWidth: 1.2)
        )
        .shadow(color: isSelected ? OVTheme.accent.opacity(0.08) : .clear, radius: 6, y: 2)
        .contentShape(Rectangle())
    }
}

struct MonogramAvatar: View {
    let title: String
    let initials: String
    let category: VaultCategory
    let size: CGFloat

    private var tint: Color {
        let palette: [Color] = [
            OVTheme.accent,
            Color(red: 0.310, green: 0.275, blue: 0.898),
            Color(red: 0.055, green: 0.525, blue: 0.565),
            OVTheme.emerald,
            OVTheme.amber,
            Color(red: 0.859, green: 0.153, blue: 0.467),
            Color(red: 0.486, green: 0.227, blue: 0.929)
        ]
        let hash = abs(title.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) })
        return palette[hash % palette.count]
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(tint.opacity(0.14))
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(tint.opacity(0.25), lineWidth: 1)
            if category == .login {
                Text(initials)
                    .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
            } else {
                Image(systemName: category.symbolName)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Pane 3: Editorial Detail Canvas

private struct CustomItemDetailPane: View {
    let record: VaultRecord
    @Bindable var vm: VaultViewModel
    @State private var revealPassword = false
    @State private var confirmDelete = false

    private var payload: VaultItemPayload { record.payload }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // Hero Header Card
                HStack(spacing: 14) {
                    MonogramAvatar(
                        title: payload.title,
                        initials: record.summary.initials,
                        category: payload.category,
                        size: 54
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        Text(payload.title.isEmpty ? "Untitled" : payload.title)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(OVTheme.inkPrimary)

                        HStack(spacing: 8) {
                            Label(payload.category.singularName, systemImage: payload.category.symbolName)
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(OVTheme.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(OVTheme.accentSoft, in: Capsule())

                            Text("Updated \(record.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.system(size: 11.5))
                                .foregroundStyle(OVTheme.inkMuted)
                        }
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            Task { await vm.toggleFavorite(id: record.id) }
                        } label: {
                            Image(systemName: payload.isFavorite ? "star.fill" : "star")
                                .foregroundStyle(payload.isFavorite ? OVTheme.amber : OVTheme.inkMuted)
                        }
                        .buttonStyle(OVSecondaryButtonStyle())
                        .help("Toggle Favorite")

                        Button {
                            vm.editingRecord = record
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        .buttonStyle(OVSecondaryButtonStyle())
                        .keyboardShortcut("e", modifiers: .command)

                        Button {
                            confirmDelete = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(OVTheme.rose)
                        }
                        .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.rose, background: OVTheme.roseSoft))
                        .help("Delete Item")
                    }
                }
                .ovCard(cornerRadius: 18, padding: 20)

                // Credentials Card
                if !payload.username.isEmpty || !payload.password.isEmpty || !payload.url.isEmpty {
                    VStack(spacing: 0) {
                        if !payload.username.isEmpty {
                            DetailRowCard(
                                eyebrow: payload.category == .card ? "HOLDER / NUMBER" : "USERNAME / EMAIL",
                                value: payload.username,
                                isMonospaced: payload.category == .card,
                                copyLabel: "Copy",
                                onCopy: { vm.copyField(.username, from: record) }
                            )
                            if !payload.password.isEmpty || !payload.url.isEmpty {
                                Divider().overlay(OVTheme.border).padding(.horizontal, 18)
                            }
                        }

                        if !payload.password.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(alignment: .center) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(payload.category == .apiKey ? "SECRET / API TOKEN" : "PASSWORD")
                                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                            .tracking(0.8)
                                            .foregroundStyle(OVTheme.inkMuted)

                                        Text(revealPassword ? payload.password : String(repeating: "•", count: min(max(payload.password.count, 10), 22)))
                                            .font(.system(size: 15, weight: .medium, design: .monospaced))
                                            .foregroundStyle(OVTheme.inkPrimary)
                                            .textSelection(.enabled)
                                    }

                                    Spacer()

                                    Button {
                                        revealPassword.toggle()
                                    } label: {
                                        Image(systemName: revealPassword ? "eye.slash.fill" : "eye.fill")
                                    }
                                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkSecondary, background: OVTheme.surfaceMuted))
                                    .help(revealPassword ? "Hide" : "Reveal")

                                    Button {
                                        vm.copyField(.password, from: record)
                                    } label: {
                                        Label("Copy", systemImage: "doc.on.doc")
                                    }
                                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.accent, background: OVTheme.accentSoft))
                                }

                                StrengthMeterView(report: PasswordGenerator.evaluateStrength(payload.password))
                            }
                            .padding(18)

                            if !payload.url.isEmpty {
                                Divider().overlay(OVTheme.border).padding(.horizontal, 18)
                            }
                        }

                        if !payload.url.isEmpty {
                            DetailRowCard(
                                eyebrow: "WEBSITE / ENDPOINT",
                                value: payload.url,
                                isMonospaced: false,
                                copyLabel: "Copy",
                                onCopy: { vm.copyField(.url, from: record) }
                            )
                        }
                    }
                    .background(OVTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))
                    .shadow(color: OVTheme.inkPrimary.opacity(0.04), radius: 10, y: 3)
                }

                // Live 2FA TOTP Card (only activates TimelineView when this item has a TOTP secret)
                if let totpConfig = TOTPGenerator.Configuration.parse(payload.totpSecret) {
                    LiveTOTPCard(config: totpConfig) {
                        vm.copyField(.totp, from: record)
                    }
                }

                // Secure Notes Card
                if !payload.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("SECURE NOTES")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .tracking(0.8)
                                .foregroundStyle(OVTheme.inkMuted)
                            Spacer()
                            Button {
                                vm.copyField(.notes, from: record)
                            } label: {
                                Label("Copy", systemImage: "doc.on.doc")
                            }
                            .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkSecondary, background: OVTheme.surfaceMuted))
                        }

                        Text(payload.notes)
                            .font(.system(size: 13.5))
                            .foregroundStyle(OVTheme.inkPrimary)
                            .lineSpacing(3)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .ovCard(cornerRadius: 18, padding: 18)
                }

                // Tags + Encryption Footer
                HStack(spacing: 8) {
                    ForEach(payload.tags, id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(OVTheme.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(OVTheme.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(OVTheme.border, lineWidth: 1))
                    }

                    Spacer()

                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundStyle(OVTheme.emerald)
                        Text("AES-256-GCM + AAD Verified")
                    }
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(OVTheme.inkMuted)
                }
                .padding(.horizontal, 4)
            }
            .padding(.horizontal, 26)
            .padding(.top, 28)
            .padding(.bottom, 32)
        }
        .onChange(of: record.id) { _, _ in
            revealPassword = false
        }
        .confirmationDialog(
            "Permanently delete \"\(payload.title)\"?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Permanently", role: .destructive) {
                Task { await vm.deleteItem(id: record.id) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

private struct DetailRowCard: View {
    let eyebrow: String
    let value: String
    let isMonospaced: Bool
    let copyLabel: String
    let onCopy: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(eyebrow)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(OVTheme.inkMuted)
                Text(value)
                    .font(isMonospaced ? .system(size: 14, design: .monospaced) : .system(size: 14.5, weight: .medium))
                    .foregroundStyle(OVTheme.inkPrimary)
                    .textSelection(.enabled)
            }
            Spacer()
            Button {
                onCopy()
            } label: {
                Label(copyLabel, systemImage: "doc.on.doc")
            }
            .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkSecondary, background: OVTheme.surfaceMuted))
        }
        .padding(18)
    }
}

struct LiveTOTPCard: View {
    let config: TOTPGenerator.Configuration
    let onCopy: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0)) { context in
            let snapshot = try? TOTPGenerator.generate(config: config, at: context.date)
            HStack(spacing: 16) {
                if let snapshot {
                    let progress = Double(snapshot.secondsRemaining) / Double(snapshot.period)
                    let isExpiring = snapshot.secondsRemaining <= 5

                    ZStack {
                        Circle()
                            .stroke(OVTheme.border, lineWidth: 4)
                        Circle()
                            .trim(from: 0, to: progress)
                            .stroke(
                                isExpiring ? OVTheme.rose : OVTheme.emerald,
                                style: StrokeStyle(lineWidth: 4, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                        Text("\(snapshot.secondsRemaining)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(isExpiring ? OVTheme.rose : OVTheme.inkPrimary)
                    }
                    .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("TWO-FACTOR CODE (OFFLINE TOTP)")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(OVTheme.emerald)
                        Text(snapshot.formattedCode)
                            .font(.system(size: 24, weight: .bold, design: .monospaced))
                            .foregroundStyle(isExpiring ? OVTheme.rose : OVTheme.inkPrimary)
                    }

                    Spacer()

                    Button {
                        onCopy()
                    } label: {
                        Label("Copy 2FA", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.emerald, background: OVTheme.emeraldSoft))
                } else {
                    Label("Invalid TOTP secret (check Base32 format)", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OVTheme.amber)
                }
            }
            .ovCard(cornerRadius: 18, padding: 18)
        }
    }
}

private struct EmptyDetailCanvas: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        VStack(spacing: 16) {
            OwnVaultLogoView(size: 56)
                .opacity(0.9)

            VStack(spacing: 4) {
                Text("Select an item to inspect")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(OVTheme.inkPrimary)
                Text("Every credential is decrypted on demand and never leaves this Mac.")
                    .font(.system(size: 13))
                    .foregroundStyle(OVTheme.inkMuted)
            }

            Button {
                vm.showingNewItemSheet = true
            } label: {
                Label("Create New Item", systemImage: "plus")
            }
            .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
