# OwnVault

**OwnVault** is a **100% local, ultra-lightweight, open-source password manager for macOS**, designed with a custom crafted light interface and zero cloud dependencies.

> **Zero cloud. Zero telemetry. Zero third-party supply-chain bloat.**
> Your credentials stay encrypted solely on your Mac. The `.app` bundle runs under macOS App Sandbox with **no network permissions**.

## Features (v0.1)

- **Native Swift 6 Performance**: ~25–45 MB RAM footprint, `0.0%` idle CPU, ~3 MB `.app` bundle, instant launch.
- **Custom Crafted Light Interface**: Bespoke 3-pane light design system with pill navigation, elevated white detail cards, instant search (`⌘F`), and cohesive Menu Bar quick access.
- **Envelope Encryption Architecture**:
  - **Argon2id** key derivation (official PHC RFC 9106 C reference vendored locally, 64 MiB default).
  - **AES-256-GCM** hardware-accelerated authenticated encryption via Apple CryptoKit with per-record UUID **AAD** binding.
  - Separate **DEK** & **KEK** keys enabling instant master password changes + offline **Recovery Key** generation.
- **OS & Memory Hardening**:
  - `SecureBuffer` pinned in physical RAM (`mlock`) to prevent SSD swap leakage and deterministic zeroing (`memset_s`).
  - Concealed clipboard (`org.nspasteboard.ConcealedType` + `TransientType`) with 25-second `changeCount`-verified auto-clear.
  - Automatic vault lock on sleep, screen lock, user switch, or inactivity + optional screen capture protection (`NSWindow.SharingType.none`).
- **Hardware Biometrics**: Local-only **Touch ID** unlock (`kSecAttrSynchronizable = false`, never synced to iCloud).
- **Built-in Essentials**: CSPRNG password & passphrase generator with entropy bits, offline **2FA TOTP** (RFC 6238) live countdown ring, and rotating local encrypted SQLite WAL backups.

## Requirements

- macOS 14 (Sonoma) or newer (Apple Silicon or Intel).
- Swift 6.0+ (`xcode-select --install` is sufficient; full Xcode is optional).

## Install & Run

```bash
# 1. Build a drag-to-Applications DMG installer (dist/OwnVault-0.1.0.dmg)
./Scripts/build-dmg.sh
open dist/OwnVault-0.1.0.dmg

# 2. Or install directly into /Applications for instant Spotlight & Dock access
./Scripts/install.sh

# 3. Live-rebuild development loop (incremental rebuild on save, no reinstall needed)
./Scripts/dev-watch.sh

# 4. Run cryptographic & storage test suite
./Scripts/test.sh
```

## Architecture & Security Audit

- `Sources/CArgon2`: Official PHC Argon2id C implementation (RFC 9106).
- `Sources/VaultCrypto`: `SecureBuffer`, Argon2id KDF, AES-256-GCM Envelope Encryption, CSPRNG generator, RFC 6238 TOTP.
- `Sources/VaultStorage`: Transactional SQLite3 WAL store (`secure_delete = ON`, `0600` permissions) & atomic local backups.
- `Sources/VaultSystem`: Local Touch ID keystore, concealed clipboard guard, auto-lock monitor, process hardening.
- `Sources/OwnVaultApp`: Bespoke light-theme SwiftUI + AppKit interface and Menu Bar popover.

See [DOCS/CRYPTOGRAPHY.md](DOCS/CRYPTOGRAPHY.md) and [SECURITY.md](SECURITY.md).

## License

Dual-licensed under **MIT** ([LICENSE](LICENSE)) or **Apache-2.0** ([LICENSE-APACHE](LICENSE-APACHE)), at your option.
