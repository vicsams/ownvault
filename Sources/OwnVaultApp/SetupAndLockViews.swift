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
            LinearGradient(
                colors: [Color.accentColor.opacity(0.08), Color.clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 22) {
                VStack(spacing: 10) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 52))
                        .foregroundStyle(Color.accentColor)
                        .symbolRenderingMode(.hierarchical)

                    Text("Bienvenido a OwnVault")
                        .font(.largeTitle.bold())

                    Text("Crea tu bóveda cifrada 100% local en este Mac.\nNada se sube a la nube ni sale de tu equipo.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Contraseña Maestra")
                                .font(.headline)
                            Spacer()
                            Button(revealPassword ? "Ocultar" : "Mostrar") {
                                revealPassword.toggle()
                            }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                        }

                        Group {
                            if revealPassword {
                                TextField("Mínimo 10 caracteres o una passphrase", text: $masterPassword)
                            } else {
                                SecureField("Mínimo 10 caracteres o una passphrase", text: $masterPassword)
                            }
                        }
                        .textFieldStyle(.roundedBorder)

                        if !masterPassword.isEmpty {
                            StrengthMeterView(report: strength)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Confirmar Contraseña Maestra")
                            .font(.headline)
                        Group {
                            if revealPassword {
                                TextField("Repite tu contraseña maestra", text: $confirmPassword)
                            } else {
                                SecureField("Repite tu contraseña maestra", text: $confirmPassword)
                            }
                        }
                        .textFieldStyle(.roundedBorder)

                        if !confirmPassword.isEmpty && !passwordsMatch {
                            Label("Las contraseñas no coinciden", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    Divider()

                    Toggle("Generar Clave de Recuperación local (recomendado)", isOn: $generateRecoveryKey)
                        .font(.callout)

                    if vm.isTouchIDAvailable {
                        Toggle("Activar desbloqueo rápido con Touch ID (solo en este Mac)", isOn: $enableTouchID)
                            .font(.callout)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "externaldrive.fill.badge.checkmark")
                            .foregroundStyle(.secondary)
                        Text("Ubicación: \(vm.vaultURL.path)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(22)
                .frame(maxWidth: 460)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.separator, lineWidth: 0.7))

                if let error = vm.errorMessage {
                    Label(error, systemImage: "xmark.octagon.fill")
                        .foregroundStyle(.red)
                        .font(.callout)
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
                            ProgressView().controlSize(.small)
                        }
                        Text(vm.isBusy ? "Derivando clave con Argon2id..." : "Crear Bóveda Local")
                            .font(.headline)
                    }
                    .frame(width: 260, height: 34)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!canCreate)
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
            LinearGradient(
                colors: [Color.accentColor.opacity(0.07), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color.accentColor)
                    .symbolRenderingMode(.hierarchical)

                VStack(spacing: 4) {
                    Text("OwnVault bloqueado")
                        .font(.title.bold())
                    if let reason = vm.lastLockReason {
                        Text(reason)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Almacenamiento 100% local · Argon2id + AES-256-GCM")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(spacing: 14) {
                    if !useRecoveryMode {
                        SecureField("Contraseña Maestra", text: $masterPassword)
                            .textFieldStyle(.roundedBorder)
                            .focused($isPasswordFocused)
                            .onSubmit {
                                submitMasterPassword()
                            }

                        Button {
                            submitMasterPassword()
                        } label: {
                            HStack(spacing: 8) {
                                if vm.isBusy {
                                    ProgressView().controlSize(.small)
                                }
                                Text(vm.isBusy ? "Verificando..." : "Desbloquear")
                                    .frame(maxWidth: .infinity)
                            }
                            .frame(height: 28)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(masterPassword.isEmpty || vm.isBusy)

                        if vm.isTouchIDEnabledForVault && vm.isTouchIDAvailable {
                            Button {
                                Task { await vm.unlockWithTouchID() }
                            } label: {
                                Label("Desbloquear con Touch ID", systemImage: "touchid")
                                    .frame(maxWidth: .infinity, minHeight: 26)
                            }
                            .buttonStyle(.bordered)
                            .disabled(vm.isBusy)
                        }
                    } else {
                        TextField("OV-XXXX-XXXX-...", text: $recoveryKeyInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                            .onSubmit {
                                submitRecoveryKey()
                            }

                        Button {
                            submitRecoveryKey()
                        } label: {
                            Text(vm.isBusy ? "Recuperando..." : "Recuperar acceso")
                                .frame(maxWidth: .infinity, minHeight: 28)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(recoveryKeyInput.isEmpty || vm.isBusy)
                    }

                    Button(useRecoveryMode ? "Volver a Contraseña Maestra" : "¿Olvidaste tu contraseña? Usar Clave de Recuperación") {
                        useRecoveryMode.toggle()
                        vm.errorMessage = nil
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(22)
                .frame(width: 360)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.separator, lineWidth: 0.7))

                if let error = vm.errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.callout)
                        .frame(maxWidth: 380)
                        .multilineTextAlignment(.center)
                }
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
            Image(systemName: "key.viewfinder")
                .font(.system(size: 42))
                .foregroundStyle(.orange)

            Text("Guarda tu Clave de Recuperación")
                .font(.title2.bold())

            Text("OwnVault es 100% local y nadie puede restablecer tu contraseña maestra. Guarda esta clave en papel o en un respaldo seguro fuera de este equipo. Solo se mostrará esta vez.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Text(recoveryKey)
                .font(.system(.callout, design: .monospaced).weight(.semibold))
                .textSelection(.enabled)
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))

            HStack(spacing: 12) {
                Button {
                    vm.copyRecoveryKey(recoveryKey)
                } label: {
                    Label("Copiar clave", systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)

                Button("La he guardado en un lugar seguro") {
                    vm.pendingRecoveryKey = nil
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(28)
        .frame(width: 520)
    }
}

struct StrengthMeterView: View {
    let report: PasswordGenerator.StrengthReport

    private var progress: Double {
        min(max(report.entropyBits / 110.0, 0.05), 1.0)
    }

    private var tint: Color {
        switch report.level {
        case .weak: return .red
        case .fair: return .orange
        case .strong: return .blue
        case .veryStrong: return .green
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ProgressView(value: progress)
                .tint(tint)
            HStack {
                Text(report.level.rawValue)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Spacer()
                Text("\(Int(report.entropyBits.rounded())) bits de entropía")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
