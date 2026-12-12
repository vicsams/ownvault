import SwiftUI
import VaultCrypto
import VaultStorage

/// Simplified 2-pane modern workspace:
/// - Pane 1: Full-row clickable Sidebar Rail with Light/Dark switcher
/// - Pane 2: Single adaptive Gallery Workspace (quick copy on cards, click card to view/edit/delete)
struct MainVaultView: View {
    @Bindable var vm: VaultViewModel
    @FocusState private var searchFocused: Bool

    var body: some View {
        HStack(spacing: 0) {
            CustomSidebarRail(vm: vm)
                .frame(width: 228)

            Rectangle()
                .fill(OVTheme.border)
                .frame(width: 1)

            GalleryWorkspacePane(vm: vm, searchFocused: $searchFocused)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(OVTheme.canvas)
        .background {
            Button("") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .opacity(0)
        }
        .sheet(isPresented: $vm.showingNewItemSheet) {
            ItemEditorSheet(vm: vm, existing: nil)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }
        .sheet(item: $vm.inspectingRecord) { record in
            ItemDetailSheet(record: record, vm: vm)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }
        .sheet(item: $vm.editingRecord) { record in
            ItemEditorSheet(vm: vm, existing: record)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }
    }
}

// MARK: - Pane 1: Full-Row Clickable Sidebar Rail

private struct CustomSidebarRail: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand Header (clears macOS traffic lights cleanly)
            HStack(spacing: 10) {
                OwnVaultLogoView(size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text("OwnVault")
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        .foregroundStyle(OVTheme.inkPrimary)
                    Text("Local Vault")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(OVTheme.inkMuted)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 38)
            .padding(.bottom, 18)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        railSectionLabel("LIBRARY")
                        SidebarNavRow(
                            filter: .all,
                            count: vm.count(for: .all),
                            isSelected: vm.selectedFilter == .all,
                            accentTint: OVTheme.accent
                        ) { vm.selectedFilter = .all }

                        SidebarNavRow(
                            filter: .favorites,
                            count: vm.count(for: .favorites),
                            isSelected: vm.selectedFilter == .favorites,
                            accentTint: OVTheme.amber
                        ) { vm.selectedFilter = .favorites }

                        SidebarNavRow(
                            filter: .totp,
                            count: vm.count(for: .totp),
                            isSelected: vm.selectedFilter == .totp,
                            accentTint: OVTheme.emerald
                        ) { vm.selectedFilter = .totp }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        railSectionLabel("CATEGORIES")
                        ForEach(VaultCategory.allCases) { category in
                            let filter = SidebarFilter.category(category)
                            SidebarNavRow(
                                filter: filter,
                                count: vm.count(for: filter),
                                isSelected: vm.selectedFilter == filter,
                                accentTint: categoryColor(category)
                            ) { vm.selectedFilter = filter }
                        }
                    }
                }
                .padding(.horizontal, 12)
            }

            Spacer(minLength: 8)

            // Bottom Controls: Theme Switcher + Quick Tools + Offline Indicator
            VStack(spacing: 9) {
                Divider().overlay(OVTheme.border)

                ThemeTogglePill(mode: $vm.themeMode)
                    .padding(.horizontal, 12)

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

    private func categoryColor(_ category: VaultCategory) -> Color {
        switch category {
        case .login: return OVTheme.accent
        case .secureNote: return OVTheme.amber
        case .card: return Color(red: 0.486, green: 0.227, blue: 0.929)
        case .apiKey: return Color(red: 0.055, green: 0.525, blue: 0.565)
        }
    }
}

