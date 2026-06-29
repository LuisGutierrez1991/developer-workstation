// Contrato con `dw status --json` (schemaVersion 2).

export type Health = "OK" | "WARN" | "ERROR" | "INFO";

export interface ReportInfo {
  exists: boolean;
  modified: string | null;
}

export interface DwStatus {
  schemaVersion: number;
  generatedAt: string;
  computer: string;
  user: string;
  overall: { status: Health; label: string };
  score: {
    available: boolean;
    value?: number;
    max?: number;
    ok?: number | null;
    warn?: number | null;
    error?: number | null;
    reportModified?: string;
  };
  disk: { drive: string; freeGB: number; sizeGB: number; minFreeGB: number; status: Health };
  ram: {
    present: boolean;
    totalGB?: number;
    freeGB?: number;
    usedGB?: number;
    usedPct?: number;
    status?: Health;
  };
  battery: { present: boolean; percent?: number; pluggedIn?: boolean; status?: Health };
  docker: { installed: boolean; service: string };
  tools: string[];
  project: { name: string; repoPath: string; exists: boolean };
  reports: Record<string, ReportInfo>;
}

export type SectionId = "dashboard" | "doctor" | "status" | "reports" | "settings";
