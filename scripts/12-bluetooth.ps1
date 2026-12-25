# ============================================================
# ByteTaller - Herramientas de Windows
# 12 - Bluetooth no funciona
# ------------------------------------------------------------
# Que hace: reinicia el servicio de Bluetooth y lista los
# dispositivos Bluetooth detectados. Con confirmacion,
# reinicia el adaptador Bluetooth.
# Que cambia: el servicio (y el adaptador, si aceptas) se
# reinician. Los dispositivos emparejados NO se borran.
# OJO: reiniciar el adaptador desconecta ratones y
# auriculares Bluetooth unos segundos.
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
Start-Transcript -Path (Join-Path $carpetaLogs "bluetooth-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Bluetooth no funciona' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Reiniciando el servicio de Bluetooth (bthserv)...'
Restart-Service -Name 'bthserv' -Force -ErrorAction SilentlyContinue
Get-Service 'bthserv' | ForEach-Object { Write-Host ("   Servicio Bluetooth: " + $_.Status) }

Write-Host ''
Write-Host '2) Dispositivos Bluetooth detectados:'
Get-PnpDevice -Class 'Bluetooth' -Status 'OK' -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host ("   - " + $_.FriendlyName)
}

$bt = Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'Bluetooth' }
if ($bt) {
    Write-Host ''
    $resp = Read-Host 'Quieres reiniciar el adaptador Bluetooth? (desconecta los accesorios unos segundos) [S/N]'
    if ($resp -match '^[Ss]') {
        foreach ($a in $bt) {
            Disable-NetAdapter -Name $a.Name -Confirm:$false
            Start-Sleep -Seconds 3
            Enable-NetAdapter -Name $a.Name -Confirm:$false
        }
        Write-Host '   Adaptador reiniciado.'
    } else {
        Write-Host '   Reinicio del adaptador omitido.'
    }
}
Write-Host ''
Write-Host 'Si un accesorio concreto no conecta: quitalo en Configuracion > Bluetooth y dispositivos, y vuelve a emparejarlo.'

Stop-Transcript | Out-Null
