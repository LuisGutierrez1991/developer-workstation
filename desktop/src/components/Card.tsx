import type { Health } from "../types";
import type { ReactNode } from "react";

export function Card(props: {
  label: string;
  value: ReactNode;
  sub?: ReactNode;
  tone?: Health;
  bar?: number; // 0-100, opcional
}) {
  const tone = (props.tone ?? "INFO").toLowerCase();
  return (
    <div className={`card tone-${tone}`}>
      <div className="card-label">{props.label}</div>
      <div className="card-value">{props.value}</div>
      {props.bar !== undefined && (
        <div className="bar">
          <div className={`bar-fill tone-${tone}`} style={{ width: `${Math.min(100, Math.max(0, props.bar))}%` }} />
        </div>
      )}
      {props.sub && <div className="card-sub">{props.sub}</div>}
    </div>
  );
}
