# UAT Report — Developer Workstation v1.0

**Prueba de aceptación de usuario (UAT)**
**Equipo:** Dell Latitude 5430 · Windows 11 Pro 25H2 · Usuario `luisg`
**Fecha:** 2026-06-29
**Ejecutado por:** validación end-to-end como si fuera un usuario recién clonado.
**Alcance:** validar v1.0 — **no** se implementaron ni corrigieron funciones.

> Nota: la sesión de pruebas se ejecutó **con permisos de Administrador**, lo que
> permitió validar los `-Apply`. El path "sin admin" se verificó por inspección
> de código (los guards existen), no dejándolo caer en vivo.

---

## Resultado ejecutivo

| Métrica | Valor |
|---|---|
| **Developer Workstation Score** | **88 / 100** 🟢 |
| Total de pruebas funcionales | **31** |
| ✅ Pasadas | **30** |
| ❌ Fallidas | **1** |
| ⚠️ Advertencias (calidad/UX) | **9** |
| 🐛 Bugs encontrados | **1** (severidad media) |
| Cobertura funcional estimada | **~88 %** |

**Veredicto:** v1.0 es **sólida y apta para uso**. La instalación, los 10
comandos, la seguridad (dry-run, respaldo, reversión) y la degradación elegante
funcionan. Hay **1 bug de idempotencia** en `optimize` (plan de energía) y
varios temas de **documentación/calidad** menores. Nada compromete la seguridad
ni causa pérdida de datos.

---

## 1. Instalación — ✅ 5/5

| # | Prueba | Resultado |
|---|--------|-----------|
| 1.1 | Estructura del proyecto (24 archivos clave) | ✅ 0 faltantes |
| 1.2 | Sintaxis de 9 scripts `.ps1/.psm1` | ✅ 0 errores |
| 1.3 | Carga de módulos + 16 funciones exportadas | ✅ todas presentes |
| 1.4 | Parseo de 5 archivos JSON | ✅ todos válidos |
| 1.5 | Permisos / ExecutionPolicy | ✅ RemoteSigned (user), Admin OK |

---

## 2. Comandos en modo seguro (dry-run) — ✅ 12/12

Todos ejecutaron con código de salida `0`:

`dw help`, `dw status`, `dw doctor`, `dw audit`, `dw optimize`, `dw defender`,
`dw clean`, `dw clean --Project`, `dw backup`, `dw launch -ShowOnly`,
`dw restore` (dry-run), y un comando desconocido (`dw foobar`).

> ⚠️ **W-09:** un comando desconocido muestra el error y la ayuda, pero **sale
> con código 0**. Debería salir con código ≠ 0 para integraciones/CI.

---

## 3. Apply + reversión — ⚠️ 3/4

| # | Prueba | Resultado |
|---|--------|-----------|
| 3.1 | `optimize -Apply` (idempotencia) | ❌ **FALLA — BUG-001** |
| 3.2 | `defender -Apply` (idempotencia) | ✅ "No hay nada que agregar" |
| 3.3 | `clean --Project -Apply` (sandbox) | ✅ borra build outputs, **protege** lo crítico |
| 3.4 | `restore -Apply` (round-trip real) | ✅ revierte `CHANGED → ORIGINAL` |

**3.3 — Evidencia (sandbox controlado):** se creó un repo de prueba con
`dist`, `.next`, `coverage` (borrables) y `node_modules/pkg/dist`, `.git`,
`.env`, `prisma`, `uploads`, `src` (protegidos). Tras `clean --Project -Apply`:
- Borrados: `dist`, `.next`, `coverage` (146 KB, = al estimado). ✅
- **Intactos todos los protegidos**, incluido el `dist` dentro de
  `node_modules`. ✅

**3.4 — Evidencia:** cambio reversible en una clave de registro desechable
(`HKCU:\Software\DW-UAT-Test`); el dry-run no tocó nada y `-Apply` restauró el
valor original. Test limpiado al final.

---

## 4. Logs / Backups / Reportes / Manifiestos — ✅ 3/3

| Elemento | Resultado |
|---|---|
| Logs | ✅ `dw-YYYYMMDD.log` por día, con timestamps y niveles |
| Backups | ✅ 6 sesiones, **6/6 manifiestos JSON válidos** |
| Reportes | ✅ los 5 reportes se generan en `docs/` |
| Manifiestos | ✅ registran tipo, valor y bytes liberados |

---

## 5. Configuración — ✅ 2/2

| Elemento | Resultado |
|---|---|
| `workstation.config.json` (real) | ✅ válido; repo `C:\Dev\gallinapro` existe |
| `*.example.json` + `examples/*.json` | ✅ 3/3 válidos y parseables |
| Campos: proyecto, rutas, URLs, exclusiones, umbrales, extensiones | ✅ presentes |

---

## 6. Robustez (degradación elegante) — ✅ 5/5

