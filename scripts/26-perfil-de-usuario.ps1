# ============================================================
# ByteTaller - Herramientas de Windows
# 26 - Perfil de usuario temporal o corrupto (diagnostico)
# ------------------------------------------------------------
# Que hace: revisa si Windows te inicio sesion con un
# perfil temporal ("No podemos iniciar sesion en tu
# cuenta"), lee los errores del servicio de perfiles y
# comprueba el estado de las carpetas de tu perfil.
# Para: escritorio vacio de repente, "perfil temporal",
# o tu cuenta no carga como siempre.
# Que cambia: NADA. Solo diagnostico y recomendaciones.
# No borra perfiles ni toca el registro: eso se hace con
# un tecnico, porque un paso mal deja la cuenta fuera.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs": envianos ese
# archivo por WhatsApp si necesitas ayuda.
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "perfil-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Perfil de usuario (diagnostico)' -ForegroundColor Cyan
Write-Host ''

Write-Host '1) Tu sesion actual:'
Write-Host ("   Usuario: " + $env:USERDOMAIN + '\' + $env:USERNAME)
Write-Host ("   Carpeta de perfil en uso: " + $env:USERPROFILE)
$esTemporal = $false
if ($env:USERPROFILE -match '\\(TEMP|TEMP\..*)$') { $esTemporal = $true }
try {
    $perfil = Get-CimInstance Win32_UserProfile -ErrorAction Stop |
        Where-Object { $_.LocalPath -eq $env:USERPROFILE }
    if ($perfil -and $perfil.Special) { $esTemporal = $true }
} catch { }
if ($esTemporal) {
    Write-Host '   ATENCION: estas en un PERFIL TEMPORAL.' -ForegroundColor Red
    Write-Host '   Todo lo que guardes en este escritorio se BORRA al'
    Write-Host '   cerrar sesion. No guardes nada aqui.'
} else {
    Write-Host '   No parece un perfil temporal.'
}

Write-Host ''
Write-Host '2) Perfiles que Windows tiene registrados en esta PC:'
try {
    Get-CimInstance Win32_UserProfile -ErrorAction Stop |
        Where-Object { -not $_.Special } |
        ForEach-Object {
            $estado = if ($_.Loaded) { 'en uso' } else { 'sin cargar' }
            Write-Host ("   - " + $_.LocalPath + " | " + $estado + " | ultimo uso: " + $_.LastUseTime)
        }
} catch {
    Write-Host '   No se pudo leer la lista de perfiles.'
}

Write-Host ''
Write-Host '3) Errores recientes del servicio de perfiles:'
$errores = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Microsoft-Windows-User Profiles Service' } -MaxEvents 30 -ErrorAction SilentlyContinue |
    Where-Object { $_.Id -in 1500, 1502, 1505, 1508, 1509, 1511, 1515, 1521, 1530, 1533, 1534 }
if ($errores) {
    foreach ($e in ($errores | Select-Object -First 8)) {
        Write-Host ("   - " + $e.TimeCreated.ToString('yyyy-MM-dd HH:mm') + " | Evento " + $e.Id)
        $primeraLinea = ($e.Message -split "`n")[0]
        Write-Host ("     " + $primeraLinea.Trim())
    }
} else {
    Write-Host '   Sin errores de perfil registrados.'
}

Write-Host ''
Write-Host '4) Estado de las carpetas de tu perfil:'
foreach ($carpeta in @(
    @{ Nombre = 'Desktop';   Etiqueta = 'Escritorio' },
    @{ Nombre = 'Documents'; Etiqueta = 'Documentos' },
    @{ Nombre = 'Downloads'; Etiqueta = 'Descargas' },
    @{ Nombre = 'Pictures';  Etiqueta = 'Imagenes' }
)) {
    $ruta = Join-Path $env:USERPROFILE $carpeta.Nombre
    if (Test-Path -LiteralPath $ruta) {
        $cantidad = (Get-ChildItem -LiteralPath $ruta -ErrorAction SilentlyContinue | Measure-Object).Count
        Write-Host ("   - " + $carpeta.Etiqueta + ": existe, " + $cantidad + " elementos")
    } else {
        Write-Host ("   - " + $carpeta.Etiqueta + ": NO existe o no se puede abrir") -ForegroundColor Yellow
    }
}

Write-Host ''
Write-Host 'Que hacer segun lo que salio:'
Write-Host '   - Perfil temporal: reinicia la PC y vuelve a entrar; a'
Write-Host '     veces es un fallo pasajero. Si se repite, NO borres'
Write-Host '     nada: tus archivos siguen en C:\Users\tu-usuario.'
Write-Host '   - Errores 1508/1515 repetidos: el perfil esta danado.'
Write-Host '     La reparacion segura es crear una cuenta nueva y'
Write-Host '     copiar tus archivos, con un tecnico guiandote.'
Write-Host '   - Sospecha de disco: corre la herramienta 20 (salud'
Write-Host '     del disco); un disco muriendo corrompe perfiles.'
Write-Host '   Envianos este log por WhatsApp y te decimos el paso exacto.'

Stop-Transcript | Out-Null
