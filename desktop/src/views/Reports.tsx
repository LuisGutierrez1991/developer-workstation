import { useEffect, useState } from "react";
import type { DwStatus } from "../types";
import { readReport, REPORT_FILES } from "../api";
import { Markdown } from "../components/Markdown";

function fmt(ts?: string | null): string {
  if (!ts) return "—";
  return ts.replace("T", " ").slice(0, 16);
}

export function Reports(props: { status: DwStatus }) {
  const s = props.status;
  const available = Object.entries(REPORT_FILES).filter(([k]) => s.reports[k]?.exists);
  const [selected, setSelected] = useState<string>(available[0]?.[0] ?? "");
  const [md, setMd] = useState<string>("");
  const [error, setError] = useState<string>("");
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!selected) return;
    const meta = REPORT_FILES[selected];
    if (!meta) return;
    let alive = true;
    setLoading(true);
    setError("");
    readReport(meta.file)
      .then((c) => alive && setMd(c))
      .catch((e) => alive && setError(String(e)))
      .finally(() => alive && setLoading(false));
    return () => {
      alive = false;
    };
  }, [selected]);

  return (
    <div className="view">
      <h2 className="view-title">Reports</h2>
      <p className="muted">Reportes Markdown generados en <code>docs/</code> (solo lectura).</p>

      {available.length === 0 ? (
        <div className="empty-block">No hay reportes generados todavía.</div>
      ) : (
        <div className="reports-layout">
          <div className="reports-list">
            {available.map(([key, meta]) => (
              <button
                key={key}
                className={`report-item ${selected === key ? "active" : ""}`}
                onClick={() => setSelected(key)}
              >
                <span>{meta.label}</span>
                <span className="muted">{fmt(s.reports[key]?.modified)}</span>
              </button>
            ))}
          </div>
          <div className="reports-content">
            {loading && <div className="muted">Cargando…</div>}
            {error && <div className="error">{error}</div>}
            {md && <Markdown content={md} />}
          </div>
        </div>
      )}
    </div>
  );
}
