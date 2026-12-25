# ============================================================
# ByteTaller - Herramientas de Windows
# 34 - Office pide activacion una y otra vez
# ------------------------------------------------------------
# Que hace: muestra el estado REAL de activacion de
# Office (ospp.vbs /dstatus) y un resumen de Windows
# (slmgr /dli), el canal de actualizacion, y si la
# fecha/hora estan sincronizadas (una hora mala rompe
# la activacion). Solo si lo confirmas: abre tu pagina
# de cuenta de Microsoft o corre la activacion oficial
# de la licencia YA instalada (ospp /act).
# Para: Office dice "producto sin licencia" o pide
# activar cada vez que abres Word, teniendo licencia.
# Que cambia: nada sin tu confirmacion. Esta herramienta
# NO salta activaciones, NO usa servidores KMS de
# terceros y NO muestra claves completas: solo usa las
# rutas oficiales de Microsoft. Si no tienes licencia,
# la solucion es comprar Microsoft 365 u Office.
# Requiere administrador: NO (si /act falla por
# permisos, se te dice como repetirlo elevado).
# Queda registro en la subcarpeta "logs".
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "activacion-office-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Office pide activacion' -ForegroundColor Cyan
Write-Host ''

function Enmascarar-Claves($texto) {
    # Nunca dejar una clave completa en pantalla ni en el log:
    # formato XXXXX-XXXXX-XXXXX-XXXXX-XXXXX -> *****-...-XXXXX
    return [regex]::Replace($texto, '\b[A-Z0-9]{5}(-[A-Z0-9]{5}){3}-([A-Z0-9]{5})\b', '*****-*****-*****-*****-$2')
}

Write-Host '1) Office instalado y canal de actualizacion:'
$c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
if ($c2r) {
    Write-Host ("   - Click-to-Run | " + $c2r.ProductReleaseIds + " | Version " + $c2r.VersionToReport)
    if ($c2r.UpdateChannel) {
        Write-Host ("   - Canal de actualizacion: " + $c2r.UpdateChannel)
    }
    Write-Host '   - En Microsoft 365 la licencia va con tu CUENTA, no'
    Write-Host '     con una clave: si iniciaste sesion con otra cuenta'
    Write-Host '     en Word (Archivo > Cuenta), pide activar de nuevo.'
} else {
    Write-Host '   - No se detecto Click-to-Run (puede ser MSI con clave).'
}

Write-Host ''
Write-Host '2) Estado de activacion de Office (ospp.vbs /dstatus):'
$ospp = $null
$basesOffice = @("$env:ProgramFiles\Microsoft Office", "${env:ProgramFiles(x86)}\Microsoft Office")
if ($c2r -and $c2r.InstallationPath) { $basesOffice += (Join-Path $c2r.InstallationPath 'root') }
foreach ($base in $basesOffice) {
    foreach ($ver in @('Office16', 'Office15', 'Office14')) {
        $candidato = Join-Path $base "$ver\ospp.vbs"
        if (Test-Path $candidato) { $ospp = $candidato; break }
    }
    if ($ospp) { break }
}
if ($ospp) {
    Write-Host ("   - ospp.vbs: " + $ospp)
    $salida = & cscript.exe //nologo $ospp /dstatus 2>&1 | Out-String
    Write-Host (Enmascarar-Claves $salida.Trim())
    Write-Host '   Lee "LICENSE STATUS": LICENSED = activado.'
    Write-Host '   NOTIFICATIONS / UNLICENSED = sin activar o vencido.'
    Write-Host '   Solo se muestran los ultimos 5 caracteres de la clave,'
    Write-Host '   como hace la propia herramienta de Microsoft.'
} else {
    Write-Host '   No se encontro ospp.vbs (instalacion no clasica o'
    Write-Host '   solo el nuevo Outlook). Revisa Archivo > Cuenta en Word.'
}

Write-Host ''
Write-Host '3) Resumen de activacion de Windows (slmgr /dli):'
try {
    $salidaWin = & cscript.exe //nologo "$env:SystemRoot\System32\slmgr.vbs" /dli 2>&1 | Out-String
    Write-Host (Enmascarar-Claves $salidaWin.Trim())
    Write-Host '   Si Windows tampoco esta activado, Office de Microsoft'
    Write-Host '   365 a veces lo refleja. Activa Windows primero, por'
    Write-Host '   la ruta oficial: Configuracion > Sistema > Activacion.'
} catch {
    Write-Host '   No se pudo leer el estado de Windows.'
}

