<#
  Consistent A/B decode-speed check for the local llama-swap server.

  Usage:
    1) Start exactly ONE launcher: Launch_baseline.bat / Launch_recommended.bat / Launch_aggressive.bat
    2) Wait until the model is loaded and /health returns OK.
    3) Run:  powershell -ExecutionPolicy Bypass -File bench\measure_tps.ps1 -Runs 3

  It reads llama.cpp's own "timings" block (predicted_per_second) when present,
  so the number is decode-only and comparable to your 63 t/s measurement.
#>
param(
    [string] $Model     = "qwen4-35b",
    [string] $Url       = "http://127.0.0.1:8080/v1/chat/completions",
    [int]    $MaxTokens = 512,
    [int]    $Runs      = 3,
    [string] $Note      = "",
    [string] $Prompt    = "Explain in detail how a GPU memory hierarchy and MoE expert offloading affect local LLM token generation speed. Be thorough, at least 500 words."
)

$ErrorActionPreference = "Stop"
$all = @()

for ($i = 1; $i -le $Runs; $i++) {
    $body = @{
        model       = $Model
        messages    = @(@{ role = "user"; content = $Prompt })
        max_tokens  = $MaxTokens
        temperature = 1.0
        top_p       = 0.95
        top_k       = 20
        min_p       = 0.0
        stream      = $false
    } | ConvertTo-Json -Depth 10

    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r  = Invoke-RestMethod -Uri $Url -Method Post -Body $body -ContentType "application/json" -TimeoutSec 900
    $sw.Stop()

    $outTok = [int]$r.usage.completion_tokens
    $predMs = 0
    $tps = $null
    if ($r.timings -and $r.timings.predicted_per_second) {
        $tps = [double]$r.timings.predicted_per_second
        $predMs = [double]$r.timings.predicted_ms
    }
    if (-not $tps -and $predMs -le 0 -and $outTok -gt 0) {
        # Fallback: wall clock includes prompt processing, so treat as a lower bound.
        $tps = $outTok / $sw.Elapsed.TotalSeconds
    }

    $all += $tps
    "{0}: {1:N1} tok/s  (out={2} tok, decode_ms={3:N0}, wall={4:N1}s)" -f `
        $i, $tps, $outTok, $predMs, $sw.Elapsed.TotalSeconds
}

$sorted = $all | Sort-Object
if ($sorted.Count -ge 3) {
    $median = [double]$sorted[1]
    "MEDIAN: {0:N1} tok/s   MIN: {1:N1}   MAX: {2:N1}" -f $median, $sorted[0], $sorted[-1]
} else {
    $median = [double](($all | Measure-Object -Average).Average)
    "AVG: {0:N1} tok/s" -f $median
}

# Append every result to bench\results.csv so the decision log can reference it.
$csv = Join-Path $PSScriptRoot "results.csv"
$needHeader = -not (Test-Path -LiteralPath $csv)
$row = [ordered]@{
    time      = (Get-Date).ToString("s")
    model     = $Model
    median_tps = [math]::Round($median, 1)
    min_tps    = [math]::Round([double]$sorted[0], 1)
    max_tps    = [math]::Round([double]$sorted[-1], 1)
    runs      = $Runs
    note      = $Note
}
if ($needHeader) { $row.Keys -join ',' | Out-File -LiteralPath $csv -Encoding utf8 }
(($row.Values | ForEach-Object { '"' + ($_ -replace '"','""') + '"' }) -join ',') |
    Out-File -LiteralPath $csv -Encoding utf8 -Append
"Appended to $csv"
