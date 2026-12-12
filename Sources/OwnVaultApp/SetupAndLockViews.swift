import SwiftUI
import VaultCrypto

struct SetupVaultView: View {
    @Bindable var vm: VaultViewModel
    @State private var masterPassword = ""
    @State private var confirmPassword = ""
    @State private var revealPassword = false
    @State private var enableTouchID = true
    @State private var generateRecoveryKey = true

    private var strength: PasswordGenerator.StrengthReport {
        PasswordGenerator.evaluateStrength(masterPassword)
    }

    private var passwordsMatch: Bool {
        !masterPassword.isEmpty && masterPassword == confirmPassword
    }

    private var canCreate: Bool {
        masterPassword.count >= 10 && passwordsMatch && !vm.isBusy
    }

    var body: some View {
        ZStack {
            DotGridBackground()

            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    OwnVaultLogoView(size: 68)

                    VStack(spacing: 4) {
                        Text("Create Your OwnVault")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(OVTheme.inkPrimary)

                        Text("Zero cloud. Zero network. Encrypted locally on this Mac.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(OVTheme.inkSecondary)
                    }
                }

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("MASTER PASSWORD")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .tracking(0.8)
                                .foregroundStyle(OVTheme.inkSecondary)
                            Spacer()
                            Button(revealPassword ? "Hide" : "Show") {
                                revealPassword.toggle()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(OVTheme.accent)
                        }

                        OVInputContainer(icon: "key.fill") {
                            if revealPassword {
                                TextField("At least 10 characters or a passphrase", text: $masterPassword)
                            } else {
                                SecureField("At least 10 characters or a passphrase", text: $masterPassword)
                            }
                        }

                        if !masterPassword.isEmpty {
                            StrengthMeterView(report: strength)
                                .padding(.top, 2)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("CONFIRM MASTER PASSWORD")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(OVTheme.inkSecondary)

                        OVInputContainer(icon: "checkmark.shield") {
                            if revealPassword {
                                TextField("Re-enter master password", text: $confirmPassword)
                            } else {
                                SecureField("Re-enter master password", text: $confirmPassword)
                            }
                        }

                        if !confirmPassword.isEmpty && !passwordsMatch {
                            Label("Passwords do not match", systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(OVTheme.rose)
                        }
                    }

                    Divider().overlay(OVTheme.border)

                    VStack(spacing: 10) {
                        Toggle(isOn: $generateRecoveryKey) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Generate Local Recovery Key")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(OVTheme.inkPrimary)
                                Text("Emergency offline key in case you forget your master password")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(OVTheme.inkMuted)
                            }
                        }
                        .toggleStyle(.switch)

                        if vm.isTouchIDAvailable {
                            Toggle(isOn: $enableTouchID) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Enable Touch ID Unlock")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(OVTheme.inkPrimary)
                                    Text("Stored strictly in this Mac's local Keychain (never iCloud)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(OVTheme.inkMuted)
                                }
                            }
                            .toggleStyle(.switch)
                        }
                    }

                    HStack(spacing: 7) {
                        Image(systemName: "externaldrive.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(OVTheme.emerald)
                        Text(vm.vaultURL.path)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(OVTheme.inkMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(OVTheme.surfaceMuted, in: RoundedRectangle(cornerRadius: 8))

                    if let error = vm.errorMessage {
                        Label(error, systemImage: "xmark.octagon.fill")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(OVTheme.rose)
                    }

                    Button {
                        let pwd = masterPassword
                        masterPassword = ""
                        confirmPassword = ""
                        Task {
                            await vm.createVault(
                                masterPassword: pwd,
                                enableTouchID: enableTouchID,
                                generateRecoveryKey: generateRecoveryKey
                            )
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if vm.isBusy {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(.white)
                            }
                            Text(vm.isBusy ? "Deriving Key with Argon2id..." : "Create Local Vault")
                        }
                    }
                    .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent, fullWidth: true))
                    .disabled(!canCreate)
                    .opacity(canCreate ? 1.0 : 0.5)
                }
                .ovCard(cornerRadius: 20, padding: 24)
                .frame(maxWidth: 460)
            }
            .padding(32)
        }
    }
}

struct LockScreenView: View {
    @Bindable var vm: VaultViewModel
    @State private var masterPassword = ""
    @State private var recoveryKeyInput = ""
    @State private var useRecoveryMode = false
    @FocusState private var isPasswordFocused: Bool

