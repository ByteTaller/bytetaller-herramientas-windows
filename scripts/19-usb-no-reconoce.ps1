# ============================================================
# ByteTaller - Herramientas de Windows
# 19 - USB no reconoce dispositivos
# ------------------------------------------------------------
# Que hace: lista los dispositivos USB con problemas,
# vuelve a buscar hardware nuevo, desactiva el ahorro de
# energia que apaga los puertos USB y, solo si lo
# confirmas, reinicia los dispositivos con error.
# Para: memorias USB, discos externos, impresoras o
# ratones que Windows no detecta o desconecta solos.
# Que cambia: el plan de energia deja de suspender los
# puertos USB. Los dispositivos con error se reinician
# solo con tu confirmacion. Tus archivos NO se tocan.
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
Start-Transcript -Path (Join-Path $carpetaLogs "usb-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - USB no reconoce dispositivos' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Dispositivos con problemas detectados:'
$conError = Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.Status -ne 'OK' -and $_.Present }
if ($conError) {
    $conError | ForEach-Object {
        Write-Host ("   - " + $_.FriendlyName + " | Clase: " + $_.Class + " | Estado: " + $_.Status)
    }
} else {
    Write-Host '   Ninguno: Windows no reporta dispositivos con error.'
}

Write-Host ''
Write-Host '2) Buscando hardware nuevo (como conectar el dispositivo otra vez)...'
pnputil /scan-devices | Out-Null
Write-Host '   Busqueda terminada.'

Write-Host ''
Write-Host '3) Desactivando la suspension selectiva USB del plan de energia...'
Write-Host '   (es el ajuste que apaga puertos USB para ahorrar energia y'
Write-Host '    desconecta dispositivos solos)'
$grupoUsb = '2a737441-1930-4402-8d77-b2bebba308a3'
$ajusteSuspension = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
powercfg /SETACVALUEINDEX SCHEME_CURRENT $grupoUsb $ajusteSuspension 0 | Out-Null
powercfg /SETDCVALUEINDEX SCHEME_CURRENT $grupoUsb $ajusteSuspension 0 | Out-Null
powercfg /SETACTIVE SCHEME_CURRENT | Out-Null
Write-Host '   Suspension USB desactivada en el plan actual.'

if ($conError) {
    Write-Host ''
    $resp = Read-Host 'Quieres reiniciar los dispositivos con error de la lista? [S/N]'
    if ($resp -match '^[Ss]') {
        foreach ($d in $conError) {
            Write-Host ("   Reiniciando: " + $d.FriendlyName)
            Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -ErrorAction SilentlyContinue
        }
        Write-Host '   Dispositivos reiniciados.'
    } else {
        Write-Host '   Reinicio omitido.'
    }
}

Write-Host ''
Write-Host 'Prueba el dispositivo ahora. Si sigue sin aparecer:'
Write-Host '   - Cambialo a otro puerto USB, sin hub de por medio.'
Write-Host '   - Prueba otro cable: muchos cables baratos son solo de carga.'
Write-Host '   - Prueba el dispositivo en otra PC para descartar que este danado.'

Stop-Transcript | Out-Null
