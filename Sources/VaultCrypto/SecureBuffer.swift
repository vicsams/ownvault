import CryptoKit
import Darwin
import Foundation
import Security

/// Contenedor de memoria sensible bloqueada en RAM física (`mlock`)
/// con limpieza determinista garantizada mediante `memset_s`.
public final class SecureBuffer: @unchecked Sendable {
    private let pointer: UnsafeMutableRawPointer
    public let count: Int
    private let lock = NSLock()
    private var isWiped = false

    public init(count: Int) throws {
        guard count > 0 else { throw CryptoError.allocationFailed }
        guard let ptr = malloc(count) else {
            throw CryptoError.allocationFailed
        }
        self.pointer = ptr
        self.count = count
        _ = memset_s(ptr, count, 0, count)
        _ = mlock(ptr, count)
    }

    public convenience init(bytes: UnsafeRawBufferPointer) throws {
        try self.init(count: max(bytes.count, 1))
        if let base = bytes.baseAddress, bytes.count > 0 {
            memcpy(self.pointer, base, bytes.count)
        }
    }

    public convenience init(data: Data) throws {
        try self.init(count: max(data.count, 1))
        data.withUnsafeBytes { raw in
            if let base = raw.baseAddress, raw.count > 0 {
                memcpy(self.pointer, base, raw.count)
            }
        }
    }

    public static func random(count: Int) throws -> SecureBuffer {
        let buffer = try SecureBuffer(count: count)
        let status = SecRandomCopyBytes(kSecRandomDefault, count, buffer.pointer)
        if status != errSecSuccess {
            buffer.wipe()
            throw CryptoError.randomGenerationFailed(status)
        }
        return buffer
    }

    public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        lock.lock()
        defer { lock.unlock() }
        precondition(!isWiped, "SecureBuffer ya ha sido borrado de memoria.")
        return try body(UnsafeRawBufferPointer(start: pointer, count: count))
    }

    public func withUnsafeMutableBytes<R>(_ body: (UnsafeMutableRawBufferPointer) throws -> R) rethrows -> R {
        lock.lock()
        defer { lock.unlock() }
        precondition(!isWiped, "SecureBuffer ya ha sido borrado de memoria.")
        return try body(UnsafeMutableRawBufferPointer(start: pointer, count: count))
    }

    public func toSymmetricKey() -> SymmetricKey {
        withUnsafeBytes { raw in
            SymmetricKey(data: raw)
        }
    }

    public func clone() throws -> SecureBuffer {
        try withUnsafeBytes { raw in
            try SecureBuffer(bytes: raw)
        }
    }

    public var isZeroed: Bool {
        lock.lock()
        defer { lock.unlock() }
        return isWiped
    }

    /// Sobrescribe la memoria con ceros mediante `memset_s` (no optimizable por el compilador)
    /// y desbloquea la página con `munlock`.
    public func wipe() {
        lock.lock()
        defer { lock.unlock() }
        guard !isWiped else { return }
        _ = memset_s(pointer, count, 0, count)
        _ = munlock(pointer, count)
        isWiped = true
    }

    deinit {
        wipe()
        free(pointer)
    }
}

public enum SecureRandom {
    public static func bytes(count: Int) throws -> Data {
        var data = Data(count: count)
        let status = data.withUnsafeMutableBytes { raw -> OSStatus in
            guard let base = raw.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, count, base)
        }
        guard status == errSecSuccess else {
            throw CryptoError.randomGenerationFailed(status)
        }
        return data
    }

    /// Genera un entero uniforme en `0 ..< upperBound` usando rejection sampling (sin sesgo modular).
    public static func uniformInt(upperBound: Int) throws -> Int {
        precondition(upperBound > 0)
        if upperBound == 1 { return 0 }
        let bound = UInt64(upperBound)
        let threshold = UInt64.max - (UInt64.max % bound)
        while true {
            var value: UInt64 = 0
            let status = withUnsafeMutableBytes(of: &value) { raw in
                SecRandomCopyBytes(kSecRandomDefault, MemoryLayout<UInt64>.size, raw.baseAddress!)
            }
            guard status == errSecSuccess else {
                throw CryptoError.randomGenerationFailed(status)
            }
            if value < threshold {
                return Int(value % bound)
            }
        }
    }
}