/// Entire row is hit-testable edge-to-edge with subtle hover feedback.
private struct SidebarNavRow: View {
    let filter: SidebarFilter
    let count: Int
    let isSelected: Bool
    let accentTint: Color
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: filter.symbolName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : accentTint)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(isSelected ? accentTint : accentTint.opacity(0.14))
                    )

                Text(filter.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? OVTheme.inkPrimary : OVTheme.inkSecondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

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
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                            ? OVTheme.surface
                            : (isHovered ? OVTheme.surface.opacity(0.55) : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? OVTheme.border : Color.clear, lineWidth: 1)
            )
            .shadow(color: isSelected ? Color.black.opacity(0.05) : .clear, radius: 4, y: 1)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Pane 2: Single Responsive Gallery Workspace

private struct GalleryWorkspacePane: View {
    @Bindable var vm: VaultViewModel
    var searchFocused: FocusState<Bool>.Binding

    private let gridColumns = [
        GridItem(.adaptive(minimum: 255, maximum: 360), spacing: 14)
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Unified Top Header Bar (Title + Search + New Item)
            HStack(spacing: 14) {
                HStack(spacing: 8) {
                    Text(vm.selectedFilter.title)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(OVTheme.inkPrimary)
                        .lineLimit(1)

                    Text("\(vm.filteredSummaries.count)")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(OVTheme.inkMuted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(OVTheme.surfaceMuted, in: Capsule())
                }

                Spacer(minLength: 10)

                // Search Pill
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
                .frame(minWidth: 180, idealWidth: 240, maxWidth: 280)
                .background(OVTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))

                Button {
                    vm.showingNewItemSheet = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                        Text("New Item")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                    }
                }
                .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                .help("New Item (⌘N)")
            }
            .padding(.horizontal, 24)
            .padding(.top, 26)
            .padding(.bottom, 16)

            Divider().overlay(OVTheme.border)

            // Responsive Card Gallery
            if vm.filteredSummaries.isEmpty {
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(OVTheme.surface)
                            .frame(width: 60, height: 60)
                            .overlay(Circle().strokeBorder(OVTheme.border, lineWidth: 1))
                        Image(systemName: vm.searchQuery.isEmpty ? "tray" : "magnifyingglass")
                            .font(.system(size: 24))
                            .foregroundStyle(OVTheme.inkMuted)
                    }

                    VStack(spacing: 4) {
                        Text(vm.searchQuery.isEmpty ? "No items in \(vm.selectedFilter.title)" : "No matching items")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(OVTheme.inkPrimary)
                        Text(vm.searchQuery.isEmpty
                             ? "Add your first credential. Everything stays encrypted locally on this Mac."
                             : "Try a different search keyword or switch categories.")
                            .font(.system(size: 13))
                            .foregroundStyle(OVTheme.inkMuted)
                            .multilineTextAlignment(.center)
                    }

                    if vm.searchQuery.isEmpty {
                        Button {
                            vm.showingNewItemSheet = true
                        } label: {
                            Label("Add First Item", systemImage: "plus")
                        }
                        .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                        .padding(.top, 4)
                    }
                }
                .padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(vm.filteredSummaries) { item in
                            VaultGalleryCard(
                                item: item,
                                onOpen: {
                                    Task { await vm.inspectItem(item.id) }
                                },
                                onCopyPassword: {
                                    Task { await vm.copyField(.password, for: item.id) }
                                },
                                onCopyUsername: {
                                    Task { await vm.copyField(.username, for: item.id) }
                                },
                                onCopyTOTP: {
                                    Task { await vm.copyField(.totp, for: item.id) }
                                }
                            )
                            .contextMenu {
                                Button("View Details") {
                                    Task { await vm.inspectItem(item.id) }
                                }
                                Divider()
                                Button("Copy Password (Concealed)") {
                                    Task { await vm.copyField(.password, for: item.id) }
                                }
                                Button("Copy Username") {
                                    Task { await vm.copyField(.username, for: item.id) }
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
                    .padding(24)
                }
            }
        }
        .background(OVTheme.canvas)
    }
}

// MARK: - Gallery Card (Essentials + Quick Copy, Click to Inspect/Edit/Delete)

