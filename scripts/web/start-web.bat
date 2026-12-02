@echo off
cd /d "%~dp0"
echo Geng - The Night Watch: http://127.0.0.1:8060
echo Open this address in a desktop browser. Press Ctrl+C to stop.
where py >nul 2>nul
if errorlevel 1 (
  python -m http.server 8060 --bind 127.0.0.1
) else (
  py -3 -m http.server 8060 --bind 127.0.0.1
)
pause
