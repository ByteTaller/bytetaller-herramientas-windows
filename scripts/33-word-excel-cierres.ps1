# ============================================================
# ByteTaller - Herramientas de Windows
# 33 - Word y Excel se cierran solos
# ------------------------------------------------------------
# Que hace: muestra la version de Office, los cierres
# recientes de Word/Excel registrados por Windows, los
# complementos COM, la impresora predeterminada (una
# impresora de red caida tumba a Word al abrir), la
# plantilla Normal.dotm, la carpeta XLSTART y la cache
# de archivos de Office.
# Para: Word o Excel se cierra al abrir, al guardar o
# sin avisar, o tarda minutos en abrir un documento.
# Que cambia: solo si lo confirmas, y de forma
# reversible: renombra Normal.dotm a
# Normal-viejo-<fecha>.dotm (Word crea una nueva) y/o
# renombra la cache de Office (Office crea una nueva).
# Nunca borra documentos ni plantillas de forma
# permanente.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs": envianos ese
# archivo por WhatsApp si necesitas ayuda.
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "word-excel-cierres-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Word y Excel se cierran solos' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Office instalado:'
$c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
if ($c2r) {
    Write-Host ("   - Click-to-Run | " + $c2r.ProductReleaseIds + " | Version " + $c2r.VersionToReport + " | " + $c2r.Platform)
} else {
    Write-Host '   - No se detecto Click-to-Run (puede ser MSI).'
}
foreach ($app in @('WINWORD', 'EXCEL')) {
    if (Get-Process -Name $app -ErrorAction SilentlyContinue) {
        Write-Host ("   - " + $app + " esta ABIERTO ahora mismo.")
    }
}

Write-Host ''
Write-Host '2) Cierres y errores recientes de Word/Excel (30 dias):'
try {
    $desde = (Get-Date).AddDays(-30)
    $eventos = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Level = 2; StartTime = $desde } -MaxEvents 300 -ErrorAction Stop |
        Where-Object { $_.Message -match 'WINWORD\.EXE|EXCEL\.EXE' } |
        Select-Object -First 10
    if ($eventos) {
        foreach ($e in $eventos) {
            $app = if ($e.Message -match 'WINWORD') { 'Word' } else { 'Excel' }
            Write-Host ("   - " + $e.TimeCreated.ToString('yyyy-MM-dd HH:mm') + " | " + $app + " | " + $e.ProviderName + " | Evento " + $e.Id) -ForegroundColor Yellow
            $modulo = [regex]::Match($e.Message, 'Faulting module name:\s*([^,\r\n]+)')
            if ($modulo.Success) {
                Write-Host ("     Modulo que fallo: " + $modulo.Groups[1].Value.Trim())
                Write-Host '     Si ese modulo es de un complemento o de la'
                Write-Host '     impresora, ahi esta el culpable.'
            }
        }
    } else {
        Write-Host '   Sin cierres registrados de Word/Excel en 30 dias.'
        Write-Host '   Si se cierran sin dejar registro, sospecha de un'
        Write-Host '   complemento o de la impresora predeterminada.'
    }
} catch {
    Write-Host '   No se pudo leer el registro de eventos.'
}

Write-Host ''
Write-Host '3) Complementos COM de Word y Excel:'
foreach ($app in @('Word', 'Excel')) {
    $encontrados = 0
    foreach ($ambito in @('HKCU', 'HKLM')) {
        $claveAddins = "${ambito}:\Software\Microsoft\Office\$app\Addins"
        if (-not (Test-Path $claveAddins)) { continue }
        Get-ChildItem $claveAddins -ErrorAction SilentlyContinue | ForEach-Object {
            $props = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
            if ($props.LoadBehavior -eq 3) {
                $encontrados++
                $nombre = if ($props.FriendlyName) { $props.FriendlyName } else { $_.PSChildName }
                Write-Host ("   - [" + $app + "] " + $nombre + " (carga al abrir)")
            }
        }
    }
    if ($encontrados -eq 0) { Write-Host ("   - [" + $app + "] sin complementos activos.") }
}
Write-Host '   Prueba rapida: abre Word con WINWORD /safe (tecla'
Write-Host '   Windows+R). Si asi no se cierra, es un complemento:'
Write-Host '   deshabilitalo en Archivo > Opciones > Complementos.'

Write-Host ''
Write-Host '4) Impresora predeterminada (causa clasica y oculta):'
try {
    $predeterminada = Get-CimInstance Win32_Printer -ErrorAction Stop | Where-Object { $_.Default }
    if ($predeterminada) {
        Write-Host ("   - " + $predeterminada.Name + " | Puerto: " + $predeterminada.PortName)
        if ($predeterminada.PortName -match '\\\\|IP_|WSD') {
            Write-Host '     Es de red: si esa impresora esta apagada o cambio'
            Write-Host '     de direccion, Word/Excel pueden tardar o cerrarse'
            Write-Host '     al abrir. Prueba poniendo otra como predeterminada'
            Write-Host '     (herramienta 36).' -ForegroundColor Yellow
        }
    } else {
        Write-Host '   - No hay impresora predeterminada definida.'
    }
} catch {
    Write-Host '   No se pudo leer la impresora predeterminada.'
}
$spooler = Get-Service -Name 'Spooler' -ErrorAction SilentlyContinue
if ($spooler) { Write-Host ("   - Servicio de impresion (Spooler): " + $spooler.Status) }

