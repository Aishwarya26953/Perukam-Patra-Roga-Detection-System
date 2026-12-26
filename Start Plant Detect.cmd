@echo off
setlocal
cd /d "%~dp0"
python -c "import sys; sys.exit(sys.version_info < (3, 8))" >nul 2>&1
if errorlevel 1 (
    echo Install Python 3.8 or newer and add it to PATH, then run this launcher again.
    pause
    exit /b 1
)
python start_laptop.py %*
if errorlevel 1 (
    echo See README.md for setup and troubleshooting.
    pause
    exit /b 1
)
