@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0fix_divx.ps1" %*
pause
