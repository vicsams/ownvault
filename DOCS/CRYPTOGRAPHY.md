# Especificación Criptográfica de OwnVault (v1)

Este documento describe exactamente cómo **OwnVault** protege las credenciales en disco y en memoria, con el objetivo de facilitar auditorías independientes.

## 1. Filosofía: Envelope Encryption (Doble Clave)

OwnVault **nunca** almacena la Contraseña Maestra ni un hash directo de verificación de la misma.

1. Al crear una bóveda se genera una **DEK (*Data Encryption Key*)** criptográficamente aleatoria de 256 bits mediante `SecRandomCopyBytes`.
2. Se genera un **Salt** aleatorio de 256 bits (32 bytes) único para la bóveda.
3. A partir de la Contraseña Maestra (normalizada a UTF-8) y el Salt, se deriva una **KEK (*Key Encryption Key*)** de 256 bits mediante **Argon2id** (RFC 9106):
   - Memoria por defecto: `65536 KiB` (64 MiB)
   - Iteraciones por defecto: `3`
   - Paralelismo por defecto: `4`
   - Longitud de salida: `32 bytes`
4. La `DEK` se cifra (envuelve) con la `KEK` utilizando **AES-256-GCM**:
   - Nonce aleatorio de 96 bits (`12 bytes`).
   - AAD (*Additional Authenticated Data*): `"ownvault:v1:dek:master"`.
   - Salida almacenada en `vault_header`: `nonce (12B) || ciphertext (32B) || tag (16B)`.
5. La `KEK` se borra inmediatamente de memoria (`memset_s`) tras envolver o desenvolver la `DEK`.

## 2. Clave de Recuperación Local (Recovery Key)

Opcionalmente, al crear la bóveda se genera una **Recovery Key** de 256 bits (mostrada al usuario una sola vez en formato legible de bloques Base32). Con ella se deriva mediante `HKDF-SHA256` una `RKEK` que envuelve una segunda copia de la `DEK` con AAD `"ownvault:v1:dek:recovery"`. Esto permite recuperar la bóveda si se olvida la Contraseña Maestra sin depender de ningún servidor externo.

## 3. Cifrado de Registros en SQLite

Cada credencial se serializa en JSON y se cifra individualmente con la `DEK` usando **AES-256-GCM**:
- Nonce único de 96 bits por cada inserción o actualización (nunca se reutiliza un nonce).
- AAD: `"ownvault:v1:item:<UUID>"`. Esto impide que un atacante con acceso al archivo SQLite pueda intercambiar el blob cifrado de una fila por el de otra (*ciphertext swapping*).
- En disco, únicamente el `id` (UUID v4), `created_at` y `updated_at` permanecen sin cifrar para ordenamiento e indexación; **títulos, URLs, usuarios, contraseñas, notas y secretos TOTP van dentro del bloque cifrado**.
- SQLite opera con `PRAGMA journal_mode = WAL`, `PRAGMA synchronous = FULL` y `PRAGMA secure_delete = ON`.

## 4. Memoria RAM y Proceso

- `SecureBuffer` asigna buffers en heap fijados en memoria física mediante `mlock()` para evitar que macOS los escriba en el archivo *swap*, y los sobrescribe con ceros mediante `memset_s()` antes de liberar memoria.
- Al iniciar en modo Release se deshabilitan los volcados *core dump* (`RLIMIT_CORE = 0`) y se bloquea la adjunción de depuradores externos (`PT_DENY_ATTACH`).

## 5. Desbloqueo con Touch ID

Cuando el usuario activa Touch ID, la `DEK` (32 bytes) se almacena en el llavero **estrictamente local** de macOS con:
- `kSecAttrSynchronizable = kCFBooleanFalse` (jamás se sincroniza con iCloud Keychain).
- `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
- `SecAccessControlCreateWithFlags(..., .biometryCurrentSet)` (invalidación automática por hardware si se registra una huella nueva).

## 6. Códigos 2FA TOTP

Implementación 100% offline conforme a **RFC 6238 / RFC 4226** usando `CryptoKit.HMAC` (`SHA1`, `SHA256`, `SHA512`), decodificación Base32 RFC 4648 y paso de tiempo configurable (por defecto 30 segundos, 6 dígitos).
