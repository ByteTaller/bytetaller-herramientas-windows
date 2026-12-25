# ============================================================
# ByteTaller - Herramientas de Windows
# 21 - Pantalla azul (BSOD): diagnostico del ultimo error
# ------------------------------------------------------------
# Que hace: lee el registro de Windows y reporta las
# ultimas pantallas azules (fecha, codigo de error y
# archivo culpable cuando Windows lo guarda), los
# apagados inesperados y los archivos de volcado
# (minidumps) que dejo el sistema.
# Para: la PC se reinicio sola con pantalla azul y
# quieres saber que paso y que hacer despues.
# Que cambia: nada. Solo lee el registro y reporta.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs": envianos ese
# archivo por WhatsApp si necesitas ayuda.
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "pantalla-azul-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Pantalla azul (BSOD)' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Ultimas pantallas azules registradas:'
$azules = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1001; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting' } -MaxEvents 5 -ErrorAction SilentlyContinue
if ($azules) {
    foreach ($e in $azules) {
        Write-Host ("   - " + $e.TimeCreated.ToString('yyyy-MM-dd HH:mm'))
        $primeraLinea = ($e.Message -split "`n")[0]
        Write-Host ("     " + $primeraLinea.Trim())
    }
} else {
    Write-Host '   Windows no tiene pantallas azules registradas.'
    Write-Host '   (Si la PC se apago de golpe sin pantalla azul, puede ser'
    Write-Host '    energia, temperatura o un corte de luz.)'
}

Write-Host ''
Write-Host '2) Apagados o reinicios inesperados recientes:'
$apagados = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41; ProviderName = 'Microsoft-Windows-Kernel-Power' } -MaxEvents 5 -ErrorAction SilentlyContinue
if ($apagados) {
    foreach ($e in $apagados) {
        Write-Host ("   - " + $e.TimeCreated.ToString('yyyy-MM-dd HH:mm'))
    }
} else {
    Write-Host '   Ninguno registrado.'
}

Write-Host ''
Write-Host '3) Archivos de volcado (la "caja negra" del fallo):'
$minidumps = Get-ChildItem 'C:\Windows\Minidump' -Filter '*.dmp' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 5
if ($minidumps) {
    $minidumps | ForEach-Object {
        Write-Host ("   - " + $_.Name + " | " + $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm') + " | " + [math]::Round($_.Length / 1KB) + " KB")
    }
} else {
    Write-Host '   No hay minidumps guardados.'
}
$memoria = Get-Item 'C:\Windows\MEMORY.DMP' -ErrorAction SilentlyContinue
if ($memoria) {
    Write-Host ("   - MEMORY.DMP | " + $memoria.LastWriteTime.ToString('yyyy-MM-dd HH:mm') + " | " + [math]::Round($memoria.Length / 1MB) + " MB")
}

Write-Host ''
Write-Host 'Que hacer segun lo que salio:'
Write-Host '   - Un solo fallo aislado: suele ser un driver; actualiza Windows'
Write-Host '     y los drivers de video/red, y observa.'
Write-Host '   - Fallos repetidos con el mismo codigo: anota el codigo (ej.'
Write-Host '     MEMORY_MANAGEMENT, IRQL_NOT_LESS_OR_EQUAL) y envianos el log.'
Write-Host '   - Sospecha de memoria RAM o disco: corre la herramienta 20'
Write-Host '     (salud del disco) y el Diagnostico de memoria de Windows.'

Stop-Transcript | Out-Null
