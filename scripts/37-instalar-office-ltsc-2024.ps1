# ============================================================
# ByteTaller - Herramientas de Windows
# 37 - Instalar Office LTSC 2024 (licencia legitima)
# ------------------------------------------------------------
# Que hace: instala Office LTSC Professional Plus 2024
# con la Office Deployment Tool (ODT) OFICIAL de
# Microsoft, producto ProPlus2024Volume, canal
# PerpetualVL2024. Genera configuration.xml, corre
# setup.exe /configure y luego la activacion oficial.
# Activacion: SOLO con licencia legitima de tu
# organizacion: clave MAK tuya o servidor KMS de TU
# organizacion. NO incluye claves, NO usa KMS de
# terceros, NO salta activaciones. Sin licencia
# valida, Office quedara sin activar: compra Office
# o Microsoft 365 por la ruta oficial.
# Requiere: administrador, internet (descarga desde
# Microsoft, ~2-4 GB), setup.exe de la ODT junto a
# este script (descargala de Microsoft, ver paso 2).
# Queda registro en la subcarpeta "logs" (sin claves).
# ============================================================

$ErrorActionPreference = 'Continue'

$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "instalar-office-ltsc-2024-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Instalar Office LTSC 2024' -ForegroundColor Cyan
Write-Host 'Solo con licencia legitima (MAK o KMS de tu organizacion).'
Write-Host ''

function Enmascarar-Claves($texto) {
    return [regex]::Replace($texto, '\b[A-Z0-9]{5}(-[A-Z0-9]{5}){3}-([A-Z0-9]{5})\b', '*****-*****-*****-*****-$2')
}

# 1) Diagnostico
Write-Host '1) Diagnostico previo:'
$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Write-Host ("   - Administrador: " + $(if ($esAdmin) { 'SI' } else { 'NO - cierra y corre el .bat como administrador' }))
$disco = Get-PSDrive -Name $env:SystemDrive.TrimEnd(':') -ErrorAction SilentlyContinue
if ($disco) { Write-Host ("   - Espacio libre en " + $env:SystemDrive + " " + [math]::Round($disco.Free/1GB,1) + ' GB (se recomiendan 10 GB)') }
$c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
if ($c2r) {
    Write-Host ("   - Office ya instalado: " + $c2r.ProductReleaseIds + ' | ' + $c2r.VersionToReport)
    Write-Host '     Instalar LTSC encima puede reemplazarlo. Guarda tu trabajo'
    Write-Host '     y cierra Word/Excel/Outlook antes de seguir.'
} else {
    Write-Host '   - No se detecto Office Click-to-Run instalado.'
}
if (-not $esAdmin) { Write-Host ''; Write-Host 'Sin administrador no se puede instalar. Solo diagnostico.'; Stop-Transcript | Out-Null; return }

# 2) ODT oficial
Write-Host ''
Write-Host '2) Office Deployment Tool (ODT) oficial de Microsoft:'
$setup = Join-Path $PSScriptRoot 'setup.exe'
if (-not (Test-Path $setup)) {
    Write-Host '   No esta setup.exe junto a este script.'
    Write-Host '   Descarga la ODT SOLO desde Microsoft:'
    Write-Host '   https://www.microsoft.com/en-us/download/details.aspx?id=49117'
    Write-Host '   Ejecuta el descargado, extrae en ESTA carpeta y corre'
    Write-Host '   esta herramienta otra vez.'
    $resp = Read-Host 'Abrir la pagina oficial de Microsoft ahora? [S/N]'
    if ($resp -match '^[Ss]') { Start-Process 'https://www.microsoft.com/en-us/download/details.aspx?id=49117' }
    Stop-Transcript | Out-Null; return
}
Write-Host ("   - setup.exe encontrado: " + $setup)

# 3) Opciones
Write-Host ''
Write-Host '3) Opciones de instalacion:'
$resp = Read-Host 'Idioma [1=Espanol es-es, 2=English en-us] (Enter=1)'
$idioma = if ($resp -eq '2') { 'en-us' } else { 'es-es' }
$resp = Read-Host 'Arquitectura [1=64 bits, 2=32 bits] (Enter=1)'
$bits = if ($resp -eq '2') { '32' } else { '64' }
Write-Host ("   - Office LTSC Professional Plus 2024 | $bits bits | $idioma")

