// Capa de acceso al backend (Rust -> dw.ps1). Todo SOLO LECTURA.
import { invoke } from "@tauri-apps/api/core";
import type { DwStatus } from "./types";

export async function getStatus(): Promise<DwStatus> {
  const raw = await invoke<string>("run_dw_status_json");
  return JSON.parse(raw) as DwStatus;
}

export async function readReport(rel: string): Promise<string> {
  return await invoke<string>("read_dw_file", { rel });
}

export async function getDwRoot(): Promise<string> {
  return await invoke<string>("dw_root");
}

// Mapa de reportes conocidos -> archivo en docs/
export const REPORT_FILES: Record<string, { label: string; file: string }> = {
  doctor: { label: "Developer Environment (Doctor)", file: "docs/DEV_ENVIRONMENT_REPORT.md" },
  maintenance: { label: "Maintenance", file: "docs/MAINTENANCE_REPORT.md" },
  audit: { label: "Auditoría del sistema", file: "docs/AUDIT_REPORT.md" },
  optimize: { label: "Plan de optimización", file: "docs/OPTIMIZATION_PLAN.md" },
  launcher: { label: "Launcher", file: "docs/LAUNCHER_GUIDE.md" },
};
