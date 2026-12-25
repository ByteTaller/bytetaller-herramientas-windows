# ============================================================
# ByteTaller - Herramientas de Windows
# 17 - Pantalla negra / driver de video
# ------------------------------------------------------------
# Que hace: muestra el adaptador de video y su driver,
# limpia la cache de shaders de DirectX y, solo si lo
# confirmas, reinicia el adaptador de pantalla.
# Para: pantalla negra con el equipo encendido, imagen
# que se congela o parpadea, driver de video que falla.
# Que cambia: la cache de shaders se borra (Windows la
# regenera sola). Reiniciar el adaptador apaga la imagen
# unos segundos. Tus archivos NO se tocan.
# OJO: si estas conectado por acceso remoto, NO reinicies
# el adaptador: puedes perder la imagen de la sesion.
# Requiere administrador: SI (el script se eleva solo).
# Queda registro en la subcarpeta "logs".
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Elevar a administrador si hace falta ---
$esAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    Write-Host 'Este script necesita permisos de administrador. Abriendo ventana elevada...'
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
    exit
}

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "pantalla-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Pantalla negra / driver de video' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Adaptador(es) de video detectados:'
Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object {
    $fechaDriver = ''
    if ($_.DriverDate) { $fechaDriver = $_.DriverDate.ToString('yyyy-MM-dd') }
    Write-Host ("   - " + $_.Name + " | Driver " + $_.DriverVersion + " (" + $fechaDriver + ") | Estado: " + $_.Status)
}
Write-Host ''
Write-Host '   Monitores detectados:'
Get-PnpDevice -Class 'Monitor' -Status 'OK' -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host ("   - " + $_.FriendlyName)
}

Write-Host ''
Write-Host '2) Limpiando la cache de shaders de DirectX (se regenera sola)...'
$cache = Join-Path $env:LOCALAPPDATA 'D3DSCache'
if (Test-Path $cache) {
    Get-ChildItem $cache -Recurse -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host '   Cache limpia.'
} else {
    Write-Host '   No habia cache que limpiar.'
}

Write-Host ''
Write-Host '3) Reinicio del adaptador de pantalla (opcional).'
Write-Host '   La imagen se apagara unos segundos. Si estas por acceso remoto, responde N.'
$resp = Read-Host 'Quieres reiniciar el adaptador de pantalla ahora? [S/N]'
if ($resp -match '^[Ss]') {
    $adaptadores = Get-PnpDevice -Class 'Display' -Status 'OK' -ErrorAction SilentlyContinue
    foreach ($a in $adaptadores) {
        Write-Host ("   Reiniciando: " + $a.FriendlyName)
        Disable-PnpDevice -InstanceId $a.InstanceId -Confirm:$false -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 3
        Enable-PnpDevice -InstanceId $a.InstanceId -Confirm:$false -ErrorAction SilentlyContinue
    }
    Write-Host '   Adaptador reiniciado.'
} else {
    Write-Host '   Reinicio omitido.'
}

Write-Host ''
Write-Host 'Atajos que ayudan con pantalla negra:'
Write-Host '   - Win + Ctrl + Shift + B  reinicia el driver grafico al instante.'
Write-Host '   - Win + P                 cambia entre pantalla unica y duplicada.'
Write-Host '   - Revisa el cable (HDMI/DisplayPort) y prueba otra entrada del monitor.'
Write-Host 'Si el problema vuelve, instala el driver mas reciente del fabricante'
Write-Host '(Intel, AMD o NVIDIA) y corre la herramienta 03 (reparar el sistema).'

Stop-Transcript | Out-Null
