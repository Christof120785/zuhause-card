@echo off
REM Startet Jarvis und oeffnet die Seite im Browser.
cd /d "%~dp0"
if not exist ".venv\Scripts\python.exe" (
  echo Jarvis ist noch nicht eingerichtet.
  echo Bitte zuerst ausfuehren: python -m venv .venv  dann  .venv\Scripts\activate  dann  pip install -r requirements.txt
  pause
  exit /b 1
)
start "" http://localhost:8765
".venv\Scripts\python.exe" backend\main.py
echo.
echo Jarvis wurde beendet.
pause
