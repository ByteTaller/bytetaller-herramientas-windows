# ============================================================
# ByteTaller - Herramientas de Windows
# 35 - Teams y OneDrive no sincronizan
# ------------------------------------------------------------
# Que hace: revisa si OneDrive esta corriendo, que
# cuentas y carpetas tiene, cuando escribio su registro
# por ultima vez, si el Teams nuevo esta instalado y
# cuanto pesa su cache, el espacio libre en disco y si
# Windows guarda credenciales de estos servicios (solo
# nombres, nunca contrasenas).
# Para: la nube de OneDrive con X roja o girando sin
# parar, archivos que no suben, Teams que no entra o
# se queda cargando.
# Que cambia: solo si lo confirmas: restablece OneDrive
# (onedrive.exe /reset: vuelve a sincronizar todo, NO
# borra tus archivos) y/o renombra la cache de Teams a
# MSTeams-viejo-<fecha> (Teams crea una nueva; tendras
# que iniciar sesion otra vez). Nunca borra archivos
# sincronizados.
# Requiere administrador: NO.
# Queda registro en la subcarpeta "logs": envianos ese
# archivo por WhatsApp si necesitas ayuda.
# ============================================================

$ErrorActionPreference = 'Continue'

# --- Registro ---
$carpetaLogs = Join-Path $PSScriptRoot 'logs'
if (-not (Test-Path $carpetaLogs)) { New-Item -ItemType Directory -Path $carpetaLogs | Out-Null }
$fecha = Get-Date -Format 'yyyyMMdd-HHmm'
Start-Transcript -Path (Join-Path $carpetaLogs "teams-onedrive-$fecha.txt") -Force | Out-Null

Write-Host 'ByteTaller - Teams y OneDrive no sincronizan' -ForegroundColor Cyan
Write-Host ''

function Tamano-CarpetaMB($ruta) {
    if (-not (Test-Path $ruta)) { return $null }
    $suma = Get-ChildItem $ruta -File -Recurse -ErrorAction SilentlyContinue |
        Measure-Object -Property Length -Sum
    if ($suma.Sum) { return [math]::Round($suma.Sum / 1MB) }
    return 0
}

Write-Host '1) OneDrive: proceso, cuentas y carpetas:'
$exeOneDrive = "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe"
if (Test-Path $exeOneDrive) {
    Write-Host ("   - Instalado: " + $exeOneDrive)
    Write-Host ("   - Version: " + (Get-Item $exeOneDrive).VersionInfo.FileVersion)
} else {
    Write-Host '   - No se encontro OneDrive en la ruta habitual.' -ForegroundColor Yellow
}
if (Get-Process -Name 'OneDrive' -ErrorAction SilentlyContinue) {
    Write-Host '   - OneDrive esta CORRIENDO.'
} else {
    Write-Host '   - OneDrive NO esta corriendo: sin el, nada sincroniza.' -ForegroundColor Yellow
    Write-Host '     Abrelo desde el menu Inicio y mira el icono de la'
    Write-Host '     nube junto al reloj.'
}
$claveCuentas = 'HKCU:\Software\Microsoft\OneDrive\Accounts'
if (Test-Path $claveCuentas) {
    Get-ChildItem $claveCuentas -ErrorAction SilentlyContinue | ForEach-Object {
        $cuenta = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        $tipo = if ($_.PSChildName -match '^Business') { 'Trabajo/escuela' }
                elseif ($_.PSChildName -match '^Personal') { 'Personal' }
                else { $_.PSChildName }
        Write-Host ("   - Cuenta " + $tipo + " | Carpeta: " + $cuenta.UserFolder)
        if ($cuenta.UserFolder -and -not (Test-Path $cuenta.UserFolder)) {
            Write-Host '     ATENCION: esa carpeta no existe en el disco.' -ForegroundColor Red
        }
    }
} else {
    Write-Host '   - Sin cuentas de OneDrive configuradas para tu usuario.'
}
if ($env:OneDrive) { Write-Host ("   - Variable OneDrive: " + $env:OneDrive) }

