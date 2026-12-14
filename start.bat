@echo off
cd /d "%~dp0"
if not exist .venv\Scripts\python.exe py -3 -m venv .venv
if errorlevel 1 goto done
.venv\Scripts\python.exe -m pip install -r requirements.txt
if errorlevel 1 goto done
set /p DB_USER=MySQL user [root]: 
choice /C YN /M "First run - install demo database tech6"
if errorlevel 2 goto serve
.venv\Scripts\python.exe app.py --init
if errorlevel 1 goto done
:serve
echo Open http://127.0.0.1:5060 after login
.venv\Scripts\python.exe app.py
:done
pause
