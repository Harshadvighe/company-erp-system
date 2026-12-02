@echo off
title Saark ERP - Backend Server
setlocal enabledelayedexpansion

:: Force IPv4 resolution first for reliable database connectivity on Windows
set "NODE_OPTIONS=--dns-result-order=ipv4first"

set "PATH=C:\Program Files\nodejs;%PATH%"

set "NODE_CMD=node"
if exist "C:\Program Files\nodejs\node.exe" (
    set "NODE_CMD=C:\Program Files\nodejs\node.exe"
)

echo ========================================================
echo Checking and releasing Port 3000...
powershell -NoProfile -Command "Get-NetTCPConnection -LocalPort 3000 -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue }"
for /f "tokens=5" %%a in ('netstat -aon ^| findstr :3000 ^| findstr LISTENING 2^>nul') do (
    echo [INFO] Releasing previous server PID %%a...
    taskkill /F /PID %%a >nul 2>&1
)
timeout /t 1 /nobreak >nul

cd /d "%~dp0apps\backend"

:: Verify node_modules
if not exist "node_modules\@nestjs\core" (
    echo [INFO] Installing backend dependencies...
    call npm install
)

:: Verify dist build
if not exist "dist\main.js" if not exist "dist\src\main.js" (
    echo [INFO] Backend build not found. Building now...
    call npx prisma generate
    call npm run build
    if !errorlevel! neq 0 (
        echo [ERROR] Backend build failed!
        pause
        exit /b !errorlevel!
    )
)

echo Starting Saark Exploration ERP Backend (Port 3000)...
echo ========================================================
echo [Localhost Web App]: http://localhost:3000
echo [Swagger Docs]:      http://localhost:3000/api/docs
echo ========================================================

if exist "dist\main.js" (
    "!NODE_CMD!" dist/main.js
) else (
    "!NODE_CMD!" dist/src/main.js
)
if !errorlevel! neq 0 (
    echo.
    echo [ERROR] Server exited with an error code: !errorlevel!
)
pause
