import SwiftUI
import VaultCrypto

struct SettingsView: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        TabView {
            SecuritySettingsTab(vm: vm)
                .tabItem {
                    Label("Seguridad", systemImage: "lock.shield")
                }

            StorageSettingsTab(vm: vm)
                .tabItem {
                    Label("Bóveda local", systemImage: "externaldrive.fill")
                }
        }
        .frame(width: 500, height: 390)
    }
}

private struct SecuritySettingsTab: View {
    @Bindable var vm: VaultViewModel
    @State private var newPassword = ""
    @State private var confirmNewPassword = ""
    @State private var passwordChangedNotice = false

    var body: some View {
        Form {
            Section("Bloqueo y Portapapeles") {
                Picker("Bloqueo automático por inactividad", selection: $vm.autoLockMinutes) {
                    Text("1 minuto").tag(1)
                    Text("3 minutos").tag(3)
                    Text("5 minutos").tag(5)
                    Text("15 minutos").tag(15)
                    Text("30 minutos").tag(30)
                    Text("Nunca (solo reposo/bloqueo)").tag(0)
                }

                Picker("Auto-borrado del portapapeles", selection: $vm.clipboardClearSeconds) {
                    Text("10 segundos").tag(10)
                    Text("25 segundos").tag(25)
                    Text("45 segundos").tag(45)
                    Text("60 segundos").tag(60)
                }

                Toggle(
                    "Ocultar ventana en capturas y compartición de pantalla",
                    isOn: $vm.screenCaptureProtectionEnabled
                )
            }

            if vm.isTouchIDAvailable {
                Section("Biometría Hardware") {
                    Toggle(
                        "Desbloquear con Touch ID (Llavero local, sin iCloud)",
                        isOn: Binding(
                            get: { vm.isTouchIDEnabledForVault },
                            set: { vm.setTouchID(enabled: $0) }
                        )
                    )
                    .disabled(vm.state != .unlocked && !vm.isTouchIDEnabledForVault)
                }
            }

            if vm.state == .unlocked {
                Section("Cambiar Contraseña Maestra (instantáneo via Envelope Encryption)") {
                    SecureField("Nueva contraseña maestra (mín. 10 caracteres)", text: $newPassword)
                    SecureField("Confirmar nueva contraseña", text: $confirmNewPassword)

                    HStack {
                        Button("Actualizar Contraseña Maestra") {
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
                        .disabled(newPassword.count < 10 || newPassword != confirmNewPassword || vm.isBusy)

                        if passwordChangedNotice {
                            Text("Actualizada")
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct StorageSettingsTab: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        Form {
            Section("Archivo de Bóveda (100% Local)") {
                LabeledContent("Ruta") {
                    Text(vm.vaultURL.path)
                        .font(.caption.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                LabeledContent("Cifrado") {
                    Text("Argon2id (64 MiB) + AES-256-GCM + AAD")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Red / Nube") {
                    Label("Deshabilitada (App Sandbox sin permisos de red)", systemImage: "wifi.slash")
                        .font(.caption)
                        .foregroundStyle(.green)
                }

                HStack {
                    Button("Mostrar en Finder") {
                        vm.revealVaultInFinder()
                    }
                    Spacer()
                    Button("Crear respaldo cifrado ahora") {
                        Task { await vm.createBackupNow() }
                    }
                    .disabled(vm.state != .unlocked)
                }
            }

            Section("Copias de seguridad locales recientes (\(vm.backupFiles.count))") {
                if vm.backupFiles.isEmpty {
                    Text("Aún no has creado copias de seguridad locales.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.backupFiles.prefix(5), id: \.self) { file in
                        HStack {
                            Image(systemName: "doc.zipper")
                                .foregroundStyle(.secondary)
                            Text(file.lastPathComponent)
                                .font(.caption.monospaced())
                            Spacer()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}