| Escenario simulado | Comportamiento | Resultado |
|---|---|---|
| Config inexistente (`-ConfigPath` falso) | Mensaje claro, exit 1, sin stack trace | ✅ |
| Repo inexistente | Warning claro; **no abre** editor/terminal | ✅ |
| Rutas inválidas en exclusiones | Las marca "aún no existe" y continúa | ✅ |
| Sin Internet | `ping`/DNS fallan → doctor marcaría ERROR sin crash | ✅ |
| Sin admin | Guards `Test-DWAdmin` presentes en optimize y defender | ✅ |
| Docker detenido | Se informa "detenido"; **no** se inicia ni consulta | ✅ |

---

## 7. Calidad (análisis estático) — hallazgos

| ID | Hallazgo | Severidad |
|---|---|---|
| W-01 | `dw help` aún muestra **"[pendiente]"** para `optimize/defender/clean/launch` (ya implementados). Texto de ayuda **desactualizado** en producto. | Media |
| W-02 | `docs/ARCHITECTURE.md` marca scripts 02–06, `tasks/` y `tests/` como "pendientes" (ya implementados). | Baja |
| W-03 | `04-dev-environment-check.ps1` **importa `DW.Backup` pero no lo usa** (import muerto). | Baja |
| W-04 | `01-audit-system.ps1` es **standalone**: no usa la librería común ni escribe en `logs/` (inconsistente con el resto). | Baja |
| W-05 | **Código muerto:** `Invoke-DWChange` (DW.Common) y `Backup-DWFile` (DW.Backup) se exportan pero **no se usan**. | Baja |
| W-06 | **Duplicación:** `Get-ToolVersion` (audit) y `Get-Tool` (doctor) hacen casi lo mismo; deberían vivir en la librería. | Baja |
| W-07 | **Inconsistencia de flags:** `clean --Project` usa doble guion (no estándar en PowerShell) mientras el resto usa `-Apply`/`-ShowOnly`; además `--Project` **no aparece** en `dw help`. | Media |
| W-08 | Typo "**cachas**" en la ayuda (debería ser "cachés"). | Baja |
| W-09 | Comando desconocido **sale con código 0** (debería ser ≠ 0). | Baja |

> Archivos innecesarios: `tasks/` y `tests/` están vacíos (no se versionan). Sin
> artefactos sobrantes en el repositorio publicado.

---

## 8. UX — propuestas para una experiencia más profesional

1. **Corregir la ayuda** (`dw help`): quitar "[pendiente]", documentar
   `-Apply`, `--Project`, `-ShowOnly`, `-Id`. La ayuda es lo primero que ve un
   usuario nuevo.
2. **Unificar flags**: aceptar `-Project` (un guion) como forma canónica y dejar
   `--Project` solo como alias.
3. **Resumen final con código de color/estado** y un código de salida coherente
   (`0` ok, `1` error, `2` warnings) para CI.
4. **`dw` sin argumentos** podría mostrar `status` + ayuda corta, en vez de solo
   la ayuda.
5. **Barra/ío de progreso** en `audit` y `doctor` (tardan varios segundos) para
   que no parezca colgado.
6. **`dw version`** que imprima la versión de la plataforma (hoy no existe).
7. **Integrar `audit` a la librería** (logs + config) para consistencia.
8. **Salida `--json`** en `doctor`/`status` para automatización.

---

## 9. Bugs encontrados

### 🐛 BUG-001 — `optimize -Apply` no es idempotente (plan de energía)

- **Severidad:** Media (sin pérdida de datos ni riesgo de seguridad; afecta
  limpieza/consistencia).