private struct VaultGalleryCard: View {
    let item: VaultItemSummary
    let onOpen: () -> Void
    let onCopyPassword: () -> Void
    let onCopyUsername: () -> Void
    let onCopyTOTP: () -> Void

    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Card Header: Brand/Monogram Avatar + Title/Subtitle + Favorite/2FA badges
            HStack(alignment: .top, spacing: 12) {
                ServiceAvatarView(
                    title: item.title,
                    initials: item.initials,
                    url: item.url,
                    category: item.category,
                    size: 40
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(item.title)
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .foregroundStyle(OVTheme.inkPrimary)
                            .lineLimit(1)

                        if item.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10.5))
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
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 3)
                        .background(OVTheme.emeraldSoft, in: Capsule())
                }
            }

            Divider().overlay(OVTheme.border)

            // Quick Copy Footer (Essentials Only)
            HStack(spacing: 7) {
                Button(action: onCopyPassword) {
                    Label(item.category == .secureNote ? "Copy Note" : "Copy Password", systemImage: "key.fill")
                        .lineLimit(1)
                }
                .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.accent, background: OVTheme.accentSoft))
                .help("Copy secret (concealed)")

                Button(action: onCopyUsername) {
                    Image(systemName: "person.fill")
                }
                .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkSecondary, background: OVTheme.surfaceMuted))
                .help("Copy username")

                if item.hasTOTP {
                    Button(action: onCopyTOTP) {
                        Image(systemName: "clock.badge.checkmark")
                    }
                    .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.emerald, background: OVTheme.emeraldSoft))
                    .help("Copy 2FA code")
                }

                Spacer(minLength: 2)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isHovered ? OVTheme.accent : OVTheme.inkMuted.opacity(0.6))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(OVTheme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isHovered ? OVTheme.accent.opacity(0.5) : OVTheme.border, lineWidth: isHovered ? 1.3 : 1)
        )
        .shadow(color: Color.black.opacity(isHovered ? 0.09 : 0.04), radius: isHovered ? 12 : 6, y: isHovered ? 4 : 2)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .onTapGesture {
            onOpen()
        }
    }
}

// MARK: - Monogram Avatar

struct MonogramAvatar: View {
    let title: String
    let initials: String
    let category: VaultCategory
    let size: CGFloat
    var overrideTint: Color? = nil

    private var tint: Color {
        if let overrideTint { return overrideTint }
        let palette: [Color] = [
            OVTheme.accent,
            Color(red: 0.388, green: 0.400, blue: 0.945),
            Color(red: 0.055, green: 0.585, blue: 0.625),
            OVTheme.emerald,
            OVTheme.amber,
            Color(red: 0.925, green: 0.282, blue: 0.600),
            Color(red: 0.545, green: 0.361, blue: 0.965)
        ]
        let hash = abs(title.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) })
        return palette[hash % palette.count]
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(tint.opacity(0.16))
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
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

// MARK: - Click-to-Inspect Detail Sheet (View / Reveal / Edit / Delete)

struct ItemDetailSheet: View {
    let record: VaultRecord
    @Bindable var vm: VaultViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var revealPassword = false
    @State private var confirmDelete = false

    private var payload: VaultItemPayload { record.payload }

