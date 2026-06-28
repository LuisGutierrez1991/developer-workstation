# Ejemplos de configuración

Estos archivos son **plantillas** para tu `config/workstation.config.json`.
Copia el que más se parezca a tu caso y ajústalo.

| Ejemplo | Para quién |
|---|---|
| [`minimal.config.json`](minimal.config.json) | Proyecto sencillo con npm; lo mínimo para empezar. |
| [`nextjs-fullstack.config.json`](nextjs-fullstack.config.json) | App Next.js + API con pnpm, Prisma, Docker y Tailwind. |

## Cómo usarlo

```powershell
# Desde la raíz del proyecto, copia un ejemplo como tu config real
copy config\examples\nextjs-fullstack.config.json config\workstation.config.json

# Edita la ruta de tu repo y tus URLs
notepad config\workstation.config.json

# Verifica que todo quede bien
powershell -ExecutionPolicy Bypass -File .\dw.ps1 doctor
```

> `config/workstation.config.json` está en `.gitignore`: es tuyo y local, no se
> sube al repositorio. Así cada máquina puede tener sus propias rutas.

## Campos clave

- `project.repoPath` — ruta local de tu repo (cambia por máquina).
- `project.openUrls` — URLs que abre `dw launch`.
- `defenderExclusions` — rutas y procesos que `dw defender` excluirá (con `-Apply`).
- `thresholds.minFreeDiskGB` — umbral para alertas de disco en `dw doctor`.
- `vscode.recommendedExtensions` — extensiones que valida `dw doctor`.
