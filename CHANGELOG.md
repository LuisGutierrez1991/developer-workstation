# Changelog — Developer Workstation

Formato basado en cambios legibles por humanos. Fechas en `YYYY-MM-DD`.

---

## [Unreleased]

### Añadido (aditivo, no rompe nada)
- **`dw status --json`** — emite el estado del equipo como JSON limpio
  (`schemaVersion: 2`) para integraciones. Incluye `overall` (estado general),
  `score` (leído del último reporte de Doctor), `ram`, además de disco, batería,
  Docker, herramientas, proyecto y timestamps de reportes. `dw status` (sin flag)
  sigue funcionando exactamente igual.
- **`desktop/`** — **Developer Workstation Desktop (MVP)** (Tauri + React + TS):
  app de escritorio **solo lectura** con sidebar (Dashboard, Doctor, Status,
  Reports, Settings). El Dashboard muestra Developer Score, disco, RAM, batería,
  Docker, repo, último Doctor, última limpieza y estado general — todo desde
  `dw status --json`. Doctor/Reports renderizan los `.md` de `docs/`. **Sin**
  acciones `-Apply`/optimize/defender/restore. Requiere Rust para compilar.

---

## [v1.1] — 2026-06-29

Versión de **calidad y estabilidad**. Sin funciones nuevas: resuelve todos los
hallazgos de la UAT de v1.0.

### Correcciones
- **BUG-001 — `optimize -Apply` no era idempotente (plan de energía).** Comparaba
  el GUID activo contra el GUID canónico de High Performance; como el plan se
  aplica por duplicación (GUID distinto), cada corrida re-duplicaba el plan y
  creaba un respaldo inútil. Ahora la idempotencia se decide por **nombre** del
  plan (`Get-DWIsHighPerf`) y se **reutiliza** el plan existente en vez de
  duplicar. Verificado: dos `-Apply` seguidos → 0 cambios, 0 backups nuevos, 1
  solo plan "Alto rendimiento".
- **Ruta del reporte de `audit`**: al estar en `scripts/audit/`, el cálculo
  manual de ruta apuntaba a `scripts/docs/`. Ahora usa `Get-DWPath` → siempre
  `docs/AUDIT_REPORT.md`.
- **Comando desconocido** ahora devuelve **código de salida 2** (antes 0).

### Mejoras de UX / documentación
- `dw help` actualizado: ya no dice "[pendiente]", documenta `-Apply`,
  `-Project`, `-ShowOnly`, `-Id`, `-Quiet`; corregido el typo "cachas".
- `docs/ARCHITECTURE.md` actualizado (scripts 02–06 ya no figuran como
  pendientes).

### Refactor (deuda técnica)
- Eliminado **código muerto**: `Invoke-DWChange` (DW.Common) y `Backup-DWFile`
  (DW.Backup).
- Eliminado **import sin uso** de `DW.Backup` en `04-dev-environment-check.ps1`.
- **Reducida duplicación**: nuevo helper compartido `Get-DWToolInfo` en
  DW.Common, usado por `audit` y `doctor` (antes `Get-ToolVersion`/`Get-Tool`).
- **`01-audit-system.ps1` ahora usa la librería común** (logging a `logs/`,
  rutas con `Get-DWPath`, lectura de herramientas con `Get-DWToolInfo`).

### Pruebas
- Nueva suite **Pester** en `tests/DW.Tests.ps1`, incluida una **prueba de
  regresión de BUG-001** (idempotencia del plan de energía).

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
