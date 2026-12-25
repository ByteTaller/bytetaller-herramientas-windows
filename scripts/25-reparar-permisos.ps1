# ============================================================
# ByteTaller - Herramientas de Windows
# 25 - Reparar permisos de carpetas (acceso denegado)
# ------------------------------------------------------------
# Que hace: revisa el propietario y los permisos (ACL) de
# UNA carpeta que tu elijas, y solo si lo confirmas toma
# posesion de ella y da control total a tu usuario,
# incluyendo subcarpetas y archivos.
# Para: "Acceso denegado" al abrir, copiar o borrar una
# carpeta tuya (disco de otra PC, carpeta heredada de un
# Windows anterior, etc.).
# Que cambia: solo con tu confirmacion: propietario y
# permisos de esa carpeta. Antes guarda una copia de los
# permisos actuales en "logs" para poder revertir.
# PROTECCION: se niega a tocar carpetas del sistema
# (Windows, Program Files, ProgramData, raiz del disco).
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
Start-Transcript -Path (Join-Path $carpetaLogs "permisos-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Reparar permisos de carpetas' -ForegroundColor Cyan
Write-Host ''
Write-Host 'Escribe o pega la ruta de la carpeta con problema'
Write-Host '(ejemplo: D:\RespaldoViejo o C:\Users\Juan\Documentos\Fotos).'
$ruta = Read-Host 'Ruta de la carpeta'
$ruta = $ruta.Trim().Trim('"')

if (-not $ruta -or -not (Test-Path -LiteralPath $ruta -PathType Container)) {
    Write-Host 'Esa carpeta no existe o la ruta esta mal escrita. No se hizo nada.' -ForegroundColor Yellow
    Stop-Transcript | Out-Null
    exit
}
$ruta = (Resolve-Path -LiteralPath $ruta).Path

# --- Proteccion: nunca carpetas del sistema ---
$protegidas = @(
    $env:SystemRoot,
    $env:ProgramFiles,
    ${env:ProgramFiles(x86)},
    $env:ProgramData,
    $env:Public
) | Where-Object { $_ }
$esProtegida = $false
if ($ruta -match '^[A-Za-z]:\\?$') { $esProtegida = $true }
foreach ($p in $protegidas) {
    if ($ruta -eq $p -or $ruta.StartsWith($p + '\', [StringComparison]::OrdinalIgnoreCase)) { $esProtegida = $true }
}
if ($esProtegida) {
    Write-Host ''
    Write-Host 'ALTO: esa es una carpeta del sistema de Windows.' -ForegroundColor Red
    Write-Host 'Cambiar sus permisos puede romper Windows o abrir un hueco'
    Write-Host 'de seguridad. Esta herramienta no la toca. Si un programa'
    Write-Host 'te pide permisos ahi, el problema es otro: envianos el log.'
    Stop-Transcript | Out-Null
    exit
}

Write-Host ''
Write-Host '1) Diagnostico de la carpeta:'
Write-Host ("   Ruta: " + $ruta)
$acl = Get-Acl -LiteralPath $ruta -ErrorAction SilentlyContinue
if ($acl) {
    Write-Host ("   Propietario actual: " + $acl.Owner)
    Write-Host '   Permisos actuales:'
    foreach ($regla in $acl.Access) {
        $derechos = "$($regla.FileSystemRights)"
        if ($derechos -match '^-?\d+$') { $derechos = 'Permisos especiales' }
        Write-Host ("     - " + $regla.IdentityReference + " | " + $derechos + " | " + $regla.AccessControlType + $(if ($regla.IsInherited) { ' (heredado)' } else { '' }))
    }
} else {
    Write-Host '   No se pudieron leer los permisos (eso ya confirma el problema).'
}
$usuario = $env:USERDOMAIN + '\' + $env:USERNAME
Write-Host ("   Tu usuario: " + $usuario)

Write-Host ''
Write-Host '2) Reparacion (solo si confirmas):'
Write-Host '   - Se guarda copia de los permisos actuales en logs.'
Write-Host '   - Tu usuario pasa a ser propietario de la carpeta.'
Write-Host '   - Tu usuario recibe control total, incluyendo todo lo'
Write-Host '     que haya dentro (subcarpetas y archivos).'
Write-Host '   - No se borra ni se mueve ningun archivo.'
$resp = Read-Host 'Aplicar la reparacion a esta carpeta? [S/N]'
if ($resp -notmatch '^[Ss]') {
    Write-Host '   Sin cambios. Solo se hizo el diagnostico.'
    Stop-Transcript | Out-Null
    exit
}

$resp2 = Read-Host 'Seguro? Esto afecta a TODO el contenido de la carpeta [S/N]'
if ($resp2 -notmatch '^[Ss]') {
    Write-Host '   Cancelado. Sin cambios.'
    Stop-Transcript | Out-Null
    exit
}

$copiaAcl = Join-Path $carpetaLogs "permisos-antes-$fecha.txt"
Write-Host '   Guardando copia de los permisos actuales...'
icacls $ruta /save $copiaAcl /T /C /Q | Out-Null
Write-Host ("   Copia guardada en: " + $copiaAcl)

Write-Host '   Tomando posesion...'
# La letra de "si" de takeown depende del idioma de Windows (S/Y)
$letraSi = if ((Get-UICulture).TwoLetterISOLanguageName -eq 'es') { 'S' } else { 'Y' }
takeown /F $ruta /R /D $letraSi | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host '   Aviso: takeown reporto errores en algunos archivos.' -ForegroundColor Yellow
}

Write-Host '   Dando control total a tu usuario...'
icacls $ruta /grant "${usuario}:(OI)(CI)F" /T /C /Q | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host '   Aviso: icacls reporto errores en algunos archivos.' -ForegroundColor Yellow
}

Write-Host ''
Write-Host '3) Resultado:'
$acl2 = Get-Acl -LiteralPath $ruta -ErrorAction SilentlyContinue
if ($acl2) {
    Write-Host ("   Propietario ahora: " + $acl2.Owner)
}
try {
    $prueba = Join-Path $ruta 'bytetaller-prueba-escritura.tmp'
    New-Item -ItemType File -Path $prueba -Force -ErrorAction Stop | Out-Null
    Remove-Item -LiteralPath $prueba -Force -ErrorAction SilentlyContinue
    Write-Host '   Prueba de escritura: OK. Ya puedes usar la carpeta.'
} catch {
    Write-Host '   La prueba de escritura sigue fallando. Puede haber un' -ForegroundColor Yellow
    Write-Host '   programa abierto usando la carpeta, o el disco con'
    Write-Host '   errores: corre la herramienta 20 y envianos este log.'
}

Write-Host ''
Write-Host 'Para revertir: icacls con /restore usando la copia guardada'
Write-Host 'en logs (pidenos ayuda si no sabes como).'

Stop-Transcript | Out-Null
