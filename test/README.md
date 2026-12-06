# Tests

- `ONE_CLICK_NORMAL.bat` — starts the daily-driver config, loads the model, runs
  5 requests, prints the median, appends to `results.csv`, and stops the server.
- `ONE_CLICK_MAX.bat` — same for the max-speed config.
- `one_click_test.ps1` — accepts `-Config`, `-Model`, `-Runs`, `-Port`.
- `measure_tps.ps1` / `run_bench.bat` — benchmark against an already running server.
- `results.csv` — all measured medians.

Logs are written to `..\logs\oneclick-*.log` relative to the main folder.
