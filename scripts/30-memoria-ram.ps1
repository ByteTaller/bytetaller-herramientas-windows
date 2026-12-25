# ============================================================
# ByteTaller - Herramientas de Windows
# 30 - Memoria RAM: reporte y prueba
# ------------------------------------------------------------
# Que hace: reporta los modulos de memoria instalados
# (capacidad, velocidad, ranuras libres), el uso actual
# y errores de hardware/memoria registrados por Windows.
# Solo si lo confirmas, programa el Diagnostico de
# memoria de Windows para el proximo reinicio.
# Para: pantallas azules, programas que se cierran,
# o saber si tu PC acepta mas memoria.
# Que cambia: nada, salvo que confirmes la prueba: en
# ese caso la PC se REINICIA y corre la prueba antes de
# entrar a Windows (10-30 minutos). Guarda tu trabajo.
# Requiere administrador: SI solo para programar la
# prueba (el script se eleva solo).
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
Start-Transcript -Path (Join-Path $carpetaLogs "memoria-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Memoria RAM' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Modulos instalados:'
$modulos = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue)
if ($modulos.Count -gt 0) {
    $total = 0
    foreach ($m in $modulos) {
        $gb = [math]::Round($m.Capacity / 1GB)
        $total += $gb
        $velocidad = if ($m.ConfiguredClockSpeed) { $m.ConfiguredClockSpeed } else { $m.Speed }
        Write-Host ("   - " + $m.DeviceLocator + ": " + $gb + " GB | " + $velocidad + " MHz | " + $m.Manufacturer + " " + $m.PartNumber)
    }
    Write-Host ("   Total instalado: " + $total + " GB en " + $modulos.Count + " modulo(s)")
} else {
    # Algunas PC (y las maquinas virtuales) no exponen los modulos
    $equipo = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    if ($equipo -and $equipo.TotalPhysicalMemory) {
        Write-Host ("   Total instalado: " + [math]::Round($equipo.TotalPhysicalMemory / 1GB) + " GB")
    }
    Write-Host '   El detalle por modulo no esta disponible en esta PC'
    Write-Host '   (pasa en maquinas virtuales y algunas placas).'
}

$placa = Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue | Select-Object -First 1
if ($placa -and $modulos.Count -gt 0) {
    $libres = $placa.MemoryDevices - $modulos.Count
    Write-Host ("   Ranuras en la placa: " + $placa.MemoryDevices + " | Libres: " + $libres)
    if ($placa.MaxCapacity) {
        Write-Host ("   Maximo que acepta la placa: " + [math]::Round($placa.MaxCapacity / 1MB) + " GB")
    }
}

Write-Host ''
Write-Host '2) Uso actual:'
$so = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
if ($so) {
    $totalGB = [math]::Round($so.TotalVisibleMemorySize / 1MB, 1)
    $libreGB = [math]::Round($so.FreePhysicalMemory / 1MB, 1)
    Write-Host ("   - " + $libreGB + " GB libres de " + $totalGB + " GB visibles para Windows")
    if ($totalGB -lt 8) {
        Write-Host '   Con menos de 8 GB, Windows 11 va justo: ampliar la' -ForegroundColor Yellow
        Write-Host '   memoria es la mejora mas barata para esta PC.'
    }
}

Write-Host ''
Write-Host '3) Errores de hardware registrados (WHEA) y resultado de'
Write-Host '   pruebas de memoria anteriores:'
$whea = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger' } -MaxEvents 5 -ErrorAction SilentlyContinue
if ($whea) {
    foreach ($e in $whea) {
        Write-Host ("   - " + $e.TimeCreated.ToString('yyyy-MM-dd HH:mm') + " | Evento " + $e.Id) -ForegroundColor Yellow
    }
    Write-Host '   Hay errores de hardware: la prueba de memoria es'
    Write-Host '   muy recomendable, y tambien revisar temperaturas.'
} else {
    Write-Host '   Sin errores WHEA registrados.'
}
$pruebas = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-MemoryDiagnostics-Results' } -MaxEvents 3 -ErrorAction SilentlyContinue
if ($pruebas) {
    foreach ($e in $pruebas) {
        $primeraLinea = ($e.Message -split "`n")[0]
        Write-Host ("   - Prueba anterior " + $e.TimeCreated.ToString('yyyy-MM-dd') + ": " + $primeraLinea.Trim())
    }
} else {
    Write-Host '   Nunca se ha corrido el Diagnostico de memoria aqui.'
}

Write-Host ''
Write-Host '4) Prueba completa de memoria (solo si confirmas):'
Write-Host '   - La PC se REINICIA de inmediato y prueba la RAM antes'
Write-Host '     de entrar a Windows. Tarda de 10 a 30 minutos.'
Write-Host '   - Guarda y cierra todo tu trabajo antes de aceptar.'
Write-Host '   - Al volver a Windows, el resultado aparece en una'
Write-Host '     notificacion y queda en el registro de eventos.'
$resp = Read-Host 'Reiniciar ahora y correr el Diagnostico de memoria? [S/N]'
if ($resp -match '^[Ss]') {
    $resp2 = Read-Host 'Seguro? Se abre la herramienta y tu eliges reiniciar ahora [S/N]'
    if ($resp2 -match '^[Ss]') {
        Write-Host '   Abriendo el Diagnostico de memoria: elige'
        Write-Host '   "Reiniciar ahora y comprobar si existen problemas".'
        Stop-Transcript | Out-Null
        mdsched.exe
        exit
    }
}
Write-Host '   Prueba no programada. Solo se hizo el reporte.'
Write-Host '   Puedes correrla cuando quieras buscando "Diagnostico de'
Write-Host '   memoria de Windows" en el menu Inicio.'

Stop-Transcript | Out-Null
