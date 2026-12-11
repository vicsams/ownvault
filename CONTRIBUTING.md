# Contribuir a OwnVault

¡Gracias por tu interés en contribuir a **OwnVault**!

## Principios del proyecto

1. **Cero dependencias de red**: Nunca agregues telemetría, peticiones HTTP, descarga de favicons externos ni sincronización en la nube.
2. **Cero dependencias opacas de terceros**: Mantenemos el grafo de dependencias al mínimo absoluto para que cualquier persona pueda auditar todo el código fuente.
3. **Bajo consumo de recursos**: Evita timers agresivos en segundo plano, cachés gigantes de secretos en texto plano o animaciones que consuman CPU en reposo.
4. **Criptografía estándar**: Nunca inventes primitivas criptográficas propias; utiliza únicamente `CryptoKit`, `CArgon2` y `SecRandomCopyBytes`.

## Flujo de desarrollo

1. Haz fork y crea una rama desde `main`:
   ```bash
   git checkout -b feat/mi-mejora
   ```
2. Ejecuta la suite de pruebas antes de subir cambios:
   ```bash
   swift test --parallel
   ```
3. Verifica que el empaquetado `.app` compila en modo Release:
   ```bash
   ./Scripts/bundle-app.sh
   ```
4. Abre un Pull Request describiendo el cambio y cómo probarlo.