Write-Host ''
Write-Host '2) Senales de sincronizacion de OneDrive:'
$carpetaLogsOD = "$env:LOCALAPPDATA\Microsoft\OneDrive\logs"
if (Test-Path $carpetaLogsOD) {
    $ultimoLog = Get-ChildItem $carpetaLogsOD -File -Recurse -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($ultimoLog) {
        Write-Host ("   - Ultima actividad en su registro: " + $ultimoLog.LastWriteTime.ToString('yyyy-MM-dd HH:mm'))
        $horas = [math]::Round(((Get-Date) - $ultimoLog.LastWriteTime).TotalHours, 1)
        if ($horas -gt 24) {
            Write-Host ("     Hace " + $horas + " horas: puede estar pausado o atascado.") -ForegroundColor Yellow
        }
    }
} else {
    Write-Host '   - Sin carpeta de registro de OneDrive todavia.'
}
Write-Host '   El estado real se ve en el icono de la nube junto al'
Write-Host '   reloj: X roja = error (clic para ver cual archivo),'
Write-Host '   pausa = sincronizacion pausada, flechas = sincronizando.'
Write-Host '   Causas clasicas: buzon de OneDrive lleno, archivo con'
Write-Host '   nombre no permitido, o sesion caducada.'

Write-Host ''
Write-Host '3) Teams (nuevo): instalacion y cache:'
$teams = Get-AppxPackage -Name 'MSTeams' -ErrorAction SilentlyContinue
$rutaCacheTeams = "$env:LOCALAPPDATA\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams"
if ($teams) {
    Write-Host ("   - Teams nuevo instalado, version " + $teams.Version)
} else {
    Write-Host '   - No se encontro el Teams nuevo (MSTeams).'
    if (Test-Path "$env:LOCALAPPDATA\Microsoft\Teams\current\Teams.exe") {
        Write-Host '     Hay un Teams CLASICO: Microsoft lo retiro; instala'
        Write-Host '     el nuevo desde la Microsoft Store o teams.microsoft.com.'
    }
}
if (Get-Process -Name 'ms-teams' -ErrorAction SilentlyContinue) {
    Write-Host '   - Teams esta ABIERTO ahora mismo.'
}
$tamanoCache = Tamano-CarpetaMB $rutaCacheTeams
if ($null -ne $tamanoCache) {
    Write-Host ("   - Cache de Teams: " + $tamanoCache + " MB")
    if ($tamanoCache -gt 1024) {
        Write-Host '     Cache muy grande: limpiarla (paso 6) suele ayudar.' -ForegroundColor Yellow
    }
} else {
    Write-Host '   - Sin cache de Teams en la ruta habitual.'
}

Write-Host ''
Write-Host '4) Espacio libre en disco:'
try {
    $disco = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'" -ErrorAction Stop
    $libreGB = [math]::Round($disco.FreeSpace / 1GB, 1)
    Write-Host ("   - " + $env:SystemDrive + " libre: " + $libreGB + " GB")
    if ($libreGB -lt 5) {
        Write-Host '     Con menos de 5 GB libres, OneDrive y Teams fallan.' -ForegroundColor Yellow
        Write-Host '     Corre la herramienta 07 (limpieza de disco).'
    }
} catch {
    Write-Host '   No se pudo leer el espacio libre.'
}

Write-Host ''
Write-Host '5) Credenciales guardadas (solo nombres, sin secretos):'
try {
    $lineas = & cmdkey.exe /list 2>&1
    $relevantes = $lineas | Where-Object { $_ -match 'Target:.*(OneDrive|Teams|Office|MicrosoftOffice|SSO_POP)' }
    if ($relevantes) {
        foreach ($l in $relevantes) { Write-Host ("   - " + $l.Trim()) }
        Write-Host '   Si cambiaste tu contrasena y sigue fallando el inicio'
        Write-Host '   de sesion, una credencial vieja puede ser la causa:'
        Write-Host '   se borra en Administrador de credenciales de Windows.'
        Write-Host '   Esta herramienta no las toca.'
    } else {
        Write-Host '   Sin credenciales de OneDrive/Teams/Office guardadas.'
    }
} catch {
    Write-Host '   No se pudo leer el Administrador de credenciales.'
}

