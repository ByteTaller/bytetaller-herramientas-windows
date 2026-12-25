# ============================================================
# ByteTaller - Herramientas de Windows
# 22 - Windows Defender desactivado
# ------------------------------------------------------------
# Que hace: comprueba el estado de la proteccion de
# Windows Defender, arranca sus servicios, reactiva la
# proteccion en tiempo real si estaba apagada, actualiza
# las definiciones y, solo si lo confirmas, corre un
# escaneo rapido.
# Para: Windows avisa que la proteccion esta desactivada
# o el escudo de Seguridad aparece con una X roja.
# Que cambia: la proteccion en tiempo real queda
# encendida y las definiciones actualizadas. Si tienes
# OTRO antivirus instalado, Defender se apaga solo a
# proposito: esta herramienta lo detecta y no lo fuerza.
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
Start-Transcript -Path (Join-Path $carpetaLogs "defender-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Windows Defender desactivado' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Antivirus registrados en esta PC:'
$antivirus = Get-CimInstance -Namespace 'root\SecurityCenter2' -ClassName 'AntivirusProduct' -ErrorAction SilentlyContinue
if ($antivirus) {
    $antivirus | ForEach-Object { Write-Host ("   - " + $_.displayName) }
} else {
    Write-Host '   Windows no reporta ningun antivirus registrado.'
}

Write-Host ''
Write-Host '2) Estado de Windows Defender:'
$estado = Get-MpComputerStatus -ErrorAction SilentlyContinue
if ($estado) {
    Write-Host ("   Antivirus activo:            " + $estado.AntivirusEnabled)
    Write-Host ("   Proteccion en tiempo real:   " + $estado.RealTimeProtectionEnabled)
    Write-Host ("   Proteccion contra manipulacion: " + $estado.IsTamperProtected)
    Write-Host ("   Definiciones actualizadas:   " + $estado.AntivirusSignatureLastUpdated)
    Write-Host ("   Ultimo escaneo rapido:       " + $estado.QuickScanEndTime)
} else {
    Write-Host '   No se pudo leer el estado (puede haber otro antivirus al mando).'
}

Write-Host ''
Write-Host '3) Arrancando los servicios de seguridad...'
foreach ($nombre in @('WinDefend', 'SecurityHealthService', 'wscsvc')) {
    $svc = Get-Service -Name $nombre -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -ne 'Running') {
        Start-Service -Name $nombre -ErrorAction SilentlyContinue
    }
    if ($svc) {
        Get-Service -Name $nombre | ForEach-Object { Write-Host ("   " + $nombre + ": " + $_.Status) }
    }
}

Write-Host ''
Write-Host '4) Reactivando la proteccion en tiempo real...'
try {
    Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop
    Set-MpPreference -DisableBehaviorMonitoring $false -ErrorAction SilentlyContinue
    Set-MpPreference -DisableIOAVProtection $false -ErrorAction SilentlyContinue
    Write-Host '   Proteccion en tiempo real encendida.' -ForegroundColor Green
} catch {
    Write-Host '   No se pudo encender desde aqui. Causas tipicas:' -ForegroundColor Yellow
    Write-Host '   - Otro antivirus esta al mando (Defender se apaga solo).'
    Write-Host '   - La proteccion contra manipulacion exige hacerlo a mano:'
    Write-Host '     Configuracion > Privacidad y seguridad > Seguridad de'
    Write-Host '     Windows > Proteccion contra virus y amenazas.'
}

Write-Host ''
Write-Host '5) Actualizando las definiciones de virus...'
try {
    Update-MpSignature -ErrorAction Stop
    Write-Host '   Definiciones actualizadas.'
} catch {
    Write-Host '   No se pudieron actualizar ahora (revisa tu internet).' -ForegroundColor Yellow
}

Write-Host ''
$resp = Read-Host 'Quieres correr un escaneo rapido ahora? (tarda unos minutos) [S/N]'
if ($resp -match '^[Ss]') {
    Write-Host '   Escaneando... no cierres esta ventana.'
    Start-MpScan -ScanType QuickScan -ErrorAction SilentlyContinue
    $amenazas = Get-MpThreatDetection -ErrorAction SilentlyContinue |
        Where-Object { $_.InitialDetectionTime -gt (Get-Date).AddDays(-1) }
    if ($amenazas) {
        Write-Host '   Se detectaron amenazas recientes: revisa Seguridad de Windows' -ForegroundColor Red
        Write-Host '   > Proteccion contra virus y amenazas > Historial de proteccion.'
    } else {
        Write-Host '   Escaneo terminado sin amenazas nuevas.' -ForegroundColor Green
    }
} else {
    Write-Host '   Escaneo omitido.'
}

Stop-Transcript | Out-Null