Write-Host ''
Write-Host '4) Fecha y hora (una hora mala rompe la activacion):'
Write-Host ("   - Ahora en esta PC: " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
$zona = Get-TimeZone -ErrorAction SilentlyContinue
if ($zona) { Write-Host ("   - Zona horaria: " + $zona.Id) }
$servicioHora = Get-Service -Name 'W32Time' -ErrorAction SilentlyContinue
if ($servicioHora) { Write-Host ("   - Servicio de hora (W32Time): " + $servicioHora.Status) }
$estadoHora = & w32tm.exe query /status 2>&1 | Out-String
if ($estadoHora -match 'Source:\s*(.+)') {
    Write-Host ("   - Fuente de hora: " + $Matches[1].Trim())
}
Write-Host '   Si la fecha/hora no coincide con tu telefono:'
Write-Host '   Configuracion > Hora e idioma > Fecha y hora >'
Write-Host '   "Establecer la hora automaticamente" y Sincronizar'
Write-Host '   ahora (herramienta 13). Luego reabre Word.'

Write-Host ''
Write-Host '5) Cuenta con la que Office cree que estas:'
Write-Host '   - En Word: Archivo > Cuenta. Ahi dice el producto,'
Write-Host '     si esta activado y con que cuenta iniciaste sesion.'
Write-Host '   - Causa clasica: la suscripcion es de una cuenta y en'
Write-Host '     Word entraste con otra (personal vs trabajo/escuela).'
Write-Host '   - Cierra sesion en Word y entra con la cuenta que paga'
Write-Host '     Microsoft 365. No necesitas ninguna clave.'
$resp = Read-Host 'Abrir tu pagina de cuenta de Microsoft en el navegador? [S/N]'
if ($resp -match '^[Ss]') {
    Start-Process 'https://account.microsoft.com/services'
    Write-Host '   Pagina abierta: ahi ves si tu suscripcion esta activa'
    Write-Host '   y en cuantos dispositivos esta instalada.'
} else {
    Write-Host '   No se abrio el navegador.'
}

Write-Host ''
Write-Host '6) Activar la licencia YA instalada (solo si confirmas):'
Write-Host '   - Corre la activacion oficial (ospp /act) contra los'
Write-Host '     servidores de Microsoft. Solo funciona si ya hay una'
Write-Host '     licencia valida instalada o tu cuenta la tiene.'
Write-Host '   - No crea licencias ni salta nada: si no hay licencia,'
Write-Host '     Microsoft lo rechazara y habra que comprar Office.'
if ($ospp) {
    $resp = Read-Host 'Correr la activacion oficial ahora? [S/N]'
    if ($resp -match '^[Ss]') {
        $salidaAct = & cscript.exe //nologo $ospp /act 2>&1 | Out-String
        Write-Host (Enmascarar-Claves $salidaAct.Trim())
        if ($salidaAct -match 'successful|correctamente') {
            Write-Host '   Activacion aceptada. Cierra y abre Word para verlo.'
        } else {
            Write-Host '   No se activo. Revisa: cuenta correcta en Word,'
            Write-Host '   suscripcion vigente, fecha/hora e internet. Si el'
            Write-Host '   error menciona permisos, corre esta herramienta'
            Write-Host '   como administrador (clic derecho en el .bat).'
            Write-Host '   Envianos este log y lo vemos contigo.'
        }
    } else {
        Write-Host '   No se corrio la activacion. Solo diagnostico.'
    }
} else {
    Write-Host '   Sin ospp.vbs no hay activacion que correr aqui:'
    Write-Host '   entra con tu cuenta en Word > Archivo > Cuenta.'
}

Write-Host ''
Write-Host 'Resumen: en Microsoft 365 manda la cuenta; en Office con'
Write-Host 'clave manda la clave instalada. Fecha/hora e internet'
Write-Host 'correctos son requisito. Nada de activadores de terceros:'
Write-Host 'traen malware y la licencia se cae a los pocos dias.'

Stop-Transcript | Out-Null
