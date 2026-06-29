import { useEffect, useState } from "react";
import type { DwStatus } from "../types";
import { readReport } from "../api";
import { Markdown } from "../components/Markdown";

export function Doctor(props: { status: DwStatus }) {
  const s = props.status;
  const [md, setMd] = useState<string>("");
  const [error, setError] = useState<string>("");
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    let alive = true;
    if (!s.reports.doctor?.exists) return;
    setLoading(true);
    readReport("docs/DEV_ENVIRONMENT_REPORT.md")
      .then((c) => alive && setMd(c))
      .catch((e) => alive && setError(String(e)))
      .finally(() => alive && setLoading(false));
    return () => {
      alive = false;
    };
  }, [s.reports.doctor?.modified]);

  return (
    <div className="view">
      <h2 className="view-title">Doctor</h2>
      <p className="muted">
        Diagnóstico del entorno. La app muestra el <strong>último reporte</strong> generado
        (solo lectura). Para regenerarlo, ejecuta <code>dw doctor</code> en una terminal.
      </p>

      {s.score.available && (
        <div className="score-strip">
          <span className="score-big">{s.score.value}</span>
          <span className="muted">/ {s.score.max}</span>
          <span className="pill ok">OK {s.score.ok ?? "—"}</span>
          <span className="pill warn">WARN {s.score.warn ?? "—"}</span>
          <span className="pill error">ERR {s.score.error ?? "—"}</span>
        </div>
      )}

      {!s.reports.doctor?.exists && (
        <div className="empty-block">
          Aún no hay reporte de Doctor. Ejecuta <code>dw doctor</code> y vuelve a esta pantalla.
        </div>
      )}
      {loading && <div className="muted">Cargando reporte…</div>}
      {error && <div className="error">{error}</div>}
      {md && <Markdown content={md} />}
    </div>
  );
}
