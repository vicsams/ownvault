import Foundation
import Testing
@testable import VaultCrypto

@Suite("VaultCrypto Security & RFC Tests")
struct VaultCryptoTests {

    @Test("Argon2id es determinista y sensible al salt")
    func argon2idDeterminismAndSaltSensitivity() throws {
        let salt1 = Data(repeating: 0x11, count: 32)
        let salt2 = Data(repeating: 0x22, count: 32)

        let k1 = try Argon2KDF.deriveKey(password: "CorrectHorseBatteryStaple!", salt: salt1, parameters: .fastForTesting)
        let k2 = try Argon2KDF.deriveKey(password: "CorrectHorseBatteryStaple!", salt: salt1, parameters: .fastForTesting)
        let k3 = try Argon2KDF.deriveKey(password: "CorrectHorseBatteryStaple!", salt: salt2, parameters: .fastForTesting)
        defer { k1.wipe(); k2.wipe(); k3.wipe() }

        let d1 = k1.withUnsafeBytes { Data($0) }
        let d2 = k2.withUnsafeBytes { Data($0) }
        let d3 = k3.withUnsafeBytes { Data($0) }

        #expect(d1.count == 32)
        #expect(d1 == d2)
        #expect(d1 != d3)
    }

    @Test("SecureBuffer borra memoria deterministamente con wipe()")
    func secureBufferWipeMarksZeroed() throws {
        let buf = try SecureBuffer.random(count: 32)
        #expect(!buf.isZeroed)
        let rawBytes = buf.withUnsafeBytes { Data($0) }
        #expect(rawBytes.count == 32)
        #expect(rawBytes != Data(repeating: 0, count: 32))

        buf.wipe()
        #expect(buf.isZeroed)
    }

    @Test("Envelope Encryption: crear, abrir, recuperar y cambiar contraseña maestra")
    func envelopeCreateUnlockRecoveryAndPasswordChange() throws {
        let created = try VaultEnvelope.createVault(
            masterPassword: "MiFraseMaestraMuySegura#2026",
            parameters: .fastForTesting,
            includeRecoveryKey: true
        )
        defer { created.dek.wipe() }

        let recoveryKey = try #require(created.recoveryKey)
        #expect(recoveryKey.hasPrefix("OV-"))

        let itemID = UUID()
        let secretPayload = Data("{\"password\":\"S3cr3t!\"}".utf8)
        let sealed = try VaultEnvelope.sealItem(plaintext: secretPayload, itemID: itemID, dek: created.dek)

        // Contraseña correcta abre la DEK y descifra el ítem
        let unlockedDEK = try VaultEnvelope.unwrapDEK(masterPassword: "MiFraseMaestraMuySegura#2026", header: created.header)
        defer { unlockedDEK.wipe() }
        let opened = try VaultEnvelope.openItem(combinedCiphertext: sealed, itemID: itemID, dek: unlockedDEK)
        #expect(opened == secretPayload)

        // Contraseña incorrecta debe fallar
        #expect(throws: CryptoError.invalidMasterPassword) {
            _ = try VaultEnvelope.unwrapDEK(masterPassword: "ClaveIncorrecta", header: created.header)
        }

        // Clave de recuperación abre la misma DEK
        let recoveredDEK = try VaultEnvelope.unwrapDEK(recoveryKey: recoveryKey, header: created.header)
        defer { recoveredDEK.wipe() }
        let openedViaRecovery = try VaultEnvelope.openItem(combinedCiphertext: sealed, itemID: itemID, dek: recoveredDEK)
        #expect(openedViaRecovery == secretPayload)

        // Cambio instantáneo de contraseña maestra sin re-cifrar registros
        let newHeader = try VaultEnvelope.changeMasterPassword(
            currentDEK: unlockedDEK,
            newMasterPassword: "NuevaFraseMaestra!2027",
            existingHeader: created.header
        )
        #expect(throws: CryptoError.invalidMasterPassword) {
            _ = try VaultEnvelope.unwrapDEK(masterPassword: "MiFraseMaestraMuySegura#2026", header: newHeader)
        }
        let newDEK = try VaultEnvelope.unwrapDEK(masterPassword: "NuevaFraseMaestra!2027", header: newHeader)
        defer { newDEK.wipe() }
        #expect(try VaultEnvelope.openItem(combinedCiphertext: sealed, itemID: itemID, dek: newDEK) == secretPayload)
    }

    @Test("AAD impide ciphertext swapping y manipulación de 1 bit en AES-256-GCM")
    func aadPreventsCiphertextSwappingAndTampering() throws {
        let dek = try SecureBuffer.random(count: 32)
        defer { dek.wipe() }

        let idA = UUID()
        let idB = UUID()
        let plaintext = Data("top-secret-token".utf8)

        var sealed = try VaultEnvelope.sealItem(plaintext: plaintext, itemID: idA, dek: dek)

        #expect(throws: CryptoError.decryptionFailed) {
            _ = try VaultEnvelope.openItem(combinedCiphertext: sealed, itemID: idB, dek: dek)
        }

        sealed[sealed.count - 1] ^= 0x01
        #expect(throws: CryptoError.decryptionFailed) {
            _ = try VaultEnvelope.openItem(combinedCiphertext: sealed, itemID: idA, dek: dek)
        }
    }

    @Test("Vectores oficiales RFC 6238 para 2FA TOTP y parseo de URI otpauth://")
    func rfc6238TOTPVectorsAndURI() throws {
        let sha1Secret = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
        let cfg = TOTPGenerator.Configuration(secretBase32: sha1Secret, digits: 8, period: 30, algorithm: .sha1)

        let snap59 = try TOTPGenerator.generate(config: cfg, at: Date(timeIntervalSince1970: 59))
        #expect(snap59.code == "94287082")
        #expect(snap59.secondsRemaining == 1)

        let snap1111111109 = try TOTPGenerator.generate(config: cfg, at: Date(timeIntervalSince1970: 1_111_111_109))
        #expect(snap1111111109.code == "07081804")

        let uri = "otpauth://totp/OwnVault:victor@example.com?secret=JBSWY3DPEHPK3PXP&issuer=OwnVault&digits=6&period=30"
        let parsed = try #require(TOTPGenerator.Configuration.parse(uri))
        #expect(parsed.secretBase32 == "JBSWY3DPEHPK3PXP")
        #expect(parsed.digits == 6)
        #expect(parsed.period == 30)
    }

    @Test("Generador CSPRNG respeta longitud, exclusión de ambiguos y passphrases")
    func passwordGeneratorOptionsAndPassphrase() throws {
        let opts = PasswordGenerator.CharacterOptions(
            length: 24,
            includeUppercase: true,
            includeLowercase: true,
            includeDigits: true,
            includeSymbols: false,
            excludeAmbiguous: true
        )
        let pwd = try PasswordGenerator.generatePassword(options: opts)
        #expect(pwd.count == 24)
        for ambiguous in ["0", "O", "1", "l", "I"] {
            #expect(!pwd.contains(ambiguous))
        }

        let phrase = try PasswordGenerator.generatePassphrase(
            options: .init(wordCount: 6, separator: "-", capitalize: true, appendNumber: true)
        )
        #expect(phrase.split(separator: "-").count == 6)
        #expect(PasswordGenerator.evaluateStrength(pwd).entropyBits > 90)
    }
}
