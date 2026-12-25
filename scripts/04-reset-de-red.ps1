# ============================================================
# ByteTaller - Herramientas de Windows
# 04 - Reset de red completo
# ------------------------------------------------------------
# Que hace: limpia la cache DNS, reinicia Winsock y la pila
# TCP/IP, restablece el proxy de Windows y (con confirmacion)
# libera y renueva la direccion IP.
# Para PCs que "no conectan": sin internet, no llegan al
# servidor, errores de red despues de cambios o infecciones.
# Que cambia: la configuracion de red vuelve a sus valores
# base. Las contrasenas WiFi guardadas NO se borran.
# Requiere administrador: SI (el script se eleva solo).
# OJO: al final hace falta REINICIAR la PC para que el reset
# de Winsock/TCP-IP surta efecto. Si estas conectado por
# soporte remoto, el paso de liberar/renovar la IP puede
# cortar la sesion unos segundos.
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
Start-Transcript -Path (Join-Path $carpetaLogs "reset-red-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Reset de red completo' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Limpiando la cache DNS...'
ipconfig /flushdns | Out-Host

Write-Host '2) Reiniciando Winsock...'
netsh winsock reset | Out-Host

Write-Host '3) Reiniciando la pila TCP/IP...'
netsh int ip reset | Out-Host

Write-Host '4) Restableciendo el proxy de Windows...'
netsh winhttp reset proxy | Out-Host

Write-Host ''
$resp = Read-Host 'Quieres liberar y renovar la direccion IP ahora? (esto corta la red unos segundos) [S/N]'
if ($resp -match '^[Ss]') {
    Write-Host '5) Liberando y renovando la IP...'
    ipconfig /release | Out-Host
    Start-Sleep -Seconds 2
    ipconfig /renew | Out-Host
} else {
    Write-Host '5) Paso de IP omitido.'
}

Write-Host ''
Write-Host 'Listo. REINICIA la PC para completar el reset de red.' -ForegroundColor Green
Stop-Transcript | Out-Null
