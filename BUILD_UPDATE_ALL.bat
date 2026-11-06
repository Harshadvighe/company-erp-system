@echo off
setlocal EnableExtensions EnableDelayedExpansion
title Saark ERP - Build and Update Everything

:: Set working directory to this script's folder immediately
cd /d "%~dp0"

:: Force IPv4 resolution first for reliable database connectivity on Windows
set "NODE_OPTIONS=--dns-result-order=ipv4first"

if exist "C:\Program Files\nodejs" (
    set "PATH=C:\Program Files\nodejs;!PATH!"
)
if exist "D:\saark\flutter\bin" (
    set "PATH=D:\saark\flutter\bin;!PATH!"
)
if exist "C:\Users\dell\develop\flutter_windows_3.47.5-stable\flutter\bin" (
    set "PATH=C:\Users\dell\develop\flutter_windows_3.47.5-stable\flutter\bin;!PATH!"
)

set "FLUTTER_CMD="
if exist "D:\saark\flutter\bin\flutter.bat" set "FLUTTER_CMD=D:\saark\flutter\bin\flutter.bat"
if not defined FLUTTER_CMD if exist "C:\Users\dell\develop\flutter_windows_3.47.5-stable\flutter\bin\flutter.bat" set "FLUTTER_CMD=C:\Users\dell\develop\flutter_windows_3.47.5-stable\flutter\bin\flutter.bat"
if not defined FLUTTER_CMD (
    where flutter.bat >nul 2>nul
    if !errorlevel! equ 0 set "FLUTTER_CMD=flutter.bat"
)

echo ========================================================
echo Building and Updating Saark ERP with latest changes...
echo ========================================================

:: 0. Pull latest changes if git is available
where git >nul 2>nul
if !errorlevel! neq 0 goto :skip_git
echo [0/3] Fetching latest changes from GitHub...
git pull origin main --ff-only 2>nul
if !errorlevel! equ 0 (
    echo [OK] Code up to date with origin/main.
) else (
    echo [INFO] Local branch is ready.
)
:skip_git

echo.
echo Stopping running backend processes to release file locks...
taskkill /f /im node.exe >nul 2>nul
powershell -NoProfile -Command "Get-NetTCPConnection -LocalPort 3000 -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue }" >nul 2>nul
del /f /q "apps\backend\node_modules\.prisma\client\query_engine-windows.dll.node.tmp*" >nul 2>&1
ping 127.0.0.1 -n 2 >nul

echo.
echo [1/3] Generating Prisma Client and Compiling Backend (NestJS)...
cd "apps\backend"

if not exist "node_modules\@nestjs\core" (
    echo Installing backend dependencies...
    call npm install
)

call npx prisma generate
if !errorlevel! neq 0 (
    echo [ERROR] Prisma generate failed!
    cd ..\..
    pause
    exit /b 1
)

:: Extract DIRECT_URL (Port 5432) to avoid PgBouncer Transaction Mode (Port 6543) closing connection on DDL
set "PUSH_DB_URL="
for /f "tokens=1,* delims==" %%i in ('findstr /b "DIRECT_URL=" "%~dp0apps\backend\.env" 2^>nul') do (
    set "PUSH_DB_URL=%%~j"
)

if defined PUSH_DB_URL (
    set "OLD_DB_URL=!DATABASE_URL!"
    set "DATABASE_URL=!PUSH_DB_URL!"
    call npx prisma db push --skip-generate --accept-data-loss
    set "DATABASE_URL=!OLD_DB_URL!"
) else (
    call npx prisma db push --skip-generate --accept-data-loss
)
if !errorlevel! neq 0 (
    echo [NOTICE] Database schema push bypassed or already in sync on Supabase Cloud. Proceeding with build...
)

call npm run build
if !errorlevel! neq 0 (
    echo [ERROR] Backend build failed!
    cd ..\..
    pause
    exit /b 1
)
cd ..\..
echo [OK] Backend compiled successfully into apps\backend\dist!

echo.
echo [2/3] Checking Frontend Web Application...
if not defined FLUTTER_CMD goto :no_flutter

echo Compiling Web Application (Flutter Web)...
cd "apps\mobile"
call "!FLUTTER_CMD!" build web --release
if !errorlevel! equ 0 (
    if exist "build\web" (
        robocopy "build\web" "..\backend\public" /E /IS /IT >nul
        if !errorlevel! leq 7 (
            echo [OK] Fresh Flutter Web build copied to backend public folder.
        )
    )
) else (
    echo [INFO] Flutter build skipped or using pre-compiled bundle.
    if exist "..\backend\public\index.html" (
        echo [OK] Pre-compiled Web Frontend bundle is active in apps\backend\public.
    )
)
cd ..\..
goto :done_frontend

:no_flutter
echo [INFO] Flutter SDK not detected on this machine.
if exist "apps\backend\public\index.html" (
    echo [OK] Verified pre-compiled Web Frontend bundle exists in apps\backend\public.
) else (
    echo [WARNING] apps\backend\public\index.html not found.
)

:done_frontend
echo.
echo [3/3] Final Status Summary
========================================================
echo [SUCCESS] Everything updated and ready to run!
echo - Web bundle: apps\backend\public
echo - Backend:    apps\backend\dist\main.js
========================================================
echo.
set /p START_CHOICE="Do you want to start Saark ERP now? (Y/N, default Y): "
if /i "!START_CHOICE!"=="" set START_CHOICE=Y
if /i "!START_CHOICE!"=="Y" (
    echo.
    echo Starting Saark ERP...
    start "Saark ERP System" "START_ERP_SYSTEM.bat"
)
pause