    var body: some View {
        VStack(spacing: 0) {
            // Modal Top Header
            HStack(spacing: 14) {
                ServiceAvatarView(
                    title: payload.title,
                    initials: record.summary.initials,
                    url: payload.url,
                    category: payload.category,
                    size: 46
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(payload.title.isEmpty ? "Untitled" : payload.title)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(OVTheme.inkPrimary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        Label(payload.category.singularName, systemImage: payload.category.symbolName)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(OVTheme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(OVTheme.accentSoft, in: Capsule())

                        Text("Updated \(record.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.system(size: 11))
                            .foregroundStyle(OVTheme.inkMuted)
                    }
                }

                Spacer()

                Button {
                    Task { await vm.toggleFavorite(id: record.id) }
                } label: {
                    Image(systemName: payload.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(payload.isFavorite ? OVTheme.amber : OVTheme.inkMuted)
                }
                .buttonStyle(OVSecondaryButtonStyle())
                .help("Toggle Favorite")

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                }
                .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkSecondary, background: OVTheme.surfaceMuted))
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
            .background(OVTheme.surface)

            Divider().overlay(OVTheme.border)

            // Detail Content
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    if !payload.username.isEmpty || !payload.password.isEmpty || !payload.url.isEmpty {
                        VStack(spacing: 0) {
                            if !payload.username.isEmpty {
                                DetailRowCard(
                                    eyebrow: payload.category == .card ? "HOLDER / NUMBER" : "USERNAME / EMAIL",
                                    value: payload.username,
                                    isMonospaced: payload.category == .card,
                                    onCopy: { vm.copyField(.username, from: record) }
                                )
                                if !payload.password.isEmpty || !payload.url.isEmpty {
                                    Divider().overlay(OVTheme.border).padding(.horizontal, 16)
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
                                                .font(.system(size: 14.5, weight: .medium, design: .monospaced))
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
                                .padding(16)

                                if !payload.url.isEmpty {
                                    Divider().overlay(OVTheme.border).padding(.horizontal, 16)
                                }
                            }

                            if !payload.url.isEmpty {
                                DetailRowCard(
                                    eyebrow: "WEBSITE / ENDPOINT",
                                    value: payload.url,
                                    isMonospaced: false,
                                    onCopy: { vm.copyField(.url, from: record) }
                                )
                            }
                        }
                        .background(OVTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))
                    }

                    if let totpConfig = TOTPGenerator.Configuration.parse(payload.totpSecret) {
                        LiveTOTPCard(config: totpConfig) {
                            vm.copyField(.totp, from: record)
                        }
                    }

                    if !payload.notes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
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
                        .ovCard(cornerRadius: 16, padding: 16)
                    }

                    if !payload.tags.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(payload.tags, id: \.self) { tag in
                                Text("#\(tag)")
                                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(OVTheme.inkSecondary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(OVTheme.surface, in: Capsule())
                                    .overlay(Capsule().strokeBorder(OVTheme.border, lineWidth: 1))
                            }
                        }
                    }

                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundStyle(OVTheme.emerald)
                        Text("AES-256-GCM + AAD Verified")
                    }
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(OVTheme.inkMuted)
                    .padding(.top, 2)
                }
                .padding(22)
            }
            .background(OVTheme.canvas)

            Divider().overlay(OVTheme.border)

            // Footer Actions: Delete & Edit
            HStack {
                Button {
                    confirmDelete = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.rose, background: OVTheme.roseSoft))

                Spacer()

                Button("Close") {
                    dismiss()
                }
                .buttonStyle(OVSecondaryButtonStyle())

                Button {
                    let target = record
                    vm.inspectingRecord = nil
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 120_000_000)
                        vm.editingRecord = target
                    }
                } label: {
                    Label("Edit Item", systemImage: "pencil")
                }
                .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                .keyboardShortcut("e", modifiers: .command)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background(OVTheme.surface)
        }
        .frame(width: 560, height: 540)
        .confirmationDialog(
            "Permanently delete \"\(payload.title)\"?",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete Permanently", role: .destructive) {
                Task {
                    await vm.deleteItem(id: record.id)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

private struct DetailRowCard: View {
    let eyebrow: String
    let value: String
    let isMonospaced: Bool
    let onCopy: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(eyebrow)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(OVTheme.inkMuted)
                Text(value)
                    .font(isMonospaced ? .system(size: 14, design: .monospaced) : .system(size: 14, weight: .medium))
                    .foregroundStyle(OVTheme.inkPrimary)
                    .textSelection(.enabled)
            }
            Spacer()
            Button {
                onCopy()
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
            }
            .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkSecondary, background: OVTheme.surfaceMuted))
        }
        .padding(16)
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
            .ovCard(cornerRadius: 16, padding: 16)
        }
    }
}
