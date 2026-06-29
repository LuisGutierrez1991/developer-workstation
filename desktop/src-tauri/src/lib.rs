// Developer Workstation Desktop — spike
// Ejecuta el backend existente (dw.ps1) y devuelve la salida.
// NOTA: este spike SOLO usa el comando de SOLO LECTURA `dw status --json`.
// No hay acciones -Apply ni nada que modifique el sistema.

use std::process::Command;

// Ruta al clon existente del backend (decision del spike: apuntar al clon).
// En fases siguientes esto vendra de un setting configurable (workstationPath).
const DW_SCRIPT: &str = r"C:\Dev\developer-workstation\dw.ps1";

/// Ejecuta `dw status --json` y devuelve el JSON (string) o un error.
#[tauri::command]
fn run_dw_status_json() -> Result<String, String> {
    let mut cmd = Command::new("powershell");
    // Argumentos SIEMPRE como array (nunca string concatenado) -> sin inyeccion.
    cmd.args([
        "-NoProfile",
        "-ExecutionPolicy",
        "Bypass",
        "-File",
        DW_SCRIPT,
        "status",
        "--json",
    ]);

    // En Windows, evita que parpadee una consola al lanzar PowerShell.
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

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_opener::init())
        .invoke_handler(tauri::generate_handler![run_dw_status_json])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}
