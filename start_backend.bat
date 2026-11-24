@echo off
echo ============================================
echo   Credit Bill System - Backend Startup
echo ============================================

echo.
echo [1/2] Starting MySQL (MariaDB via XAMPP)...
tasklist /FI "IMAGENAME eq mysqld.exe" 2>NUL | find /I "mysqld.exe" >NUL
if errorlevel 1 (
    start "MySQL" /MIN "C:\xampp\mysql\bin\mysqld.exe" --defaults-file="C:\xampp\mysql\bin\my.ini" --standalone
    timeout /t 3 /nobreak >NUL
    echo MySQL started.
) else (
    echo MySQL is already running.
)

echo.
echo [2/2] Starting Node.js API server on port 5000...
cd /D "%~dp0server"
node server.js

echo.
echo Backend stopped.
pause
