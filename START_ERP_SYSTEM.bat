@echo off
title Saark ERP - Master Launcher
setlocal enabledelayedexpansion

echo ========================================================
echo Launching Saark Exploration ERP System...
echo ========================================================

echo 1. Starting Backend API Server (Port 3000)...
start "Saark ERP Backend Server" "%~dp01_START_BACKEND_SERVER.bat"

echo 2. Waiting for Backend Server to initialize...
set /a ATTEMPTS=0
:wait_loop
timeout /t 2 /nobreak >nul
set /a ATTEMPTS+=1
powershell -NoProfile -Command "Get-NetTCPConnection -LocalPort 3000 -State Listen -ErrorAction SilentlyContinue" | findstr 3000 >nul 2>nul
if !errorlevel! equ 0 (
    echo [OK] Server is ready!
    goto :open_browser
)
if !ATTEMPTS! lss 15 goto :wait_loop

:open_browser
echo 3. Opening Saark ERP Web Application...
start "" "http://localhost:3000"
echo ========================================================
echo Saark ERP is now running at http://localhost:3000
echo ========================================================
timeout /t 3 /nobreak >nul
