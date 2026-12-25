# ============================================================
# ByteTaller - Herramientas de Windows
# 09 - Reparar DNS y navegacion
# ------------------------------------------------------------
# Que hace: limpia la cache DNS y permite cambiar los
# servidores DNS de los adaptadores activos: Cloudflare
# (1.1.1.1), Google (8.8.8.8) o volver al automatico del
# router (DHCP). Al final prueba la resolucion de nombres.
# Que cambia: el DNS de los adaptadores activos, solo si
# eliges una opcion. La opcion 3 lo deja como estaba de
# fabrica (automatico).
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
Start-Transcript -Path (Join-Path $carpetaLogs "dns-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Reparar DNS y navegacion' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Limpiando la cache DNS...'
ipconfig /flushdns | Out-Host

$adaptadores = Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' }
Write-Host ''
Write-Host 'Adaptadores activos y su DNS actual:'
foreach ($a in $adaptadores) {
    $dnsActual = (Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses -join ', '
    Write-Host ("   - " + $a.Name + ": " + $dnsActual)
}

Write-Host ''
Write-Host 'Que DNS quieres usar?'
Write-Host '   1 = Cloudflare (1.1.1.1 / 1.0.0.1) - rapido y privado'
Write-Host '   2 = Google (8.8.8.8 / 8.8.4.4)'
Write-Host '   3 = Automatico (el del router, como viene de fabrica)'
Write-Host '   0 = No cambiar nada'
$op = Read-Host 'Escribe el numero y pulsa Enter'

foreach ($a in $adaptadores) {
    switch ($op) {
        '1' { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses @('1.1.1.1','1.0.0.1'); Write-Host ("   " + $a.Name + ": DNS Cloudflare aplicado.") }
        '2' { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses @('8.8.8.8','8.8.4.4'); Write-Host ("   " + $a.Name + ": DNS Google aplicado.") }
        '3' { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses; Write-Host ("   " + $a.Name + ": DNS automatico restablecido.") }
        default { Write-Host ("   " + $a.Name + ": sin cambios.") }
    }
}

Write-Host ''
Write-Host '2) Limpiando la cache de nuevo y probando...'
ipconfig /flushdns | Out-Host
try {
    $r = Resolve-DnsName -Name 'www.microsoft.com' -ErrorAction Stop | Select-Object -First 1
    Write-Host ("   OK: www.microsoft.com resuelve a " + $r.IPAddress) -ForegroundColor Green
} catch {
    Write-Host '   Sigue fallando la resolucion. Corre la herramienta 08 (diagnostico) y envianos el reporte.' -ForegroundColor Yellow
}
Write-Host ''
Write-Host 'Listo. Cierra y abre el navegador para probar.'

Stop-Transcript | Out-Null
