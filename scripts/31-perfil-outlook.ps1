# ============================================================
# ByteTaller - Herramientas de Windows
# 31 - Outlook: perfil y complementos
# ------------------------------------------------------------
# Que hace: muestra que Outlook tienes (Click-to-Run o
# MSI), los perfiles de correo registrados y cual es el
# predeterminado, y la lista de complementos con su
# estado. Solo si lo confirmas: abre Outlook en modo
# seguro (sin complementos) o deshabilita UN complemento
# que elijas, con respaldo previo en "logs".
# Para: Outlook no abre, se queda en "Cargando perfil",
# se cierra al abrir o un complemento da error.
# Que cambia: nada sin tu confirmacion. Deshabilitar un
# complemento cambia solo su valor LoadBehavior en tu
# usuario (HKCU) y se puede revertir importando el
# respaldo. NUNCA borra perfiles ni correo.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs": envianos ese
# archivo por WhatsApp si necesitas ayuda.
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "perfil-outlook-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Outlook: perfil y complementos' -ForegroundColor Cyan
Write-Host ''

$rutaOutlook = $null

Write-Host '1) Que Outlook tienes instalado:'
$c2r = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
if ($c2r) {
    Write-Host '   - Tipo: Click-to-Run (Microsoft 365 / Office 2021+ moderno)'
    Write-Host ("   - Productos: " + $c2r.ProductReleaseIds)
    Write-Host ("   - Version: " + $c2r.VersionToReport + " | Plataforma: " + $c2r.Platform)
    if ($c2r.InstallationPath) {
        $candidato = Join-Path $c2r.InstallationPath 'root\Office16\OUTLOOK.EXE'
        if (Test-Path $candidato) { $rutaOutlook = $candidato }
    }
}
if (-not $rutaOutlook) {
    foreach ($base in @("$env:ProgramFiles\Microsoft Office", "${env:ProgramFiles(x86)}\Microsoft Office")) {
        foreach ($ver in @('Office16', 'Office15', 'Office14')) {
            $candidato = Join-Path $base "$ver\OUTLOOK.EXE"
            if (Test-Path $candidato) { $rutaOutlook = $candidato; break }
        }
        if ($rutaOutlook) { break }
    }
    if ($rutaOutlook -and -not $c2r) {
        Write-Host '   - Tipo: MSI (instalador clasico) o instalacion antigua'
    }
}
if ($rutaOutlook) {
    $versionExe = (Get-Item $rutaOutlook).VersionInfo.FileVersion
    Write-Host ("   - OUTLOOK.EXE: " + $rutaOutlook + " | Version del archivo: " + $versionExe)
} else {
    Write-Host '   - No se encontro el Outlook clasico (OUTLOOK.EXE).' -ForegroundColor Yellow
}
$nuevoOutlook = Get-AppxPackage -Name 'Microsoft.OutlookForWindows' -ErrorAction SilentlyContinue
if ($nuevoOutlook) {
    Write-Host '   - Tambien esta el "nuevo Outlook" (app de Windows).'
    Write-Host '     Ese no usa perfiles clasicos: si es el que usas,'
    Write-Host '     esta herramienta solo sirve de referencia.'
}
$procOutlook = Get-Process -Name 'OUTLOOK' -ErrorAction SilentlyContinue
if ($procOutlook) { Write-Host '   - Outlook clasico esta ABIERTO ahora mismo.' }

Write-Host ''
Write-Host '2) Perfiles de correo registrados (solo lectura):'
$hayPerfiles = $false
foreach ($ver in @('16.0', '15.0', '14.0')) {
    $claveOutlook = "HKCU:\Software\Microsoft\Office\$ver\Outlook"
    $clavePerfiles = "$claveOutlook\Profiles"
    if (Test-Path $clavePerfiles) {
        $hayPerfiles = $true
        $predeterminado = (Get-ItemProperty $claveOutlook -ErrorAction SilentlyContinue).DefaultProfile
        Write-Host ("   Office " + $ver + " | Perfil predeterminado: " + $predeterminado)
        Get-ChildItem $clavePerfiles -ErrorAction SilentlyContinue | ForEach-Object {
            $marca = if ($_.PSChildName -eq $predeterminado) { '  <- predeterminado' } else { '' }
            Write-Host ("     - " + $_.PSChildName + $marca)
        }
    }
}
if (-not $hayPerfiles) {
    Write-Host '   No hay perfiles clasicos registrados para tu usuario.'
    Write-Host '   Si Outlook pide crear cuenta al abrir, eso lo explica.'
}
Write-Host '   Esta herramienta nunca borra ni renombra perfiles:'
Write-Host '   un perfil nuevo se crea desde Panel de control > Mail.'

