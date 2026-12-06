<#
  One-click A/B test: starts llama-swap with a config, warms the model,
  runs the benchmark, prints the median, and cleans up. No second window.
  Double-click ONE_CLICK_STRATA_TEST.bat (or ONE_CLICK_BASELINE_TEST.bat).
#>
param(
    [string] $Config     = 'config_strata.yaml',
    [string] $Model      = 'qwen4-strata',
    [int]    $Runs       = 5,
    [int]    $Port       = 18084,
    [switch] $KeepServer
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$swap = Join-Path $root 'llama-swap.exe'
$logDir = Join-Path $root 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$outLog = Join-Path $logDir "oneclick-$stamp.out.log"
$errLog = Join-Path $logDir "oneclick-$stamp.err.log"
$url = "http://127.0.0.1:$Port/v1/chat/completions"

Write-Host "Config: $Config   Model: $Model   Runs: $Runs   Port: $Port"
Write-Host "Logs:   $outLog"
$proc = $null
try {
    $proc = Start-Process -FilePath $swap `
        -ArgumentList @('-config', $Config, '-listen', "127.0.0.1:$Port") `
        -WorkingDirectory $root -RedirectStandardOutput $outLog `
        -RedirectStandardError $errLog -PassThru -WindowStyle Hidden

    # Wait for llama-swap to accept requests.
    $deadline = (Get-Date).AddSeconds(120)
    $ready = $false
    while ((Get-Date) -lt $deadline) {
        try {
            $r = Invoke-WebRequest -UseBasicParsing "http://127.0.0.1:$Port/health" -TimeoutSec 5
            if ($r.StatusCode -eq 200) { $ready = $true; break }
        } catch { }
        Start-Sleep -Milliseconds 500
    }
    if (-not $ready) { throw "llama-swap did not become healthy; see $errLog" }

    # Warm-up request: this is what triggers the model load (can take a minute).
    Write-Host "Loading/warming the model (first request may take ~1 min)..."
    $warm = @{
        model = $Model
        messages = @(@{ role = 'user'; content = 'Say ok.' })
        max_tokens = 8
        stream = $false
    } | ConvertTo-Json -Depth 10
    Invoke-RestMethod -Uri $url -Method Post -Body $warm -ContentType 'application/json' -TimeoutSec 900 | Out-Null

    # Benchmark (dot-source so results.csv is appended by measure_tps.ps1).
    . (Join-Path $PSScriptRoot 'measure_tps.ps1') -Url $url -Model $Model -Runs $Runs `
        -Note "one-click $Config"
}
finally {
    if (-not $KeepServer) {
        if ($proc -and -not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
        $strata = Join-Path $root 'engines\strata\control\bin\strata.cmd'
        if (Test-Path -LiteralPath $strata) {
            & $strata launch --stop 2>$null | Out-Null
        }
        Get-CimInstance Win32_Process -Filter "Name='strata.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like '*--serve*' -or $_.CommandLine -like '*Qwen4_Strata_Final*' } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        Write-Host "Server stopped. Logs kept in $logDir"
    }
}
