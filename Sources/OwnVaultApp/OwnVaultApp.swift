import AppKit
import SwiftUI
import VaultSystem

@main
struct OwnVaultApp: App {
    @State private var vm = VaultViewModel()
    @NSApplicationDelegateAdaptor(AppLifecycleDelegate.self) private var appDelegate

    init() {
        ProcessHardening.applyStartupHardening()
    }

    var body: some Scene {
        WindowGroup("OwnVault", id: "main") {
            RootContentView(vm: vm)
                .frame(minWidth: 820, minHeight: 540)
                .onAppear {
                    ProcessHardening.setScreenCaptureProtection(enabled: vm.screenCaptureProtectionEnabled)
                }
        }
        .defaultSize(width: 980, height: 640)
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Nuevo elemento") {
                    if vm.state == .unlocked {
                        vm.showingNewItemSheet = true
                    }
                }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(vm.state != .unlocked)
            }

            CommandMenu("Bóveda") {
                Button("Bloquear bóveda ahora") {
                    vm.lock(reason: "Bloqueado manualmente")
                }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(vm.state != .unlocked)

                Button("Generador de contraseñas") {
                    vm.showingGeneratorSheet = true
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])

                Divider()

                Button("Crear copia de seguridad local") {
                    Task { await vm.createBackupNow() }
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
                .disabled(vm.state != .unlocked)
            }
        }

        Settings {
            SettingsView(vm: vm)
        }

        MenuBarExtra(
            "OwnVault",
            systemImage: vm.state == .unlocked ? "lock.open.fill" : "lock.shield.fill"
        ) {
            MenuBarPopoverView(vm: vm)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppLifecycleDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Permite mostrar correctamente la ventana y recibir foco incluso ejecutado con `swift run`
        if NSApplication.shared.activationPolicy() != .regular {
            NSApplication.shared.setActivationPolicy(.regular)
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Mantiene activo el icono de la Barra de Menús con consumo mínimo
        false
    }
}

struct RootContentView: View {
    @Bindable var vm: VaultViewModel

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch vm.state {
                case .needsSetup:
                    SetupVaultView(vm: vm)
                case .locked:
                    LockScreenView(vm: vm)
                case .unlocked:
                    MainVaultView(vm: vm)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: vm.state)

            if let toast = vm.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(toast)
                        .font(.callout.weight(.medium))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.separator, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $vm.showingGeneratorSheet) {
            PasswordGeneratorSheet(vm: vm)
        }
        .sheet(item: Binding(
            get: { vm.pendingRecoveryKey.map { RecoveryKeyBox(key: $0) } },
            set: { if $0 == nil { vm.pendingRecoveryKey = nil } }
        )) { box in
            RecoveryKeySheet(recoveryKey: box.key, vm: vm)
        }
    }
}

struct RecoveryKeyBox: Identifiable {
    let id = UUID()
    let key: String
}
