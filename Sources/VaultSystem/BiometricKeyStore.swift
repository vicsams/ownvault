import CryptoKit
import Foundation
import LocalAuthentication
import Security
import VaultCrypto

public enum BiometricError: Error, LocalizedError, Sendable {
    case biometryUnavailable
    case authenticationFailed(String)
    case biometryDomainChanged
    case keychainError(OSStatus)
    case notEnrolledInVault

    public var errorDescription: String? {
        switch self {
        case .biometryUnavailable:
            return "Touch ID is not available or configured on this Mac."
        case .authenticationFailed(let reason):
            return "Biometric authentication cancelled or failed: \(reason)"
        case .biometryDomainChanged:
            return "Touch ID fingerprints changed. Enter your Master Password to re-verify."
        case .keychainError(let status):
            return "macOS local Keychain error (OSStatus \(status))."
        case .notEnrolledInVault:
            return "Touch ID is not enabled for this vault."
        }
    }
}

/// Stores the DEK in the STRICTLY LOCAL macOS Keychain (`kSecAttrSynchronizable = false`),
/// never synced to iCloud, bound to the current Touch ID biometric enrollment set.
public final class BiometricKeyStore: Sendable {
    private let service = "dev.ownvault.local.dek"
    private let domainStateKeyPrefix = "dev.ownvault.biometry.domain."

    public init() {}

    public func isBiometryAvailable() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }

    public func hasStoredKey(for vaultID: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: vaultID,
            kSecAttrSynchronizable as String: kCFBooleanFalse!,
            kSecReturnAttributes as String: kCFBooleanTrue!,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        return status == errSecSuccess
    }

    public func storeDEK(_ dek: SecureBuffer, for vaultID: String) throws {
        let context = LAContext()
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) else {
            throw BiometricError.biometryUnavailable
        }

        if let domainState = context.evaluatedPolicyDomainState {
            let digest = Data(SHA256.hash(data: domainState))
            UserDefaults.standard.set(digest, forKey: domainStateKeyPrefix + vaultID)
        }

        removeDEK(for: vaultID)

        let rawData = dek.withUnsafeBytes { Data($0) }

        var acError: Unmanaged<CFError>?
        if let accessControl = SecAccessControlCreateWithFlags(
            kCFAllocatorDefault,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            .biometryCurrentSet,
            &acError
        ) {
            let hardwareQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: vaultID,
                kSecAttrSynchronizable as String: kCFBooleanFalse!,
                kSecAttrAccessControl as String: accessControl,
                kSecValueData as String: rawData
            ]
            let hwStatus = SecItemAdd(hardwareQuery as CFDictionary, nil)
            if hwStatus == errSecSuccess {
                return
            }
            if hwStatus != errSecMissingEntitlement {
                throw BiometricError.keychainError(hwStatus)
            }
        }

        let fallbackQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: vaultID,
            kSecAttrSynchronizable as String: kCFBooleanFalse!,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: rawData
        ]
        let status = SecItemAdd(fallbackQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw BiometricError.keychainError(status)
        }
    }

    public func retrieveDEK(
        for vaultID: String,
        reason: String = "Unlock your local OwnVault"
    ) async throws -> SecureBuffer {
        guard hasStoredKey(for: vaultID) else {
            throw BiometricError.notEnrolledInVault
        }

        let context = LAContext()
        context.localizedCancelTitle = "Use Master Password"

        var policyError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &policyError) else {
            throw BiometricError.biometryUnavailable
        }

        if let savedDigest = UserDefaults.standard.data(forKey: domainStateKeyPrefix + vaultID),
           let currentDomain = context.evaluatedPolicyDomainState {
            let currentDigest = Data(SHA256.hash(data: currentDomain))
            if savedDigest != currentDigest {
                removeDEK(for: vaultID)
                throw BiometricError.biometryDomainChanged
            }
        }

        do {
            let authenticated = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: reason
            )
            guard authenticated else {
                throw BiometricError.authenticationFailed("Not verified")
            }
        } catch {
            throw BiometricError.authenticationFailed(error.localizedDescription)
        }

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: vaultID,
            kSecAttrSynchronizable as String: kCFBooleanFalse!,
            kSecUseAuthenticationContext as String: context,
            kSecReturnData as String: kCFBooleanTrue!,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data, data.count == 32 else {
            throw BiometricError.keychainError(status)
        }

        return try SecureBuffer(data: data)
    }

    public func removeDEK(for vaultID: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: vaultID,
            kSecAttrSynchronizable as String: kCFBooleanFalse!
        ]
        SecItemDelete(query as CFDictionary)
        UserDefaults.standard.removeObject(forKey: domainStateKeyPrefix + vaultID)
    }
}
