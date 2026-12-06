@echo off
REM Separate-window helper for the speed test.
REM Usage:  bench\run_bench.bat qwen4-original
cd /d "%~dp0"
set "MODEL=%~1"
if "%MODEL%"=="" set "MODEL=qwen4-original"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0measure_tps.ps1" -Model "%MODEL%" -Runs 3
pause
