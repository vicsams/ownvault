import CryptoKit
import Foundation

public struct VaultHeader: Codable, Sendable, Equatable {
    public static let currentFormatVersion = 1

    public let formatVersion: Int
    public let kdfMemoryKiB: UInt32
    public let kdfIterations: UInt32
    public let kdfParallelism: UInt32
    public let kdfSalt: Data
    public let wrappedDEK: Data
    public let recoverySalt: Data?
    public let recoveryWrappedDEK: Data?

    public var kdfParameters: Argon2KDF.Parameters {
        Argon2KDF.Parameters(
            memoryKiB: kdfMemoryKiB,
            iterations: kdfIterations,
            parallelism: kdfParallelism,
            outputLength: 32
        )
    }

    public init(
        formatVersion: Int = VaultHeader.currentFormatVersion,
        kdfMemoryKiB: UInt32,
        kdfIterations: UInt32,
        kdfParallelism: UInt32,
        kdfSalt: Data,
        wrappedDEK: Data,
        recoverySalt: Data?,
        recoveryWrappedDEK: Data?
    ) {
        self.formatVersion = formatVersion
        self.kdfMemoryKiB = kdfMemoryKiB
        self.kdfIterations = kdfIterations
        self.kdfParallelism = kdfParallelism
        self.kdfSalt = kdfSalt
        self.wrappedDEK = wrappedDEK
        self.recoverySalt = recoverySalt
        self.recoveryWrappedDEK = recoveryWrappedDEK
    }
}

/// Implementa Envelope Encryption (KEK via Argon2id -> DEK AES-256-GCM -> Items AES-256-GCM + AAD).
public enum VaultEnvelope {
    private static let masterDEKAAD = Data("ownvault:v1:dek:master".utf8)
    private static let recoveryDEKAAD = Data("ownvault:v1:dek:recovery".utf8)
    private static let recoveryHKDFInfo = Data("ownvault:v1:recovery-kek".utf8)

    public struct CreatedVault: Sendable {
        public let header: VaultHeader
        public let dek: SecureBuffer
        public let recoveryKey: String?
    }

    /// Crea una bóveda nueva generando una DEK aleatoria de 256 bits y envolviéndola con la Contraseña Maestra
    /// y opcionalmente con una Clave de Recuperación local.
    public static func createVault(
        masterPassword: String,
        parameters: Argon2KDF.Parameters = .standard,
        includeRecoveryKey: Bool = true
    ) throws -> CreatedVault {
        let dek = try SecureBuffer.random(count: 32)
        let kdfSalt = try SecureRandom.bytes(count: 32)
        let kek = try Argon2KDF.deriveKey(password: masterPassword, salt: kdfSalt, parameters: parameters)
        defer { kek.wipe() }

        let wrappedDEK = try wrapDEK(dek: dek, using: kek, aad: masterDEKAAD)

        var recoverySalt: Data?
        var recoveryWrappedDEK: Data?
        var formattedRecoveryKey: String?

        if includeRecoveryKey {
            let rawRecovery = try SecureBuffer.random(count: 32)
            defer { rawRecovery.wipe() }
            let rSalt = try SecureRandom.bytes(count: 32)
            let rkek = deriveRecoveryKEK(recoveryBytes: rawRecovery, salt: rSalt)
            defer { rkek.wipe() }

            recoverySalt = rSalt
            recoveryWrappedDEK = try wrapDEK(dek: dek, using: rkek, aad: recoveryDEKAAD)
            formattedRecoveryKey = formatRecoveryKey(rawRecovery)
        }

        let header = VaultHeader(
            kdfMemoryKiB: parameters.memoryKiB,
            kdfIterations: parameters.iterations,
            kdfParallelism: parameters.parallelism,
            kdfSalt: kdfSalt,
            wrappedDEK: wrappedDEK,
            recoverySalt: recoverySalt,
            recoveryWrappedDEK: recoveryWrappedDEK
        )

        return CreatedVault(header: header, dek: dek, recoveryKey: formattedRecoveryKey)
    }

    /// Desenvuelve la DEK utilizando la Contraseña Maestra.
    public static func unwrapDEK(
        masterPassword: String,
        header: VaultHeader
    ) throws -> SecureBuffer {
        let kek = try Argon2KDF.deriveKey(
            password: masterPassword,
            salt: header.kdfSalt,
            parameters: header.kdfParameters
        )
        defer { kek.wipe() }

        do {
            return try unwrapDEK(wrapped: header.wrappedDEK, using: kek, aad: masterDEKAAD)
        } catch {
            throw CryptoError.invalidMasterPassword
        }
    }

    /// Desenvuelve la DEK utilizando la Clave de Recuperación local.
    public static func unwrapDEK(
        recoveryKey: String,
        header: VaultHeader
    ) throws -> SecureBuffer {
        guard let recoverySalt = header.recoverySalt,
              let recoveryWrapped = header.recoveryWrappedDEK,
              let rawRecovery = try? decodeRecoveryKey(recoveryKey)
        else {
            throw CryptoError.invalidRecoveryKey
        }
        defer { rawRecovery.wipe() }

        let rkek = deriveRecoveryKEK(recoveryBytes: rawRecovery, salt: recoverySalt)
        defer { rkek.wipe() }

        do {
            return try unwrapDEK(wrapped: recoveryWrapped, using: rkek, aad: recoveryDEKAAD)
        } catch {
            throw CryptoError.invalidRecoveryKey
        }
    }

