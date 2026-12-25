# ============================================================
# ByteTaller - Herramientas de Windows
# 32 - Outlook lento: archivos PST / OST
# ------------------------------------------------------------
# Que hace: busca los archivos de datos de Outlook
# (PST y OST) en las carpetas habituales, muestra su
# tamano y avisa si pasan de 20 GB o se acercan al
# limite de 50 GB. Revisa el modo cache, los
# complementos y donde esta SCANPST (reparador de
# archivos de datos que trae Office).
# Para: Outlook tarda en abrir, se congela al buscar o
# al cambiar de carpeta, o avisa que el buzon esta lleno.
# Que cambia: NADA. Solo diagnostico y guia. Nunca
# borra, mueve ni renombra un PST u OST: ahi vive tu
# correo. La compactacion se hace desde el propio
# Outlook, paso a paso, como se explica al final.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs": envianos ese
# archivo por WhatsApp si necesitas ayuda.
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "outlook-lento-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Outlook lento: PST / OST' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Outlook instalado:'
$c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
if ($c2r) {
    Write-Host ("   - Click-to-Run | " + $c2r.ProductReleaseIds + " | Version " + $c2r.VersionToReport)
} else {
    Write-Host '   - No se detecto Click-to-Run (puede ser MSI o el nuevo Outlook).'
}
if (Get-Process -Name 'OUTLOOK' -ErrorAction SilentlyContinue) {
    Write-Host '   - Outlook esta ABIERTO: los tamanos de abajo son los'
    Write-Host '     actuales, pero no compactes ni repares con el abierto.'
}

Write-Host ''
Write-Host '2) Archivos de datos PST / OST encontrados:'
$carpetas = @(
    "$env:LOCALAPPDATA\Microsoft\Outlook",
    "$env:USERPROFILE\Documents\Outlook Files",
    "$env:USERPROFILE\OneDrive\Documents\Outlook Files"
)
$archivos = @()
foreach ($carpeta in $carpetas) {
    if (Test-Path $carpeta) {
        $archivos += @(Get-ChildItem -Path $carpeta -Include '*.pst', '*.ost' -File -Recurse -Depth 1 -ErrorAction SilentlyContinue)
    }
}
if ($archivos.Count -eq 0) {
    Write-Host '   No se encontraron PST/OST en las carpetas habituales.'
    Write-Host '   En Outlook: Archivo > Configuracion de la cuenta >'
    Write-Host '   Archivos de datos muestra la ruta real de cada uno.'
} else {
    foreach ($a in ($archivos | Sort-Object Length -Descending)) {
        $gb = [math]::Round($a.Length / 1GB, 2)
        Write-Host ("   - " + $a.Name + " | " + $gb + " GB | modificado " + $a.LastWriteTime.ToString('yyyy-MM-dd'))
        Write-Host ("     " + $a.FullName)
        if ($gb -ge 45) {
            Write-Host '     CRITICO: cerca del limite de 50 GB de Outlook.' -ForegroundColor Red
            Write-Host '     Hay que archivar correo o ampliar el buzon ya.'
        } elseif ($gb -ge 20) {
            Write-Host '     ATENCION: mas de 20 GB suele volver lento a Outlook.' -ForegroundColor Yellow
        }
    }
    Write-Host '   Referencia: el limite duro de un PST/OST moderno es'
    Write-Host '   50 GB. El rendimiento cae mucho antes, desde ~20 GB.'
    Write-Host '   Un OST es copia local del buzon del servidor (se puede'
    Write-Host '   reconstruir con un tecnico); un PST puede ser la UNICA'
    Write-Host '   copia de ese correo. No los muevas ni los borres.'
}

