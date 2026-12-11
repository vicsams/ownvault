import AppKit
import SwiftUI
import VaultStorage

/// Acceso ultrarrápido desde la Barra de Menús de macOS sin abrir la ventana principal.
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
            // Cabecera
            HStack {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(Color.accentColor)
                Text("OwnVault")
                    .font(.headline)
                Spacer()
                Text(vm.state == .unlocked ? "Abierta" : "Bloqueada")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        (vm.state == .unlocked ? Color.green : Color.secondary).opacity(0.15),
                        in: Capsule()
                    )
                    .foregroundStyle(vm.state == .unlocked ? .green : .secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            switch vm.state {
            case .needsSetup:
                VStack(spacing: 10) {
                    Text("Aún no has creado tu bóveda local.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("Abrir asistente") {
                        activateMainWindow()
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(20)

            case .locked:
                VStack(spacing: 10) {
                    SecureField("Contraseña Maestra", text: $quickPassword)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            let pwd = quickPassword
                            quickPassword = ""
                            Task { await vm.unlock(masterPassword: pwd) }
                        }

                    HStack(spacing: 8) {
                        Button("Desbloquear") {
                            let pwd = quickPassword
                            quickPassword = ""
                            Task { await vm.unlock(masterPassword: pwd) }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(quickPassword.isEmpty || vm.isBusy)

                        if vm.isTouchIDEnabledForVault && vm.isTouchIDAvailable {
                            Button {
                                Task { await vm.unlockWithTouchID() }
                            } label: {
                                Label("Touch ID", systemImage: "touchid")
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if let error = vm.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(14)

            case .unlocked:
                VStack(spacing: 8) {
                    TextField("Buscar rápido...", text: $quickQuery)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal, 12)
                        .padding(.top, 10)

                    if matchingItems.isEmpty {
                        Text("Sin coincidencias")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(matchingItems) { item in
                                    HStack(spacing: 8) {
                                        MonogramAvatar(
                                            title: item.title,
                                            initials: item.initials,
                                            category: item.category,
                                            size: 26
                                        )

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.title)
                                                .font(.callout.weight(.medium))
                                                .lineLimit(1)
                                            Text(item.subtitle)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Button {
                                            Task { await vm.copyField(.username, for: item.id) }
                                        } label: {
                                            Image(systemName: "person.fill")
                                        }
                                        .buttonStyle(.borderless)
                                        .help("Copiar usuario")

                                        Button {
                                            Task { await vm.copyField(.password, for: item.id) }
                                        } label: {
                                            Image(systemName: "key.fill")
                                        }
                                        .buttonStyle(.borderless)
                                        .help("Copiar contraseña oculta")

                                        if item.hasTOTP {
                                            Button {
                                                Task { await vm.copyField(.totp, for: item.id) }
                                            } label: {
                                                Image(systemName: "clock.badge.checkmark")
                                                    .foregroundStyle(.green)
                                            }
                                            .buttonStyle(.borderless)
                                            .help("Copiar código 2FA")
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color(nsColor: .controlBackgroundColor).opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.bottom, 8)
                        }
                        .frame(maxHeight: 280)
                    }

                    if let toast = vm.toastMessage {
                        Text(toast)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.green)
                            .padding(.bottom, 4)
                    }
                }
            }

            Divider()

            HStack {
                Button("Abrir ventana") {
                    activateMainWindow()
                }
                .buttonStyle(.plain)
                .font(.caption)

                Spacer()

                if vm.state == .unlocked {
                    Button {
                        vm.lock(reason: "Bloqueado desde Barra de Menús")
                    } label: {
                        Label("Bloquear", systemImage: "lock.fill")
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                }

                Button("Salir") {
                    vm.lock(reason: nil)
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.leading, 8)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
        }
        .frame(width: 330)
    }

    private func activateMainWindow() {
        openWindow(id: "main")
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}
