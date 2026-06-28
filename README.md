# Developer Workstation `v1.0`

> Herramienta de PowerShell para **mantener, diagnosticar, automatizar y lanzar**
> estaciones de desarrollo en **Windows**, de forma segura y reversible.

No es solo un conjunto de scripts: es una plataforma con un **punto de entrada
único** (`dw`), configuración central, librería compartida y un **modelo de
seguridad estricto** (dry-run por defecto, respaldo y reversión).

Sirve para cualquier desarrollador en Windows; el repositorio incluye ejemplos
de configuración para distintos stacks (ver [`config/examples`](config/examples)).

![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-blue)
![Plataforma](https://img.shields.io/badge/OS-Windows%2010%2F11-0078D6)
![Licencia](https://img.shields.io/badge/license-MIT-green)
![Versión](https://img.shields.io/badge/version-1.0-brightgreen)

---

## Requisitos

- **Windows 10 u 11**
- **Windows PowerShell 5.1** o **PowerShell 7+**
- **Git**

## Instalación

```powershell
# 1. Clona el repositorio (en la carpeta que prefieras)
git clone https://github.com/LuisGutierrez1991/developer-workstation.git
cd developer-workstation

# 2. Crea tu configuración a partir de un ejemplo
copy config\examples\minimal.config.json config\workstation.config.json
#   (o usa config\workstation.config.example.json)

# 3. Ajusta tus rutas (repo, URLs) y verifica el entorno
notepad config\workstation.config.json
powershell -ExecutionPolicy Bypass -File .\dw.ps1 doctor
```

> **Tip:** para escribir solo `.\dw.ps1 <comando>` en cada sesión, puedes
> permitir scripts para tu usuario con
> `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` (opcional; el método con
> `-ExecutionPolicy Bypass -File` no cambia nada permanente).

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

## Comandos principales

| Comando | Qué hace | ¿Modifica? |
|---|---|---|
| `dw help` | Muestra la ayuda y la lista de comandos | ❌ |
| `dw audit` | Reporte completo del sistema → `docs/AUDIT_REPORT.md` | ❌ (solo lee) |
| `dw doctor` | Developer Doctor: 17 chequeos + Developer Score → `docs/DEV_ENVIRONMENT_REPORT.md` | ❌ |
| `dw status` | Resumen rápido: disco, batería, Docker, herramientas, repo | ❌ |
| `dw launch` | Abre el entorno de Negocio Control (editor + terminal + URLs) | ⚪ solo abre |
| `dw clean` | Maintenance Center: limpia regenerables → `docs/MAINTENANCE_REPORT.md` | ✅ con `-Apply` |
| `dw backup` | Lista los puntos de respaldo | ❌ |
| `dw restore -Id <id>` | Revierte un cambio aplicado | ↩️ con `-Apply` |

Comandos que cambian el sistema (`optimize`, `defender`, `clean`, `restore`):
**previsualizan por defecto** y solo actúan con `-Apply`.

| Comando | Qué hace |
|---|---|
| `dw optimize [-Apply]` | Optimizaciones seguras (rutas largas, plan de energía) |
| `dw defender [-Apply]` | Exclusiones de Microsoft Defender para velocidad de dev |
| `dw clean [-Apply] [--Project]` | Limpia cachés/temporales (o solo build outputs del repo) |

> Guía completa paso a paso: [`docs/HOW_TO_USE.md`](docs/HOW_TO_USE.md)

---

## Estructura

Ver [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) para el mapa completo del
proyecto, [`docs/CONVENTIONS.md`](docs/CONVENTIONS.md) para las convenciones de
código, y [`docs/SECURITY.md`](docs/SECURITY.md) para el modelo de seguridad y
reversión. Historial en [`CHANGELOG.md`](CHANGELOG.md).

---

## Estado de implementación — v1.0 ✅

- [x] Paso 1 — Cimientos (config, librería, `dw`, docs)
- [x] `01-audit-system.ps1` (auditoría del sistema)
- [x] `02-optimize-safe.ps1` (optimizaciones seguras)
- [x] `03-defender-exclusions.ps1` (exclusiones de Defender)
- [x] `04-dev-environment-check.ps1` (Developer Doctor)
- [x] `05-negocio-control-launcher.ps1` (launcher)
- [x] `06-clean-dev-cache.ps1` (Maintenance Center)

---

## Proyecto

- 📜 Licencia: [MIT](LICENSE)
- 🤝 Contribuir: [CONTRIBUTING.md](CONTRIBUTING.md)
- 💬 Código de conducta: [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
- 🗺️ Roadmap: [ROADMAP.md](ROADMAP.md) — v1.1, v1.2, v2.0
- 📝 Cambios: [CHANGELOG.md](CHANGELOG.md) · [RELEASE_NOTES.md](RELEASE_NOTES.md)
- ⚙️ Ejemplos de configuración: [config/examples](config/examples)

> Hecho para administrar **todas** mis estaciones de desarrollo desde una sola
> herramienta. Aportes bienvenidos siempre que respeten el modelo de seguridad.
