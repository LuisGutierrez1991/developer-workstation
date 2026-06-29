import { useCallback, useEffect, useState } from "react";
import "./App.css";
import type { DwStatus, SectionId } from "./types";
import { getStatus } from "./api";
import { Sidebar } from "./components/Sidebar";
import { Dashboard } from "./views/Dashboard";
import { Status } from "./views/Status";
import { Doctor } from "./views/Doctor";
import { Reports } from "./views/Reports";
import { Settings } from "./views/Settings";

const TITLES: Record<SectionId, string> = {
  dashboard: "Dashboard",
  doctor: "Doctor",
  status: "Status",
  reports: "Reports",
  settings: "Settings",
};

function App() {
  const [section, setSection] = useState<SectionId>("dashboard");
  const [status, setStatus] = useState<DwStatus | null>(null);
  const [error, setError] = useState<string>("");
  const [loading, setLoading] = useState(false);

  const refresh = useCallback(async () => {
    setLoading(true);
    setError("");
    try {
      setStatus(await getStatus());
    } catch (e) {
      setError(String(e));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void refresh();
  }, [refresh]);

  const needsStatus = section === "dashboard" || section === "status" || section === "doctor" || section === "reports";

  return (
    <div className="layout">
      <Sidebar active={section} onSelect={setSection} />

      <div className="main">
        <header className="header">
          <h1>{TITLES[section]}</h1>
          <div className="header-actions">
            {status && <span className="muted">{status.computer}</span>}
            <button className="ghost-btn" onClick={() => void refresh()} disabled={loading}>
              {loading ? "Actualizando…" : "↻ Refrescar"}
            </button>
          </div>
        </header>

        <div className="content">
          {error && (
            <div className="error">
              <strong>No se pudo leer el estado.</strong> {error}
              <div className="hint">
                Verifica que exista <code>C:\Dev\developer-workstation\dw.ps1</code>.
              </div>
            </div>
          )}

          {needsStatus && !status && !error && (
            <div className="muted">Cargando estado del sistema…</div>
          )}

          {section === "dashboard" && status && <Dashboard status={status} />}
          {section === "status" && status && <Status status={status} />}
          {section === "doctor" && status && <Doctor status={status} />}
          {section === "reports" && status && <Reports status={status} />}
          {section === "settings" && <Settings />}
        </div>
      </div>
    </div>
  );
}

export default App;
