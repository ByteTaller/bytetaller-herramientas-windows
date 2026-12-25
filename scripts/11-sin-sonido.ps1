# ============================================================
# ByteTaller - Herramientas de Windows
# 11 - Sin sonido
# ------------------------------------------------------------
# Que hace: reinicia los servicios de audio de Windows
# (Audiosrv y AudioEndpointBuilder) y lista los
# dispositivos de salida de sonido detectados.
# Que cambia: solo reinicia los servicios de audio.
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
Start-Transcript -Path (Join-Path $carpetaLogs "sonido-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Sin sonido' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Reiniciando los servicios de audio...'
Restart-Service -Name 'AudioEndpointBuilder' -Force -ErrorAction SilentlyContinue
Restart-Service -Name 'Audiosrv' -Force -ErrorAction SilentlyContinue
Get-Service 'Audiosrv' | ForEach-Object { Write-Host ("   Servicio de audio: " + $_.Status) }

Write-Host ''
Write-Host '2) Dispositivos de sonido detectados:'
Get-PnpDevice -Class 'AudioEndpoint' -Status 'OK' -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host ("   - " + $_.FriendlyName)
}
Write-Host ''
Write-Host 'Si sigue sin sonido: clic derecho en el icono del altavoz > Configuracion de sonido,'
Write-Host 'y comprueba que la salida elegida es la correcta (altavoces, auriculares o el monitor).'
Write-Host 'Prueba tambien el volumen fisico y otro programa: a veces el problema es de una sola aplicacion.'

Stop-Transcript | Out-Null
