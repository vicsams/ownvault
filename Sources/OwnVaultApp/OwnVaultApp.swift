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
                .preferredColorScheme(.light)
                .frame(minWidth: 860, minHeight: 560)
                .onAppear {
                    ProcessHardening.setScreenCaptureProtection(enabled: vm.screenCaptureProtectionEnabled)
                }
        }
        .defaultSize(width: 1020, height: 660)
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

                Button("Create Local Backup") {
                    Task { await vm.createBackupNow() }
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
                .disabled(vm.state != .unlocked)
            }
        }

        Settings {
            SettingsView(vm: vm)
                .preferredColorScheme(.light)
        }

        MenuBarExtra(
            "OwnVault",
            systemImage: vm.state == .unlocked ? "lock.open.fill" : "lock.shield.fill"
        ) {
            MenuBarPopoverView(vm: vm)
                .preferredColorScheme(.light)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppLifecycleDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        if NSApplication.shared.activationPolicy() != .regular {
            NSApplication.shared.setActivationPolicy(.regular)
        }
        NSApplication.shared.appearance = NSAppearance(named: .aqua)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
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
                        .foregroundStyle(OVTheme.emerald)
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(OVTheme.obsidian, in: Capsule())
                .shadow(color: OVTheme.obsidian.opacity(0.25), radius: 12, y: 5)
                .padding(.bottom, 22)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $vm.showingGeneratorSheet) {
            PasswordGeneratorSheet(vm: vm)
                .preferredColorScheme(.light)
        }
        .sheet(isPresented: $vm.showingSettingsSheet) {
            SettingsSheetWrapper(vm: vm)
                .preferredColorScheme(.light)
        }
        .sheet(item: Binding(
            get: { vm.pendingRecoveryKey.map { RecoveryKeyBox(key: $0) } },
            set: { if $0 == nil { vm.pendingRecoveryKey = nil } }
        )) { box in
            RecoveryKeySheet(recoveryKey: box.key, vm: vm)
                .preferredColorScheme(.light)
        }
    }
}

struct RecoveryKeyBox: Identifiable {
    let id = UUID()
    let key: String
}
