# ============================================================
# ByteTaller - Herramientas de Windows
# 15 - Crear punto de restauracion
# ------------------------------------------------------------
# Que hace: activa la proteccion del sistema en C: (si
# estaba apagada) y crea un punto de restauracion con la
# fecha de hoy, identificado como ByteTaller.
# Para que sirve: si algo sale mal despues (un programa,
# un driver, una actualizacion), Windows puede volver a
# este punto sin tocar tus documentos.
# Que cambia: activa Restaurar sistema en C: y crea el
# punto. No borra nada.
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
Start-Transcript -Path (Join-Path $carpetaLogs "restauracion-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Crear punto de restauracion' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Activando la proteccion del sistema en C:...'
Enable-ComputerRestore -Drive 'C:\' -ErrorAction SilentlyContinue
# Permitir mas de un punto al dia (Windows limita la frecuencia por defecto)
New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force -ErrorAction SilentlyContinue | Out-Null
Write-Host '   Hecho.'

Write-Host '2) Creando el punto de restauracion...'
$desc = 'ByteTaller - ' + (Get-Date -Format 'yyyy-MM-dd HH:mm')
Checkpoint-Computer -Description $desc -RestorePointType 'MODIFY_SETTINGS'
Write-Host ("   Punto creado: " + $desc)
Write-Host ''
Write-Host 'Para usarlo un dia: busca "Restaurar sistema" en el menu Inicio y elige este punto.'

Stop-Transcript | Out-Null
