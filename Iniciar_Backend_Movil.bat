@echo off
title Distrito 3D Movil - Backend API REST + Tunel Remoto
cd /d "%~dp0backend"
if not exist "node_modules" (
    echo Instalando dependencias del backend...
    call npm install
)
if not exist ".env" (
    echo Creando archivo .env desde .env.example...
    copy ".env.example" ".env" >nul
)
echo Iniciando servidor Distrito 3D Movil API (Local + Acceso Remoto HTTPS)...
node src\index.js
pause
