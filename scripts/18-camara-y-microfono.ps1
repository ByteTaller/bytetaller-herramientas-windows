# ============================================================
# ByteTaller - Herramientas de Windows
# 18 - Camara y microfono
# ------------------------------------------------------------
# Que hace: comprueba que Windows permita a las apps usar
# la camara y el microfono (privacidad), reinicia el
# servicio de camara y lista los dispositivos detectados.
# Para: Zoom, Teams o Meet dicen que no hay camara o
# microfono, o la camara se ve negra.
# Que cambia: los permisos de privacidad de camara y
# microfono quedan en "Permitir" para tu usuario y el
# servicio de camara se reinicia. Nada se graba ni se
# envia a ningun sitio.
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
Start-Transcript -Path (Join-Path $carpetaLogs "camara-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Camara y microfono' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Permisos de privacidad (camara y microfono)...'
foreach ($disp in @('webcam', 'microphone')) {
    $ruta = "HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$disp"
    if (-not (Test-Path $ruta)) { New-Item -Path $ruta -Force | Out-Null }
    $antes = (Get-ItemProperty -Path $ruta -Name 'Value' -ErrorAction SilentlyContinue).Value
    Set-ItemProperty -Path $ruta -Name 'Value' -Value 'Allow'
    $rutaApps = Join-Path $ruta 'NonPackaged'
    if (-not (Test-Path $rutaApps)) { New-Item -Path $rutaApps -Force | Out-Null }
    Set-ItemProperty -Path $rutaApps -Name 'Value' -Value 'Allow'
    Write-Host ("   " + $disp + ": antes=" + $antes + " -> ahora=Allow (Permitir)")
}

Write-Host ''
Write-Host '2) Reiniciando el servicio de camara de Windows...'
$svc = Get-Service -Name 'FrameServer' -ErrorAction SilentlyContinue
if ($svc) {
    Restart-Service -Name 'FrameServer' -Force -ErrorAction SilentlyContinue
    Get-Service 'FrameServer' | ForEach-Object { Write-Host ("   Servicio de camara: " + $_.Status) }
} else {
    Write-Host '   Este Windows no tiene el servicio FrameServer; se omite.'
}

Write-Host ''
Write-Host '3) Dispositivos detectados:'
Write-Host '   Camaras:'
Get-PnpDevice -Class 'Camera' -Status 'OK' -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host ("   - " + $_.FriendlyName)
}
Get-PnpDevice -Class 'Image' -Status 'OK' -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host ("   - " + $_.FriendlyName)
}
Write-Host '   Entradas y salidas de audio:'
Get-PnpDevice -Class 'AudioEndpoint' -Status 'OK' -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host ("   - " + $_.FriendlyName)
}

Write-Host ''
Write-Host 'Listo. Cierra y vuelve a abrir Zoom/Teams/Meet y prueba la camara.'
Write-Host 'Si la camara sigue negra: revisa la tapa fisica de privacidad y la'
Write-Host 'tecla de camara del teclado (suele ser F8 o Fn + una tecla con camara).'

Stop-Transcript | Out-Null
