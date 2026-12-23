@echo off
setlocal
cd /d "%~dp0"
set "engine=godot"
if not "%~1"=="" set "engine=%~f1"
if exist ORVECT.pck goto play
if exist ORVECT.zip goto check
copy /b ORVECT.zip.part00+ORVECT.zip.part01+ORVECT.zip.part02+ORVECT.zip.part03+ORVECT.zip.part04+ORVECT.zip.part05+ORVECT.zip.part06+ORVECT.zip.part07 ORVECT.zip || goto failed
:check
powershell.exe -NoProfile -Command "if ((Get-FileHash -LiteralPath 'ORVECT.zip' -Algorithm SHA256).Hash -ne '9b57e1699e9e70dc3d3ba3545f343ffa2af899b15e3507928db8828564a3b7fa') { exit 1 }; Expand-Archive -LiteralPath 'ORVECT.zip' -DestinationPath . -ErrorAction Stop" || goto failed
:play
"%engine%" --main-pack ORVECT.pck || goto failed
exit /b 0
:failed
echo Check all eight parts and drag the Godot 4.8 executable onto this file.
pause
exit /b 1
