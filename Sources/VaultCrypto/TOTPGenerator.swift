import CryptoKit
import Foundation

/// Codificador/decodificador Base32 conforme a RFC 4648 (sin padding obligatorio).
public enum Base32Codec {
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")

    public static func encode(_ data: Data) -> String {
        var result = ""
        var buffer: UInt32 = 0
        var bitsLeft = 0

        for byte in data {
            buffer = (buffer << 8) | UInt32(byte)
            bitsLeft += 8
            while bitsLeft >= 5 {
                let index = Int((buffer >> (bitsLeft - 5)) & 0x1F)
                result.append(alphabet[index])
                bitsLeft -= 5
            }
        }

        if bitsLeft > 0 {
            let index = Int((buffer << (5 - bitsLeft)) & 0x1F)
            result.append(alphabet[index])
        }
        return result
    }

    public static func decode(_ input: String) throws -> Data {
        let normalized = input
            .uppercased()
            .filter { $0 != " " && $0 != "-" && $0 != "=" }

        guard !normalized.isEmpty else {
            throw CryptoError.invalidTOTPSecret
        }

        var output = Data()
        var buffer: UInt32 = 0
        var bitsLeft = 0

        for char in normalized {
            let val: UInt32
            switch char {
            case "A"..."Z":
                val = UInt32(char.asciiValue! - Character("A").asciiValue!)
            case "2"..."7":
                val = UInt32(char.asciiValue! - Character("2").asciiValue!) + 26
            default:
                throw CryptoError.invalidTOTPSecret
            }

            buffer = (buffer << 5) | val
            bitsLeft += 5
            if bitsLeft >= 8 {
                output.append(UInt8((buffer >> (bitsLeft - 8)) & 0xFF))
                bitsLeft -= 8
            }
        }
        return output
    }
}

/// Generador 2FA TOTP 100% offline conforme a RFC 6238 / RFC 4226.
public enum TOTPGenerator {
    public enum Algorithm: String, Codable, Sendable, CaseIterable {
        case sha1 = "SHA1"
        case sha256 = "SHA256"
        case sha512 = "SHA512"
    }

    public struct Configuration: Codable, Sendable, Equatable {
        public let secretBase32: String
        public let digits: Int
        public let period: Int
        public let algorithm: Algorithm

        public init(
            secretBase32: String,
            digits: Int = 6,
            period: Int = 30,
            algorithm: Algorithm = .sha1
        ) {
            self.secretBase32 = secretBase32
            self.digits = digits
            self.period = period
            self.algorithm = algorithm
        }

        /// Permite pegar directamente tanto una semilla Base32 como una URI `otpauth://totp/...`.
        public static func parse(_ rawInput: String) -> Configuration? {
            let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }

            if trimmed.lowercased().hasPrefix("otpauth://"),
               let components = URLComponents(string: trimmed),
               let queryItems = components.queryItems {
                guard let secret = queryItems.first(where: { $0.name.lowercased() == "secret" })?.value,
                      !secret.isEmpty else {
                    return nil
                }
                let digits = queryItems.first(where: { $0.name.lowercased() == "digits" })
                    .flatMap { $0.value.flatMap(Int.init) } ?? 6
                let period = queryItems.first(where: { $0.name.lowercased() == "period" })
                    .flatMap { $0.value.flatMap(Int.init) } ?? 30
                let algoStr = queryItems.first(where: { $0.name.lowercased() == "algorithm" })?
                    .value?.uppercased() ?? "SHA1"
                let algo = Algorithm(rawValue: algoStr) ?? .sha1
                return Configuration(secretBase32: secret, digits: digits, period: period, algorithm: algo)
            }

            return Configuration(secretBase32: trimmed)
        }
    }

    public struct CodeSnapshot: Sendable, Equatable {
        public let code: String
        public let secondsRemaining: Int
        public let period: Int

        public var formattedCode: String {
            if code.count == 6 {
                return "\(code.prefix(3)) \(code.suffix(3))"
            } else if code.count == 8 {
                return "\(code.prefix(4)) \(code.suffix(4))"
            }
            return code
        }
    }

    public static func generate(
        config: Configuration,
        at date: Date = Date()
    ) throws -> CodeSnapshot {
        let keyData = try Base32Codec.decode(config.secretBase32)
        let period = max(config.period, 1)
        let unixSeconds = Int(floor(date.timeIntervalSince1970))
        let counter = UInt64(max(unixSeconds, 0) / period)
        let remaining = period - (max(unixSeconds, 0) % period)

        var bigEndianCounter = counter.bigEndian
        let counterData = withUnsafeBytes(of: &bigEndianCounter) { Data($0) }
        let key = SymmetricKey(data: keyData)

        let macBytes: [UInt8]
        switch config.algorithm {
        case .sha1:
            macBytes = Array(HMAC<Insecure.SHA1>.authenticationCode(for: counterData, using: key))
        case .sha256:
            macBytes = Array(HMAC<SHA256>.authenticationCode(for: counterData, using: key))
        case .sha512:
            macBytes = Array(HMAC<SHA512>.authenticationCode(for: counterData, using: key))
        }

        let offset = Int(macBytes[macBytes.count - 1] & 0x0F)
        let truncated =
            (UInt32(macBytes[offset] & 0x7F) << 24) |
            (UInt32(macBytes[offset + 1]) << 16) |
            (UInt32(macBytes[offset + 2]) << 8) |
            UInt32(macBytes[offset + 3])

        let digits = min(max(config.digits, 6), 8)
        let modulo: UInt32 = digits == 8 ? 100_000_000 : (digits == 7 ? 10_000_000 : 1_000_000)
        let codeNumber = truncated % modulo
        let code = String(format: "%0\(digits)u", codeNumber)

        return CodeSnapshot(code: code, secondsRemaining: remaining, period: period)
    }
}
