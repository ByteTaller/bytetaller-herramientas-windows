# ============================================================
# ByteTaller - Herramientas de Windows
# 14 - Reparar el Explorador e iconos
# ------------------------------------------------------------
# Que hace: borra la cache de iconos y de miniaturas de
# Windows (archivos que se regeneran solos) y reinicia el
# Explorador de archivos.
# Para: iconos en blanco o genericos, miniaturas que no
# cargan, Explorador lento o que se queda pensando.
# Que cambia: las caches se borran y se regeneran. El
# Explorador se cierra y se vuelve a abrir: guarda lo que
# tengas abierto en carpetas.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs".
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "explorador-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Reparar el Explorador e iconos' -ForegroundColor Cyan
Write-Host ''
Write-Host 'Se va a cerrar el Explorador de Windows unos segundos (la barra de tareas desaparece y vuelve).'
$resp = Read-Host 'Continuar? [S/N]'
if ($resp -notmatch '^[Ss]') { Write-Host 'Cancelado.'; Stop-Transcript | Out-Null; exit }

Write-Host '1) Cerrando el Explorador...'
Stop-Process -Name 'explorer' -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

Write-Host '2) Borrando la cache de iconos y miniaturas...'
$local = $env:LOCALAPPDATA
Remove-Item (Join-Path $local 'IconCache.db') -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $local 'Microsoft\Windows\Explorer\iconcache_*.db') -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $local 'Microsoft\Windows\Explorer\thumbcache_*.db') -Force -ErrorAction SilentlyContinue
Write-Host '   Hecho (se regeneran solas al abrir carpetas).'

Write-Host '3) Abriendo el Explorador de nuevo...'
Start-Process 'explorer.exe'
Write-Host ''
Write-Host 'Listo. Los iconos y miniaturas pueden tardar un poco en reaparecer la primera vez.'

Stop-Transcript | Out-Null
