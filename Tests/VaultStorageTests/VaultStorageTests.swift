import Foundation
import Testing
@testable import VaultCrypto
@testable import VaultStorage

@Suite("VaultStorage SQLite WAL & Zero-Plaintext Tests")
struct VaultStorageTests {

    @Test("Ciclo completo, 0% fuga de texto plano en disco, permisos 0600 y backup atómico")
    func fullLifecycleZeroPlaintextLeakageAndBackup() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ownvault-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let vaultURL = tempDir.appendingPathComponent("test.ownvault")
        let store = try EncryptedSQLiteStore(fileURL: vaultURL)

        let created = try VaultEnvelope.createVault(
            masterPassword: "SuperStrongMasterPass!2026",
            parameters: .fastForTesting,
            includeRecoveryKey: true
        )
        defer { created.dek.wipe() }

        try await store.saveHeader(created.header)

        var expectedIDs: [UUID] = []
        for i in 0..<100 {
            let record = VaultRecord(
                payload: VaultItemPayload(
                    title: "ServicioSecreto-\(i)",
                    category: i % 2 == 0 ? .login : .apiKey,
                    username: "usuario_\(i)@privado.local",
                    password: "ClaveUltraSecreta_\(i)_XYZ",
                    url: "https://interno-\(i).local",
                    notes: "Nota confidencial número \(i)",
                    totpSecret: "JBSWY3DPEHPK3PXP",
                    isFavorite: i == 0,
                    tags: ["produccion", "mac"]
                )
            )
            expectedIDs.append(record.id)
            try await store.upsertItem(record, dek: created.dek)
        }

        let backupURL = try await VaultBackupManager.performRotatingBackup(
            store: store,
            vaultURL: vaultURL,
            maxBackups: 5
        )
        #expect(FileManager.default.fileExists(atPath: backupURL.path))

        let attrs = try FileManager.default.attributesOfItem(atPath: vaultURL.path)
        let posixPerms = (attrs[.posixPermissions] as? NSNumber)?.intValue
        #expect(posixPerms == 0o600)

        await store.close()

        let rawFileData = try Data(contentsOf: vaultURL)
        let forbiddenStrings = [
            "ServicioSecreto-0",
            "usuario_0@privado.local",
            "ClaveUltraSecreta_0_XYZ",
            "Nota confidencial",
            "JBSWY3DPEHPK3PXP"
        ]
        for secret in forbiddenStrings {
            #expect(rawFileData.range(of: Data(secret.utf8)) == nil)
        }

        let reopenedBackup = try EncryptedSQLiteStore(fileURL: backupURL)
        let header = try await reopenedBackup.loadHeader()
        let dek2 = try VaultEnvelope.unwrapDEK(masterPassword: "SuperStrongMasterPass!2026", header: header)
        defer { dek2.wipe() }

        let allItems = try await reopenedBackup.fetchAllItems(dek: dek2)
        #expect(allItems.count == 100)

        let firstRecord = try await reopenedBackup.fetchItem(id: expectedIDs[0], dek: dek2)
        #expect(firstRecord?.payload.title == "ServicioSecreto-0")
        #expect(firstRecord?.payload.password == "ClaveUltraSecreta_0_XYZ")
        #expect(firstRecord?.payload.isFavorite == true)

        try await reopenedBackup.deleteItem(id: expectedIDs[0])
        let afterDelete = try await reopenedBackup.fetchAllSummaries(dek: dek2)
        #expect(afterDelete.count == 99)
    }
}
