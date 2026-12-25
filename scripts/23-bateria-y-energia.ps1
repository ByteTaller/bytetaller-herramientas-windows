# ============================================================
# ByteTaller - Herramientas de Windows
# 23 - Bateria y energia (laptop)
# ------------------------------------------------------------
# Que hace: reporta el estado y la carga de la bateria,
# genera el informe oficial de bateria de Windows
# (batteryreport) en la carpeta logs y, solo si lo
# confirmas, deja el plan de energia en "Equilibrado".
# Para: la bateria dura poco, la laptop se apaga sola o
# quieres saber si la bateria ya esta gastada.
# Que cambia: solo el plan de energia, y solo con tu
# confirmacion. El informe es un archivo HTML que se
# abre con el navegador.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs".
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "bateria-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Bateria y energia' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Bateria detectada:'
$baterias = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
if ($baterias) {
    $baterias | ForEach-Object {
        Write-Host ("   - " + $_.Name + " | Carga: " + $_.EstimatedChargeRemaining + " % | Estado: " + $_.Status)
        if ($_.EstimatedRunTime -and $_.EstimatedRunTime -lt 100000) {
            Write-Host ("     Tiempo estimado restante: " + $_.EstimatedRunTime + " minutos")
        }
    }
} else {
    Write-Host '   No se detecto bateria (normal en una PC de escritorio).'
}

Write-Host ''
Write-Host '2) Plan de energia actual:'
powercfg /GETACTIVESCHEME

Write-Host ''
Write-Host '3) Generando el informe oficial de bateria...'
$informe = Join-Path $carpetaLogs "informe-bateria-$fecha.html"
powercfg /BATTERYREPORT /OUTPUT "$informe" | Out-Null
if (Test-Path $informe) {
    Write-Host ("   Informe guardado en: " + $informe)
    Write-Host '   Abrelo con el navegador y busca "Full Charge Capacity" frente a'
    Write-Host '   "Design Capacity": si la primera es mucho menor, la bateria'
    Write-Host '   esta gastada y toca reemplazarla.'
    $abrir = Read-Host 'Quieres abrir el informe ahora? [S/N]'
    if ($abrir -match '^[Ss]') { Start-Process $informe }
} else {
    Write-Host '   No se pudo generar el informe (sin bateria no hay informe).'
}

Write-Host ''
$resp = Read-Host 'Quieres dejar el plan de energia en Equilibrado (recomendado en laptops)? [S/N]'
if ($resp -match '^[Ss]') {
    powercfg /SETACTIVE SCHEME_BALANCED | Out-Null
    Write-Host '   Plan Equilibrado activado.'
    powercfg /GETACTIVESCHEME
} else {
    Write-Host '   Plan de energia sin cambios.'
}

Write-Host ''
Write-Host 'Consejos rapidos: baja el brillo, cierra las apps que no uses y'
Write-Host 'revisa Configuracion > Sistema > Energia y bateria para ver que'
Write-Host 'aplicacion es la que mas consume.'

Stop-Transcript | Out-Null
