import Darwin
import Foundation
import SQLite3
import VaultCrypto

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

private final class SQLiteHandleBox: @unchecked Sendable {
    var pointer: OpaquePointer?
    init(_ pointer: OpaquePointer?) {
        self.pointer = pointer
    }
    func close() {
        if let pointer {
            sqlite3_close(pointer)
            self.pointer = nil
        }
    }
    deinit {
        close()
    }
}

/// Almacenamiento local transaccional sobre SQLite3 en modo WAL + `secure_delete = ON`.
/// Todos los datos de credenciales se almacenan cifrados individualmente con AES-256-GCM + AAD(UUID).
public actor EncryptedSQLiteStore {
    public let fileURL: URL
    private let handleBox: SQLiteHandleBox
    private var db: OpaquePointer? { handleBox.pointer }
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) throws {
        self.fileURL = fileURL
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()

        let parentDir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(fileURL.path, &handle, flags, nil) != SQLITE_OK {
            let msg = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Error desconocido"
            if let handle { sqlite3_close(handle) }
            throw StorageError.databaseOpenFailed(msg)
        }
        // Permisos estrictos solo lectura/escritura para el usuario actual (0600)
        _ = chmod(fileURL.path, 0o600)

        try Self.executePragmaAndSchema(on: handle)
        self.handleBox = SQLiteHandleBox(handle)
    }

    public static func defaultVaultURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport
            .appendingPathComponent("OwnVault", isDirectory: true)
            .appendingPathComponent("vault.ownvault")
    }

    public func hasHeader() throws -> Bool {
        let sql = "SELECT COUNT(*) FROM vault_header WHERE id = 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW else { return false }
        return sqlite3_column_int(stmt, 0) > 0
    }

    public func saveHeader(_ header: VaultHeader) throws {
        let encoded = try encoder.encode(header)
        let sql = """
        INSERT INTO vault_header (id, payload, updated_at)
        VALUES (1, ?, ?)
        ON CONFLICT(id) DO UPDATE SET payload = excluded.payload, updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        encoded.withUnsafeBytes { raw in
            _ = sqlite3_bind_blob(stmt, 1, raw.baseAddress, Int32(raw.count), sqliteTransient)
        }
        sqlite3_bind_double(stmt, 2, Date().timeIntervalSince1970)

        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
    }

    public func loadHeader() throws -> VaultHeader {
        let sql = "SELECT payload FROM vault_header WHERE id = 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        guard sqlite3_step(stmt) == SQLITE_ROW else {
            throw StorageError.vaultNotInitialized
        }

        guard let bytes = sqlite3_column_blob(stmt, 0) else {
            throw StorageError.headerCorrupted
        }
        let length = Int(sqlite3_column_bytes(stmt, 0))
        let data = Data(bytes: bytes, count: length)
        do {
            return try decoder.decode(VaultHeader.self, from: data)
        } catch {
            throw StorageError.headerCorrupted
        }
    }

    public func upsertItem(_ record: VaultRecord, dek: SecureBuffer) throws {
        let plaintext = try encoder.encode(record.payload)
        let ciphertext = try VaultEnvelope.sealItem(plaintext: plaintext, itemID: record.id, dek: dek)

        let sql = """
        INSERT INTO vault_items (id, created_at, updated_at, ciphertext)
        VALUES (?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            updated_at = excluded.updated_at,
            ciphertext = excluded.ciphertext;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, record.id.uuidString, -1, sqliteTransient)
        sqlite3_bind_double(stmt, 2, record.createdAt.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 3, record.updatedAt.timeIntervalSince1970)
        ciphertext.withUnsafeBytes { raw in
            _ = sqlite3_bind_blob(stmt, 4, raw.baseAddress, Int32(raw.count), sqliteTransient)
        }

        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
    }

    public func deleteItem(id: UUID) throws {
        let sql = "DELETE FROM vault_items WHERE id = ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, id.uuidString, -1, sqliteTransient)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
    }

    public func fetchItem(id: UUID, dek: SecureBuffer) throws -> VaultRecord? {
        let sql = "SELECT id, created_at, updated_at, ciphertext FROM vault_items WHERE id = ?;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_text(stmt, 1, id.uuidString, -1, sqliteTransient)
        guard sqlite3_step(stmt) == SQLITE_ROW else {
            return nil
        }
        return try decodeRow(stmt: stmt, dek: dek)
    }

    public func fetchAllSummaries(dek: SecureBuffer) throws -> [VaultItemSummary] {
        let records = try fetchAllItems(dek: dek)
        return records.map(\.summary)
    }

    public func fetchAllItems(dek: SecureBuffer) throws -> [VaultRecord] {
        let sql = "SELECT id, created_at, updated_at, ciphertext FROM vault_items ORDER BY updated_at DESC;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw StorageError.statementFailed(lastErrorMessage())
        }
        defer { sqlite3_finalize(stmt) }

        var records: [VaultRecord] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            records.append(try decodeRow(stmt: stmt, dek: dek))
        }
        return records
    }

    /// Crea una copia de seguridad local atómica y consistente mediante la API nativa SQLite Online Backup.
    public func createAtomicBackup(to destinationURL: URL) throws {
        let parentDir = destinationURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        var destDB: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE
        if sqlite3_open_v2(destinationURL.path, &destDB, flags, nil) != SQLITE_OK {
            let msg = destDB.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "Error al crear destino"
            if let destDB { sqlite3_close(destDB) }
            throw StorageError.backupFailed(msg)
        }
        defer {
            sqlite3_close(destDB)
            _ = chmod(destinationURL.path, 0o600)
        }

        guard let backup = sqlite3_backup_init(destDB, "main", db, "main") else {
            let msg = destDB.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "sqlite3_backup_init falló"
            throw StorageError.backupFailed(msg)
        }

        let stepResult = sqlite3_backup_step(backup, -1)
        let finishResult = sqlite3_backup_finish(backup)

        if stepResult != SQLITE_DONE || finishResult != SQLITE_OK {
            throw StorageError.backupFailed("Código SQLite step=\(stepResult), finish=\(finishResult)")
        }
    }

    public func close() {
        handleBox.close()
    }

    // MARK: - Private

    private func decodeRow(stmt: OpaquePointer?, dek: SecureBuffer) throws -> VaultRecord {
        guard let idCStr = sqlite3_column_text(stmt, 0) else {
            throw StorageError.invalidUUID("<nil>")
        }
        let idStr = String(cString: idCStr)
        guard let uuid = UUID(uuidString: idStr) else {
            throw StorageError.invalidUUID(idStr)
        }

        let createdAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 1))
        let updatedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 2))

        guard let blobPtr = sqlite3_column_blob(stmt, 3) else {
            throw CryptoError.decryptionFailed
        }
        let blobLen = Int(sqlite3_column_bytes(stmt, 3))
        let ciphertext = Data(bytes: blobPtr, count: blobLen)

        let plaintext = try VaultEnvelope.openItem(combinedCiphertext: ciphertext, itemID: uuid, dek: dek)
        let payload = try decoder.decode(VaultItemPayload.self, from: plaintext)
        return VaultRecord(id: uuid, createdAt: createdAt, updatedAt: updatedAt, payload: payload)
    }

    private static func executePragmaAndSchema(on db: OpaquePointer?) throws {
        let statements = [
            "PRAGMA journal_mode = WAL;",
            "PRAGMA synchronous = FULL;",
            "PRAGMA secure_delete = ON;",
            "PRAGMA foreign_keys = ON;",
            """
            CREATE TABLE IF NOT EXISTS vault_header (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                payload BLOB NOT NULL,
                updated_at REAL NOT NULL
            );
            """,
            """
            CREATE TABLE IF NOT EXISTS vault_items (
                id TEXT PRIMARY KEY,
                created_at REAL NOT NULL,
                updated_at REAL NOT NULL,
                ciphertext BLOB NOT NULL
            );
            """
        ]

        for sql in statements {
            var errMsg: UnsafeMutablePointer<CChar>?
            if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
                let message = errMsg.map { String(cString: $0) }
                    ?? db.flatMap { String(cString: sqlite3_errmsg($0)) }
                    ?? "Error desconocido"
                if let errMsg { sqlite3_free(errMsg) }
                throw StorageError.statementFailed(message)
            }
        }
    }

    private func lastErrorMessage() -> String {
        guard let db else { return "Base de datos cerrada" }
        return String(cString: sqlite3_errmsg(db))
    }
}
