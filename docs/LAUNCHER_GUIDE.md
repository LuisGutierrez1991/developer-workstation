# Launcher Guide - Negocio Control

**Generado:** 2026-06-28 07:43:29
**Repo (config):** C:\Dev\negocio-control
**Repo existe:** False

> `dw launch` solo ABRE herramientas. No toca Docker, no hace git pull, no arranca servidores.

## Que hace `dw launch`

Clonar: git clone <URL-del-repo> "C:\Dev\negocio-control"
Ajustar ruta: editar project.repoPath en config/workstation.config.json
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
git clone <URL-del-repo> "C:\Dev\negocio-control"
```
