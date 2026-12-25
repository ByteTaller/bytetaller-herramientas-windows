# ============================================================
# ByteTaller - Herramientas de Windows
# 05 - Reparar impresoras (cola de impresion)
# ------------------------------------------------------------
# Que hace: detiene el servicio de impresion (spooler),
# borra los trabajos atascados en la cola y vuelve a iniciar
# el servicio. Al final lista las impresoras y su estado.
# Para cuando una impresora "no imprime" por un trabajo
# trabado bloqueando toda la cola.
# Que cambia: se cancelan TODOS los trabajos de impresion
# pendientes en esta PC. Nada mas.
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
Start-Transcript -Path (Join-Path $carpetaLogs "impresoras-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Reparar impresoras' -ForegroundColor Cyan
Write-Host 'Esto cancela TODOS los trabajos de impresion pendientes en esta PC.'
$resp = Read-Host 'Continuar? [S/N]'
if ($resp -notmatch '^[Ss]') {
    Write-Host 'Cancelado. No se hizo ningun cambio.'
    Stop-Transcript | Out-Null
    exit
}

Write-Host '1) Deteniendo el servicio de impresion...'
try { Stop-Service -Name 'Spooler' -Force -ErrorAction Stop; Write-Host '   - Spooler detenido' }
catch { Write-Host "   - No se pudo detener el spooler ($($_.Exception.Message))" }

Write-Host '2) Borrando trabajos atascados...'
$cola = "$env:SystemRoot\System32\spool\PRINTERS"
$antes = (Get-ChildItem -Path $cola -File -ErrorAction SilentlyContinue).Count
Get-ChildItem -Path $cola -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
Write-Host "   - Archivos en la cola antes de limpiar: $antes"

Write-Host '3) Iniciando el servicio de impresion...'
try { Start-Service -Name 'Spooler' -ErrorAction Stop; Write-Host '   - Spooler iniciado' }
catch { Write-Host "   - No se pudo iniciar el spooler ($($_.Exception.Message))" }

Write-Host ''
Write-Host 'Impresoras instaladas:'
try {
    Get-Printer | ForEach-Object { Write-Host ("- " + $_.Name + '  [' + $_.PrinterStatus + ']') }
} catch { Write-Host 'No se pudo listar las impresoras.' }

Write-Host ''
Write-Host 'Listo. Manda una pagina de prueba desde la impresora que fallaba.' -ForegroundColor Green
Stop-Transcript | Out-Null
