import { useEffect, useState } from "react";
import { getDwRoot, readReport } from "../api";

export function Settings() {
  const [root, setRoot] = useState<string>("");
  const [config, setConfig] = useState<string>("");
  const [error, setError] = useState<string>("");

  useEffect(() => {
    let alive = true;
    getDwRoot().then((r) => alive && setRoot(r)).catch(() => {});
    readReport("config/workstation.config.json")
      .then((c) => alive && setConfig(c))
      .catch((e) => alive && setError(String(e)));
    return () => {
      alive = false;
    };
  }, []);

  let project: { name?: string; repoPath?: string } = {};
  try {
    project = JSON.parse(config)?.project ?? {};
  } catch {
    /* config aún no cargada */
  }

  return (
    <div className="view">
      <h2 className="view-title">Settings</h2>
      <p className="muted">Configuración (solo lectura en esta versión).</p>

      <div className="kv">
        <div className="kv-row">
          <div className="kv-key">Backend (workstationPath)</div>
          <div className="kv-val">{root || "—"}</div>
        </div>
        <div className="kv-row">
          <div className="kv-key">Proyecto</div>
          <div className="kv-val">{project.name ?? "—"}</div>
        </div>
        <div className="kv-row">
          <div className="kv-key">Repo</div>
          <div className="kv-val">{project.repoPath ?? "—"}</div>
        </div>
        <div className="kv-row">
          <div className="kv-key">App</div>
          <div className="kv-val">Developer Workstation Desktop · v0.0.1 (MVP · solo lectura)</div>
        </div>
      </div>

      <h3 className="view-subtitle">config/workstation.config.json</h3>
      {error && <div className="error">{error}</div>}
      <pre className="config-view">{config || "cargando…"}</pre>
      <p className="muted">La edición con validación JSON llegará en una versión siguiente.</p>
    </div>
  );
}
