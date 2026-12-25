# ============================================================
# ByteTaller - Herramientas de Windows
# 24 - Carpetas compartidas y red local
# ------------------------------------------------------------
# Que hace: arranca los servicios que Windows usa para
# ver otros equipos y compartir carpetas, enciende las
# reglas del firewall de "Compartir archivos e
# impresoras", comprueba que tu red este como Privada y
# lista las carpetas que esta PC comparte.
# Para: no ves la otra PC en la red, no puedes entrar a
# una carpeta compartida o la impresora compartida
# desaparecio.
# Que cambia: servicios de red local encendidos y reglas
# de firewall de compartir activadas. NO comparte ninguna
# carpeta nueva ni cambia contrasenas.
# OJO: en redes publicas (cafe, aeropuerto) NO pongas la
# red como Privada. Esta herramienta pregunta antes.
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
Start-Transcript -Path (Join-Path $carpetaLogs "compartidas-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Carpetas compartidas y red local' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Servicios de red local y descubrimiento...'
$servicios = @('LanmanWorkstation', 'LanmanServer', 'FDResPub', 'fdPHost', 'SSDPSRV', 'upnphost')
foreach ($nombre in $servicios) {
    $svc = Get-Service -Name $nombre -ErrorAction SilentlyContinue
    if ($svc) {
        if ($svc.StartType -eq 'Disabled') {
            Set-Service -Name $nombre -StartupType Manual -ErrorAction SilentlyContinue
        }
        if ($svc.Status -ne 'Running') {
            Start-Service -Name $nombre -ErrorAction SilentlyContinue
        }
        Get-Service -Name $nombre | ForEach-Object { Write-Host ("   " + $nombre + ": " + $_.Status) }
    }
}

Write-Host ''
Write-Host '2) Reglas del firewall para compartir archivos e impresoras...'
try {
    Enable-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction Stop
    Write-Host '   Reglas activadas.'
} catch {
    try {
        Enable-NetFirewallRule -DisplayGroup 'Compartir archivos e impresoras' -ErrorAction Stop
        Write-Host '   Reglas activadas.'
    } catch {
        Write-Host '   No se pudieron activar automaticamente; revisa el Firewall de Windows.' -ForegroundColor Yellow
    }
}

Write-Host ''
Write-Host '3) Tipo de red actual (debe ser Privada en casa u oficina):'
$perfiles = Get-NetConnectionProfile -ErrorAction SilentlyContinue
foreach ($p in $perfiles) {
    Write-Host ("   - " + $p.Name + " | Categoria: " + $p.NetworkCategory)
}
$publicas = $perfiles | Where-Object { $_.NetworkCategory -eq 'Public' }
if ($publicas) {
    Write-Host ''
    Write-Host '   Tu red esta como Publica: Windows oculta tu PC y bloquea compartir.'
    $resp = Read-Host 'Estas en tu casa u oficina y quieres pasarla a Privada? [S/N]'
    if ($resp -match '^[Ss]') {
        foreach ($p in $publicas) {
            Set-NetConnectionProfile -InterfaceIndex $p.InterfaceIndex -NetworkCategory Private -ErrorAction SilentlyContinue
        }
        Write-Host '   Red marcada como Privada.'
    } else {
        Write-Host '   Se deja como Publica.'
    }
}

Write-Host ''
Write-Host '4) Carpetas que esta PC comparte ahora:'
$compartidas = Get-SmbShare -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch '\$$' }
if ($compartidas) {
    $compartidas | ForEach-Object { Write-Host ("   - \\" + $env:COMPUTERNAME + "\" + $_.Name + "  ->  " + $_.Path) }
} else {
    Write-Host '   Ninguna carpeta compartida (aparte de las administrativas).'
}

Write-Host ''
Write-Host '5) SMB1 (protocolo viejo e inseguro; debe estar apagado):'
$smb1 = Get-SmbServerConfiguration -ErrorAction SilentlyContinue
if ($smb1) {
    if ($smb1.EnableSMB1Protocol) {
        Write-Host '   ATENCION: SMB1 esta ENCENDIDO. Es inseguro; salvo que un equipo' -ForegroundColor Yellow
        Write-Host '   muy viejo lo necesite, conviene apagarlo.'
    } else {
        Write-Host '   Apagado. Correcto.'
    }
}

Write-Host ''
Write-Host 'Prueba ahora: abre el Explorador > Red, o escribe la ruta directa,'
Write-Host 'por ejemplo \\NOMBRE-DE-LA-OTRA-PC en la barra de direcciones.'
Write-Host 'Si pide usuario y contrasena, son los de la OTRA PC, no los tuyos.'

Stop-Transcript | Out-Null
