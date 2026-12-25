# ============================================================
# ByteTaller - Herramientas de Windows
# 07 - Limpieza de disco
# ------------------------------------------------------------
# Que limpia:
#   1) Archivos temporales del usuario (%TEMP%)
#   2) Archivos temporales de Windows (C:\Windows\Temp)
#   3) Cache de descargas de Windows Update
#      (SoftwareDistribution\Download)
#   4) Cache de Delivery Optimization
#   5) Papelera de reciclaje (SOLO con confirmacion aparte)
# Primero MIDE cuanto ocupa cada cosa y muestra el total;
# no borra nada hasta que confirmes.
# NO toca: documentos, fotos, descargas del usuario, ni las
# carpetas de programas. Los archivos en uso se omiten solos.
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
Start-Transcript -Path (Join-Path $carpetaLogs "limpieza-$fecha.txt") -Force | Out-Null

function Tamano-Carpeta($ruta) {
    if (-not (Test-Path $ruta)) { return 0 }
    $suma = (Get-ChildItem -Path $ruta -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    if ($null -eq $suma) { return 0 }
    return $suma
}
function Formato-MB($bytes) {
    return ([math]::Round($bytes / 1MB, 1)).ToString() + ' MB'
}
function Limpiar-Carpeta($ruta) {
    if (-not (Test-Path $ruta)) { return }
    Get-ChildItem -Path $ruta -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host 'ByteTaller - Limpieza de disco' -ForegroundColor Cyan
Write-Host ''
Write-Host 'Midiendo... (puede tardar un momento)'

$objetivos = @(
    @{ Nombre = 'Temporales del usuario';  Ruta = $env:TEMP },
    @{ Nombre = 'Temporales de Windows';   Ruta = "$env:SystemRoot\Temp" },
    @{ Nombre = 'Cache de Windows Update'; Ruta = "$env:SystemRoot\SoftwareDistribution\Download" }
)

$disco = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
$libreAntes = $disco.FreeSpace
Write-Host ("Espacio libre en $($env:SystemDrive) antes: " + (Formato-MB $libreAntes))
Write-Host ''

$total = 0
foreach ($o in $objetivos) {
    $o.Tamano = Tamano-Carpeta $o.Ruta
    $total += $o.Tamano
    Write-Host ("- " + $o.Nombre + ': ' + (Formato-MB $o.Tamano) + '  (' + $o.Ruta + ')')
}
Write-Host ("Total recuperable (sin papelera): " + (Formato-MB $total))
Write-Host ''

$resp = Read-Host 'Borrar estos archivos temporales? [S/N]'
if ($resp -notmatch '^[Ss]') {
    Write-Host 'Cancelado. No se borro nada.'
    Stop-Transcript | Out-Null
    exit
}

foreach ($o in $objetivos) {
    Write-Host ("Limpiando " + $o.Nombre + '...')
    Limpiar-Carpeta $o.Ruta
}

Write-Host 'Limpiando cache de Delivery Optimization...'
try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop | Out-Null; Write-Host '   - Hecho' }
catch { Write-Host '   - No disponible en esta PC, omitido' }

Write-Host ''
$resp2 = Read-Host 'Quieres vaciar tambien la Papelera de reciclaje? (esto SI es definitivo) [S/N]'
if ($resp2 -match '^[Ss]') {
    try { Clear-RecycleBin -Force -ErrorAction Stop; Write-Host 'Papelera vaciada.' }
    catch { Write-Host "No se pudo vaciar la papelera ($($_.Exception.Message))" }
} else {
    Write-Host 'Papelera intacta.'
}

$disco = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
$libreDespues = $disco.FreeSpace
Write-Host ''
Write-Host ("Espacio libre en $($env:SystemDrive) despues: " + (Formato-MB $libreDespues)) -ForegroundColor Green
Write-Host ("Espacio recuperado: " + (Formato-MB ($libreDespues - $libreAntes))) -ForegroundColor Green
Stop-Transcript | Out-Null
