import AppKit
import SwiftUI
import VaultStorage

/// Sleek light-theme Menu Bar popover for 1-click credential copying without opening the main window.
struct MenuBarPopoverView: View {
    @Bindable var vm: VaultViewModel
    @Environment(\.openWindow) private var openWindow
    @State private var quickQuery = ""
    @State private var quickPassword = ""

    private var matchingItems: [VaultItemSummary] {
        let q = quickQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = vm.summaries
        if q.isEmpty {
            return Array(base.prefix(8))
        }
        return Array(
            base.filter {
                $0.title.lowercased().contains(q)
                    || $0.subtitle.lowercased().contains(q)
                    || $0.url.lowercased().contains(q)
            }.prefix(8)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                OwnVaultLogoView(size: 22)
                Text("OwnVault")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(OVTheme.inkPrimary)
                Spacer()
                Text(vm.state == .unlocked ? "Unlocked" : "Locked")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        (vm.state == .unlocked ? OVTheme.emeraldSoft : OVTheme.surfaceMuted),
                        in: Capsule()
                    )
                    .foregroundStyle(vm.state == .unlocked ? OVTheme.emerald : OVTheme.inkMuted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(OVTheme.surface)

            Divider().overlay(OVTheme.border)

            Group {
                switch vm.state {
                case .needsSetup:
                    VStack(spacing: 12) {
                        Text("You haven't created a local vault yet.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(OVTheme.inkSecondary)
                        Button("Open Setup Assistant") {
                            activateMainWindow()
                        }
                        .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                    }
                    .padding(22)

                case .locked:
                    VStack(spacing: 10) {
                        OVInputContainer(icon: "lock.fill") {
                            SecureField("Master password", text: $quickPassword)
                                .onSubmit {
                                    let pwd = quickPassword
                                    quickPassword = ""
                                    Task { await vm.unlock(masterPassword: pwd) }
                                }
                        }

                        HStack(spacing: 8) {
                            Button("Unlock") {
                                let pwd = quickPassword
                                quickPassword = ""
                                Task { await vm.unlock(masterPassword: pwd) }
                            }
                            .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.obsidian, fullWidth: true))
                            .disabled(quickPassword.isEmpty || vm.isBusy)

                            if vm.isTouchIDEnabledForVault && vm.isTouchIDAvailable {
                                Button {
                                    Task { await vm.unlockWithTouchID() }
                                } label: {
                                    Image(systemName: "touchid")
                                }
                                .buttonStyle(OVSecondaryButtonStyle())
                                .help("Unlock with Touch ID")
                            }
                        }

                        if let error = vm.errorMessage {
                            Text(error)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(OVTheme.rose)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(14)

                case .unlocked:
                    VStack(spacing: 8) {
                        OVInputContainer(icon: "magnifyingglass") {
                            TextField("Quick search...", text: $quickQuery)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 10)

                        if matchingItems.isEmpty {
                            Text("No matching items")
                                .font(.system(size: 12.5))
                                .foregroundStyle(OVTheme.inkMuted)
                                .padding(.vertical, 24)
                        } else {
                            ScrollView(showsIndicators: false) {
                                LazyVStack(spacing: 5) {
                                    ForEach(matchingItems) { item in
                                        HStack(spacing: 9) {
                                            ServiceAvatarView(
                                                title: item.title,
                                                initials: item.initials,
                                                url: item.url,
                                                category: item.category,
                                                size: 28
                                            )

                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(item.title)
                                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                                    .foregroundStyle(OVTheme.inkPrimary)
                                                    .lineLimit(1)
                                                Text(item.subtitle)
                                                    .font(.system(size: 11))
                                                    .foregroundStyle(OVTheme.inkMuted)
                                                    .lineLimit(1)
                                            }

                                            Spacer()

                                            Button {
                                                Task { await vm.copyField(.username, for: item.id) }
                                            } label: {
                                                Image(systemName: "person.fill")
                                            }
                                            .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.inkSecondary, background: OVTheme.surfaceMuted))
                                            .help("Copy Username")

                                            Button {
                                                Task { await vm.copyField(.password, for: item.id) }
                                            } label: {
                                                Image(systemName: "key.fill")
                                            }
                                            .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.accent, background: OVTheme.accentSoft))
                                            .help("Copy Password (Concealed)")

                                            if item.hasTOTP {
                                                Button {
                                                    Task { await vm.copyField(.totp, for: item.id) }
                                                } label: {
                                                    Image(systemName: "clock.badge.checkmark")
                                                }
                                                .buttonStyle(OVPillIconButtonStyle(tint: OVTheme.emerald, background: OVTheme.emeraldSoft))
                                                .help("Copy 2FA Code")
                                            }
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .background(OVTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(OVTheme.border, lineWidth: 1))
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.bottom, 8)
                            }
                            .frame(maxHeight: 280)
                        }

                        if let toast = vm.toastMessage {
                            Text(toast)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(OVTheme.emerald)
                                .padding(.bottom, 6)
                        }
                    }
                }
            }
            .background(OVTheme.canvas)

            Divider().overlay(OVTheme.border)

            // Footer Bar
            HStack {
                Button("Open Window") {
                    activateMainWindow()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(OVTheme.accent)

                Spacer()

                if vm.state == .unlocked {
                    Button {
                        vm.lock(reason: "Locked from Menu Bar")
                    } label: {
                        Label("Lock", systemImage: "lock.fill")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(OVTheme.inkSecondary)
                }

                Button("Quit") {
                    vm.lock(reason: nil)
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(OVTheme.inkMuted)
                .padding(.leading, 10)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(OVTheme.surface)
        }
        .frame(width: 344)
    }

    private func activateMainWindow() {
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
