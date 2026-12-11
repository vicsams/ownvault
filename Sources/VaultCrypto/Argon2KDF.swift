import CArgon2
import Darwin
import Foundation

/// Derivación de clave resistente a GPU/ASIC mediante Argon2id (RFC 9106).
public enum Argon2KDF {
    public struct Parameters: Codable, Sendable, Equatable {
        public let memoryKiB: UInt32
        public let iterations: UInt32
        public let parallelism: UInt32
        public let outputLength: Int

        public init(
            memoryKiB: UInt32 = 65_536, // 64 MiB (OWASP recommended minimum)
            iterations: UInt32 = 3,
            parallelism: UInt32 = 4,
            outputLength: Int = 32
        ) {
            self.memoryKiB = memoryKiB
            self.iterations = iterations
            self.parallelism = parallelism
            self.outputLength = outputLength
        }

        public static let standard = Parameters()
        public static let fastForTesting = Parameters(
            memoryKiB: 4_096,
            iterations: 2,
            parallelism: 1,
            outputLength: 32
        )
    }

    public static func deriveKey(
        password: String,
        salt: Data,
        parameters: Parameters = .standard
    ) throws -> SecureBuffer {
        var passwordBytes = Array(password.utf8)
        defer {
            if !passwordBytes.isEmpty {
                passwordBytes.withUnsafeMutableBytes { raw in
                    if let base = raw.baseAddress {
                        _ = memset_s(base, raw.count, 0, raw.count)
                    }
                }
            }
        }
        return try deriveKey(passwordBytes: passwordBytes, salt: salt, parameters: parameters)
    }

    public static func deriveKey(
        passwordBytes: [UInt8],
        salt: Data,
        parameters: Parameters = .standard
    ) throws -> SecureBuffer {
        let output = try SecureBuffer(count: parameters.outputLength)

        let result: Int32 = passwordBytes.withUnsafeBytes { pwdRaw in
            salt.withUnsafeBytes { saltRaw in
                output.withUnsafeMutableBytes { outRaw in
                    argon2id_hash_raw(
                        parameters.iterations,
                        parameters.memoryKiB,
                        parameters.parallelism,
                        pwdRaw.baseAddress,
                        pwdRaw.count,
                        saltRaw.baseAddress,
                        saltRaw.count,
                        outRaw.baseAddress,
                        outRaw.count
                    )
                }
            }
        }

        if result != Int32(ARGON2_OK.rawValue) {
            output.wipe()
            throw CryptoError.kdfFailed(result)
        }
        return output
    }
}
