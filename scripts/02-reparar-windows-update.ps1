# ============================================================
# ByteTaller - Herramientas de Windows
# 02 - Reparar Windows Update
# ------------------------------------------------------------
# Que hace: detiene los servicios de actualizacion, renombra
# las carpetas de cache (SoftwareDistribution y catroot2) y
# vuelve a iniciar los servicios. Windows crea carpetas
# nuevas y reintenta las actualizaciones desde cero.
# Que cambia: las carpetas viejas NO se borran; quedan con el
# sufijo .old-FECHA junto a las nuevas. Si todo funciona,
# se pueden borrar a mano dias despues.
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
Start-Transcript -Path (Join-Path $carpetaLogs "windows-update-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Reparar Windows Update' -ForegroundColor Cyan
Write-Host ''

$servicios = 'wuauserv', 'bits', 'cryptsvc', 'msiserver'

Write-Host '1) Deteniendo servicios de actualizacion...'
foreach ($s in $servicios) {
    try { Stop-Service -Name $s -Force -ErrorAction Stop; Write-Host "   - $s detenido" }
    catch { Write-Host "   - $s : no se pudo detener (puede que ya estuviera detenido)" }
}

Write-Host '2) Renombrando carpetas de cache...'
$sufijo = Get-Date -Format 'yyyyMMdd-HHmm'
$carpetas = @(
    @{ Ruta = "$env:SystemRoot\SoftwareDistribution"; Nombre = 'SoftwareDistribution' },
    @{ Ruta = "$env:SystemRoot\System32\catroot2";    Nombre = 'catroot2' }
)
foreach ($c in $carpetas) {
    if (Test-Path $c.Ruta) {
        $nuevo = "$($c.Ruta).old-$sufijo"
        try {
            Rename-Item -Path $c.Ruta -NewName (Split-Path $nuevo -Leaf) -ErrorAction Stop
            Write-Host "   - $($c.Nombre) -> $($c.Nombre).old-$sufijo"
        } catch {
            Write-Host "   - $($c.Nombre): no se pudo renombrar ($($_.Exception.Message))"
        }
    } else {
        Write-Host "   - $($c.Nombre): no existe, nada que renombrar"
    }
}

Write-Host '3) Iniciando servicios...'
foreach ($s in $servicios) {
    try { Start-Service -Name $s -ErrorAction Stop; Write-Host "   - $s iniciado" }
    catch { Write-Host "   - $s : no se pudo iniciar ($($_.Exception.Message))" }
}

Write-Host '4) Pidiendo a Windows que busque actualizaciones de nuevo...'
try { & "$env:SystemRoot\System32\UsoClient.exe" StartScan } catch { }

Write-Host ''
Write-Host 'Listo. Abre Configuracion > Windows Update y pulsa "Buscar actualizaciones".' -ForegroundColor Green
Write-Host 'Las carpetas viejas quedaron renombradas (.old); no se borro nada.'
Stop-Transcript | Out-Null
