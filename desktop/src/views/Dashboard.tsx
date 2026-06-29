import type { DwStatus } from "../types";
import { Card } from "../components/Card";
import { ScoreGauge } from "../components/ScoreGauge";

function fmt(ts?: string | null): string {
  if (!ts) return "—";
  return ts.replace("T", " ").slice(0, 16);
}

export function Dashboard(props: { status: DwStatus }) {
  const s = props.status;
  const diskUsedPct = s.disk.sizeGB > 0 ? Math.round(((s.disk.sizeGB - s.disk.freeGB) / s.disk.sizeGB) * 100) : 0;

  return (
    <div className="view">
      {/* Estado general */}
      <div className={`overall tone-${s.overall.status.toLowerCase()}`}>
        <div>
          <div className="overall-label">Estado general</div>
          <div className="overall-value">{s.overall.label}</div>
        </div>
        <div className="overall-meta">
          <div>{s.computer}</div>
          <div className="muted">{fmt(s.generatedAt)}</div>
        </div>
      </div>

      <div className="dash-grid">
        {/* Developer Score */}
        <div className="panel score-panel">
          <div className="panel-title">Developer Score</div>
          {s.score.available ? (
            <ScoreGauge
              value={s.score.value ?? 0}
              max={s.score.max ?? 100}
              ok={s.score.ok}
              warn={s.score.warn}
              error={s.score.error}
            />
          ) : (
            <div className="empty">
              Aún no hay reporte de Doctor.
              <div className="muted">Ejecuta <code>dw doctor</code> para calcularlo.</div>
            </div>
          )}
        </div>

        {/* Tarjetas de sistema */}
        <div className="cards">
          <Card
            label="Disco"
            value={`${s.disk.freeGB} GB libres`}
            sub={`de ${s.disk.sizeGB} GB · mínimo ${s.disk.minFreeGB} GB`}
            tone={s.disk.status}
            bar={diskUsedPct}
          />
          <Card
            label="RAM"
            value={s.ram.present ? `${s.ram.usedGB} / ${s.ram.totalGB} GB` : "—"}
            sub={s.ram.present ? `${s.ram.usedPct}% en uso` : "no disponible"}
            tone={s.ram.status}
            bar={s.ram.usedPct}
          />
          <Card
            label="Batería"
            value={
              s.battery.present
                ? `${s.battery.percent}%`
                : "no detectada"
            }
            sub={s.battery.present ? (s.battery.pluggedIn ? "enchufado" : "con batería") : undefined}
            tone={s.battery.status}
            bar={s.battery.present ? s.battery.percent : undefined}
          />
          <Card
            label="Docker"
            value={s.docker.installed ? s.docker.service : "no instalado"}
            sub={s.docker.installed ? "Docker Desktop" : undefined}
            tone={s.docker.installed ? "INFO" : "WARN"}
          />
          <Card
            label={`Repo · ${s.project.name}`}
            value={s.project.exists ? "Encontrado" : "No encontrado"}
            sub={s.project.repoPath}
            tone={s.project.exists ? "OK" : "WARN"}
          />
          <Card
            label="Último Doctor"
            value={fmt(s.reports.doctor?.modified)}
            sub={s.reports.doctor?.exists ? "reporte disponible" : "sin reporte"}
            tone={s.reports.doctor?.exists ? "OK" : "INFO"}
          />
          <Card
            label="Última limpieza"
            value={fmt(s.reports.maintenance?.modified)}
            sub={s.reports.maintenance?.exists ? "maintenance report" : "sin reporte"}
            tone={s.reports.maintenance?.exists ? "OK" : "INFO"}
          />
          <Card
            label="Herramientas"
            value={s.tools.length ? s.tools.join(" · ") : "—"}
            tone="INFO"
          />
        </div>
      </div>
    </div>
  );
}
