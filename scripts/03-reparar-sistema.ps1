# ============================================================
# ByteTaller - Herramientas de Windows
# 03 - Reparar el sistema (DISM + SFC)
# ------------------------------------------------------------
# Que hace: ejecuta las dos herramientas oficiales de
# reparacion de Windows, en orden:
#   1) DISM /RestoreHealth - repara la imagen del sistema
#   2) SFC /scannow - verifica y repara archivos del sistema
# Que cambia: solo archivos de Windows que esten danados.
# Requiere administrador: SI (el script se eleva solo).
# Tiempo estimado: 20 a 60 minutos. No apagar la PC.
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
Start-Transcript -Path (Join-Path $carpetaLogs "reparar-sistema-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Reparar el sistema (DISM + SFC)' -ForegroundColor Cyan
Write-Host 'Esto puede tardar de 20 a 60 minutos. No apagues la PC.'
Write-Host ''

Write-Host '1) DISM: reparando la imagen de Windows...'
& dism.exe /Online /Cleanup-Image /RestoreHealth
Write-Host "   DISM termino con codigo $LASTEXITCODE"
Write-Host ''

Write-Host '2) SFC: verificando archivos del sistema...'
& sfc.exe /scannow
Write-Host "   SFC termino con codigo $LASTEXITCODE"
Write-Host ''

Write-Host 'Listo. Si DISM o SFC reportaron reparaciones, reinicia la PC.' -ForegroundColor Green
Write-Host 'El detalle completo quedo en el registro de la carpeta logs.'
Stop-Transcript | Out-Null