Write-Host ''
Write-Host '3) Complementos de Outlook y su estado:'
function Estado-Carga($valor) {
    switch ($valor) {
        3 { 'carga al abrir (activo)' }
        2 { 'carga solo bajo demanda' }
        1 { 'no carga' }
        0 { 'DESHABILITADO' }
        default { "LoadBehavior=$valor" }
    }
}
$complementosUsuario = @()
foreach ($ambito in @('HKCU', 'HKLM')) {
    $claveAddins = "${ambito}:\Software\Microsoft\Office\Outlook\Addins"
    if (-not (Test-Path $claveAddins)) { continue }
    Get-ChildItem $claveAddins -ErrorAction SilentlyContinue | ForEach-Object {
        $props = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        $nombre = if ($props.FriendlyName) { $props.FriendlyName } else { $_.PSChildName }
        $carga = $props.LoadBehavior
        Write-Host ("   - [" + $ambito + "] " + $nombre + " | " + (Estado-Carga $carga))
        if ($ambito -eq 'HKCU') {
            $complementosUsuario += [PSCustomObject]@{
                Nombre = $nombre
                Clave  = $_.PSChildName
                Ruta   = $_.PSPath
                Carga  = $carga
            }
        }
    }
}
if ($complementosUsuario.Count -eq 0) {
    Write-Host '   Sin complementos en tu usuario (HKCU).'
}
Write-Host '   Un complemento que carga al abrir es la causa numero'
Write-Host '   uno de que Outlook no abra o se cierre solo.'

Write-Host ''
Write-Host '4) Abrir Outlook en modo seguro (solo si confirmas):'
Write-Host '   - Abre sin complementos, para comprobar si uno de'
Write-Host '     ellos es el problema. No cambia nada permanente.'
if ($rutaOutlook) {
    $resp = Read-Host 'Abrir Outlook en modo seguro ahora? [S/N]'
    if ($resp -match '^[Ss]') {
        if ($procOutlook) {
            Write-Host '   Outlook ya esta abierto: cierra Outlook primero y'
            Write-Host '   vuelve a correr esta herramienta.' -ForegroundColor Yellow
        } else {
            Start-Process -FilePath $rutaOutlook -ArgumentList '/safe'
            Write-Host '   Outlook abriendo en modo seguro. Si asi abre bien,'
            Write-Host '   el problema es un complemento (paso 5).'
        }
    } else {
        Write-Host '   No se abrio Outlook.'
    }
} else {
    Write-Host '   No se encontro OUTLOOK.EXE: se omite este paso.'
}

Write-Host ''
Write-Host '5) Deshabilitar UN complemento (solo si confirmas):'
$activos = @($complementosUsuario | Where-Object { $_.Carga -eq 3 })
if ($activos.Count -eq 0) {
    Write-Host '   No hay complementos activos de tu usuario que deshabilitar.'
    Write-Host '   (Los de HKLM necesitan administrador y no se tocan aqui.)'
} else {
    for ($i = 0; $i -lt $activos.Count; $i++) {
        Write-Host ("   " + ($i + 1) + ") " + $activos[$i].Nombre)
    }
    $resp = Read-Host 'Numero del complemento a deshabilitar (Enter = ninguno)'
    $numero = 0
    if ([int]::TryParse($resp, [ref]$numero) -and $numero -ge 1 -and $numero -le $activos.Count) {
        $elegido = $activos[$numero - 1]
        Write-Host ("   Elegiste: " + $elegido.Nombre)
        Write-Host '   Se exporta un respaldo de su clave a logs y se pone'
        Write-Host '   LoadBehavior en 0. Se revierte importando el respaldo'
        Write-Host '   o reactivandolo en Outlook > Opciones > Complementos.'
        $resp2 = Read-Host 'Deshabilitar ese complemento? [S/N]'
        if ($resp2 -match '^[Ss]') {
            $respaldo = Join-Path $carpetaLogs "complemento-outlook-respaldo-$fecha.reg"
            $rutaReg = 'HKCU\Software\Microsoft\Office\Outlook\Addins\' + $elegido.Clave
            reg.exe export $rutaReg $respaldo /y | Out-Null
            if (Test-Path $respaldo) {
                Write-Host ("   Respaldo guardado en: " + $respaldo)
                Set-ItemProperty -Path $elegido.Ruta -Name 'LoadBehavior' -Value 0
                Write-Host '   Complemento deshabilitado. Cierra y abre Outlook'
                Write-Host '   para comprobar si era el culpable.'
            } else {
                Write-Host '   No se pudo exportar el respaldo. Se cancela por' -ForegroundColor Red
                Write-Host '   seguridad: sin respaldo no se cambia nada.'
            }
        } else {
            Write-Host '   Cancelado. Sin cambios.'
        }
    } else {
        Write-Host '   Sin cambios. Solo se hizo el diagnostico.'
    }
}

Write-Host ''
Write-Host 'Resumen: si Outlook abre en modo seguro pero no normal,'
Write-Host 'deshabilita complementos de uno en uno (paso 5) hasta dar'
Write-Host 'con el culpable. Si ni en modo seguro abre, el perfil'
Write-Host 'puede estar danado: no lo borres, envianos este log y'
Write-Host 'creamos un perfil nuevo sin perder el correo.'

Stop-Transcript | Out-Null
