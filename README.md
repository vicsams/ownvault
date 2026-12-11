# OwnVault

**OwnVault** es un gestor de contraseñas **100% local, nativo para macOS y de código abierto**, diseñado para consumir la mínima cantidad de recursos posible sin sacrificar una interfaz moderna, rápida y agradable.

> **Cero nube. Cero telemetría. Cero dependencias opacas.**
> Tus credenciales viven cifradas únicamente en tu Mac. La aplicación se empaqueta con App Sandbox **sin permisos de red**.

## Características (MVP v0.1)

- **Nativo en Swift 6 + SwiftUI + AppKit**: ~25–45 MB de RAM en uso, `0.0%` de CPU en reposo, arranque instantáneo.
- **Cifrado de Grado Militar (Envelope Encryption)**:
  - Derivación de clave maestra con **Argon2id** (implementación oficial PHC RFC 9106 vendoreada en C).
  - Cifrado autenticado **AES-256-GCM** (acelerado por hardware con Apple CryptoKit) con **AAD** vinculado al UUID de cada registro.
  - Llave de datos interna (**DEK**) separada de la clave derivada (**KEK**) + generación de **Clave de Recuperación (Recovery Key)** local.
- **Higiene de Memoria y Sistema**:
  - `SecureBuffer` con páginas bloqueadas en RAM (`mlock`) para evitar swap en SSD y limpieza determinista (`memset_s`).
  - Portapapeles oculto (`org.nspasteboard.ConcealedType` + `TransientType`) con auto-borrado seguro a los 25 segundos.
  - Auto-bloqueo al suspender el Mac, bloquear la pantalla, cambiar de usuario o tras inactividad.
  - Protección opcional contra capturas/compartición de pantalla (`NSWindow.SharingType.none`).
- **Biometría Hardware**: Desbloqueo rápido con **Touch ID** respaldado por el llavero estrictamente local (`kSecAttrSynchronizable = false`, `.biometryCurrentSet`).
- **Productividad Nativa**:
  - Ventana principal con navegación de 3 paneles, búsqueda instantánea (`⌘F`) y categorías (Logins, Notas Seguras, Tarjetas, Claves API, Favoritos).
  - Acceso ultrarrápido desde la **Barra de Menús** de macOS (`MenuBarExtra`).
  - Generador CSPRNG de contraseñas y *passphrases* con cálculo real de entropía en bits.
  - Códigos **2FA TOTP** (RFC 6238) completamente offline con contador visual en vivo.

## Requisitos

- macOS 14 (Sonoma) o superior (Apple Silicon o Intel).
- Swift 6.0+ (basta con `xcode-select --install`; no es obligatorio instalar los 15 GB de Xcode completo).

## Compilar y ejecutar en desarrollo

```bash
# Ejecutar tests criptográficos y de almacenamiento
./Scripts/test.sh

# Modo live-rebuild al guardar cambios en archivos .swift (sin reinstalar)
./Scripts/dev-watch.sh

# Empaquetar la aplicación nativa OwnVault.app en dist/ (con App Sandbox sin red)
./Scripts/bundle-app.sh
open dist/OwnVault.app
```

## Arquitectura y Auditoría

El repositorio está dividido en módulos independientes para facilitar su auditoría de seguridad:

- `Sources/CArgon2`: Implementación oficial C de referencia PHC Argon2id (RFC 9106).
- `Sources/VaultCrypto`: `SecureBuffer`, Argon2id, AES-256-GCM Envelope Encryption, CSPRNG, TOTP RFC 6238.
- `Sources/VaultStorage`: Almacenamiento SQLite3 local en modo WAL (`secure_delete = ON`) y respaldos atómicos.
- `Sources/VaultSystem`: Touch ID, portapapeles protegido, monitor de reposo/bloqueo y endurecimiento de proceso.
- `Sources/OwnVaultApp`: Interfaz SwiftUI + AppKit y `MenuBarExtra`.

Consulta la especificación criptográfica detallada en [DOCS/CRYPTOGRAPHY.md](DOCS/CRYPTOGRAPHY.md) y nuestra política de divulgación en [SECURITY.md](SECURITY.md).

## Licencia

Distribuido bajo licencia dual **MIT** ([LICENSE](LICENSE)) o **Apache-2.0** ([LICENSE-APACHE](LICENSE-APACHE)), a tu elección.
