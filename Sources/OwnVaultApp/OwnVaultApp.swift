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
        Window("OwnVault", id: "main") {
            RootContentView(vm: vm, appDelegate: appDelegate)
                .preferredColorScheme(vm.themeMode.colorScheme)
                .frame(minWidth: 700, minHeight: 520)
                .onAppear {
                    ProcessHardening.setScreenCaptureProtection(enabled: vm.screenCaptureProtectionEnabled)
                }
        }
        .defaultSize(width: 960, height: 640)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Item") {
                    if vm.state == .unlocked {
                        vm.showingNewItemSheet = true
                    }
                }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(vm.state != .unlocked)
            }

            CommandMenu("Vault") {
                Button("Show Main Window") {
                    appDelegate.showMainWindow()
                }
                .keyboardShortcut("0", modifiers: .command)

                Divider()

                Button("Lock Vault Now") {
                    vm.lock(reason: "Locked manually")
                }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(vm.state != .unlocked)

                Button("Password Generator") {
                    vm.showingGeneratorSheet = true
                }
                .keyboardShortcut("g", modifiers: [.command, .shift])

                Divider()

                Button("Toggle Light / Dark Theme") {
                    vm.themeMode = vm.themeMode == .light ? .dark : .light
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button("Create Local Backup") {
                    Task { await vm.createBackupNow() }
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
                .disabled(vm.state != .unlocked)
            }
        }

        Settings {
            SettingsView(vm: vm)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }

        MenuBarExtra(
            "OwnVault",
            systemImage: vm.state == .unlocked ? "lock.open.fill" : "lock.shield.fill"
        ) {
            MenuBarPopoverView(vm: vm)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppLifecycleDelegate: NSObject, NSApplicationDelegate {
    var openMainWindowAction: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if NSApplication.shared.activationPolicy() != .regular {
            NSApplication.shared.setActivationPolicy(.regular)
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showMainWindow()
        } else {
            sender.activate(ignoringOtherApps: true)
        }
        return true
    }

    func showMainWindow() {
        // Si hay una ventana minimizada en el Dock, restaurarla
        if let minimized = NSApplication.shared.windows.first(where: { $0.isMiniaturized && $0.canBecomeMain }) {
            minimized.deminiaturize(nil)
            minimized.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate(ignoringOtherApps: true)
            return
        }
        // Si la ventana ya existe pero está oculta/detrás, traerla al frente; si se cerró, reabrirla via SwiftUI
        if let existing = NSApplication.shared.windows.first(where: { $0.canBecomeMain && $0.isVisible }) {
            existing.makeKeyAndOrderFront(nil)
        } else {
            openMainWindowAction?()
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
    }
}

struct RootContentView: View {
    @Bindable var vm: VaultViewModel
    let appDelegate: AppLifecycleDelegate
    @Environment(\.openWindow) private var openWindow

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
                        .foregroundStyle(OVTheme.emerald)
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(red: 0.08, green: 0.11, blue: 0.18), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.28), radius: 12, y: 5)
                .padding(.bottom, 22)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            appDelegate.openMainWindowAction = {
                openWindow(id: "main")
            }
        }
        .sheet(isPresented: $vm.showingGeneratorSheet) {
            PasswordGeneratorSheet(vm: vm)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }
        .sheet(isPresented: $vm.showingSettingsSheet) {
            SettingsSheetWrapper(vm: vm)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }
        .sheet(item: Binding(
            get: { vm.pendingRecoveryKey.map { RecoveryKeyBox(key: $0) } },
            set: { if $0 == nil { vm.pendingRecoveryKey = nil } }
        )) { box in
            RecoveryKeySheet(recoveryKey: box.key, vm: vm)
                .preferredColorScheme(vm.themeMode.colorScheme)
        }
    }
}

struct RecoveryKeyBox: Identifiable {
    let id = UUID()
    let key: String
}
