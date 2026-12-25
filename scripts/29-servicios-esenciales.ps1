# ============================================================
# ByteTaller - Herramientas de Windows
# 29 - Servicios esenciales de Windows detenidos
# ------------------------------------------------------------
# Que hace: revisa los servicios basicos de los que
# depende casi todo (red, DNS, hora, actualizaciones,
# eventos, perfiles, tareas, WMI) y reporta cuales
# estan detenidos o con el tipo de inicio cambiado.
# Solo si lo confirmas, restaura el tipo de inicio
# predeterminado y arranca los que deben estar corriendo.
# Para: errores raros en cadena tras un "optimizador",
# un virus o una reparacion a medias.
# Que cambia: solo con tu confirmacion: tipo de inicio
# y arranque de esos servicios. Guarda el estado
# anterior en "logs". No toca servicios de programas
# tuyos ni el de impresoras (ese es la herramienta 05).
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
Start-Transcript -Path (Join-Path $carpetaLogs "servicios-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Servicios esenciales de Windows' -ForegroundColor Cyan
Write-Host ''

# Nombre, descripcion corta, tipo de inicio de fabrica, debe correr siempre?
$esenciales = @(
    @{ Nombre = 'Dhcp';               Desc = 'Cliente DHCP (obtiene tu IP)';        Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'Dnscache';           Desc = 'Cliente DNS (resuelve nombres)';      Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'W32Time';            Desc = 'Hora de Windows';                     Fabrica = 'Manual';    Siempre = $false },
    @{ Nombre = 'BITS';               Desc = 'Transferencia en segundo plano';      Fabrica = 'Manual';    Siempre = $false },
    @{ Nombre = 'CryptSvc';           Desc = 'Servicios de cifrado';                Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'EventLog';           Desc = 'Registro de eventos';                 Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'LanmanWorkstation';  Desc = 'Estacion de trabajo (red local)';     Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'LanmanServer';       Desc = 'Servidor (compartir carpetas)';       Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'ProfSvc';            Desc = 'Servicio de perfiles de usuario';     Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'Schedule';           Desc = 'Programador de tareas';               Fabrica = 'Automatic'; Siempre = $true },
    @{ Nombre = 'Winmgmt';            Desc = 'Instrumentacion de Windows (WMI)';    Fabrica = 'Automatic'; Siempre = $true }
)

function Nombre-Estado($estado) {
    switch ("$estado") {
        'Running' { 'Corriendo' }
        'Stopped' { 'Detenido' }
        default   { "$estado" }
    }
}
function Nombre-Inicio($inicio) {
    switch ("$inicio") {
        'Automatic' { 'Automatico' }
        'Manual'    { 'Manual' }
        'Disabled'  { 'Desactivado' }
        default     { "$inicio" }
    }
}

Write-Host '1) Estado actual:'
$problemas = @()
foreach ($e in $esenciales) {
    $svc = Get-Service -Name $e.Nombre -ErrorAction SilentlyContinue
    if (-not $svc) {
        Write-Host ("   - " + $e.Nombre + " (" + $e.Desc + "): NO EXISTE") -ForegroundColor Red
        continue
    }
    $mal = $false
    if ($svc.StartType -eq 'Disabled') { $mal = $true }
    if ($e.Siempre -and $svc.Status -ne 'Running') { $mal = $true }
    $nota = ''
    if (-not $mal -and "$($svc.StartType)" -ne $e.Fabrica) {
        $nota = ' (distinto de fabrica, no es problema)'
    }
    $linea = "   - " + $e.Nombre + " (" + $e.Desc + "): " + (Nombre-Estado $svc.Status) + " | Inicio: " + (Nombre-Inicio $svc.StartType) + " (fabrica: " + (Nombre-Inicio $e.Fabrica) + ")" + $nota
    if ($mal) {
        Write-Host $linea -ForegroundColor Yellow
        $problemas += $e
    } else {
        Write-Host $linea
    }
}

Write-Host ''
if ($problemas.Count -eq 0) {
    Write-Host 'Todos los servicios esenciales estan como deben. Nada que reparar.'
    Stop-Transcript | Out-Null
    exit
}

Write-Host ("2) Hay " + $problemas.Count + " servicio(s) fuera de su estado normal.")
Write-Host '   Con tu confirmacion: se guarda el estado anterior en logs,'
Write-Host '   se restaura el tipo de inicio de fabrica y se arrancan'
Write-Host '   los que deben estar corriendo siempre.'
$resp = Read-Host 'Restaurar y arrancar esos servicios? [S/N]'
if ($resp -notmatch '^[Ss]') {
    Write-Host '   Sin cambios. Solo se hizo el diagnostico.'
    Stop-Transcript | Out-Null
    exit
}

$estadoAnterior = Join-Path $carpetaLogs "servicios-antes-$fecha.txt"
foreach ($e in $problemas) {
    $svc = Get-Service -Name $e.Nombre -ErrorAction SilentlyContinue
    if ($svc) {
        Add-Content -Path $estadoAnterior -Value ($e.Nombre + " | Estado: " + $svc.Status + " | Inicio: " + $svc.StartType)
    }
}
Write-Host ("   Estado anterior guardado en: " + $estadoAnterior)

foreach ($e in $problemas) {
    Write-Host ("   Reparando " + $e.Nombre + "...")
    Set-Service -Name $e.Nombre -StartupType $e.Fabrica -ErrorAction SilentlyContinue
    if ($e.Siempre) {
        Start-Service -Name $e.Nombre -ErrorAction SilentlyContinue
    }
}

Write-Host ''
Write-Host '3) Estado despues de la reparacion:'
foreach ($e in $problemas) {
    $svc = Get-Service -Name $e.Nombre -ErrorAction SilentlyContinue
    if ($svc) {
        Write-Host ("   - " + $e.Nombre + ": " + (Nombre-Estado $svc.Status) + " | Inicio: " + (Nombre-Inicio $svc.StartType))
        if ($e.Siempre -and $svc.Status -ne 'Running') {
            Write-Host '     Sigue sin arrancar: puede faltar una dependencia o' -ForegroundColor Yellow
            Write-Host '     haber dano del sistema. Corre la herramienta 03'
            Write-Host '     (reparar sistema) y envianos este log.'
        }
    }
}

Write-Host ''
Write-Host 'Si algun servicio vuelve a aparecer desactivado tras reiniciar,'
Write-Host 'un programa lo esta apagando: sospecha de "optimizadores" o'
Write-Host 'software no deseado (herramienta 22, Defender).'

Stop-Transcript | Out-Null
