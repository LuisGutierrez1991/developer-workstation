# Changelog — Developer Workstation

Formato basado en cambios legibles por humanos. Fechas en `YYYY-MM-DD`.

---

## [v1.0] — 2026-06-28

Primera versión estable. Plataforma completa para mantener, diagnosticar,
automatizar y lanzar el entorno de desarrollo de **Negocio Control** en Windows.

### Cimientos
- Punto de entrada único `dw.ps1` (dispatcher de comandos).
- Configuración central `config/workstation.config.json` (+ plantilla `.example`).
- Librería compartida:
  - `lib/DW.Common.psm1` — rutas, carga de config, logging a consola y archivo,
    guards (`Test-DWAdmin`, `Assert-DWWindows`) y el patrón dry-run.
  - `lib/DW.Backup.psm1` — puntos de respaldo y reversión (`dw restore`).
- Modelo de seguridad: **dry-run por defecto + `-Apply` + respaldo + logs**.
- Git local con `.gitignore` (ignora logs, backups y reportes generados).
- Documentación: `ARCHITECTURE.md`, `CONVENTIONS.md`, `SECURITY.md`,
  `HOW_TO_USE.md`.

### Módulos implementados
- **`01-audit-system.ps1`** — Auditoría del sistema (solo lectura) →
  `docs/AUDIT_REPORT.md`.
- **`02-optimize-safe.ps1`** — Optimizaciones seguras y reversibles: rutas
  largas en Windows y Git, plan de energía "Alto rendimiento". Revisa (sin
  cambiar) pnpm, Docker en inicio y BitLocker → `docs/OPTIMIZATION_PLAN.md`.
- **`03-defender-exclusions.ps1`** — Exclusiones de Microsoft Defender para
  acelerar el desarrollo. **No desactiva Defender** ni la protección en tiempo
  real; reversible.
- **`04-dev-environment-check.ps1`** — *Developer Doctor*: 17 chequeos +
  **Developer Score 0–100** (solo lectura) → `docs/DEV_ENVIRONMENT_REPORT.md`.
- **`05-negocio-control-launcher.ps1`** — *Launcher*: abre editor + terminal +
  URLs del proyecto. No toca Docker, no hace `git pull`, no arranca servidores.
  Flags `-ShowOnly`, `-NoEditor`, `-NoTerminal`, `-NoBrowser` →
  `docs/LAUNCHER_GUIDE.md`.
- **`06-clean-dev-cache.ps1`** — *Maintenance Center*: limpia solo regenerables
  (caché npm/pnpm/yarn, build outputs, `%TEMP%`, logs antiguos), con tabla
  antes/después y espacio recuperable estimado/real. De Git y Docker solo
  informa. Modo `--Project` para limpiar únicamente `.next/dist/coverage` →
  `docs/MAINTENANCE_REPORT.md`.

### Comandos
- `dw help`, `dw audit`, `dw doctor`, `dw status`, `dw launch`, `dw clean`,
  `dw optimize`, `dw defender`, `dw backup`, `dw restore`.

### Correcciones
- **`clean` / npm cache:** los comandos nativos (`npm cache clean --force`,
  `pnpm store prune`, `yarn cache clean`) escriben avisos en *stderr*; con
  `ErrorActionPreference='Stop'` eso se escalaba a error fatal y **abortaba la
  limpieza** (npm cache nunca se limpiaba; "recuperado" salía ~0 o negativo).
  Arreglado: se ejecuta la limpieza con `ErrorActionPreference='Continue'` y la
  verdad se mide con el tamaño antes/después. Además, el manifiesto ahora
  registra el espacio **realmente liberado** y el log nunca muestra valores
  negativos.
- **`restore` (dry-run):** fallaba con `Set-StrictMode` al leer una propiedad
  inexistente en entradas que no eran de registro; ahora lee el objetivo de
  cada entrada de forma segura.
- **`audit` / Node:** un parámetro llamado `$Args` (nombre reservado) abría la
  consola interactiva de Node y colgaba el script; renombrado.
- **`audit` / WSL:** salida de `wsl.exe` (UTF-16) se leía con espacios entre
  letras; corregida la codificación.

### Garantías de seguridad
- Nunca desinstala programas. Nunca desactiva Microsoft Defender.
- Nunca instala antivirus ni "optimizadores".
- Nunca activa ni toca BitLocker. Nunca cambia Docker automáticamente.
- Todo cambio se previsualiza, se respalda y se registra.
