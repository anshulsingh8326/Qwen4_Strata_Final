@echo off
REM Stops llama-swap and any Strata engine in --serve mode.
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'llama-swap.exe' -or ($_.Name -eq 'strata.exe' -and $_.CommandLine -like '*--serve*') } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }"
echo Stopped.