# 4) Licencia legitima (nunca se guarda en el log)
Write-Host ''
Write-Host '4) Licencia (elige la de TU organizacion):'
Write-Host '   [1] KMS de mi organizacion (sin clave aqui; activa contra'
Write-Host '       el servidor KMS de tu empresa/escuela)'
Write-Host '   [2] Clave MAK legitima mia (se pide oculta, no va al log,'
Write-Host '       el XML temporal se borra al terminar)'
Write-Host '   [3] Todavia no tengo licencia (instala sin activar; luego'
Write-Host '       compra Office/Microsoft 365 por la ruta oficial)'
$metodo = Read-Host 'Metodo [1/2/3] (Enter=1)'
$pidkey = $null; $kmsHost = $null
if ($metodo -eq '2') {
    $segura = Read-Host 'Pega tu clave MAK legitima (no se muestra)' -AsSecureString
    $pidkey = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($segura))
    if ($pidkey -notmatch '^[A-Z0-9]{5}(-[A-Z0-9]{5}){4}$') { Write-Host '   Formato de clave no valido. Se cancela.'; Stop-Transcript | Out-Null; return }
} elseif ($metodo -ne '3') {
    $kmsHost = Read-Host 'Servidor KMS de tu organizacion (Enter = deteccion automatica DNS)'
}

# 5) Confirmacion doble e instalacion
Write-Host ''
Write-Host '5) Instalar ahora: descarga desde Microsoft e instala.'
Write-Host '   Puede tardar 10-40 min segun tu internet. No apagues la PC.'
$resp = Read-Host 'Confirmas instalar Office LTSC 2024? [S/N]'
if ($resp -notmatch '^[Ss]') { Write-Host 'Cancelado. No se instalo nada.'; Stop-Transcript | Out-Null; return }
$resp = Read-Host 'Segunda confirmacion: cierra Office y confirma [S/N]'
if ($resp -notmatch '^[Ss]') { Write-Host 'Cancelado. No se instalo nada.'; Stop-Transcript | Out-Null; return }

$xmlPath = Join-Path $env:TEMP 'bytetaller-office-ltsc-2024.xml'
$pidAttr = if ($pidkey) { ' PIDKEY="' + $pidkey + '"' } else { '' }
$xml = @"
<Configuration>
  <Add OfficeClientEdition="$bits" Channel="PerpetualVL2024">
    <Product ID="ProPlus2024Volume"$pidAttr>
      <Language ID="$idioma" />
    </Product>
  </Add>
  <Display Level="Full" AcceptEULA="TRUE" />
  <Property Name="AUTOACTIVATE" Value="1" />
</Configuration>
"@
Set-Content -Path $xmlPath -Value $xml -Encoding UTF8
try {
    Write-Host '   Corriendo setup.exe /configure (ventana de Microsoft)...'
    $proc = Start-Process -FilePath $setup -ArgumentList '/configure', "`"$xmlPath`"" -Wait -PassThru
    Write-Host ("   setup.exe termino con codigo " + $proc.ExitCode + ' (0 = OK)')
} finally {
    Remove-Item $xmlPath -Force -ErrorAction SilentlyContinue
    $pidkey = $null
}

# 6) Activacion oficial y verificacion
Write-Host ''
Write-Host '6) Activacion oficial y verificacion:'
$ospp = $null
foreach ($base in @("$env:ProgramFiles\Microsoft Office", "${env:ProgramFiles(x86)}\Microsoft Office")) {
    $candidato = Join-Path $base 'Office16\ospp.vbs'
    if (Test-Path $candidato) { $ospp = $candidato; break }
}
if ($ospp) {
    if ($kmsHost) {
        Write-Host ("   Apuntando al KMS de tu organizacion: " + $kmsHost)
        & cscript.exe //nologo $ospp /sethst:$kmsHost | Out-Null
    }
    $resp = Read-Host 'Correr la activacion oficial (ospp /act)? [S/N]'
    if ($resp -match '^[Ss]') {
        $salida = & cscript.exe //nologo $ospp /act 2>&1 | Out-String
        Write-Host (Enmascarar-Claves $salida.Trim())
    }
    $estado = & cscript.exe //nologo $ospp /dstatus 2>&1 | Out-String
    Write-Host (Enmascarar-Claves $estado.Trim())
    Write-Host '   LICENSE STATUS: LICENSED = activado correctamente.'
    Write-Host '   Si no activo: verifica tu licencia MAK/KMS con el'
    Write-Host '   administrador de tu organizacion, fecha/hora e internet.'
    Write-Host '   Herramienta 34 diagnostica activaciones que se repiten.'
} else {
    Write-Host '   No se encontro ospp.vbs: la instalacion no termino.'
    Write-Host '   Revisa internet, espacio en disco y corre de nuevo.'
}

Write-Host ''
Write-Host 'Resumen: Office LTSC 2024 se instala con la ODT oficial y se'
Write-Host 'activa solo con licencia legitima MAK/KMS de tu organizacion.'
Write-Host 'Nada de activadores de terceros: traen malware y se cae.'

Stop-Transcript | Out-Null