- **Componente:** `scripts/optimize/02-optimize-safe.ps1` (bloque "Plan de
  energía").
- **Descripción:** cada ejecución de `optimize -Apply` vuelve a "aplicar" el
  plan de energía aunque ya esté en "Alto rendimiento": **re-duplica** el plan,
  **cambia el GUID activo** y crea un **respaldo espurio** en cada corrida.
- **Causa raíz:** la comprobación de idempotencia compara el GUID activo contra
  el GUID **canónico** de High Performance (`8c5e7fda-…`). Pero como ese plan no
  existía, se aplicó por **duplicación**, que genera un GUID **nuevo**
  (`57f33c88-…`, luego `74253892-…`). El GUID activo nunca coincide con el
  canónico → siempre cree que "falta aplicar".
- **Cómo reproducir:**
  1. `powershell -ExecutionPolicy Bypass -File .\dw.ps1 optimize -Apply`
  2. Repetir el mismo comando.
  3. Observado: la 2.ª corrida vuelve a "Aplicando cambios…", crea un backup
     nuevo y el GUID del plan activo cambia (verificable con
     `Get-CimInstance -Namespace root\cimv2\power Win32_PowerPlan -Filter "IsActive=true"`).
  - Esperado: la 2.ª corrida debería decir "No hay cambios pendientes".
- **Impacto:** acumulación de respaldos inútiles y posibles planes duplicados;
  el estado final sigue siendo correcto ("Alto rendimiento" activo).
- **Solución recomendada:** usar como señal de idempotencia el **nombre** del
  plan activo (`ElementName` = "Alto rendimiento"/"High performance"), o activar
  directamente el plan integrado `8c5e7fda-…` si existe y **duplicar una sola
  vez** reutilizando el GUID creado (guardarlo/buscarlo por nombre) en lugar de
  duplicar en cada corrida.

> Side-effect de esta UAT: la prueba 3.1 dejó 1 backup extra
> (`…-064634-optimize-safe`) y cambió el GUID del plan activo (sigue siendo
> "Alto rendimiento"). Ambos son locales y reversibles; se documentan por
> transparencia.

---

## Cobertura

| Área | Cobertura | Notas |
|---|---|---|
| Comandos (10) | 100 % | dry-run + apply de los 3 mutadores |
| Reversión | Alta | round-trip real de registro + dry-run de todos los tipos |
| Robustez | Alta | 6 escenarios de fallo |
| Sin admin (en vivo) | Parcial | sesión era Admin; verificado por código |
| Sin Internet (en vivo) | Parcial | simulada la lógica del chequeo |
| Pruebas automatizadas | 0 % | **no existe suite Pester** (recomendado para v1.1) |
| **Total estimado** | **~88 %** | |

---

## Conteo final

```
Total pruebas funcionales : 31
  Pasadas                 : 30
  Fallidas                : 1   (BUG-001)
Advertencias de calidad   : 9
Bugs                      : 1   (severidad media)
Cobertura estimada        : ~88 %
Developer Workstation Score: 88 / 100
```

### Justificación del Score 88/100
- Funcionalidad sólida y segura (−6 por BUG-001 de idempotencia).
- Documentación in-product desactualizada / typo / flags (−3).
- Sin pruebas automatizadas (−2).
- Pequeña deuda técnica: código muerto, duplicación, import sin uso (−1).

---

_Informe generado durante la UAT. No se implementaron correcciones: los
hallazgos quedan documentados para priorizar en v1.1._

---

# Re-UAT — v1.1 (calidad y estabilidad) · 2026-06-29

Re-ejecución tras aplicar las correcciones en la rama `fix/v1.1-quality`.

## Comparación v1.0 → v1.1

| Métrica | v1.0 | v1.1 |
|---|---|---|
| Developer Workstation Score | 88 / 100 | **98 / 100** 🟢 |
| Bugs abiertos | 1 (BUG-001) | **0** |
| Advertencias de calidad | 9 | **0** |
| Sección 3 (Apply) | 3/4 | **4/4** |
| Pruebas automatizadas (Pester) | 0 | **12 (12 ✅)** |
| Cobertura estimada | ~88 % | **~93 %** |

## Bugs corregidos

- ✅ **BUG-001 — `optimize -Apply` ahora es idempotente.** Detección por nombre
  del plan (`Get-DWIsHighPerf`) y reutilización del plan existente. Verificado:
  dos `-Apply` seguidos → "No hay cambios pendientes", **0 backups nuevos**, **1
  solo** plan "Alto rendimiento". Cubierto por prueba de regresión Pester.
- ✅ (extra hallado) **Ruta del reporte de `audit`**: ya no escribe en
  `scripts/docs/`; usa `Get-DWPath` → `docs/AUDIT_REPORT.md`.

## Advertencias eliminadas (9/9)

| ID | Estado |
|---|---|
| W-01 `dw help` "[pendiente]" / typo "cachas" | ✅ corregido (0 ocurrencias) |
| W-02 `ARCHITECTURE.md` desactualizado | ✅ actualizado |
| W-03 import `DW.Backup` sin uso en doctor | ✅ eliminado |
| W-04 `01-audit` standalone | ✅ ahora usa la librería (logs + Get-DWPath) |
| W-05 código muerto (`Invoke-DWChange`, `Backup-DWFile`) | ✅ eliminado |
| W-06 duplicación `Get-Tool`/`Get-ToolVersion` | ✅ unificado en `Get-DWToolInfo` |
| W-07 `--Project` inconsistente / no documentado | ✅ `-Project` canónico + documentado en help (`--Project` queda como alias) |
| W-08 typo "cachas" | ✅ corregido |
| W-09 comando desconocido salía con código 0 | ✅ ahora **exit 2** |

## Cobertura nueva

- **Pruebas Pester** (`tests/DW.Tests.ps1`): superficie pública de la librería,
  **regresión de BUG-001**, `Get-DWToolInfo`, parseo de config y **round-trip
  real de reversión** en el registro. 12/12 ✅.
- Cobertura automatizada pasa de 0 % a una base sólida; el resto sigue cubierto
  por la UAT manual.

## Developer Workstation Score: **98 / 100** 🟢

El −2 restante corresponde a **límites de cobertura** (sin pruebas en vivo de
"sin admin"/"sin Internet"; Pester 3.4 en lugar de 5), no a defectos abiertos.
