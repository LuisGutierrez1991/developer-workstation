import type { SectionId } from "../types";

const ITEMS: { id: SectionId; label: string; icon: string }[] = [
  { id: "dashboard", label: "Dashboard", icon: "▣" },
  { id: "doctor", label: "Doctor", icon: "✚" },
  { id: "status", label: "Status", icon: "◉" },
  { id: "reports", label: "Reports", icon: "▤" },
  { id: "settings", label: "Settings", icon: "⚙" },
];

export function Sidebar(props: {
  active: SectionId;
  onSelect: (id: SectionId) => void;
}) {
  return (
    <aside className="sidebar">
      <div className="brand">
        <div className="brand-mark">DW</div>
        <div className="brand-text">
          <strong>Developer</strong>
          <span>Workstation</span>
        </div>
      </div>
      <nav className="nav">
        {ITEMS.map((it) => (
          <button
            key={it.id}
            className={`nav-item ${props.active === it.id ? "active" : ""}`}
            onClick={() => props.onSelect(it.id)}
          >
            <span className="nav-icon">{it.icon}</span>
            <span>{it.label}</span>
          </button>
        ))}
      </nav>
      <div className="sidebar-foot">
        <span className="muted">v0.0.1 · solo lectura</span>
      </div>
    </aside>
  );
}
