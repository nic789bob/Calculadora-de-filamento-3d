@echo off
title Activar / Desactivar Inicio Automatico - Distrito 3D Movil
set "VBS_PATH=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\Distrito3D_Movil_Backend.vbs"
set "BACKEND_DIR=%~dp0backend"

for /f "delims=" %%i in ('where node 2^>nul') do (
    set "NODE_EXE=%%i"
    goto :found_node
)
set "NODE_EXE=C:\Program Files\nodejs\node.exe"

:found_node
if exist "%VBS_PATH%" (
    del /f /q "%VBS_PATH%"
    echo.
    echo [OK] Inicio automatico DESACTIVADO.
    echo El backend movil ya no arrancara solo al encender Windows.
    echo.
    pause
    exit /b 0
)

(
    echo Set WshShell = CreateObject("WScript.Shell"^)
    echo WshShell.CurrentDirectory = "%BACKEND_DIR%"
    echo WshShell.Run """%NODE_EXE%"" src\index.js", 0, False
) > "%VBS_PATH%"

echo.
echo [OK] Inicio automatico ACTIVADO correctamente.
echo Nodo usado: %NODE_EXE%
echo Cada vez que enciendas el PC Principal, el servidor de Distrito 3D Movil
echo y su tunel HTTPS de Cloudflare arrancaran solos en segundo plano (sin ventanas)
echo para que tu celular se conecte desde cualquier red (4G/5G u otro Wi-Fi).
echo.
echo Vuelve a ejecutar este mismo archivo si deseas desactivarlo.
echo.
pause
