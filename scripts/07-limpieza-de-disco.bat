@echo off
REM Lanzador: ejecuta el .ps1 con el MISMO nombre que este .bat,
REM saltando la politica de ejecucion solo para esa corrida.
REM Uso: deja este .bat junto al .ps1, con el mismo nombre base.
REM Si renombras el .ps1 (conf03, conf04...), renombra este .bat igual.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0%~n0.ps1"
pause
