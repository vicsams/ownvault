import AppKit
import Foundation
import Observation
import VaultCrypto
import VaultStorage
import VaultSystem

public enum VaultSessionState: Equatable {
    case needsSetup
    case locked
    case unlocked
}

public enum SidebarFilter: Hashable {
    case all
    case favorites
    case totp
    case category(VaultCategory)

    var title: String {
        switch self {
        case .all: return "All Items"
        case .favorites: return "Favorites"
        case .totp: return "2FA Codes"
        case .category(let cat): return cat.displayName
        }
    }

    var symbolName: String {
        switch self {
        case .all: return "square.grid.2x2.fill"
        case .favorites: return "star.fill"
        case .totp: return "clock.badge.checkmark.fill"
        case .category(let cat): return cat.symbolName
        }
    }
}

public enum CopyField {
    case username
    case password
    case totp
    case url
    case notes
}

@MainActor
@Observable
public final class VaultViewModel {
    // MARK: - Session State
    public var state: VaultSessionState = .needsSetup
    public var summaries: [VaultItemSummary] = []
    public var selectedItemID: UUID?
    public var selectedRecord: VaultRecord?
    public var selectedFilter: SidebarFilter = .all
    public var searchQuery: String = ""

    public var isBusy: Bool = false
    public var errorMessage: String?
    public var toastMessage: String?
    public var pendingRecoveryKey: String?
    public var showingGeneratorSheet: Bool = false
    public var showingNewItemSheet: Bool = false
    public var showingSettingsSheet: Bool = false
    public var inspectingRecord: VaultRecord?
    public var editingRecord: VaultRecord?
    public var lastLockReason: String?

    // MARK: - Local Preferences (non-sensitive)
    public var themeMode: AppThemeMode {
        didSet {
            UserDefaults.standard.set(themeMode.rawValue, forKey: Keys.themeMode)
            NSApplication.shared.appearance = NSAppearance(named: themeMode == .dark ? .darkAqua : .aqua)
        }
    }
    public var autoLockMinutes: Int {
        didSet {
            UserDefaults.standard.set(autoLockMinutes, forKey: Keys.autoLockMinutes)
            autoLockMonitor?.updateIdleTimeout(minutes: autoLockMinutes)
        }
    }

    public var clipboardClearSeconds: Int {
        didSet {
            UserDefaults.standard.set(clipboardClearSeconds, forKey: Keys.clipboardClearSeconds)
        }
    }

    public var screenCaptureProtectionEnabled: Bool {
        didSet {
            UserDefaults.standard.set(screenCaptureProtectionEnabled, forKey: Keys.screenCaptureProtection)
            ProcessHardening.setScreenCaptureProtection(enabled: screenCaptureProtectionEnabled)
        }
    }

    public var isTouchIDAvailable: Bool {
        biometricStore.isBiometryAvailable()
    }

    public var isTouchIDEnabledForVault: Bool = false

    // MARK: - Internal Services
    public let vaultURL: URL
    private let vaultIdentifier: String
    private var store: EncryptedSQLiteStore?
    private var dek: SecureBuffer?
    private let clipboardGuard = ClipboardGuard()
    private let biometricStore = BiometricKeyStore()
    private var autoLockMonitor: AutoLockMonitor?
    private var toastTask: Task<Void, Never>?

    private enum Keys {
        static let autoLockMinutes = "ownvault.pref.autoLockMinutes"
        static let clipboardClearSeconds = "ownvault.pref.clipboardClearSeconds"
        static let screenCaptureProtection = "ownvault.pref.screenCaptureProtection"
        static let themeMode = "ownvault.pref.themeMode"
    }

    public init(vaultURL: URL = EncryptedSQLiteStore.defaultVaultURL()) {
        self.vaultURL = vaultURL
        self.vaultIdentifier = vaultURL.path

        let defaults = UserDefaults.standard
        let savedTheme = defaults.string(forKey: Keys.themeMode).flatMap(AppThemeMode.init(rawValue:)) ?? .light
        self.themeMode = savedTheme
        self.autoLockMinutes = defaults.object(forKey: Keys.autoLockMinutes) as? Int ?? 5
        self.clipboardClearSeconds = defaults.object(forKey: Keys.clipboardClearSeconds) as? Int ?? 25
        self.screenCaptureProtectionEnabled = defaults.object(forKey: Keys.screenCaptureProtection) as? Bool ?? true
        NSApplication.shared.appearance = NSAppearance(named: savedTheme == .dark ? .darkAqua : .aqua)

        self.isTouchIDEnabledForVault = biometricStore.hasStoredKey(for: vaultIdentifier)

        self.autoLockMonitor = AutoLockMonitor(idleTimeoutMinutes: autoLockMinutes) { [weak self] reason in
            guard let self, self.state == .unlocked else { return }
            self.lock(reason: reason.rawValue)
        }
        self.autoLockMonitor?.start()

        Task {
            await inspectExistingVault()
        }
    }

