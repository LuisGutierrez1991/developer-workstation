// Developer Workstation Desktop — MVP (solo lectura)
// La app es una cascara visual: ejecuta el backend existente (dw.ps1) y lee
// reportes/config. NO reimplementa logica. NO hay acciones -Apply.

use std::process::Command;

// Decision del MVP: apuntar al clon existente del backend.
// En una fase siguiente esto vendra de un setting configurable (workstationPath).
const DW_ROOT: &str = r"C:\Dev\developer-workstation";

/// Ruta al script dw.ps1, derivada de DW_ROOT (evita duplicar la ruta).
fn dw_script() -> String {
    format!(r"{DW_ROOT}\dw.ps1")
}

/// Ejecuta `dw status --json` (SOLO LECTURA) y devuelve el JSON.
#[tauri::command]
fn run_dw_status_json() -> Result<String, String> {
    let mut cmd = Command::new("powershell");
    // Argumentos SIEMPRE como array (nunca string concatenado) -> sin inyeccion.
    cmd.args([
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        &dw_script(),
        "status",
        "--json",
    ]);

    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        cmd.creation_flags(CREATE_NO_WINDOW);
    }

    let output = cmd
        .output()
        .map_err(|e| format!("No se pudo ejecutar PowerShell: {e}"))?;

    if !output.status.success() {
        let err = String::from_utf8_lossy(&output.stderr);
        return Err(format!("`dw status --json` fallo: {err}"));
    }

    Ok(String::from_utf8_lossy(&output.stdout).trim().to_string())
}

/// Lee un archivo de SOLO LECTURA bajo el repo (solo docs/ o config/).
/// Con proteccion contra path traversal.
#[tauri::command]
fn read_dw_file(rel: String) -> Result<String, String> {
    let norm = rel.replace('\\', "/");
    if norm.contains("..") || norm.contains(':') || norm.starts_with('/') {
        return Err("Ruta no permitida".into());
    }
    if !(norm.starts_with("docs/") || norm.starts_with("config/")) {
        return Err("Solo se permiten archivos en docs/ o config/".into());
    }
    let path = std::path::Path::new(DW_ROOT).join(&norm);
    std::fs::read_to_string(&path).map_err(|e| format!("No se pudo leer {}: {e}", path.display()))
}

/// Devuelve la ruta del backend que usa la app (para Settings).
#[tauri::command]
fn dw_root() -> String {
    DW_ROOT.to_string()
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![
            run_dw_status_json,
            read_dw_file,
            dw_root
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
