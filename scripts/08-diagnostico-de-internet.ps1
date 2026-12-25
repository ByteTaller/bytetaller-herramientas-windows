# ============================================================
# ByteTaller - Herramientas de Windows
# 08 - Diagnostico de conexion a internet
# ------------------------------------------------------------
# Que hace: corre una serie de pruebas de solo lectura y
# dice donde esta el problema: en esta PC, en el router o
# en el proveedor. Prueba: adaptador e IP, puerta de enlace
# (router), servidor DNS, resolucion de nombres y salida
# real a internet por HTTP.
# Que cambia: NADA. Solo lee y guarda el reporte.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "reportes".
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'reportes'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "internet-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Diagnostico de conexion a internet' -ForegroundColor Cyan
Write-Host ''

$fallos = 0

Write-Host '1) Adaptadores de red activos:'
Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' } | ForEach-Object {
    Write-Host ("   - " + $_.Name + " (" + $_.InterfaceDescription + ") - " + $_.LinkSpeed)
}
$ip = Get-NetIPConfiguration | Where-Object { $_.IPv4Address -and $_.IPv4DefaultGateway } | Select-Object -First 1
if (-not $ip) {
    Write-Host '   PROBLEMA: ningun adaptador tiene IP y puerta de enlace. Revisa el cable o el WiFi.' -ForegroundColor Yellow
    $fallos++
} else {
    $gw = $ip.IPv4DefaultGateway.NextHop
    Write-Host ("   IP de esta PC: " + $ip.IPv4Address.IPAddress + " - Puerta de enlace: " + $gw)

    Write-Host ''
    Write-Host '2) Prueba al router (puerta de enlace)...'
    if (Test-Connection -ComputerName $gw -Count 2 -Quiet) {
        Write-Host '   OK: la PC llega al router.' -ForegroundColor Green
    } else {
        Write-Host '   FALLO: la PC NO llega al router. El problema esta entre esta PC y el router (cable, WiFi o el router apagado).' -ForegroundColor Red
        $fallos++
    }

    $dns = ($ip.DNSServer | Where-Object { $_.AddressFamily -eq 2 }).ServerAddresses | Select-Object -First 1
    Write-Host ''
    Write-Host ("3) Prueba al servidor DNS (" + $dns + ")...")
    if ($dns -and (Test-Connection -ComputerName $dns -Count 2 -Quiet)) {
        Write-Host '   OK: el servidor DNS responde.' -ForegroundColor Green
    } else {
        Write-Host '   FALLO: el DNS no responde. Puede ser el proveedor o el DNS configurado.' -ForegroundColor Red
        $fallos++
    }

    Write-Host ''
    Write-Host '4) Resolucion de nombres (DNS)...'
    try {
        $r = Resolve-DnsName -Name 'www.microsoft.com' -ErrorAction Stop | Select-Object -First 1
        Write-Host ("   OK: www.microsoft.com resuelve a " + $r.IPAddress) -ForegroundColor Green
    } catch {
        Write-Host '   FALLO: no se pueden resolver nombres. Problema de DNS (la herramienta 09 lo repara).' -ForegroundColor Red
        $fallos++
    }

    Write-Host ''
    Write-Host '5) Salida real a internet (HTTP)...'
    try {
        $w = Invoke-WebRequest -Uri 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
        if ($w.Content -match 'Microsoft Connect Test') {
            Write-Host '   OK: hay salida a internet.' -ForegroundColor Green
        } else {
            Write-Host '   AVISO: hubo respuesta pero no la esperada (posible portal cautivo de un hotel o red publica).' -ForegroundColor Yellow
        }
    } catch {
        Write-Host '   FALLO: sin salida a internet por HTTP. Si las pruebas 2 y 3 pasaron, el problema es del PROVEEDOR.' -ForegroundColor Red
        $fallos++
    }
}

Write-Host ''
if ($fallos -eq 0) {
    Write-Host 'VEREDICTO: todas las pruebas pasaron. La conexion de esta PC esta bien; si una pagina o programa falla, el problema es de esa pagina o programa.' -ForegroundColor Green
} else {
    Write-Host ("VEREDICTO: " + $fallos + " prueba(s) con fallo. Lee arriba donde se corto la cadena: PC, router o proveedor.") -ForegroundColor Yellow
    Write-Host 'Envianos este reporte (carpeta reportes) y te decimos el siguiente paso.'
}

Stop-Transcript | Out-Null