    // MARK: - Computed Lists

    public var filteredSummaries: [VaultItemSummary] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return summaries.filter { item in
            let matchesFilter: Bool
            switch selectedFilter {
            case .all:
                matchesFilter = true
            case .favorites:
                matchesFilter = item.isFavorite
            case .totp:
                matchesFilter = item.hasTOTP
            case .category(let cat):
                matchesFilter = item.category == cat
            }
            guard matchesFilter else { return false }

            if query.isEmpty { return true }
            return item.title.lowercased().contains(query)
                || item.subtitle.lowercased().contains(query)
                || item.url.lowercased().contains(query)
                || item.tags.contains(where: { $0.lowercased().contains(query) })
        }
    }

    public func count(for filter: SidebarFilter) -> Int {
        switch filter {
        case .all:
            return summaries.count
        case .favorites:
            return summaries.filter(\.isFavorite).count
        case .totp:
            return summaries.filter(\.hasTOTP).count
        case .category(let cat):
            return summaries.filter { $0.category == cat }.count
        }
    }

    public var backupFiles: [URL] {
        VaultBackupManager.listBackups(for: vaultURL)
    }

    // MARK: - Vault Lifecycle

    public func inspectExistingVault() async {
        do {
            if FileManager.default.fileExists(atPath: vaultURL.path) {
                let opened = try EncryptedSQLiteStore(fileURL: vaultURL)
                self.store = opened
                let initialized = try await opened.hasHeader()
                self.state = initialized ? .locked : .needsSetup
            } else {
                self.state = .needsSetup
            }
            self.isTouchIDEnabledForVault = biometricStore.hasStoredKey(for: vaultIdentifier)
        } catch {
            self.errorMessage = error.localizedDescription
            self.state = .needsSetup
        }
    }

    public func createVault(
        masterPassword: String,
        enableTouchID: Bool,
        generateRecoveryKey: Bool
    ) async {
        guard !masterPassword.isEmpty else {
            errorMessage = "Please enter a master password."
            return
        }
        isBusy = true
        errorMessage = nil

        do {
            let created = try await Task.detached(priority: .userInitiated) {
                try VaultEnvelope.createVault(
                    masterPassword: masterPassword,
                    parameters: .standard,
                    includeRecoveryKey: generateRecoveryKey
                )
            }.value

            let store = try EncryptedSQLiteStore(fileURL: vaultURL)
            try await store.saveHeader(created.header)

            self.store = store
            self.dek = created.dek
            self.summaries = []
            self.selectedItemID = nil
            self.selectedRecord = nil
            self.state = .unlocked
            self.pendingRecoveryKey = created.recoveryKey

            if enableTouchID && isTouchIDAvailable {
                do {
                    try biometricStore.storeDEK(created.dek, for: vaultIdentifier)
                    self.isTouchIDEnabledForVault = true
                } catch {
                    showToast("Vault created (Touch ID skipped: \(error.localizedDescription))")
                }
            }

            ProcessHardening.setScreenCaptureProtection(enabled: screenCaptureProtectionEnabled)
        } catch {
            self.errorMessage = error.localizedDescription
        }

        isBusy = false
    }

    public func unlock(masterPassword: String) async {
        guard !masterPassword.isEmpty else {
            errorMessage = "Enter your master password."
            return
        }
        isBusy = true
        errorMessage = nil
        lastLockReason = nil

        do {
            let store = try ensureStore()
            let header = try await store.loadHeader()

            let unlockedDEK = try await Task.detached(priority: .userInitiated) {
                try VaultEnvelope.unwrapDEK(masterPassword: masterPassword, header: header)
            }.value

            let loadedSummaries = try await store.fetchAllSummaries(dek: unlockedDEK)

            self.dek = unlockedDEK
            self.summaries = loadedSummaries
            self.selectedItemID = loadedSummaries.first?.id
            self.state = .unlocked
            if let firstID = self.selectedItemID {
                await selectItem(firstID)
            }
            ProcessHardening.setScreenCaptureProtection(enabled: screenCaptureProtectionEnabled)
        } catch {
            self.errorMessage = error.localizedDescription
        }

        isBusy = false
    }

    public func unlockWithRecoveryKey(_ recoveryKey: String) async {
        let trimmed = recoveryKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Enter your recovery key."
            return
        }
        isBusy = true
        errorMessage = nil

        do {
            let store = try ensureStore()
            let header = try await store.loadHeader()

            let unlockedDEK = try await Task.detached(priority: .userInitiated) {
                try VaultEnvelope.unwrapDEK(recoveryKey: trimmed, header: header)
            }.value

            let loadedSummaries = try await store.fetchAllSummaries(dek: unlockedDEK)
            self.dek = unlockedDEK
            self.summaries = loadedSummaries
            self.selectedItemID = loadedSummaries.first?.id
            self.state = .unlocked
            if let firstID = self.selectedItemID {
                await selectItem(firstID)
            }
            showToast("Vault recovered. You can set a new master password in Settings.")
        } catch {
            self.errorMessage = error.localizedDescription
        }

        isBusy = false
    }

    public func unlockWithTouchID() async {
        guard isTouchIDEnabledForVault else { return }
        isBusy = true
        errorMessage = nil
        lastLockReason = nil

        do {
            let store = try ensureStore()
            let unlockedDEK = try await biometricStore.retrieveDEK(for: vaultIdentifier)
            let loadedSummaries = try await store.fetchAllSummaries(dek: unlockedDEK)

            self.dek = unlockedDEK
            self.summaries = loadedSummaries
            self.selectedItemID = loadedSummaries.first?.id
            self.state = .unlocked
            if let firstID = self.selectedItemID {
                await selectItem(firstID)
            }
            ProcessHardening.setScreenCaptureProtection(enabled: screenCaptureProtectionEnabled)
        } catch {
            self.isTouchIDEnabledForVault = biometricStore.hasStoredKey(for: vaultIdentifier)
            self.errorMessage = error.localizedDescription
        }

        isBusy = false
    }

    public func lock(reason: String? = nil) {
        dek?.wipe()
        dek = nil
        summaries = []
        selectedRecord = nil
        selectedItemID = nil
        searchQuery = ""
        inspectingRecord = nil
        editingRecord = nil
        showingNewItemSheet = false
        clipboardGuard.clearImmediatelyIfOwned()
        lastLockReason = reason
        if state == .unlocked {
            state = .locked
        }
    }

    // MARK: - Item Operations

    public func selectItem(_ id: UUID?) async {
        selectedItemID = id
        guard let id, let dek, let store else {
            selectedRecord = nil
            return
        }
        do {
            selectedRecord = try await store.fetchItem(id: id, dek: dek)
        } catch {
            errorMessage = error.localizedDescription
            selectedRecord = nil
        }
    }

    public func inspectItem(_ id: UUID) async {
        selectedItemID = id
        guard let dek, let store else { return }
        do {
            let record = try await store.fetchItem(id: id, dek: dek)
            self.selectedRecord = record
            self.inspectingRecord = record
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func saveItem(_ record: VaultRecord) async {
        guard let dek, let store else { return }
        var updated = record
        updated.updatedAt = Date()

        do {
            try await store.upsertItem(updated, dek: dek)
            self.summaries = try await store.fetchAllSummaries(dek: dek)
            self.selectedItemID = updated.id
            self.selectedRecord = updated
            if self.inspectingRecord?.id == updated.id {
                self.inspectingRecord = updated
            }
            showToast("Saved & encrypted locally")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteItem(id: UUID) async {
        guard let dek, let store else { return }
        do {
            try await store.deleteItem(id: id)
            self.summaries = try await store.fetchAllSummaries(dek: dek)
            if inspectingRecord?.id == id {
                inspectingRecord = nil
            }
            if selectedItemID == id {
                selectedItemID = filteredSummaries.first?.id
                await selectItem(selectedItemID)
            }
            showToast("Item permanently removed")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func toggleFavorite(id: UUID) async {
        guard let dek, let store else { return }
        do {
            guard var record = try await store.fetchItem(id: id, dek: dek) else { return }
            record.payload.isFavorite.toggle()
            record.updatedAt = Date()
            try await store.upsertItem(record, dek: dek)
            self.summaries = try await store.fetchAllSummaries(dek: dek)
            if selectedItemID == id {
                self.selectedRecord = record
            }
            if inspectingRecord?.id == id {
                self.inspectingRecord = record
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Clipboard & Quick Copy

    public func copyField(_ field: CopyField, for itemID: UUID) async {
        guard let dek, let store else { return }
        do {
            guard let record = try await store.fetchItem(id: itemID, dek: dek) else { return }
            copyField(field, from: record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func copyField(_ field: CopyField, from record: VaultRecord) {
        switch field {
        case .username:
            guard !record.payload.username.isEmpty else { return }
            clipboardGuard.copyPlain(record.payload.username)
            showToast("Username copied")
        case .password:
            guard !record.payload.password.isEmpty else { return }
            clipboardGuard.copySecret(record.payload.password, clearAfterSeconds: TimeInterval(clipboardClearSeconds))
            showToast("Password copied · Clears in \(clipboardClearSeconds)s")
        case .totp:
            guard let config = TOTPGenerator.Configuration.parse(record.payload.totpSecret),
                  let snapshot = try? TOTPGenerator.generate(config: config)
            else {
                showToast("Invalid 2FA secret")
                return
            }
            clipboardGuard.copySecret(snapshot.code, clearAfterSeconds: TimeInterval(min(clipboardClearSeconds, 30)))
            showToast("2FA code \(snapshot.formattedCode) copied")
        case .url:
            guard !record.payload.url.isEmpty else { return }
            clipboardGuard.copyPlain(record.payload.url)
            showToast("URL copied")
        case .notes:
            guard !record.payload.notes.isEmpty else { return }
            clipboardGuard.copySecret(record.payload.notes, clearAfterSeconds: TimeInterval(clipboardClearSeconds))
            showToast("Secure notes copied · Clears in \(clipboardClearSeconds)s")
        }
    }

    public func copyGeneratedSecret(_ secret: String) {
        clipboardGuard.copySecret(secret, clearAfterSeconds: TimeInterval(clipboardClearSeconds))
        showToast("Generated password copied · Clears in \(clipboardClearSeconds)s")
    }

    public func copyRecoveryKey(_ key: String) {
        clipboardGuard.copySecret(key, clearAfterSeconds: 60)
        showToast("Recovery key copied · Clears in 60s")
    }

    // MARK: - Security & Backup Settings

    public func setTouchID(enabled: Bool) {
        if enabled {
            guard let dek else {
                errorMessage = "Unlock the vault first to enable Touch ID."
                return
            }
            do {
                try biometricStore.storeDEK(dek, for: vaultIdentifier)
                isTouchIDEnabledForVault = true
                showToast("Local Touch ID enabled")
            } catch {
                errorMessage = error.localizedDescription
                isTouchIDEnabledForVault = false
            }
        } else {
            biometricStore.removeDEK(for: vaultIdentifier)
            isTouchIDEnabledForVault = false
            showToast("Touch ID disabled")
        }
    }

    public func changeMasterPassword(newPassword: String) async -> Bool {
        guard let dek, let store, !newPassword.isEmpty else { return false }
        isBusy = true
        defer { isBusy = false }

        do {
            let currentHeader = try await store.loadHeader()
            let dekCopy = try dek.clone()
            let updatedHeader = try await Task.detached(priority: .userInitiated) {
                defer { dekCopy.wipe() }
                return try VaultEnvelope.changeMasterPassword(
                    currentDEK: dekCopy,
                    newMasterPassword: newPassword,
                    existingHeader: currentHeader
                )
            }.value
            try await store.saveHeader(updatedHeader)
            showToast("Master password updated instantly")
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    public func createBackupNow() async {
        guard let store else { return }
        do {
            let url = try await VaultBackupManager.performRotatingBackup(store: store, vaultURL: vaultURL)
            showToast("Encrypted backup created: \(url.lastPathComponent)")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func revealVaultInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([vaultURL])
    }

    public func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.toastMessage = nil
        }
    }

    private func ensureStore() throws -> EncryptedSQLiteStore {
        if let store { return store }
        let opened = try EncryptedSQLiteStore(fileURL: vaultURL)
        self.store = opened
        return opened
    }
}
