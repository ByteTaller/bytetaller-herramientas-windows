# ============================================================
# ByteTaller - Herramientas de Windows
# 13 - Hora y fecha incorrectas
# ------------------------------------------------------------
# Que hace: pone el servicio de hora de Windows en
# automatico, lo reinicia y fuerza la sincronizacion con
# el servidor de tiempo de Microsoft. Muestra la hora
# antes y despues.
# Por que importa: con la hora mal, las paginas seguras
# (HTTPS) dan error de certificado y muchas aplicaciones
# no dejan iniciar sesion.
# Que cambia: el servicio de hora y la hora del sistema.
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
Start-Transcript -Path (Join-Path $carpetaLogs "hora-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Hora y fecha incorrectas' -ForegroundColor Cyan
Write-Host ''

Write-Host ("Hora actual del sistema: " + (Get-Date))
Write-Host ''
Write-Host '1) Ajustando el servicio de hora (W32Time) en automatico...'
Set-Service -Name 'W32Time' -StartupType Automatic
Restart-Service -Name 'W32Time' -Force -ErrorAction SilentlyContinue

Write-Host '2) Configurando el servidor de tiempo y sincronizando...'
w32tm /config /manualpeerlist:"time.windows.com,0x8" /syncfromflags:manual /reliable:no /update | Out-Host
Restart-Service -Name 'W32Time' -Force -ErrorAction SilentlyContinue
w32tm /resync /force | Out-Host

Write-Host ''
Write-Host ("Hora despues de sincronizar: " + (Get-Date))
Write-Host 'Si la hora sigue mal tras reiniciar, la pila interna de la placa (CMOS) puede estar agotada: en PCs de escritorio se cambia en minutos.'

Stop-Transcript | Out-Null
