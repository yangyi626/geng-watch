@echo off
setlocal
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js 20 or later is required for the source server.
  echo To play without installing anything, open Play.html instead.
  pause
  exit /b 1
)
echo Open http://localhost:5173 in your browser.
echo Press Ctrl+C to stop the local development server.
node scripts\serve.mjs
endlocal
