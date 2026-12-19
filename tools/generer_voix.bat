@echo off
chcp 65001 >nul
echo Generation des annonces vocales francaises F3A (32 kHz 16-bit Mono)...
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0generate_voices.ps1"
echo.
pause
