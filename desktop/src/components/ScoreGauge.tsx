// Indicador circular del Developer Score (SVG, sin dependencias).
export function ScoreGauge(props: {
  value: number;
  max: number;
  ok?: number | null;
  warn?: number | null;
  error?: number | null;
}) {
  const pct = props.max > 0 ? Math.min(100, (props.value / props.max) * 100) : 0;
  const tone = props.value >= 85 ? "ok" : props.value >= 60 ? "warn" : "error";
  const r = 54;
  const c = 2 * Math.PI * r;
  const dash = (pct / 100) * c;

  return (
    <div className="gauge">
      <svg width="140" height="140" viewBox="0 0 140 140">
        <circle cx="70" cy="70" r={r} className="gauge-track" />
        <circle
          cx="70"
          cy="70"
          r={r}
          className={`gauge-arc tone-${tone}`}
          strokeDasharray={`${dash} ${c}`}
          transform="rotate(-90 70 70)"
        />
        <text x="70" y="66" className="gauge-value">{props.value}</text>
        <text x="70" y="88" className="gauge-max">/ {props.max}</text>
      </svg>
      <div className="gauge-legend">
        <span className="dot-ok" /> OK {props.ok ?? "—"}
        <span className="dot-warn" /> WARN {props.warn ?? "—"}
        <span className="dot-error" /> ERR {props.error ?? "—"}
      </div>
    </div>
  );
}
