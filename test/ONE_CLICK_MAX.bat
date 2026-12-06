@echo off
REM Double-click: starts max config, warms model, 5 runs, prints median, stops.
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "one_click_test.ps1" -Config config_max.yaml -Model qwen4-strata-max -Runs 5 -Port 18085
echo.
pause
