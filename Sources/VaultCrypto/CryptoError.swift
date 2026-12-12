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
            return "Unable to allocate protected memory in RAM."
        case .randomGenerationFailed(let code):
            return "Failed to read cryptographic entropy from macOS (code \(code))."
        case .kdfFailed(let code):
            return "Failed to derive master key using Argon2id (code \(code))."
        case .invalidMasterPassword:
            return "Incorrect master password or corrupted vault header."
        case .invalidRecoveryKey:
            return "Invalid recovery key or key does not match this vault."
        case .decryptionFailed:
            return "Unable to authenticate or decrypt record (possible tampering)."
        case .invalidTOTPSecret:
            return "Invalid 2FA Base32 secret."
        case .invalidKeyLength:
            return "Invalid cryptographic key length."
        }
    }
}
