@echo off
cd /d "%~dp0"

python -c "import PySide6, fastapi, openpyxl, segno, xlrd2" 1>nul 2>nul
if errorlevel 1 (
    echo [*] Installing requirements...
    python -m pip install -r requirements.txt
    if errorlevel 1 goto :err
)

echo [*] Starting KvShop Inventory...
python main.py
if errorlevel 1 goto :err
exit /b 0

:err
echo [!] Error. Check Python is on PATH.
pause
exit /b 1
