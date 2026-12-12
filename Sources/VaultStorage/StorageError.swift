import Foundation

public enum StorageError: Error, LocalizedError, Sendable {
    case databaseOpenFailed(String)
    case statementFailed(String)
    case vaultNotInitialized
    case headerCorrupted
    case backupFailed(String)
    case invalidUUID(String)

    public var errorDescription: String? {
        switch self {
        case .databaseOpenFailed(let msg):
            return "Could not open local vault file: \(msg)"
        case .statementFailed(let msg):
            return "Local SQLite operation failed: \(msg)"
        case .vaultNotInitialized:
            return "This vault file has not been initialized yet."
        case .headerCorrupted:
            return "The vault cryptographic header is corrupted."
        case .backupFailed(let msg):
            return "Could not create local encrypted backup: \(msg)"
        case .invalidUUID(let raw):
            return "Invalid record identifier in database: \(raw)"
        }
    }
}