    var body: some View {
        ZStack {
            DotGridBackground()

            VStack(spacing: 22) {
                VStack(spacing: 12) {
                    OwnVaultLogoView(size: 72)

                    VStack(spacing: 5) {
                        Text("OwnVault is Locked")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(OVTheme.inkPrimary)

                        HStack(spacing: 6) {
                            Circle()
                                .fill(OVTheme.emerald)
                                .frame(width: 7, height: 7)
                            Text(vm.lastLockReason ?? "Local-Only · Argon2id + AES-256-GCM")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(OVTheme.inkSecondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(OVTheme.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(OVTheme.border, lineWidth: 1))
                    }
                }

                VStack(spacing: 14) {
                    if !useRecoveryMode {
                        OVInputContainer(icon: "lock.fill") {
                            SecureField("Enter master password", text: $masterPassword)
                                .focused($isPasswordFocused)
                                .onSubmit { submitMasterPassword() }
                        }

                        Button {
                            submitMasterPassword()
                        } label: {
                            HStack(spacing: 8) {
                                if vm.isBusy {
                                    ProgressView().controlSize(.small).tint(.white)
                                }
                                Text(vm.isBusy ? "Unlocking..." : "Unlock Vault")
                            }
                        }
                        .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.obsidian, fullWidth: true))
                        .disabled(masterPassword.isEmpty || vm.isBusy)
                        .opacity(masterPassword.isEmpty || vm.isBusy ? 0.55 : 1)

                        if vm.isTouchIDEnabledForVault && vm.isTouchIDAvailable {
                            Button {
                                Task { await vm.unlockWithTouchID() }
                            } label: {
                                Label("Unlock with Touch ID", systemImage: "touchid")
                            }
                            .buttonStyle(OVSecondaryButtonStyle(fullWidth: true))
                            .disabled(vm.isBusy)
                        }
                    } else {
                        OVInputContainer(icon: "key.viewfinder") {
                            TextField("OV-XXXX-XXXX-...", text: $recoveryKeyInput)
                                .font(.system(size: 13, design: .monospaced))
                                .onSubmit { submitRecoveryKey() }
                        }

                        Button {
                            submitRecoveryKey()
                        } label: {
                            Text(vm.isBusy ? "Recovering..." : "Recover Access")
                        }
                        .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.accent, fullWidth: true))
                        .disabled(recoveryKeyInput.isEmpty || vm.isBusy)
                        .opacity(recoveryKeyInput.isEmpty || vm.isBusy ? 0.55 : 1)
                    }

                    if let error = vm.errorMessage {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text(error)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(OVTheme.rose)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(OVTheme.roseSoft, in: RoundedRectangle(cornerRadius: 8))
                    }

                    Button(useRecoveryMode ? "Back to Master Password" : "Forgot password? Use Recovery Key") {
                        useRecoveryMode.toggle()
                        vm.errorMessage = nil
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(OVTheme.inkMuted)
                    .padding(.top, 2)
                }
                .ovCard(cornerRadius: 20, padding: 22)
                .frame(width: 380)
            }
            .padding(32)
        }
        .onAppear {
            isPasswordFocused = true
        }
    }

    private func submitMasterPassword() {
        guard !masterPassword.isEmpty, !vm.isBusy else { return }
        let pwd = masterPassword
        masterPassword = ""
        Task { await vm.unlock(masterPassword: pwd) }
    }

    private func submitRecoveryKey() {
        guard !recoveryKeyInput.isEmpty, !vm.isBusy else { return }
        let key = recoveryKeyInput
        recoveryKeyInput = ""
        Task { await vm.unlockWithRecoveryKey(key) }
    }
}

struct RecoveryKeySheet: View {
    let recoveryKey: String
    @Bindable var vm: VaultViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(OVTheme.amberSoft)
                    .frame(width: 58, height: 58)
                Image(systemName: "key.viewfinder")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(OVTheme.amber)
            }

            VStack(spacing: 6) {
                Text("Save Your Recovery Key")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(OVTheme.inkPrimary)

                Text("OwnVault is 100% local and zero-knowledge—nobody can reset your master password. Store this key safely offline. It will only be shown once.")
                    .font(.system(size: 13))
                    .foregroundStyle(OVTheme.inkSecondary)
                    .multilineTextAlignment(.center)
            }

            Text(recoveryKey)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(OVTheme.inkPrimary)
                .textSelection(.enabled)
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(OVTheme.surfaceMuted, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(OVTheme.borderStrong, lineWidth: 1))

            HStack(spacing: 12) {
                Button {
                    vm.copyRecoveryKey(recoveryKey)
                } label: {
                    Label("Copy Key", systemImage: "doc.on.doc")
                }
                .buttonStyle(OVSecondaryButtonStyle())

                Button("I Have Saved It Safely") {
                    vm.pendingRecoveryKey = nil
                    dismiss()
                }
                .buttonStyle(OVPrimaryButtonStyle(color: OVTheme.obsidian))
            }
        }
        .padding(28)
        .frame(width: 520)
        .background(OVTheme.surface)
    }
}
