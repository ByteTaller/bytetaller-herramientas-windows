# ============================================================
# ByteTaller - Herramientas de Windows
# 28 - Proxy y archivo hosts (navegacion secuestrada)
# ------------------------------------------------------------
# Que hace: muestra el proxy configurado en Windows
# (WinINET, el de los navegadores, y WinHTTP, el del
# sistema) y las lineas no estandar del archivo hosts.
# Solo si lo confirmas, apaga el proxy y restaura el
# archivo hosts a su contenido predeterminado.
# Para: paginas que no abren, redirigen a otro sitio, o
# un programa dejo un proxy fantasma tras desinstalarse.
# Que cambia: solo con tu confirmacion: proxy apagado y
# hosts limpio. Antes guarda copia del hosts en "logs".
# OJO: si tu trabajo o escuela usa un proxy legitimo,
# NO lo apagues sin preguntar a tu departamento de IT.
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
Start-Transcript -Path (Join-Path $carpetaLogs "proxy-hosts-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Proxy y archivo hosts' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Proxy de los navegadores (WinINET, tu usuario):'
$claveProxy = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
$proxy = Get-ItemProperty -Path $claveProxy -ErrorAction SilentlyContinue
if ($proxy -and $proxy.ProxyEnable -eq 1) {
    Write-Host ("   ENCENDIDO -> " + $proxy.ProxyServer) -ForegroundColor Yellow
    if ($proxy.AutoConfigURL) { Write-Host ("   Script de configuracion: " + $proxy.AutoConfigURL) }
    Write-Host '   Si tu no pusiste este proxy, sospecha de un programa'
    Write-Host '   que quedo a medias o de software no deseado.'
} else {
    Write-Host '   Apagado. Correcto para una PC de casa.'
    if ($proxy -and $proxy.AutoConfigURL) {
        Write-Host ("   Ojo: hay script de configuracion automatica: " + $proxy.AutoConfigURL) -ForegroundColor Yellow
    }
}

Write-Host ''
Write-Host '2) Proxy del sistema (WinHTTP, actualizaciones y servicios):'
netsh winhttp show proxy

Write-Host ''
Write-Host '3) Archivo hosts (lineas que no son el contenido de fabrica):'
$rutaHosts = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$lineasRaras = @()
if (Test-Path $rutaHosts) {
    foreach ($linea in (Get-Content $rutaHosts -ErrorAction SilentlyContinue)) {
        $limpia = $linea.Trim()
        if (-not $limpia -or $limpia.StartsWith('#')) { continue }
        if ($limpia -match '^(127\.0\.0\.1|::1)\s+localhost$') { continue }
        $lineasRaras += $limpia
    }
}
if ($lineasRaras.Count -gt 0) {
    foreach ($l in $lineasRaras) { Write-Host ("   - " + $l) -ForegroundColor Yellow }
    Write-Host '   Cada linea de arriba fuerza un sitio a otra direccion.'
    Write-Host '   Si no las reconoces, conviene limpiar el archivo.'
} else {
    Write-Host '   Limpio: solo el contenido predeterminado.'
}

Write-Host ''
Write-Host '4) Limpieza (solo si confirmas):'
Write-Host '   - Proxy de navegadores apagado y script automatico fuera.'
Write-Host '   - Proxy WinHTTP restablecido a directo (sin proxy).'
Write-Host '   - Copia del hosts actual guardada en logs y archivo'
Write-Host '     restaurado al contenido predeterminado de Windows.'
$resp = Read-Host 'Aplicar la limpieza de proxy y hosts? [S/N]'
if ($resp -notmatch '^[Ss]') {
    Write-Host '   Sin cambios. Solo se hizo el diagnostico.'
    Stop-Transcript | Out-Null
    exit
}

Write-Host '   Apagando proxy de navegadores...'
Set-ItemProperty -Path $claveProxy -Name ProxyEnable -Value 0 -ErrorAction SilentlyContinue
Remove-ItemProperty -Path $claveProxy -Name ProxyServer -ErrorAction SilentlyContinue
Remove-ItemProperty -Path $claveProxy -Name AutoConfigURL -ErrorAction SilentlyContinue

Write-Host '   Restableciendo proxy del sistema...'
netsh winhttp reset proxy | Out-Null

if ($lineasRaras.Count -gt 0) {
    $copiaHosts = Join-Path $carpetaLogs "hosts-antes-$fecha.txt"
    Copy-Item -LiteralPath $rutaHosts -Destination $copiaHosts -Force -ErrorAction SilentlyContinue
    Write-Host ("   Copia del hosts guardada en: " + $copiaHosts)
    $contenidoBase = @(
        '# Copyright (c) 1993-2009 Microsoft Corp.',
        '#',
        '# This is a sample HOSTS file used by Microsoft TCP/IP for Windows.',
        '#',
        '# localhost name resolution is handled within DNS itself.',
        '#	127.0.0.1       localhost',
        '#	::1             localhost'
    )
    Set-Content -LiteralPath $rutaHosts -Value $contenidoBase -Encoding ASCII -ErrorAction SilentlyContinue
    $quedan = Get-Content $rutaHosts -ErrorAction SilentlyContinue |
        Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') }
    if ($quedan) {
        Write-Host '   Aviso: el archivo hosts NO se pudo restaurar (puede' -ForegroundColor Yellow
        Write-Host '   estar protegido por un antivirus). Envianos este log.'
    } else {
        Write-Host '   Archivo hosts restaurado a predeterminado.'
    }
}

Write-Host '   Limpiando la cache DNS para aplicar los cambios...'
Clear-DnsClientCache -ErrorAction SilentlyContinue

Write-Host ''
Write-Host 'Listo. Cierra y abre el navegador y prueba las paginas que'
Write-Host 'fallaban. Si el proxy vuelve solo al reiniciar, hay un'
Write-Host 'programa reinstalandolo: corre la herramienta 22 (Defender)'
Write-Host 'y envianos este log.'

Stop-Transcript | Out-Null
