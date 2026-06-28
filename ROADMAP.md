# Roadmap — Developer Workstation

Plan de evolución. Las fechas son orientativas; la prioridad la marcan el uso
real y la seguridad. Todo lo nuevo respeta el modelo: dry-run + `-Apply` +
respaldo + logs.

---

## v1.1 — Pulido y seguridad (corto plazo)

Mejoras de calidad de vida sin cambios grandes de arquitectura.

- [ ] `dw bitlocker` — **solo lectura**: verifica el estado de cifrado y guía
  para activarlo manualmente (nunca lo activa por sí solo).
- [ ] `dw docker --on-demand` — propuesta reversible para quitar Docker del
  arranque (con respaldo), en vez de solo informar.
- [ ] `dw update` — comprueba versiones de Node/pnpm/Git/CLIs e informa si hay
  actualizaciones (no instala).
- [ ] `dw doctor --json` — salida en JSON para integraciones/CI.
- [ ] Pruebas automatizadas con Pester (`tests/`).
- [ ] Auto-instalación opcional del comando `dw` en el PATH del usuario.
- [ ] Extensión de exclusiones de Defender por proyecto (rutas relativas).

## v1.2 — Multi-máquina y perfiles (mediano plazo)

Pensado para administrar **varias** estaciones con una sola herramienta.

- [ ] Perfiles de configuración por equipo (`config/profiles/<host>.json`),
  selección automática por `hostname`.
- [ ] `dw sync` — comparar la config local contra un perfil de referencia.
- [ ] Plantillas de stack (Next.js, NestJS, T3, etc.) para `suggestedCommands`.
- [ ] `dw report --all` — un único reporte consolidado de todos los módulos.
- [ ] Internacionalización de mensajes (ES/EN).
- [ ] Historial de Developer Score a lo largo del tiempo.

## v2.0 — Plataforma (largo plazo)

Salto mayor: de scripts a plataforma administrable de forma centralizada.

- [ ] Soporte PowerShell 7 multiplataforma donde aplique (módulos comunes).
- [ ] Empaquetado como módulo de PowerShell publicable en PowerShell Gallery
  (`Install-Module DeveloperWorkstation`).
- [ ] Panel/TUI interactivo para ejecutar comandos y ver el score.
- [ ] Política/“policy as code”: definir el estado deseado de una estación y
  que `dw` lo verifique y proponga cómo alcanzarlo (siempre reversible).
- [ ] Telemetría local opcional (sin enviar nada a internet) para tendencias.
- [ ] Sistema de *plugins* para que terceros añadan módulos `dw <plugin>`.

---

> ¿Ideas? Abre un *issue* describiendo el caso de uso. Las propuestas que mejor
> encajan son las que ahorran tiempo y **no comprometen la seguridad ni la
> reversibilidad**.
