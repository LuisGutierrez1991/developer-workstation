# Developer Workstation

Plataforma personal para **mantener, diagnosticar, automatizar y lanzar** mi
entorno de desarrollo en Windows (Dell Latitude 5430), enfocada en el proyecto
**Negocio Control**.

No es solo un conjunto de scripts: es una pequeña plataforma con un punto de
entrada único (`dw`), configuración central, librería compartida, y un modelo
de seguridad estricto.

---

## Principios

- 🔒 **Seguro por defecto.** Todo cambio se *previsualiza* (dry-run). Solo se
  aplica con `-Apply`.
- 💾 **Reversible.** Antes de cambiar algo se guarda un respaldo. `dw restore`
  lo deshace.
- 📝 **Auditable.** Cada acción queda en `logs/`.
- 🚫 **Sin sorpresas.** Nunca desinstala programas. Nunca desactiva Microsoft
  Defender. Nunca instala antivirus ni "optimizadores".

---

## Inicio rápido

```powershell
cd C:\Dev\developer-workstation

# Ayuda
.\dw.ps1 help

# Auditar el sistema (solo lectura -> genera docs/AUDIT_REPORT.md)
.\dw.ps1 audit

# Resumen rápido del equipo (solo lectura)
.\dw.ps1 status

# Diagnóstico del entorno de desarrollo (solo lectura)
.\dw.ps1 doctor
```

> Si Windows bloquea los scripts, ejecútalos así (no cambia nada permanente):
> ```powershell
> powershell -ExecutionPolicy Bypass -File .\dw.ps1 status
> ```

---

## Comandos

| Comando | Qué hace | ¿Modifica? |
|---|---|---|
| `dw help` | Ayuda | ❌ |
| `dw audit` | Reporte completo del sistema | ❌ (solo lee) |
| `dw status` | Resumen: disco, batería, Docker, tools | ❌ |
| `dw doctor` | Versiones de node/git/pnpm/etc. | ❌ |
| `dw backup` | Lista puntos de respaldo | ❌ |
| `dw optimize [-Apply]` | Optimizaciones seguras | ✅ *(pendiente)* |
| `dw defender [-Apply]` | Exclusiones de Defender | ✅ *(pendiente)* |
| `dw clean [-Apply]` | Limpia cachés de dev | ✅ *(pendiente)* |
| `dw launch` | Abre Negocio Control | ⚪ *(pendiente)* |
| `dw restore -Id <id> [-Apply]` | Revierte un cambio | ↩️ |

---

## Estructura

Ver [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) para el mapa completo del
proyecto, [`docs/CONVENTIONS.md`](docs/CONVENTIONS.md) para las convenciones de
código, y [`docs/SECURITY.md`](docs/SECURITY.md) para el modelo de seguridad y
reversión.

---

## Estado de implementación

- [x] Paso 1 — Cimientos (config, librería, `dw`, docs)
- [x] `01-audit-system.ps1` (auditoría)
- [ ] `02-optimize-safe.ps1`
- [ ] `03-defender-exclusions.ps1`
- [x] `04-dev-environment-check.ps1` (Developer Doctor)
- [x] `05-negocio-control-launcher.ps1`
- [x] `06-clean-dev-cache.ps1` (Maintenance Center)
