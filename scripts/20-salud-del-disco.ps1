# ============================================================
# ByteTaller - Herramientas de Windows
# 20 - Salud del disco SSD/HDD
# ------------------------------------------------------------
# Que hace: reporta la salud de cada disco (estado SMART,
# temperatura, desgaste y errores cuando el disco los
# informa), el espacio libre de cada unidad y, solo si
# lo confirmas, corre una comprobacion de errores en
# linea de la unidad C: (chkdsk /scan, sin reiniciar).
# Para: PC que se congela, archivos que tardan en abrir,
# o sospecha de que el disco esta muriendo.
# Que cambia: nada. Solo lee y reporta; la comprobacion
# /scan no repara ni borra archivos.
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
Start-Transcript -Path (Join-Path $carpetaLogs "disco-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Salud del disco SSD/HDD' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Discos fisicos y su salud:'
Get-PhysicalDisk -ErrorAction SilentlyContinue | ForEach-Object {
    $gb = [math]::Round($_.Size / 1GB)
    Write-Host ("   - " + $_.FriendlyName + " | " + $_.MediaType + " " + $gb + " GB | Salud: " + $_.HealthStatus + " | Estado: " + $_.OperationalStatus)
    try {
        $rel = $_ | Get-StorageReliabilityCounter -ErrorAction Stop
        if ($rel.Temperature) { Write-Host ("     Temperatura: " + $rel.Temperature + " C") }
        if ($null -ne $rel.Wear) { Write-Host ("     Desgaste (SSD): " + $rel.Wear + " %") }
        if ($null -ne $rel.ReadErrorsTotal) { Write-Host ("     Errores de lectura acumulados: " + $rel.ReadErrorsTotal) }
        if ($null -ne $rel.WriteErrorsTotal) { Write-Host ("     Errores de escritura acumulados: " + $rel.WriteErrorsTotal) }
        if ($rel.PowerOnHours) { Write-Host ("     Horas encendido: " + $rel.PowerOnHours) }
    } catch {
        Write-Host '     (Este disco no informa temperatura/desgaste a Windows.)'
    }
}

Write-Host ''
Write-Host '   Aviso SMART de fallo proximo:'
$smart = Get-CimInstance -Namespace 'root\wmi' -ClassName 'MSStorageDriver_FailurePredictStatus' -ErrorAction SilentlyContinue
if ($smart) {
    $smart | ForEach-Object {
        if ($_.PredictFailure) {
            Write-Host '   ATENCION: un disco avisa fallo proximo. Haz copia de tus archivos HOY.' -ForegroundColor Red
        } else {
            Write-Host '   Sin avisos de fallo proximo.'
        }
    }
} else {
    Write-Host '   No disponible en este equipo (normal en algunos SSD NVMe).'
}

Write-Host ''
Write-Host '2) Espacio libre por unidad:'
Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter } | ForEach-Object {
    $libre = [math]::Round($_.SizeRemaining / 1GB, 1)
    $total = [math]::Round($_.Size / 1GB, 1)
    Write-Host ("   - " + $_.DriveLetter + ":  " + $libre + " GB libres de " + $total + " GB | Salud: " + $_.HealthStatus)
}

Write-Host ''
$resp = Read-Host 'Quieres comprobar errores del sistema de archivos en C: (chkdsk /scan, tarda unos minutos)? [S/N]'
if ($resp -match '^[Ss]') {
    Write-Host '   Comprobando C: ...'
    chkdsk C: /scan
} else {
    Write-Host '   Comprobacion omitida.'
}

Write-Host ''
Write-Host 'Como leer esto: Salud "Healthy" es lo normal. "Warning" o avisos'
Write-Host 'SMART significan: copia tus archivos ya y planifica cambiar el disco.'
Write-Host 'Un SSD con desgaste alto o un HDD con errores crecientes no se repara'
Write-Host 'con software: se reemplaza.'

Stop-Transcript | Out-Null
