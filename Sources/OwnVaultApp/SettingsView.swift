import SwiftUI
import VaultCrypto

struct SettingsSheetWrapper: View {
    @Bindable var vm: VaultViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Settings")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(OVTheme.inkPrimary)
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(OVSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background(OVTheme.surface)

            Divider().overlay(OVTheme.border)

            SettingsView(vm: vm)
        }
        .frame(width: 560, height: 470)
    }
}

struct SettingsView: View {
    enum Tab: String, CaseIterable {
        case security = "Security"
        case storage = "Local Storage & Backups"
    }

    @Bindable var vm: VaultViewModel
    @State private var selectedTab: Tab = .security

    var body: some View {
        VStack(spacing: 0) {
            // Custom Segmented Tabs
            HStack(spacing: 6) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    let active = selectedTab == tab
                    Button {
                        selectedTab = tab
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(active ? .white : OVTheme.inkSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(active ? OVTheme.obsidian : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(OVTheme.canvas)

            ScrollView(showsIndicators: false) {
                Group {
                    if selectedTab == .security {
                        SecuritySettingsPane(vm: vm)
                    } else {
                        StorageSettingsPane(vm: vm)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .background(OVTheme.canvas)
        }
        .frame(minWidth: 520, minHeight: 400)
    }
}

private struct SecuritySettingsPane: View {
    @Bindable var vm: VaultViewModel
    @State private var newPassword = ""
    @State private var confirmNewPassword = ""
    @State private var passwordChangedNotice = false

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text("APPEARANCE")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(OVTheme.inkMuted)

                HStack {
                    Text("Interface Theme")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OVTheme.inkPrimary)
                    Spacer()
                    ThemeTogglePill(mode: $vm.themeMode)
                        .frame(width: 170)
                }
            }
            .ovCard(cornerRadius: 14, padding: 16)

            VStack(alignment: .leading, spacing: 14) {
                Text("AUTO-LOCK & CLIPBOARD")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(OVTheme.inkMuted)

                HStack {
                    Text("Auto-lock after inactivity")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OVTheme.inkPrimary)
                    Spacer()
                    Picker("", selection: $vm.autoLockMinutes) {
                        Text("1 minute").tag(1)
                        Text("3 minutes").tag(3)
                        Text("5 minutes").tag(5)
                        Text("15 minutes").tag(15)
                        Text("30 minutes").tag(30)
                        Text("Never (sleep/lock only)").tag(0)
                    }
                    .labelsHidden()
                    .frame(width: 190)
                }

                Divider().overlay(OVTheme.border)

                HStack {
                    Text("Clear copied secrets after")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OVTheme.inkPrimary)
                    Spacer()
                    Picker("", selection: $vm.clipboardClearSeconds) {
                        Text("10 seconds").tag(10)
                        Text("25 seconds").tag(25)
                        Text("45 seconds").tag(45)
                        Text("60 seconds").tag(60)
                    }
                    .labelsHidden()
                    .frame(width: 190)
                }

                Divider().overlay(OVTheme.border)

                Toggle(isOn: $vm.screenCaptureProtectionEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Hide window from screen capture & sharing")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(OVTheme.inkPrimary)
                        Text("Prevents screenshots, Zoom, Meet, or OBS from capturing open credentials")
                            .font(.system(size: 11.5))
                            .foregroundStyle(OVTheme.inkMuted)
                    }
                }
                .toggleStyle(.switch)

                if vm.isTouchIDAvailable {
                    Divider().overlay(OVTheme.border)
                    Toggle(
                        isOn: Binding(
                            get: { vm.isTouchIDEnabledForVault },
                            set: { vm.setTouchID(enabled: $0) }
                        )
                    ) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Unlock with Touch ID")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(OVTheme.inkPrimary)
                            Text("Strictly local Keychain entry — never synced to iCloud")
                                .font(.system(size: 11.5))
                                .foregroundStyle(OVTheme.inkMuted)
                        }
                    }
                    .toggleStyle(.switch)
                    .disabled(vm.state != .unlocked && !vm.isTouchIDEnabledForVault)
                }
            }
            .ovCard(cornerRadius: 14, padding: 16)

            if vm.state == .unlocked {
                VStack(alignment: .leading, spacing: 12) {
                    Text("CHANGE MASTER PASSWORD (INSTANT ENVELOPE RE-WRAP)")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(OVTheme.inkMuted)

                    OVInputContainer(icon: "key.fill") {
                        SecureField("New master password (min 10 chars)", text: $newPassword)
                    }
                    OVInputContainer(icon: "checkmark.shield") {
                        SecureField("Confirm new master password", text: $confirmNewPassword)
                    }

                    HStack {
                        Button("Update Master Password") {
                            let pwd = newPassword
                            Task {
                                let ok = await vm.changeMasterPassword(newPassword: pwd)
                                if ok {
                                    newPassword = ""
                                    confirmNewPassword = ""
                                    passwordChangedNotice = true
                                }
                            }
                        }
                        .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent))
                        .disabled(newPassword.count < 10 || newPassword != confirmNewPassword || vm.isBusy)
                        .opacity(newPassword.count >= 10 && newPassword == confirmNewPassword && !vm.isBusy ? 1 : 0.5)

                        if passwordChangedNotice {
                            Label("Updated", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(OVTheme.emerald)
                        }
                    }
                }
                .ovCard(cornerRadius: 14, padding: 16)
            }
        }
    }
}

private struct StorageSettingsPane: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text("LOCAL VAULT FILE")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(OVTheme.inkMuted)

                HStack {
                    Text("Location")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OVTheme.inkSecondary)
                    Spacer()
                    Text(vm.vaultURL.path)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(OVTheme.inkPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Divider().overlay(OVTheme.border)

                HStack {
                    Text("Encryption")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OVTheme.inkSecondary)
                    Spacer()
                    Text("Argon2id (64 MiB) + AES-256-GCM + AAD")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(OVTheme.inkPrimary)
                }

                Divider().overlay(OVTheme.border)

                HStack {
                    Text("Network Access")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(OVTheme.inkSecondary)
                    Spacer()
                    Label("Disabled (App Sandbox Zero-Network)", systemImage: "wifi.slash")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(OVTheme.emerald)
                }

                HStack(spacing: 10) {
                    Button {
                        vm.revealVaultInFinder()
                    } label: {
                        Label("Reveal in Finder", systemImage: "folder")
                    }
                    .buttonStyle(OVSecondaryButtonStyle())

                    Spacer()

                    Button {
                        Task { await vm.createBackupNow() }
                    } label: {
                        Label("Create Encrypted Backup", systemImage: "externaldrive.badge.plus")
                    }
                    .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.obsidian))
                    .disabled(vm.state != .unlocked)
                    .opacity(vm.state == .unlocked ? 1 : 0.5)
                }
                .padding(.top, 4)
            }
            .ovCard(cornerRadius: 14, padding: 16)

            VStack(alignment: .leading, spacing: 10) {
                Text("LOCAL ROTATING BACKUPS (\(vm.backupFiles.count))")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(OVTheme.inkMuted)

                if vm.backupFiles.isEmpty {
                    Text("No local encrypted backups created yet.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(OVTheme.inkMuted)
                } else {
                    ForEach(vm.backupFiles.prefix(5), id: \.self) { file in
                        HStack(spacing: 8) {
                            Image(systemName: "doc.zipper")
                                .foregroundStyle(OVTheme.accent)
                            Text(file.lastPathComponent)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(OVTheme.inkPrimary)
                            Spacer()
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
            .ovCard(cornerRadius: 14, padding: 16)
        }
    }
}
