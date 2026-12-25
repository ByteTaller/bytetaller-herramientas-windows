# ============================================================
# ByteTaller - Herramientas de Windows
# 16 - Microsoft Store y apps no abren
# ------------------------------------------------------------
# Que hace: limpia la cache de Microsoft Store con la
# herramienta oficial wsreset y vuelve a registrar la
# aplicacion de la Store para tu usuario.
# Para: la Store no abre, las apps de la Store se cierran
# al abrir, o las descargas se quedan atascadas.
# Que cambia: la cache de la Store se limpia y su
# registro se renueva. Tus apps y datos NO se borran.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs".
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "store-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Microsoft Store y apps no abren' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Limpiando la cache de la Store (wsreset)... la Store se abrira sola al terminar.'
Start-Process 'wsreset.exe' -Wait
Write-Host '   Hecho.'

Write-Host ''
Write-Host '2) Volviendo a registrar Microsoft Store para tu usuario...'
try {
    Get-AppxPackage -Name 'Microsoft.WindowsStore' -ErrorAction Stop | ForEach-Object {
        Add-AppxPackage -DisableDevelopmentMode -Register (Join-Path $_.InstallLocation 'AppXManifest.xml') -ErrorAction Stop
    }
    Write-Host '   Store registrada de nuevo.' -ForegroundColor Green
} catch {
    Write-Host '   No se pudo registrar la Store con este metodo. Si sigue sin abrir, corre la herramienta 03 (reparar el sistema).' -ForegroundColor Yellow
}
Write-Host ''
Write-Host 'Listo. Abre Microsoft Store y prueba a descargar o actualizar una app.'

Stop-Transcript | Out-Null
