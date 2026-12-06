@echo off
REM Daily-driver server (~100 t/s, RAM left for browser/VS Code). Only one launcher at a time.
cd /d "%~dp0"
llama-swap.exe -config config.yaml -listen 127.0.0.1:8080 -watch-config
pause
