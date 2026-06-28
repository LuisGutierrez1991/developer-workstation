# Release Notes

## v1.0 — 2026-06-28

Primera versión estable de **Developer Workstation**: una plataforma de
PowerShell para **mantener, diagnosticar, automatizar y lanzar** estaciones de
desarrollo en Windows, de forma segura y reversible.

### ✨ Lo más importante

- **Un solo comando: `dw`.** Punto de entrada único para todo.
- **Seguro por defecto.** Lo que cambia el sistema se previsualiza (dry-run) y
  solo actúa con `-Apply`, siempre con respaldo y logs.
- **Developer Score 0–100** para saber, de un vistazo, si tu equipo está listo.

### 📦 Módulos incluidos

| Comando | Qué hace |
|---|---|
| `dw audit` | Auditoría completa del sistema (solo lectura). |
| `dw doctor` | 17 chequeos del entorno + Developer Score. |
| `dw status` | Resumen rápido: disco, batería, Docker, repo. |
| `dw optimize` | Rutas largas (Windows/Git) y plan de energía. Reversible. |
| `dw defender` | Exclusiones de Defender para acelerar el dev. **No** lo desactiva. |
| `dw launch` | Abre editor + terminal + URLs del proyecto. |
| `dw clean` | Maintenance Center: limpia solo regenerables. |
| `dw backup` / `dw restore` | Lista y revierte cambios aplicados. |

### 🛡️ Garantías de seguridad

- Nunca desinstala programas ni desactiva Microsoft Defender.
- Nunca instala antivirus ni "optimizadores".
- Nunca activa BitLocker ni cambia Docker automáticamente.
- Nunca borra archivos del usuario o de proyectos (solo regenerables).

### 🐛 Correcciones destacadas

- **`clean` / caché de npm:** los comandos nativos (`npm cache clean --force`,
  `pnpm store prune`, `yarn cache clean`) escriben avisos en *stderr*; con
  `ErrorActionPreference='Stop'` se escalaban a error fatal y **abortaban la
  limpieza**. Corregido: ahora la limpieza corre con tolerancia a esos avisos y
  el espacio recuperado se mide de forma real (antes/después).
- **`restore` (dry-run):** ya no falla al revertir entradas que no son de
  registro (gitconfig, plan de energía, exclusiones, limpieza).
- **`audit`:** corregido un cuelgue por un parámetro con nombre reservado y la
  codificación UTF-16 de la salida de WSL.

### 📋 Requisitos

- Windows 10/11
- Windows PowerShell 5.1 o PowerShell 7+
- Git

### 🚀 Instalación rápida

```powershell
git clone https://github.com/LuisGutierrez1991/developer-workstation.git
cd developer-workstation
copy config\workstation.config.example.json config\workstation.config.json
powershell -ExecutionPolicy Bypass -File .\dw.ps1 doctor
```

Consulta [`docs/HOW_TO_USE.md`](docs/HOW_TO_USE.md) para la guía paso a paso.
