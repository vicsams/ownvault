import Foundation

/// Administra copias de seguridad cifradas rotativas en local (sin nube).
public enum VaultBackupManager {
    public static func backupsDirectory(for vaultURL: URL) -> URL {
        vaultURL.deletingLastPathComponent().appendingPathComponent("Backups", isDirectory: true)
    }

    @discardableResult
    public static func performRotatingBackup(
        store: EncryptedSQLiteStore,
        vaultURL: URL,
        maxBackups: Int = 10
    ) async throws -> URL {
        let directory = backupsDirectory(for: vaultURL)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let timestamp = formatter.string(from: Date())
        let backupURL = directory.appendingPathComponent("ownvault-\(timestamp).ownvault.bak")

        try await store.createAtomicBackup(to: backupURL)
        pruneOldBackups(in: directory, maxBackups: maxBackups)
        return backupURL
    }

    public static func listBackups(for vaultURL: URL) -> [URL] {
        let directory = backupsDirectory(for: vaultURL)
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return files
            .filter { $0.pathExtension == "bak" || $0.lastPathComponent.hasSuffix(".ownvault.bak") }
            .sorted { lhs, rhs in
                let d1 = (try? lhs.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                let d2 = (try? rhs.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                return d1 > d2
            }
    }

    private static func pruneOldBackups(in directory: URL, maxBackups: Int) {
        let sorted = listBackups(for: directory.deletingLastPathComponent().appendingPathComponent("vault.ownvault"))
        if sorted.count > maxBackups {
            for old in sorted.dropFirst(maxBackups) {
                try? FileManager.default.removeItem(at: old)
            }
        }
    }
}
