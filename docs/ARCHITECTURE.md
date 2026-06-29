# Arquitectura — Developer Workstation

Este documento es el **mapa** del proyecto: qué hay, dónde, y por qué.

## Visión general

Una plataforma con **un punto de entrada único** (`dw.ps1`) que orquesta
módulos especializados por dominio. Todos comparten una **librería común**
(`lib/`) y leen de una **configuración central** (`config/`). El sistema gira
en torno a una regla:

> **Todo cambio es previsualizable (dry-run), reversible (respaldo) y
> registrado (log).**

## Árbol del proyecto

```
developer-workstation/
├─ dw.ps1                      # Punto de entrada: dw <comando>
├─ README.md                   # Presentación e inicio rápido
├─ CHANGELOG.md                # Historial de versiones
├─ .gitignore
│
├─ config/
│  ├─ workstation.config.json          # Configuración real (no se versiona)
│  └─ workstation.config.example.json  # Plantilla versionable
│
├─ lib/                        # Librería compartida (no se ejecuta sola)
│  ├─ DW.Common.psm1           # Rutas, config, logging, guards, dry-run
│  └─ DW.Backup.psm1           # Respaldo y reversión
│
├─ scripts/                    # Módulos de trabajo, agrupados por dominio
│  ├─ audit/        01-audit-system.ps1
│  ├─ optimize/     02-optimize-safe.ps1
│  ├─ security/     03-defender-exclusions.ps1
│  ├─ environment/  04-dev-environment-check.ps1
│  ├─ launcher/     05-negocio-control-launcher.ps1
│  └─ maintenance/  06-clean-dev-cache.ps1
│
├─ tasks/                      # Automatización (tareas programadas) (futuro)
├─ backups/                    # Puntos de reversión (generado)
├─ logs/                       # Bitácoras (generado)
├─ docs/                       # Documentación + reportes
└─ tests/                      # Pruebas Pester (DW.Tests.ps1)
```

## Capas

1. **Configuración (`config/`)** — la "verdad única". Rutas, exclusiones,
   umbrales, datos del proyecto. Los scripts no llevan rutas escritas a mano:
   las leen de aquí.

2. **Librería (`lib/`)** — funciones reutilizables. Ningún módulo de `lib/`
   modifica el sistema; solo provee herramientas:
   - `DW.Common.psm1`: rutas del proyecto, carga de config, logging a consola
     y archivo, guards (`Test-DWAdmin`, `Assert-DWWindows`), y el patrón
     dry-run (`Invoke-DWChange`).
   - `DW.Backup.psm1`: crear puntos de respaldo, respaldar valores de registro
     o archivos antes de cambiarlos, listar y revertir.

3. **Scripts (`scripts/`)** — el trabajo real, uno por dominio. Cada script:
   - Es ejecutable de forma independiente (revisable y auditable por separado).
   - También se invoca a través de `dw` por comodidad.

4. **Punto de entrada (`dw.ps1`)** — traduce comandos simples (`dw audit`) a la
   ejecución del módulo correspondiente. Carga la librería y la config una vez.

## Flujo de un comando que cambia algo (diseño)

```
dw optimize            -> PREVIEW: describe qué haría, no toca nada
dw optimize -Apply     -> 1) crea punto de respaldo en backups/
                          2) respalda el estado previo (registro/archivo)
                          3) aplica el cambio
                          4) registra todo en logs/
dw restore -Id <id> -Apply  -> deshace ese cambio
```

## Decisiones de diseño aprobadas

- **Punto de entrada único `dw`** (además de scripts sueltos).
- **Scripts agrupados por dominio** (no lista plana).
- **Git local** con `.gitignore` (ignora logs, backups y reportes generados).
- **Modelo de seguridad** dry-run por defecto + `-Apply` + respaldo + logs.

## Estado

| Componente | Estado |
|---|---|
| config/ | ✅ |
| lib/DW.Common.psm1 | ✅ |
| lib/DW.Backup.psm1 | ✅ |
| dw.ps1 | ✅ |
| docs (ARCHITECTURE/CONVENTIONS/SECURITY) | ✅ |
| scripts/audit/01 | ✅ |
| scripts 02–06 | ✅ (todos implementados en v1.0) |
| tests/ (Pester) | ✅ (DW.Tests.ps1, desde v1.1) |
| tasks/ | ⏳ Futuro (automatización programada) |
