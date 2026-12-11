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
            return "No se pudo abrir el archivo de bóveda local: \(msg)"
        case .statementFailed(let msg):
            return "Error en operación SQLite local: \(msg)"
        case .vaultNotInitialized:
            return "El archivo de bóveda todavía no está inicializado."
        case .headerCorrupted:
            return "La cabecera criptográfica de la bóveda está dañada."
        case .backupFailed(let msg):
            return "No se pudo crear la copia de seguridad local: \(msg)"
        case .invalidUUID(let raw):
            return "Identificador de registro inválido en base de datos: \(raw)"
        }
    }
}
