import Foundation

public enum CryptoError: Error, LocalizedError, Sendable, Equatable {
    case allocationFailed
    case randomGenerationFailed(Int32)
    case kdfFailed(Int32)
    case invalidMasterPassword
    case invalidRecoveryKey
    case decryptionFailed
    case invalidTOTPSecret
    case invalidKeyLength

    public var errorDescription: String? {
        switch self {
        case .allocationFailed:
            return "No se pudo reservar memoria segura en RAM."
        case .randomGenerationFailed(let code):
            return "Error al obtener entropía criptográfica del sistema (código \(code))."
        case .kdfFailed(let code):
            return "Error al derivar la clave maestra con Argon2id (código \(code))."
        case .invalidMasterPassword:
            return "Contraseña maestra incorrecta o cabecera dañada."
        case .invalidRecoveryKey:
            return "Clave de recuperación inválida o no corresponde a esta bóveda."
        case .decryptionFailed:
            return "No se pudo autenticar o descifrar el registro (posible manipulación)."
        case .invalidTOTPSecret:
            return "La semilla 2FA (Base32) no es válida."
        case .invalidKeyLength:
            return "Longitud de clave criptográfica inválida."
        }
    }
}