    /// Cambia la contraseña maestra instantáneamente re-envolviendo solo la DEK de 32 bytes.
    public static func changeMasterPassword(
        currentDEK: SecureBuffer,
        newMasterPassword: String,
        existingHeader: VaultHeader,
        parameters: Argon2KDF.Parameters? = nil
    ) throws -> VaultHeader {
        let params = parameters ?? existingHeader.kdfParameters
        let newSalt = try SecureRandom.bytes(count: 32)
        let newKEK = try Argon2KDF.deriveKey(password: newMasterPassword, salt: newSalt, parameters: params)
        defer { newKEK.wipe() }

        let newWrappedDEK = try wrapDEK(dek: currentDEK, using: newKEK, aad: masterDEKAAD)

        return VaultHeader(
            formatVersion: existingHeader.formatVersion,
            kdfMemoryKiB: params.memoryKiB,
            kdfIterations: params.iterations,
            kdfParallelism: params.parallelism,
            kdfSalt: newSalt,
            wrappedDEK: newWrappedDEK,
            recoverySalt: existingHeader.recoverySalt,
            recoveryWrappedDEK: existingHeader.recoveryWrappedDEK
        )
    }

    /// Cifra un registro individual con AES-256-GCM vinculando su UUID como AAD.
    public static func sealItem(
        plaintext: Data,
        itemID: UUID,
        dek: SecureBuffer
    ) throws -> Data {
        let key = dek.toSymmetricKey()
        let nonce = AES.GCM.Nonce()
        let aad = itemAAD(for: itemID)
        let sealed = try AES.GCM.seal(plaintext, using: key, nonce: nonce, authenticating: aad)
        guard let combined = sealed.combined else {
            throw CryptoError.decryptionFailed
        }
        return combined
    }

    /// Descifra y autentica un registro individual verificando su UUID como AAD.
    public static func openItem(
        combinedCiphertext: Data,
        itemID: UUID,
        dek: SecureBuffer
    ) throws -> Data {
        let key = dek.toSymmetricKey()
        let aad = itemAAD(for: itemID)
        do {
            let box = try AES.GCM.SealedBox(combined: combinedCiphertext)
            return try AES.GCM.open(box, using: key, authenticating: aad)
        } catch {
            throw CryptoError.decryptionFailed
        }
    }

    // MARK: - Helpers

    private static func itemAAD(for itemID: UUID) -> Data {
        Data("ownvault:v1:item:\(itemID.uuidString)".utf8)
    }

    private static func wrapDEK(dek: SecureBuffer, using kek: SecureBuffer, aad: Data) throws -> Data {
        let symmetricKEK = kek.toSymmetricKey()
        let nonce = AES.GCM.Nonce()
        let sealed = try dek.withUnsafeBytes { rawDEK in
            try AES.GCM.seal(rawDEK, using: symmetricKEK, nonce: nonce, authenticating: aad)
        }
        guard let combined = sealed.combined else {
            throw CryptoError.decryptionFailed
        }
        return combined
    }

    private static func unwrapDEK(wrapped: Data, using kek: SecureBuffer, aad: Data) throws -> SecureBuffer {
        let symmetricKEK = kek.toSymmetricKey()
        let box = try AES.GCM.SealedBox(combined: wrapped)
        let plaintextDEK = try AES.GCM.open(box, using: symmetricKEK, authenticating: aad)
        guard plaintextDEK.count == 32 else {
            throw CryptoError.invalidKeyLength
        }
        return try SecureBuffer(data: plaintextDEK)
    }

    private static func deriveRecoveryKEK(recoveryBytes: SecureBuffer, salt: Data) -> SecureBuffer {
        let inputKey = recoveryBytes.toSymmetricKey()
        let derived = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: inputKey,
            salt: salt,
            info: recoveryHKDFInfo,
            outputByteCount: 32
        )
        return derived.withUnsafeBytes { raw in
            try! SecureBuffer(bytes: raw)
        }
    }

    private static func formatRecoveryKey(_ buffer: SecureBuffer) -> String {
        let rawBase32 = buffer.withUnsafeBytes { raw in
            Base32Codec.encode(Data(raw))
        }
        // Divide en grupos de 4 caracteres separados por guiones: OV-XXXX-XXXX-...
        let chunks = stride(from: 0, to: rawBase32.count, by: 4).map { idx -> String in
            let start = rawBase32.index(rawBase32.startIndex, offsetBy: idx)
            let end = rawBase32.index(start, offsetBy: min(4, rawBase32.count - idx))
            return String(rawBase32[start..<end])
        }
        return "OV-" + chunks.joined(separator: "-")
    }

    private static func decodeRecoveryKey(_ formatted: String) throws -> SecureBuffer {
        var cleaned = formatted
            .uppercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
        if cleaned.hasPrefix("OV") {
            cleaned.removeFirst(2)
        }
        let decoded = try Base32Codec.decode(cleaned)
        guard decoded.count == 32 else {
            throw CryptoError.invalidRecoveryKey
        }
        return try SecureBuffer(data: decoded)
    }
}
