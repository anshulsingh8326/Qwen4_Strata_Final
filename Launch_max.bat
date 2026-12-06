@echo off
REM Max-speed server (~135 t/s, uses more RAM). Only one launcher at a time.
cd /d "%~dp0"
llama-swap.exe -config config_max.yaml -listen 127.0.0.1:8080 -watch-config
pause