Write-Host ''
Write-Host '6) Restablecer OneDrive (solo si confirmas):'
Write-Host '   - Corre onedrive.exe /reset: OneDrive se cierra, se'
Write-Host '     reconfigura y VUELVE A SINCRONIZAR todo desde cero.'
Write-Host '     Con muchos archivos puede tardar horas y usar red.'
Write-Host '   - NO borra tus archivos ni en la PC ni en la nube.'
Write-Host '   - Antes: mira el icono de la nube. Si dice que el'
Write-Host '     almacenamiento esta lleno, el reset no lo arregla.'
if (Test-Path $exeOneDrive) {
    $resp = Read-Host 'Restablecer OneDrive ahora? [S/N]'
    if ($resp -match '^[Ss]') {
        $resp2 = Read-Host 'Seguro? Re-sincronizara todo (puede tardar) [S/N]'
        if ($resp2 -match '^[Ss]') {
            Start-Process -FilePath $exeOneDrive -ArgumentList '/reset'
            Write-Host '   Reset lanzado. OneDrive reaparecera junto al reloj'
            Write-Host '   en unos minutos y empezara a sincronizar. No apagues'
            Write-Host '   la PC mientras tanto.'
        } else {
            Write-Host '   Cancelado. Sin cambios.'
        }
    } else {
        Write-Host '   Sin cambios en OneDrive.'
    }
} else {
    Write-Host '   Sin OneDrive instalado no hay nada que restablecer.'
}

Write-Host ''
Write-Host '7) Limpiar la cache de Teams (solo si confirmas):'
Write-Host '   - La carpeta de cache se RENOMBRA a'
Write-Host '     MSTeams-viejo-<fecha> (no se borra) y Teams crea una'
Write-Host '     nueva. Tendras que iniciar sesion otra vez.'
Write-Host '   - Teams debe estar CERRADO del todo (tambien junto al'
Write-Host '     reloj: clic derecho en su icono > Salir).'
if (Test-Path $rutaCacheTeams) {
    $resp = Read-Host 'Renombrar la cache de Teams ahora? [S/N]'
    if ($resp -match '^[Ss]') {
        if (Get-Process -Name 'ms-teams' -ErrorAction SilentlyContinue) {
            Write-Host '   Teams sigue abierto: cierralo del todo y vuelve a' -ForegroundColor Yellow
            Write-Host '   correr la herramienta. No se cambio nada.'
        } else {
            $nuevoNombre = "MSTeams-viejo-$fecha"
            Rename-Item -Path $rutaCacheTeams -NewName $nuevoNombre
            if (Test-Path (Join-Path (Split-Path $rutaCacheTeams) $nuevoNombre)) {
                Write-Host ("   Hecho: la cache vieja quedo como " + $nuevoNombre)
                Write-Host '   Abre Teams, inicia sesion y comprueba. La carpeta'
                Write-Host '   vieja se puede borrar en unos dias.'
            } else {
                Write-Host '   No se pudo renombrar. Sin cambios.' -ForegroundColor Red
            }
        }
    } else {
        Write-Host '   Sin cambios en Teams.'
    }
} else {
    Write-Host '   No hay cache de Teams que limpiar.'
}

Write-Host ''
Write-Host 'Si sigue sin sincronizar: revisa internet (herramienta 08),'
Write-Host 'que la cuenta no este llena y la fecha/hora (13). Envianos'
Write-Host 'este log con una foto del icono de la nube y su mensaje.'

Stop-Transcript | Out-Null
