import type { DwStatus } from "../types";
import { REPORT_FILES } from "../api";

function fmt(ts?: string | null): string {
  if (!ts) return "—";
  return ts.replace("T", " ").slice(0, 19);
}

export function Status(props: { status: DwStatus }) {
  const s = props.status;
  const rows: [string, string][] = [
    ["Equipo", `${s.computer} · ${s.user}`],
    ["Generado", fmt(s.generatedAt)],
    ["Schema", `v${s.schemaVersion}`],
    ["Estado general", `${s.overall.status} · ${s.overall.label}`],
    ["Disco", `${s.disk.freeGB} / ${s.disk.sizeGB} GB libres (${s.disk.status})`],
    ["RAM", s.ram.present ? `${s.ram.usedGB} / ${s.ram.totalGB} GB · ${s.ram.usedPct}% (${s.ram.status})` : "no disponible"],
    ["Batería", s.battery.present ? `${s.battery.percent}% · ${s.battery.pluggedIn ? "enchufado" : "batería"} (${s.battery.status})` : "no detectada"],
    ["Docker", s.docker.installed ? `instalado · servicio ${s.docker.service}` : "no instalado"],
    ["Herramientas", s.tools.join(", ") || "—"],
    ["Proyecto", `${s.project.name} · ${s.project.exists ? "encontrado" : "no encontrado"}`],
    ["Repo path", s.project.repoPath],
  ];

  return (
    <div className="view">
      <h2 className="view-title">Status del sistema</h2>
      <p className="muted">Fuente: <code>dw status --json</code> (solo lectura).</p>

      <div className="kv">
        {rows.map(([k, v]) => (
          <div className="kv-row" key={k}>
            <div className="kv-key">{k}</div>
            <div className="kv-val">{v}</div>
          </div>
        ))}
      </div>

      <h3 className="view-subtitle">Reportes generados</h3>
      <div className="kv">
        {Object.entries(REPORT_FILES).map(([key, meta]) => {
          const r = s.reports[key];
          return (
            <div className="kv-row" key={key}>
              <div className="kv-key">{meta.label}</div>
              <div className="kv-val">{r?.exists ? fmt(r.modified) : "— (no generado)"}</div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
