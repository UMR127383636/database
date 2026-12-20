@echo off
setlocal
set PYTHONUTF8=1
cd /d "%~dp0"
if exist .venv\Scripts\python.exe goto deps
where py >nul 2>&1
if errorlevel 1 (
  python -m venv .venv
) else (
  py -3 -m venv .venv
)
if errorlevel 1 goto done
:deps
.venv\Scripts\python.exe -c "import flask,pymysql,cryptography" >nul 2>&1
if not errorlevel 1 goto login
.venv\Scripts\python.exe -m pip install -r requirements.txt
if errorlevel 1 goto done
:login
set "DB_USER=root"
set /p DB_USER=MySQL user [root]: 
choice /C YN /M "First run - create empty database tech6"
if errorlevel 3 goto done
if errorlevel 2 goto serve
if not errorlevel 1 goto done
.venv\Scripts\python.exe app.py --init
if errorlevel 1 goto done
:serve
echo Open http://127.0.0.1:8080 after login
.venv\Scripts\python.exe app.py
:done
pause
