# ============================================================
# ByteTaller - Herramientas de Windows
# 01 - Diagnostico general
# ------------------------------------------------------------
# Que hace: genera un reporte .txt con el estado de la PC:
# sistema operativo, CPU, RAM, discos (espacio y salud),
# red, antivirus, ultimas actualizaciones y ultimos errores
# graves del sistema.
# Que cambia: NADA. Es de solo lectura.
# Requiere administrador: NO.
# El reporte queda en la subcarpeta "reportes", junto al script.
# ============================================================

$ErrorActionPreference = 'Continue'

$carpetaReportes = Join-Path $PSScriptRoot 'reportes'
if (-not (Test-Path $carpetaReportes)) { New-Item -ItemType Directory -Path $carpetaReportes | Out-Null }

$nombrePC  = $env:COMPUTERNAME
$fecha     = Get-Date -Format 'yyyyMMdd-HHmm'
$rutaReporte = Join-Path $carpetaReportes "diagnostico-$nombrePC-$fecha.txt"

$lineas = New-Object System.Collections.Generic.List[string]
function Agregar($texto) {
    $lineas.Add($texto)
    Write-Host $texto
}
function Seccion($titulo) {
    Agregar ''
    Agregar ('=' * 60)
    Agregar $titulo
    Agregar ('=' * 60)
}

Agregar 'ByteTaller - Diagnostico general'
Agregar ("PC: $nombrePC   Fecha: " + (Get-Date -Format 'yyyy-MM-dd HH:mm'))

try {
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    Seccion 'SISTEMA'
    Agregar ("Equipo:        " + $cs.Manufacturer + ' ' + $cs.Model)
    Agregar ("Windows:       " + $os.Caption + ' (build ' + $os.BuildNumber + ')')
    Agregar ("Instalado:     " + $os.InstallDate)
    Agregar ("Ultimo inicio: " + $os.LastBootUpTime)
    Agregar ("Usuario:       " + $cs.UserName)
} catch { Agregar "Sistema: no disponible ($($_.Exception.Message))" }

try {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
    Seccion 'PROCESADOR Y MEMORIA'
    Agregar ("CPU:    " + $cpu.Name + ' (' + $cpu.NumberOfCores + ' nucleos)')
    Agregar ("RAM:    $ramGB GB")
    $os2 = Get-CimInstance Win32_OperatingSystem
    $ramLibre = [math]::Round($os2.FreePhysicalMemory / 1MB, 1)
    Agregar ("RAM libre al momento del diagnostico: $ramLibre GB")
} catch { Agregar "CPU/RAM: no disponible ($($_.Exception.Message))" }

try {
    Seccion 'DISCOS (espacio)'
    Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
        $total = [math]::Round($_.Size / 1GB, 1)
        $libre = [math]::Round($_.FreeSpace / 1GB, 1)
        $pct   = if ($_.Size -gt 0) { [math]::Round(100 * $_.FreeSpace / $_.Size, 0) } else { 0 }
        Agregar ("$($_.DeviceID)  Total: $total GB   Libre: $libre GB ($pct % libre)")
    }
} catch { Agregar "Discos: no disponible ($($_.Exception.Message))" }

try {
    Seccion 'DISCOS (salud fisica)'
    Get-PhysicalDisk | ForEach-Object {
        Agregar ("$($_.FriendlyName) - $($_.MediaType) - Salud: $($_.HealthStatus) - Estado: $($_.OperationalStatus)")
    }
} catch { Agregar "Salud de discos: no disponible en este equipo" }

try {
    Seccion 'RED'
    Get-NetIPConfiguration | Where-Object { $_.IPv4Address } | ForEach-Object {
        Agregar ("Adaptador: " + $_.InterfaceAlias)
        Agregar ("  IPv4:      " + $_.IPv4Address.IPAddress)
        Agregar ("  Puerta de enlace: " + $_.IPv4DefaultGateway.NextHop)
        Agregar ("  DNS:       " + ($_.DNSServer.ServerAddresses -join ', '))
    }
} catch { Agregar "Red: no disponible ($($_.Exception.Message))" }

try {
    Seccion 'ANTIVIRUS'
    $av = Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct
    if ($av) { $av | ForEach-Object { Agregar ("- " + $_.displayName) } }
    else { Agregar 'No se detecto antivirus registrado.' }
} catch { Agregar "Antivirus: no disponible ($($_.Exception.Message))" }

try {
    Seccion 'ULTIMAS ACTUALIZACIONES INSTALADAS'
    Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 5 | ForEach-Object {
        Agregar ("$($_.HotFixID)  -  $($_.InstalledOn)")
    }
} catch { Agregar "Actualizaciones: no disponible ($($_.Exception.Message))" }

try {
    Seccion 'PROCESOS QUE MAS MEMORIA USAN'
    Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 5 | ForEach-Object {
        $mb = [math]::Round($_.WorkingSet64 / 1MB, 0)
        Agregar ("$($_.ProcessName)  -  $mb MB")
    }
} catch { Agregar "Procesos: no disponible ($($_.Exception.Message))" }

try {
    Seccion 'ULTIMOS ERRORES GRAVES DEL SISTEMA (7 dias)'
    $desde = (Get-Date).AddDays(-7)
    $eventos = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2; StartTime = $desde } -MaxEvents 10 -ErrorAction Stop
    if ($eventos) {
        $eventos | ForEach-Object { Agregar ("$($_.TimeCreated)  [$($_.ProviderName)]  ID $($_.Id)") }
    } else { Agregar 'Sin errores graves en los ultimos 7 dias.' }
} catch { Agregar 'Sin errores graves registrados en los ultimos 7 dias.' }

Agregar ''
Agregar 'Fin del diagnostico.'

$lineas | Out-File -FilePath $rutaReporte -Encoding UTF8
Write-Host ''
Write-Host "Reporte guardado en: $rutaReporte" -ForegroundColor Green
