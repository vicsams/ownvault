# Política de Seguridad (Security Policy)

## Versiones soportadas

Actualmente la versión en desarrollo activo es `v0.1.x` (`main`).

## Reportar una vulnerabilidad

La seguridad es la razón de ser de **OwnVault**. Si descubres una vulnerabilidad criptográfica, de memoria, de almacenamiento local o de privilegios:

1. **No abras un Issue público** con detalles explotables.
2. Usa la pestaña **Security → Advisories → Report a vulnerability** en GitHub para abrir un reporte privado.
3. Incluye:
   - Descripción clara del problema y el vector de ataque.
   - Pasos reproducibles o prueba de concepto mínima.
   - Versión de macOS y commit afectado.

Nos comprometemos a acusar recibo en un máximo de 72 horas y coordinar un parche transparente con crédito al investigador (si así lo desea).

## Modelo de Amenazas

Consulta [DOCS/CRYPTOGRAPHY.md](DOCS/CRYPTOGRAPHY.md) para revisar las amenazas cubiertas por OwnVault y los límites explícitos del espacio de usuario en macOS.
