# Cómo usar Developer Workstation

Guía paso a paso. Lenguaje simple. Todo se maneja con el comando `dw`.

---

## 0. Antes de empezar

Abre **PowerShell** y ve a la carpeta del proyecto:

```powershell
cd C:\Dev\developer-workstation
```

Si Windows bloquea los scripts, usa este formato (no cambia nada permanente del
sistema, solo permite ejecutar el script en esa ventana):

```powershell
powershell -ExecutionPolicy Bypass -File .\dw.ps1 <comando>
```

> **Regla de oro:** los comandos que cambian algo **previsualizan por defecto**
> (modo *dry-run*) y solo actúan cuando agregas `-Apply`. Antes de aplicar,
> siempre verás exactamente qué se haría.

---

## 1. Ver la ayuda

```powershell
.\dw.ps1 help
```
Muestra todos los comandos disponibles.

---

## 2. Auditar el equipo (solo lectura)

```powershell
.\dw.ps1 audit
```
Genera un reporte completo del hardware y software en
`docs/AUDIT_REPORT.md`. No modifica nada.

---

## 3. Diagnóstico del entorno — "Developer Doctor" (solo lectura)

```powershell
.\dw.ps1 doctor
```
Hace 17 chequeos (Node, Git, VS Code, Docker, WSL, internet, repo, exclusiones
de Defender, rutas largas, plan de energía, etc.) y te da un **Developer Score
0–100**. Genera `docs/DEV_ENVIRONMENT_REPORT.md`.

---

## 4. Estado rápido (solo lectura)

```powershell
.\dw.ps1 status
```
Resumen en segundos: espacio en disco, batería, servicio de Docker,
herramientas presentes y si el repo del proyecto existe.

---

## 5. Optimizaciones seguras

Primero **previsualiza** (no cambia nada):
```powershell
.\dw.ps1 optimize
```
Si estás de acuerdo, **aplica** (necesita PowerShell como **Administrador**):
```powershell
.\dw.ps1 optimize -Apply
```
Incluye: rutas largas en Windows y Git, y plan de energía "Alto rendimiento".
Crea un respaldo y se puede revertir. Genera `docs/OPTIMIZATION_PLAN.md`.

---

## 6. Exclusiones de Microsoft Defender (acelera el desarrollo)

Previsualiza:
```powershell
.\dw.ps1 defender
```
Aplica (necesita **Administrador**):
```powershell
.\dw.ps1 defender -Apply
```
Agrega exclusiones de carpetas y procesos de desarrollo para que Defender no
escanee miles de archivos en cada `npm install`, build o git.
**No desactiva Defender** ni la protección en tiempo real. Es reversible.

---

## 7. Abrir el proyecto — Launcher

Ver qué haría, sin abrir nada:
```powershell
.\dw.ps1 launch -ShowOnly
```
Abrir el entorno de verdad (editor + terminal + URLs):
```powershell
.\dw.ps1 launch
```
Opciones: `-NoEditor`, `-NoTerminal`, `-NoBrowser`.
Solo **abre herramientas**: no toca Docker, no hace `git pull`, no arranca
servidores. Genera `docs/LAUNCHER_GUIDE.md`.

> La ruta del repo se configura en `config/workstation.config.json`
> (`project.repoPath`).

---

## 8. Mantenimiento — Maintenance Center

Previsualiza qué se limpiaría y cuánto espacio recuperarías:
```powershell
.\dw.ps1 clean
```
Limpia de verdad (con respaldo de auditoría):
```powershell
.\dw.ps1 clean -Apply
```
Limpia **solo** los build outputs del proyecto (`.next`, `dist`, `coverage`):
```powershell
.\dw.ps1 clean --Project -Apply
```
Limpia únicamente elementos **regenerables**: caché de npm/pnpm/yarn,
build outputs, `%TEMP%` (items > 1 día) y logs antiguos de la plataforma.
**Nunca** toca `.git`, `node_modules`, `.env`, `prisma`, `uploads`, ni logs del
proyecto. De Git y Docker **solo informa** (no borra). Genera
`docs/MAINTENANCE_REPORT.md`.

---

## 9. Respaldos y reversión

Ver los puntos de respaldo guardados:
```powershell
.\dw.ps1 backup
```
Simular una reversión (no cambia nada):
```powershell
.\dw.ps1 restore -Id <id-del-respaldo>
```
Revertir de verdad:
```powershell
.\dw.ps1 restore -Id <id-del-respaldo> -Apply
```
La reversión devuelve registro/archivos al estado previo. Las limpiezas no se
"restauran" (son regenerables: se rehacen solas al usar la herramienta).

---

## 10. Dónde queda todo

| Carpeta | Contenido |
|---|---|
| `docs/` | Reportes generados (audit, doctor, optimize, launcher, maintenance) |
| `logs/` | Bitácora de cada ejecución (`dw-YYYYMMDD.log`) |
| `backups/` | Puntos de respaldo para revertir |
| `config/workstation.config.json` | Tu configuración (rutas, exclusiones, proyecto) |

---

## Flujo recomendado para un equipo nuevo

```powershell
.\dw.ps1 audit            # 1. ver cómo está el equipo
.\dw.ps1 doctor           # 2. score y diagnóstico de dev
.\dw.ps1 defender         # 3. previsualizar exclusiones ...
.\dw.ps1 defender -Apply  #    ... y aplicarlas (como admin)
.\dw.ps1 optimize -Apply  # 4. optimizaciones seguras (como admin)
.\dw.ps1 doctor           # 5. confirmar que subió el score
.\dw.ps1 launch           # 6. a trabajar en Negocio Control
```