Write-Host ''
Write-Host '3) Modo cache (correo sin conexion):'
$claveCache = 'HKCU:\Software\Microsoft\Office\16.0\Outlook\Cached Mode'
$cache = Get-ItemProperty $claveCache -ErrorAction SilentlyContinue
if ($cache -and $null -ne $cache.Enable) {
    $estadoCache = if ($cache.Enable -eq 1) { 'ACTIVADO' } else { 'DESACTIVADO' }
    Write-Host ("   - Modo cache: " + $estadoCache)
    if ($cache.Enable -ne 1) {
        Write-Host '     Sin cache, Outlook espera al servidor en cada clic:'
        Write-Host '     es una causa clasica de lentitud.' -ForegroundColor Yellow
    }
} else {
    Write-Host '   - No se pudo leer el ajuste global (depende del perfil).'
}
Write-Host '   Para verlo/cambiarlo: Archivo > Configuracion de la'
Write-Host '   cuenta > tu cuenta > "Usar modo de intercambio en cache"'
Write-Host '   y el deslizador de cuanto correo guardar (1 ano basta'
Write-Host '   para la mayoria; "Todo" hace crecer el OST sin limite).'

Write-Host ''
Write-Host '4) Complementos que cargan al abrir Outlook:'
$activos = 0
foreach ($ambito in @('HKCU', 'HKLM')) {
    $claveAddins = "${ambito}:\Software\Microsoft\Office\Outlook\Addins"
    if (-not (Test-Path $claveAddins)) { continue }
    Get-ChildItem $claveAddins -ErrorAction SilentlyContinue | ForEach-Object {
        $props = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        if ($props.LoadBehavior -eq 3) {
            $activos++
            $nombre = if ($props.FriendlyName) { $props.FriendlyName } else { $_.PSChildName }
            Write-Host ("   - " + $nombre)
        }
    }
}
if ($activos -eq 0) { Write-Host '   Ninguno activo.' }
Write-Host '   Cada complemento suma segundos al abrir. Para probar'
Write-Host '   sin ellos usa la herramienta 31 (modo seguro).'

Write-Host ''
Write-Host '5) SCANPST: reparador de PST/OST que trae Office:'
$scanpst = $null
$basesOffice = @("$env:ProgramFiles\Microsoft Office", "${env:ProgramFiles(x86)}\Microsoft Office")
if ($c2r -and $c2r.InstallationPath) { $basesOffice += (Join-Path $c2r.InstallationPath 'root') }
foreach ($base in $basesOffice) {
    foreach ($ver in @('Office16', 'Office15', 'Office14')) {
        $candidato = Join-Path $base "$ver\SCANPST.EXE"
        if (Test-Path $candidato) { $scanpst = $candidato; break }
    }
    if ($scanpst) { break }
}
if ($scanpst) {
    Write-Host ("   - Encontrado en: " + $scanpst)
    Write-Host '   Sirve si Outlook avisa de errores en el archivo de'
    Write-Host '   datos. Se corre con Outlook CERRADO y hace copia de'
    Write-Host '   seguridad antes de reparar. Si no sabes cual archivo'
    Write-Host '   elegir, no lo corras: envianos este log primero.'
    $resp = Read-Host 'Abrir la carpeta donde esta SCANPST? [S/N]'
    if ($resp -match '^[Ss]') {
        Start-Process explorer.exe -ArgumentList ("/select,`"" + $scanpst + "`"")
        Write-Host '   Carpeta abierta con SCANPST.EXE seleccionado.'
    } else {
        Write-Host '   No se abrio nada.'
    }
} else {
    Write-Host '   No se encontro SCANPST.EXE (instalacion no clasica).'
}

Write-Host ''
Write-Host 'Que hacer segun el tamano:'
Write-Host ' - Buzon del servidor lleno: archiva correo viejo en'
Write-Host '   Outlook (Archivo > Herramientas > Limpiar buzon) o'
Write-Host '   pide ampliar el plan. Compactar no libera buzon.'
Write-Host ' - PST grande: Archivo > Configuracion de la cuenta >'
Write-Host '   Archivos de datos > tu PST > Configuracion > Compactar'
Write-Host '   ahora (con tiempo: puede tardar mucho en archivos'
Write-Host '   grandes). Antes borra/archiva correo dentro de Outlook.'
Write-Host ' - OST grande: baja el deslizador de cache a 1 ano y'
Write-Host '   reinicia Outlook; el OST se ajusta solo con el tiempo.'
Write-Host 'Nunca borres el OST/PST a mano para "hacer espacio".'

Stop-Transcript | Out-Null
