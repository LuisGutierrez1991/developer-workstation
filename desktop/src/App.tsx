import { useEffect, useState } from "react";
import { invoke } from "@tauri-apps/api/core";
import "./App.css";

// Contrato con `dw status --json` (schemaVersion 1).
type DwStatus = {
  schemaVersion: number;
  generatedAt: string;
  computer: string;
  user: string;
  disk: { drive: string; freeGB: number; sizeGB: number; minFreeGB: number; status: string };
  battery: { present: boolean; percent?: number; pluggedIn?: boolean; status?: string };
  docker: { installed: boolean; service: string };
  tools: string[];
  project: { name: string; repoPath: string; exists: boolean };
  reports: Record<string, { exists: boolean; modified: string | null }>;
};

function StatCard(props: { label: string; value: string; tone?: string }) {
  return (
    <div className={`card ${props.tone ?? ""}`}>
      <div className="card-label">{props.label}</div>
      <div className="card-value">{props.value}</div>
    </div>
  );
}

function App() {
  const [raw, setRaw] = useState("");
  const [status, setStatus] = useState<DwStatus | null>(null);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);

  async function load() {
    setLoading(true);
    setError("");
    try {
      const out = await invoke<string>("run_dw_status_json");
      setRaw(out);
      setStatus(JSON.parse(out) as DwStatus);
    } catch (e) {
      setError(String(e));
      setStatus(null);
      setRaw("");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void load();
  }, []);

  return (
    <main className="app">
      <header className="topbar">
        <div>
          <h1>Developer Workstation Desktop</h1>
          <span className="subtitle">spike · solo lectura · backend: dw.ps1 status --json</span>
        </div>
        <button className="run-btn" onClick={() => void load()} disabled={loading}>
          {loading ? "Ejecutando…" : "Run dw status --json"}
        </button>
      </header>

      {error && (
        <div className="error">
          <strong>Error:</strong> {error}
          <div className="hint">
            ¿Existe <code>C:\Dev\developer-workstation\dw.ps1</code>? Este spike apunta a ese clon.
          </div>
        </div>
      )}

      {status && (
        <>
          <section className="cards">
            <StatCard
              label="Disco"
              value={`${status.disk.freeGB} / ${status.disk.sizeGB} GB`}
              tone={status.disk.status === "OK" ? "ok" : "warn"}
            />
            <StatCard
              label="Bateria"
              value={
                status.battery.present
                  ? `${status.battery.percent}% ${status.battery.pluggedIn ? "(enchufado)" : "(bateria)"}`
                  : "no detectada"
              }
              tone={status.battery.status === "WARN" ? "warn" : "ok"}
            />
            <StatCard
              label="Docker"
              value={status.docker.installed ? status.docker.service : "no instalado"}
            />
            <StatCard
              label={`Repo · ${status.project.name}`}
              value={status.project.exists ? "encontrado" : "no encontrado"}
              tone={status.project.exists ? "ok" : "warn"}
            />
            <StatCard label="Herramientas" value={status.tools.join(", ") || "—"} />
            <StatCard
              label="Ultimo doctor"
              value={status.reports.doctor?.modified?.replace("T", " ") ?? "—"}
            />
          </section>

          <section className="json-block">
            <div className="json-head">
              <span>Salida cruda (schemaVersion {status.schemaVersion})</span>
              <span className="muted">{status.computer} · {status.generatedAt.replace("T", " ")}</span>
            </div>
            <pre>{raw}</pre>
          </section>
        </>
      )}
    </main>
  );
}

export default App;
