# Cómo contribuir a Developer Workstation

¡Gracias por tu interés! Este proyecto es una plataforma de PowerShell para
administrar estaciones de desarrollo en Windows de forma **segura y reversible**.

## Principios que NO se negocian

Cualquier contribución debe respetar el modelo de seguridad del proyecto:

- 🔒 **Dry-run por defecto.** Todo lo que cambie el sistema se previsualiza y
  solo actúa con `-Apply`.
- 💾 **Reversible.** Si algo se cambia, debe poder revertirse (`dw restore`).
- 📝 **Auditable.** Toda acción se registra en `logs/`.
- 🚫 **Nunca:** desinstalar programas, desactivar Microsoft Defender, instalar
  antivirus/"optimizadores", tocar BitLocker o Docker automáticamente, ni
  eliminar archivos del usuario o de proyectos.

Si una idea no puede cumplir esto, probablemente no entra en el proyecto.

## Antes de empezar

- Lee [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) (mapa del proyecto).
- Lee [`docs/CONVENTIONS.md`](docs/CONVENTIONS.md) (estilo y reglas de código).
- Lee [`docs/SECURITY.md`](docs/SECURITY.md) (qué se toca y qué nunca).

## Requisitos del entorno

- Windows 10/11
- Windows PowerShell 5.1 o PowerShell 7+
- Git

## Flujo de trabajo

1. Haz un *fork* y crea una rama descriptiva:
   `git checkout -b feat/nombre-corto` o `fix/nombre-corto`.
2. Sigue las convenciones:
   - Scripts: `NN-verbo-objeto.ps1` en `kebab-case`.
   - Funciones: `Verbo-DWNombre` (con prefijo `DW`).
   - Nunca uses nombres reservados de PowerShell como `$Args`, `$Input`.
   - Usa la librería compartida (`Write-DWLog`, `Get-DWConfig`, respaldo, etc.).
3. **Prueba siempre en dry-run primero.** Adjunta la salida en tu PR.
4. Si tu cambio modifica el sistema, demuestra que `dw restore` lo revierte.
5. Actualiza la documentación y el `CHANGELOG.md`.

## Estilo de commits

Usa prefijos claros: `feat:`, `fix:`, `docs:`, `refactor:`, `chore:`.
Ejemplo: `feat(clean): soporte para limpiar caché de Turbo`.

## Probar localmente

```powershell
# Comandos de solo lectura (seguros para validar tu entorno)
powershell -ExecutionPolicy Bypass -File .\dw.ps1 doctor
powershell -ExecutionPolicy Bypass -File .\dw.ps1 audit

# Cualquier comando que cambie algo: primero en dry-run
powershell -ExecutionPolicy Bypass -File .\dw.ps1 <comando>
```

## Reportar bugs / proponer ideas

Abre un *issue* con:
- Qué esperabas y qué pasó.
- La salida del comando (en dry-run si aplica).
- Tu versión de Windows y de PowerShell (`$PSVersionTable.PSVersion`).

Gracias por ayudar a que la herramienta sea más útil y más segura. 🙌
