# Launcher Guide - Negocio Control

**Generado:** 2026-06-28 08:54:54
**Repo (config):** C:\Dev\gallinapro
**Repo existe:** True

> `dw launch` solo ABRE herramientas. No toca Docker, no hace git pull, no arranca servidores.

## Que hace `dw launch`

Git -> rama: master, cambios sin confirmar: 0
- VS Code : code "C:\Dev\gallinapro"
- Terminal : wt -d "C:\Dev\gallinapro"
Sugerido instalar:  pnpm install
Sugerido frontend:  pnpm dev
Sugerido backend:   pnpm dev:api
- Navegador : abrir http://localhost:3000

## Parametros

| Comando | Efecto |
|---------|--------|
| `dw launch` | Abre editor + terminal + URLs |
| `dw launch -ShowOnly` | No abre nada; solo muestra el plan |
| `dw launch -NoEditor` | No abre VS Code |
| `dw launch -NoTerminal` | No abre la terminal |
| `dw launch -NoBrowser` | No abre las URLs |

## Configurar la ruta real del repo

Edita `config/workstation.config.json`:
```json
"project": {
  "repoPath": "C:\\\\Dev\\\\negocio-control",   // <- tu ruta real
  "repoUrl":  "https://github.com/tu-org/negocio-control.git",
  "openUrls": ["http://localhost:3000"]
}
```

Si el repo aun no existe, clonalo:
```powershell
git clone <URL-del-repo> "C:\Dev\gallinapro"
```
