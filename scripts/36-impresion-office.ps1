# ============================================================
# ByteTaller - Herramientas de Windows
# 36 - Imprimir desde Word / Excel
# ------------------------------------------------------------
# Que hace: revisa la impresora predeterminada y su
# estado, el servicio de impresion (Spooler), la lista
# de impresoras con trabajos en cola y las causas
# tipicas de que SOLO Office no imprima (predeterminada
# de red caida, Word esperando a una impresora que ya
# no existe, controlador danado).
# Para: imprimes bien desde el navegador o el Bloc de
# notas, pero Word/Excel tarda, se congela o no imprime.
# (Si NADA imprime por un trabajo atascado, esa es la
# herramienta 05, que limpia la cola general.)
# Que cambia: solo si lo confirmas: reinicia el
# Spooler (sin borrar la cola) y/o pone como
# predeterminada la impresora que elijas de la lista.
# Requiere administrador: SI (el script se eleva solo,
# para poder reiniciar el Spooler).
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
Start-Transcript -Path (Join-Path $carpetaLogs "impresion-office-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Imprimir desde Word / Excel' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Impresora predeterminada (la que Office usa primero):'
$predeterminada = $null
try {
    $predeterminada = Get-CimInstance Win32_Printer -ErrorAction Stop | Where-Object { $_.Default }
    if ($predeterminada) {
        Write-Host ("   - " + $predeterminada.Name)
        Write-Host ("   - Puerto: " + $predeterminada.PortName + " | Controlador: " + $predeterminada.DriverName)
        if ($predeterminada.WorkOffline) {
            Write-Host '     ATENCION: Windows la marca SIN CONEXION. Word puede' -ForegroundColor Yellow
            Write-Host '     quedarse esperando o cerrarse al imprimir.'
        }
        if ($predeterminada.PortName -match '\\\\|IP_|WSD') {
            Write-Host '     Es de red: si esta apagada o cambio de direccion,'
            Write-Host '     Office sufre aunque otras apps impriman en otra.'
        }
    } else {
        Write-Host '   - No hay impresora predeterminada definida.' -ForegroundColor Yellow
        Write-Host '     Office puede elegir una cualquiera: elige una en'
        Write-Host '     el paso 5.'
    }
} catch {
    Write-Host '   No se pudo leer la impresora predeterminada.'
}
$administraWindows = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows' -ErrorAction SilentlyContinue).LegacyDefaultPrinterMode
if ($administraWindows -ne 1) {
    Write-Host '   - Windows administra la predeterminada (la cambia a la'
    Write-Host '     ultima usada): eso confunde a Office. Se apaga en'
    Write-Host '     Configuracion > Bluetooth y dispositivos > Impresoras'
    Write-Host '     > "Permitir que Windows administre mi impresora".'
}

Write-Host ''
Write-Host '2) Servicio de impresion (Spooler):'
$spooler = Get-Service -Name 'Spooler' -ErrorAction SilentlyContinue
if ($spooler) {
    Write-Host ("   - Estado: " + $spooler.Status + " | Inicio: " + $spooler.StartType)
    if ($spooler.Status -ne 'Running') {
        Write-Host '     Detenido: nada puede imprimir. Reinicialo en el paso 4.' -ForegroundColor Yellow
    }
} else {
    Write-Host '   No se encontro el servicio Spooler.'
}

Write-Host ''
Write-Host '3) Impresoras instaladas y trabajos en cola:'
$impresoras = @()
try {
    $impresoras = @(Get-Printer -ErrorAction Stop | Sort-Object Name)
    foreach ($imp in $impresoras) {
        $marca = if ($predeterminada -and $imp.Name -eq $predeterminada.Name) { '  <- predeterminada' } else { '' }
        $trabajos = @(Get-PrintJob -PrinterName $imp.Name -ErrorAction SilentlyContinue).Count
        Write-Host ("   - " + $imp.Name + " [" + $imp.PrinterStatus + "] | trabajos en cola: " + $trabajos + $marca)
    }
    if ($impresoras.Count -eq 0) {
        Write-Host '   No hay impresoras instaladas en esta PC.'
    }
} catch {
    Write-Host '   No se pudo listar las impresoras.'
}
foreach ($app in @('WINWORD', 'EXCEL')) {
    if (Get-Process -Name $app -ErrorAction SilentlyContinue) {
        Write-Host ("   - " + $app + " esta abierto: tras cambiar la predeterminada,")
        Write-Host '     cierra y reabre el documento para que la tome.'
    }
}

Write-Host ''
Write-Host 'Causas tipicas de que solo Office no imprima:'
Write-Host ' - La predeterminada es de red y esta caida (paso 1).'
Write-Host ' - El documento guarda otra impresora/bandeja que ya no'
Write-Host '   existe: en Word, Archivo > Imprimir y elige la tuya.'
Write-Host ' - Controlador danado: si la pagina de prueba de Windows'
Write-Host '   sale bien pero Word no, reinstala el controlador.'
Write-Host ' - Complemento de Word: prueba WINWORD /safe e imprime.'
Write-Host ' - "Imprimir en segundo plano" atascado: Archivo >'
Write-Host '   Opciones > Avanzadas > Imprimir, desmarcalo y prueba.'

Write-Host ''
Write-Host '4) Reiniciar el Spooler (solo si confirmas):'
Write-Host '   - Reinicia el servicio de impresion SIN borrar la cola'
Write-Host '     (borrar trabajos atascados es la herramienta 05).'
Write-Host '   - Un trabajo que este imprimiendo ahora puede fallar.'
$resp = Read-Host 'Reiniciar el servicio de impresion? [S/N]'
if ($resp -match '^[Ss]') {
    try {
        Restart-Service -Name 'Spooler' -Force -ErrorAction Stop
        $spooler = Get-Service -Name 'Spooler'
        Write-Host ("   Spooler reiniciado. Estado: " + $spooler.Status)
    } catch {
        Write-Host '   No se pudo reiniciar el Spooler.' -ForegroundColor Red
        Write-Host ("   " + $_.Exception.Message)
    }
} else {
    Write-Host '   Sin cambios en el Spooler.'
}

Write-Host ''
Write-Host '5) Elegir impresora predeterminada (solo si confirmas):'
if ($impresoras.Count -eq 0) {
    Write-Host '   No hay impresoras entre las que elegir.'
} else {
    for ($i = 0; $i -lt $impresoras.Count; $i++) {
        Write-Host ("   " + ($i + 1) + ") " + $impresoras[$i].Name + " [" + $impresoras[$i].PrinterStatus + "]")
    }
    $resp = Read-Host 'Numero de la impresora predeterminada (Enter = no cambiar)'
    $numero = 0
    if ([int]::TryParse($resp, [ref]$numero) -and $numero -ge 1 -and $numero -le $impresoras.Count) {
        $elegida = $impresoras[$numero - 1].Name
        Write-Host ("   Elegiste: " + $elegida)
        $resp2 = Read-Host 'Ponerla como predeterminada para tu usuario? [S/N]'
        if ($resp2 -match '^[Ss]') {
            try {
                $red = New-Object -ComObject WScript.Network
                $red.SetDefaultPrinter($elegida)
                $nueva = Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue |
                    Where-Object { $_.Default }
                if ($nueva -and $nueva.Name -eq $elegida) {
                    Write-Host ("   Hecho: predeterminada ahora es " + $elegida)
                } else {
                    Write-Host '   Se aplico, pero Windows aun reporta otra como'
                    Write-Host '   predeterminada (puede ser "Windows administra'
                    Write-Host '   mi impresora", paso 1). Revisa ese ajuste.'
                }
                Write-Host '   Cierra y reabre Word/Excel y prueba imprimir.'
            } catch {
                Write-Host '   No se pudo cambiar la predeterminada.' -ForegroundColor Red
                Write-Host ("   " + $_.Exception.Message)
            }
        } else {
            Write-Host '   Cancelado. Sin cambios.'
        }
    } else {
        Write-Host '   Sin cambios. Solo se hizo el diagnostico.'
    }
}

Write-Host ''
Write-Host 'Prueba final: imprime una pagina de prueba desde Word'
Write-Host '(Archivo > Imprimir). Si Windows imprime su pagina de'
Write-Host 'prueba pero Word no, el problema es el controlador o un'
Write-Host 'complemento: envianos este log y lo vemos contigo.'

Stop-Transcript | Out-Null
