# ============================================================
# ByteTaller - Herramientas de Windows
# 10 - Problemas de WiFi
# ------------------------------------------------------------
# Que hace: reinicia el servicio de WiFi (WlanSvc), quita
# el ahorro de energia del adaptador inalambrico (causa
# comun de cortes) y, con confirmacion, reinicia el
# adaptador. Muestra las redes guardadas.
# Que cambia: el servicio y el adaptador se reinician; la
# opcion de ahorro de energia del adaptador queda apagada.
# Las contrasenas WiFi guardadas NO se borran.
# OJO: reiniciar el adaptador corta el WiFi unos segundos.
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
Start-Transcript -Path (Join-Path $carpetaLogs "wifi-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Problemas de WiFi' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Reiniciando el servicio de WiFi (WlanSvc)...'
Restart-Service -Name 'WlanSvc' -Force -ErrorAction SilentlyContinue
Write-Host '   Hecho.'

$wifi = Get-NetAdapter -Physical | Where-Object { $_.InterfaceDescription -match 'Wireless|Wi-Fi|802.11|WLAN' -or $_.Name -match 'Wi-Fi|Wireless' }
if (-not $wifi) {
    Write-Host ''
    Write-Host 'No se encontro adaptador WiFi en esta PC. Si es de escritorio con adaptador USB, revisa que este conectado.'
} else {
    foreach ($a in $wifi) {
        Write-Host ''
        Write-Host ("2) Adaptador: " + $a.Name + " (" + $a.InterfaceDescription + ")")
        Write-Host '   Apagando el ahorro de energia del adaptador (Windows no podra apagarlo para ahorrar)...'
        try {
            Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Disabled -ErrorAction Stop
            Write-Host '   Hecho.'
        } catch {
            Write-Host '   No se pudo cambiar en este modelo (algunos drivers no lo permiten). Se continua.'
        }
        Write-Host ''
        $resp = Read-Host ("Quieres reiniciar el adaptador " + $a.Name + "? (corta el WiFi unos segundos) [S/N]")
        if ($resp -match '^[Ss]') {
            Disable-NetAdapter -Name $a.Name -Confirm:$false
            Start-Sleep -Seconds 3
            Enable-NetAdapter -Name $a.Name -Confirm:$false
            Write-Host '   Adaptador reiniciado.'
        } else {
            Write-Host '   Reinicio del adaptador omitido.'
        }
    }
}

Write-Host ''
Write-Host '3) Redes WiFi guardadas en esta PC:'
netsh wlan show profiles | Out-Host
Write-Host 'Si el problema sigue: olvidala red problematica en Configuracion > Red e Internet > WiFi > Administrar redes conocidas, y vuelve a conectarte escribiendo la contrasena.'

Stop-Transcript | Out-Null
