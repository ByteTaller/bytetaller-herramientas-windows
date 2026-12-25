# ============================================================
# ByteTaller - Herramientas de Windows
# 27 - Firewall de Windows
# ------------------------------------------------------------
# Que hace: muestra el estado del firewall por perfil
# (Dominio, Privado, Publico), resume las reglas de
# entrada activas y, solo si lo confirmas, restablece
# el firewall a sus valores predeterminados de fabrica.
# Para: un programa no conecta por reglas viejas o
# danadas, o el firewall quedo tocado por un programa.
# Que cambia: solo con tu confirmacion: el restablecido
# BORRA las reglas personalizadas (las que crearon tus
# programas). Antes exporta un respaldo completo a
# "logs" para poder importarlas de vuelta.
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
Start-Transcript -Path (Join-Path $carpetaLogs "firewall-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Firewall de Windows' -ForegroundColor Cyan
Write-Host ''

function Nombre-Perfil($nombre) {
    switch ($nombre) {
        'Domain'  { 'Dominio' }
        'Private' { 'Privado' }
        'Public'  { 'Publico' }
        default   { $nombre }
    }
}
function Nombre-Accion($accion, $esEntrada) {
    switch ("$accion") {
        'Allow' { 'Permitir' }
        'Block' { 'Bloquear' }
        # Sin configurar = el predeterminado de Windows:
        # bloquear la entrada y permitir la salida
        default { if ($esEntrada) { 'Bloquear (predeterminado)' } else { 'Permitir (predeterminado)' } }
    }
}

Write-Host '1) Estado del firewall por perfil:'
try {
    Get-NetFirewallProfile -ErrorAction Stop | ForEach-Object {
        $estado = if ($_.Enabled) { 'ENCENDIDO' } else { 'APAGADO' }
        Write-Host ("   - " + (Nombre-Perfil $_.Name) + ": " + $estado + " | Entrada por defecto: " + (Nombre-Accion $_.DefaultInboundAction $true) + " | Salida: " + (Nombre-Accion $_.DefaultOutboundAction $false))
        if (-not $_.Enabled) {
            Write-Host '     ATENCION: un perfil apagado deja la PC expuesta.' -ForegroundColor Yellow
        }
    }
} catch {
    Write-Host '   No se pudo leer el estado del firewall.'
}

Write-Host ''
Write-Host '2) Resumen de reglas de entrada activas:'
try {
    $reglas = Get-NetFirewallRule -Direction Inbound -Enabled True -ErrorAction Stop
    $permitir = ($reglas | Where-Object { $_.Action -eq 'Allow' }).Count
    $bloquear = ($reglas | Where-Object { $_.Action -eq 'Block' }).Count
    Write-Host ("   - Reglas de entrada activas: " + $reglas.Count)
    Write-Host ("   - Permiten conexion: " + $permitir)
    Write-Host ("   - Bloquean conexion: " + $bloquear)
    if ($bloquear -gt 0) {
        Write-Host '   Reglas de bloqueo activas (suelen ser las que dan problema):'
        $reglas | Where-Object { $_.Action -eq 'Block' } | Select-Object -First 15 | ForEach-Object {
            Write-Host ("     - " + $_.DisplayName)
        }
    } else {
        Write-Host '   Sin reglas de bloqueo activas.'
    }
} catch {
    Write-Host '   No se pudieron leer las reglas.'
}

Write-Host ''
Write-Host '3) Restablecer a valores de fabrica (solo si confirmas):'
Write-Host '   - Se exporta un respaldo completo de tus reglas a logs.'
Write-Host '   - Se BORRAN las reglas personalizadas de tus programas.'
Write-Host '   - Al abrir cada programa, Windows volvera a preguntar si'
Write-Host '     permites su conexion: eso es normal.'
Write-Host '   - Si usas VPN, camaras o un servidor en esta PC, sus'
Write-Host '     reglas habra que recrearlas o importar el respaldo.'
$resp = Read-Host 'Restablecer el firewall a valores predeterminados? [S/N]'
if ($resp -notmatch '^[Ss]') {
    Write-Host '   Sin cambios. Solo se hizo el diagnostico.'
    Stop-Transcript | Out-Null
    exit
}

$resp2 = Read-Host 'Seguro? Se pierden las reglas personalizadas (con respaldo en logs) [S/N]'
if ($resp2 -notmatch '^[Ss]') {
    Write-Host '   Cancelado. Sin cambios.'
    Stop-Transcript | Out-Null
    exit
}

$respaldo = Join-Path $carpetaLogs "firewall-respaldo-$fecha.wfw"
Write-Host '   Exportando respaldo de reglas...'
netsh advfirewall export $respaldo | Out-Null
if (Test-Path $respaldo) {
    Write-Host ("   Respaldo guardado en: " + $respaldo)
} else {
    Write-Host '   No se pudo exportar el respaldo. Se cancela por seguridad.' -ForegroundColor Red
    Stop-Transcript | Out-Null
    exit
}

Write-Host '   Restableciendo el firewall...'
netsh advfirewall reset | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Host '   Aviso: el restablecido reporto un error. Revisa el' -ForegroundColor Yellow
    Write-Host '   estado de abajo y envianos este log si sigue mal.'
}

Write-Host ''
Write-Host '4) Estado despues del restablecido:'
Get-NetFirewallProfile -ErrorAction SilentlyContinue | ForEach-Object {
    $estado = if ($_.Enabled) { 'ENCENDIDO' } else { 'APAGADO' }
    Write-Host ("   - " + (Nombre-Perfil $_.Name) + ": " + $estado)
}

Write-Host ''
Write-Host 'Prueba ahora el programa que no conectaba. Si Windows pregunta'
Write-Host 'si permites la conexion, acepta solo si reconoces el programa.'
Write-Host 'Para revertir: importa el respaldo desde el Firewall de Windows'
Write-Host 'con seguridad avanzada, o pidenos ayuda con este log.'

Stop-Transcript | Out-Null
