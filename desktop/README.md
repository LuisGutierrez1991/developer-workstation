# Developer Workstation Desktop — Spike

App de escritorio (Tauri + React + TypeScript) que sirve de **interfaz visual**
para el backend existente `dw.ps1`. **No reescribe lógica**: ejecuta los scripts
actuales como backend.

> **Estado: spike.** Solo demuestra una cosa: ejecutar el comando de **solo
> lectura** `dw status --json` y mostrar el JSON en pantalla. **No** hay acciones
> `-Apply`, no toca Windows, Defender ni `gallinapro`.

## Qué hace este spike

1. Llama (desde Rust) a:
   `powershell -NoProfile -ExecutionPolicy Bypass -File C:\Dev\developer-workstation\dw.ps1 status --json`
2. Recibe el JSON (schemaVersion 1) y lo muestra: tarjetas de estado (disco,
   batería, Docker, repo, herramientas, último doctor) + la salida cruda.

La ruta al backend está fija a `C:\Dev\developer-workstation\dw.ps1` (decisión del
spike: apuntar al clon existente). En fases siguientes será un setting
`workstationPath`.

## Requisitos

- **Node.js** y **npm** (ya instalados en este equipo).
- **Rust** (toolchain) — **falta en este equipo**. Es lo único que necesitas
  instalar para correr la app:
  - Instala desde https://www.rust-lang.org/tools/install (rustup), o
  - revisa los prerequisitos de Tauri: https://tauri.app/start/prerequisites/

> Instalar Rust es una herramienta de desarrollo; **no modifica la configuración
> de Windows** ni toca Defender.

## Cómo ejecutarlo

```powershell
cd C:\Dev\developer-workstation\desktop

# 1) Dependencias del frontend (una sola vez)
npm install

# 2) Ejecutar en modo desarrollo (abre la ventana de la app)
npm run tauri dev
```

La primera compilación de Rust tarda varios minutos (descarga crates). Las
siguientes son rápidas.

## Empaquetar un instalador .exe (cuando quieras)

```powershell
npm run tauri build
```
Genera el instalador en `src-tauri/target/release/bundle/` (NSIS `.exe` / `.msi`),
**per-user**, sin requerir administrador.

## Estructura

```
desktop/
├─ src/                 # Frontend React + TS
│  ├─ App.tsx           # UI: botón + tarjetas + JSON crudo
│  └─ App.css           # Tema oscuro tipo dev-tools
├─ src-tauri/           # Core Rust
│  ├─ src/lib.rs        # Comando run_dw_status_json (ejecuta dw.ps1)
│  └─ tauri.conf.json   # Config de la app/ventana/bundle
└─ package.json
```

## Seguridad (incluso en el spike)

- Solo se invoca `dw status --json` (**solo lectura**).
- Argumentos pasados como **array** (sin concatenar strings) → sin inyección.
- Nada de `-Apply`, nada destructivo, nada elevado.
