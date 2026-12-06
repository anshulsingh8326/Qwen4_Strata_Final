@echo off
REM Double-click: starts normal config, warms model, 5 runs, prints median, stops.
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "one_click_test.ps1" -Config config.yaml -Model qwen4-strata -Runs 5 -Port 18084
echo.
pause