Write-Host ''
Write-Host '5) Plantilla Normal.dotm, XLSTART y cache de Office:'
$rutaNormal = "$env:APPDATA\Microsoft\Templates\Normal.dotm"
if (Test-Path $rutaNormal) {
    $normal = Get-Item $rutaNormal
    Write-Host ("   - Normal.dotm: " + [math]::Round($normal.Length / 1KB) + " KB | modificado " + $normal.LastWriteTime.ToString('yyyy-MM-dd'))
    if ($normal.Length -gt 5MB) {
        Write-Host '     Muy grande para una plantilla: puede estar danada.' -ForegroundColor Yellow
    }
} else {
    Write-Host '   - Normal.dotm no existe todavia (Word la crea al usarlo).'
}
$rutaXlstart = "$env:APPDATA\Microsoft\Excel\XLSTART"
if (Test-Path $rutaXlstart) {
    $enXlstart = @(Get-ChildItem $rutaXlstart -File -ErrorAction SilentlyContinue)
    if ($enXlstart.Count -gt 0) {
        Write-Host '   - XLSTART (Excel abre esto siempre al iniciar):'
        foreach ($f in $enXlstart) { Write-Host ("     - " + $f.Name) }
        Write-Host '     Un archivo danado aqui tumba a Excel al abrir.'
    } else {
        Write-Host '   - XLSTART vacia (normal).'
    }
} else {
    Write-Host '   - Sin carpeta XLSTART (normal).'
}
$rutaCache = "$env:LOCALAPPDATA\Microsoft\Office\16.0\OfficeFileCache"
$tamanoCache = 0
if (Test-Path $rutaCache) {
    $suma = Get-ChildItem $rutaCache -File -Recurse -ErrorAction SilentlyContinue |
        Measure-Object -Property Length -Sum
    if ($suma.Sum) { $tamanoCache = $suma.Sum }
    Write-Host ("   - Cache de archivos de Office: " + [math]::Round($tamanoCache / 1MB) + " MB")
    Write-Host '     Una cache danada causa errores al guardar en'
    Write-Host '     OneDrive/SharePoint y cierres al sincronizar.'
} else {
    Write-Host '   - Sin cache de archivos de Office (16.0).'
}

Write-Host ''
Write-Host '6) Renombrar Normal.dotm (solo si confirmas):'
Write-Host '   - Se renombra a Normal-viejo-<fecha>.dotm en la misma'
Write-Host '     carpeta. Word crea una plantilla nueva y limpia.'
Write-Host '   - Pierdes tus macros/estilos guardados en la plantilla'
Write-Host '     vieja (siguen en el archivo renombrado, recuperables).'
if (Test-Path $rutaNormal) {
    $resp = Read-Host 'Renombrar Normal.dotm ahora? [S/N]'
    if ($resp -match '^[Ss]') {
        if (Get-Process -Name 'WINWORD' -ErrorAction SilentlyContinue) {
            Write-Host '   Word esta abierto: cierralo y vuelve a correr la' -ForegroundColor Yellow
            Write-Host '   herramienta. No se cambio nada.'
        } else {
            $nuevoNombre = "Normal-viejo-$fecha.dotm"
            Rename-Item -Path $rutaNormal -NewName $nuevoNombre
            if (Test-Path (Join-Path (Split-Path $rutaNormal) $nuevoNombre)) {
                Write-Host ("   Hecho: ahora se llama " + $nuevoNombre)
                Write-Host '   Abre Word y comprueba si dejo de cerrarse.'
            } else {
                Write-Host '   No se pudo renombrar. Sin cambios.' -ForegroundColor Red
            }
        }
    } else {
        Write-Host '   Sin cambios en la plantilla.'
    }
} else {
    Write-Host '   No hay Normal.dotm que renombrar.'
}

Write-Host ''
Write-Host '7) Limpiar la cache de Office (solo si confirmas):'
Write-Host '   - La carpeta OfficeFileCache se RENOMBRA a'
Write-Host '     OfficeFileCache-vieja-<fecha> (no se borra) y Office'
Write-Host '     crea una nueva. Cierra Word/Excel/Outlook antes.'
Write-Host '   - Si tenias cambios sin subir a OneDrive, subelos'
Write-Host '     primero: la cache guarda copias pendientes.'
if (Test-Path $rutaCache) {
    $resp = Read-Host 'Renombrar la cache de Office ahora? [S/N]'
    if ($resp -match '^[Ss]') {
        $abiertas = Get-Process -Name 'WINWORD', 'EXCEL', 'OUTLOOK' -ErrorAction SilentlyContinue
        if ($abiertas) {
            Write-Host '   Hay programas de Office abiertos: cierralos y' -ForegroundColor Yellow
            Write-Host '   vuelve a correr la herramienta. No se cambio nada.'
        } else {
            $nuevoNombre = "OfficeFileCache-vieja-$fecha"
            Rename-Item -Path $rutaCache -NewName $nuevoNombre
            if (Test-Path (Join-Path (Split-Path $rutaCache) $nuevoNombre)) {
                Write-Host ("   Hecho: la cache vieja quedo como " + $nuevoNombre)
                Write-Host '   Puedes borrar esa carpeta vieja en unos dias,'
                Write-Host '   cuando confirmes que todo guarda bien.'
            } else {
                Write-Host '   No se pudo renombrar. Sin cambios.' -ForegroundColor Red
            }
        }
    } else {
        Write-Host '   Sin cambios en la cache.'
    }
} else {
    Write-Host '   No hay cache que limpiar.'
}

Write-Host ''
Write-Host 'Si sigue cerrandose: prueba en modo seguro (WINWORD /safe'
Write-Host 'o EXCEL /safe), revisa la impresora predeterminada (36) y'
Write-Host 'repara Office en Configuracion > Aplicaciones > Microsoft'
Write-Host '365 > Modificar > Reparacion rapida. Envianos este log.'

Stop-Transcript | Out-Null
