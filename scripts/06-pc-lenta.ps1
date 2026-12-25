# ============================================================
# ByteTaller - Herramientas de Windows
# 06 - PC lenta (optimizacion)
# ------------------------------------------------------------
# Aplica los ajustes que mejor resultado han dado en PCs
# lentas SIN hardware danado:
#   1) SysMain (antes SuperFetch): se detiene y queda Manual.
#      En PCs con disco mecanico o poca RAM suele ser la
#      causa de disco al 100 %.
#   2) Telemetria (DiagTrack y dmwappushservice): se
#      deshabilita DiagTrack y dmwappush queda Manual.
#   3) Busqueda de Windows (WSearch): queda Manual y se
#      detiene. OJO: las busquedas de archivos seran mas
#      lentas; el correo de Outlook clasico usa este servicio.
#   4) Plan de energia: Alto rendimiento.
# Ademas lista los programas que arrancan con Windows
# (solo los muestra; NO deshabilita ninguno).
# Antes de cambiar nada, guarda el estado anterior de cada
# servicio y del plan de energia en la carpeta logs, y al
# final imprime como revertir cada cambio.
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
Start-Transcript -Path (Join-Path $carpetaLogs "pc-lenta-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - PC lenta (optimizacion)' -ForegroundColor Cyan
Write-Host ''

# --- Estado anterior (para poder revertir) ---
$rutaEstado = Join-Path $carpetaLogs "06-estado-anterior-$fecha.txt"
$serviciosObjetivo = 'SysMain', 'DiagTrack', 'dmwappushservice', 'WSearch'
"Estado anterior - $(Get-Date -Format 'yyyy-MM-dd HH:mm')" | Out-File $rutaEstado -Encoding UTF8
foreach ($nombre in $serviciosObjetivo) {
    $s = Get-Service -Name $nombre -ErrorAction SilentlyContinue
    if ($s) {
        "Servicio $nombre : Inicio=$($s.StartType) Estado=$($s.Status)" | Out-File $rutaEstado -Append -Encoding UTF8
    } else {
        "Servicio $nombre : no existe en esta PC" | Out-File $rutaEstado -Append -Encoding UTF8
    }
}
$planActivo = (powercfg /getactivescheme) -join ' '
"Plan de energia activo: $planActivo" | Out-File $rutaEstado -Append -Encoding UTF8
Write-Host "Estado anterior guardado en: $rutaEstado"

Write-Host ''
Write-Host 'Cambios que se van a aplicar:'
Write-Host '  1) SysMain: detener y dejar en Manual'
Write-Host '  2) DiagTrack: deshabilitar; dmwappushservice: Manual'
Write-Host '  3) WSearch: detener y dejar en Manual'
Write-Host '  4) Plan de energia: Alto rendimiento'
Write-Host ''
$resp = Read-Host 'Aplicar estos cambios? [S/N]'
if ($resp -notmatch '^[Ss]') {
    Write-Host 'Cancelado. No se hizo ningun cambio.'
    Stop-Transcript | Out-Null
    exit
}

function Ajustar-Servicio($nombre, $inicio, $detener) {
    $s = Get-Service -Name $nombre -ErrorAction SilentlyContinue
    if (-not $s) { Write-Host "   - $nombre : no existe en esta PC, omitido"; return }
    try {
        if ($detener -and $s.Status -eq 'Running') { Stop-Service -Name $nombre -Force -ErrorAction Stop }
        Set-Service -Name $nombre -StartupType $inicio -ErrorAction Stop
        Write-Host "   - $nombre : inicio $inicio"
    } catch {
        Write-Host "   - $nombre : no se pudo ajustar ($($_.Exception.Message))"
    }
}

Write-Host '1) SysMain...'
Ajustar-Servicio 'SysMain' 'Manual' $true
Write-Host '2) Telemetria...'
Ajustar-Servicio 'DiagTrack' 'Disabled' $true
Ajustar-Servicio 'dmwappushservice' 'Manual' $true
Write-Host '3) Busqueda de Windows (WSearch)...'
Ajustar-Servicio 'WSearch' 'Manual' $true

Write-Host '4) Plan de energia: Alto rendimiento...'
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c | Out-Host

Write-Host ''
Write-Host 'Programas que arrancan con Windows (solo lista, no se toco ninguno):'
try {
    Get-CimInstance Win32_StartupCommand | ForEach-Object { Write-Host ("- " + $_.Name + '  [' + $_.Location + ']') }
} catch { Write-Host 'No se pudo obtener la lista de arranque.' }

Write-Host ''
Write-Host 'Listo. Reinicia la PC para notar el cambio completo.' -ForegroundColor Green
Write-Host 'Para revertir: abre services.msc y devuelve cada servicio a su estado'
Write-Host "anterior (guardado en logs\06-estado-anterior-$fecha.txt), y en"
Write-Host 'Configuracion > Energia vuelve al plan que tenias.'
Stop-Transcript | Out-Null
