# Developer Environment Report

**Generado:** 2026-06-28 07:32:22
**Proyecto:** Negocio Control

## Developer Score: 96 / 100

- OK: 19
- WARNING: 2
- ERROR: 0

> 100% solo lectura. Este reporte no modifica nada del sistema.

## Detalle de chequeos

| # | Categoria | Chequeo | Estado | Detalle |
|---|-----------|---------|--------|---------|
| 1a | Runtime | Node.js | OK | v24.18.0 |
| 1b | Runtime | npm | OK | 11.16.0 |
| 1c | Runtime | pnpm | OK | 11.9.0 |
| 2a | Control de versiones | Git | OK | git version 2.54.0.windows.1 |
| 2b | Control de versiones | GitHub CLI | OK | gh version 2.95.0 (2026-06-17) https://github.com/cli/cli/releases/tag/v2.95.0 |
| 3a | Editor | VS Code | OK | 1.126.0 |
| 3b | Editor | Extensiones recomendadas | WARN | 5/6; faltan: esbenp.prettier-vscode |
| 4 | IA | Claude Code | OK | 2.1.195 (Claude Code) |
| 5 | IA | Servidores MCP | OK | 11 configurado(s) |
| 6 | Contenedores | Docker | OK | Docker version 29.5.3, build d1c06ef; servicio: Stopped |
| 7 | Linux | WSL | OK | instalado; distros: docker-desktop |
| 8 | Stack (opcional) | Railway CLI | OK | railway 5.23.1 |
| 9 | Stack (opcional) | Vercel CLI | OK |  |
| 10 | Stack (opcional) | Supabase CLI | OK | 2.108.0 |
| 11 | Stack (opcional) | Prisma CLI | INFO | no instalado (global) |
| 12 | Red | Internet y DNS | OK | ping OK + DNS OK |
| 13 | Proyecto | Repo 'Negocio Control' | WARN | no existe: C:\Dev\negocio-control |
| 14 | Sistema | Espacio libre | OK | 128.7 GB libres |
| 15 | Seguridad/Velocidad | Exclusiones Defender | OK | 8/8 aplicadas |
| 16a | Optimizacion | Rutas largas Windows | OK | activado (=1) |
| 16b | Optimizacion | Rutas largas Git | OK | true |
| 17 | Optimizacion | Plan de energia | OK | Alto rendimiento |

## Advertencias
- **Extensiones recomendadas:** 5/6; faltan: esbenp.prettier-vscode  ->  Instalalas desde VS Code (opcional).
- **Repo 'Negocio Control':** no existe: C:\Dev\negocio-control  ->  Crea el repo o ajusta project.repoPath en la config.

## Recomendaciones
- Extensiones recomendadas: Instalalas desde VS Code (opcional).
- Prisma CLI: Normal: suele usarse via "npx prisma".
- Repo 'Negocio Control': Crea el repo o ajusta project.repoPath en la config.

---
_Generado por `scripts/environment/04-dev-environment-check.ps1` (solo lectura)._
