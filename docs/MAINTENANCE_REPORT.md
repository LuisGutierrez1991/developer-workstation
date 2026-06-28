# Maintenance Report - Developer Workstation

**Generado:** 2026-06-28 09:52:22
**Modo:** PREVIEW (dry-run)   |   **Alcance:** Completo
**Tiempo de ejecucion:** 2,2s

- **Espacio recuperable estimado:** 1,66 GB
- **Espacio realmente recuperado:** 0 B (dry-run)

## Tabla antes / despues

| Categoria | Elemento | Antes | Despues | Recuperado | Accion |
|-----------|----------|-------|---------|------------|--------|
| Node | npm cache | 851,2 MB | 851,2 MB | 0 B | limpiar |
| Temporales | %TEMP% (items > 1 dia) | 848,9 MB | 848,9 MB | 0 B | limpiar |
| Temporales | Logs antiguos de la plataforma | 0 B | 0 B | 0 B | limpiar |
| Git | Ramas merged | 0 B | 0 B | 0 B | informar |
| Git | Worktrees | 0 B | 0 B | 0 B | informar |
| Docker | Estado | 0 B | 0 B | 0 B | sugerir |

## Que se limpia (regenerable)
- Node: npm cache, pnpm store prune, yarn cache (si existe).
- Proyecto: `.next`, `dist`, `coverage` (build outputs).
- Temporales: `%TEMP%` (items > 1 dia) y logs antiguos de la plataforma.

## Que NUNCA se toca
- `.git`, `node_modules`, `.env`, `prisma`, `uploads`, logs del proyecto.
- Archivos del usuario.
- Git: no `gc`, no `clean`, no borra ramas/worktrees (solo informa).
- Docker: no borra nada (solo informa y sugiere `docker system prune`).

## Como aplicar / alcance
```powershell
# Limpieza completa (con respaldo de auditoria)
powershell -ExecutionPolicy Bypass -File .\dw.ps1 clean -Apply

# Solo build outputs del proyecto (.next/dist/coverage)
powershell -ExecutionPolicy Bypass -File .\dw.ps1 clean --Project -Apply
```
