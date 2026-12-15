# Runs the Flutter integration edge suites against the local backend.
#
#   .\tools\e2e\run_integration.ps1                       # technician suite
#   .\tools\e2e\run_integration.ps1 -App all              # every app with a suite
#   .\tools\e2e\run_integration.ps1 -App workshop -Suite workshop_edges_test.dart
#
# Requires: Chrome, a matching chromedriver (CHROMEDRIVER or -ChromeDriver),
# the backend on -ApiBaseUrl, and server/.env.local for DEV_SEED_PASSWORD.
param(
    [ValidateSet('technician', 'workshop', 'platform', 'all')]
    [string]$App = 'technician',
    [string]$Suite = '',
    [string]$ApiBaseUrl = 'http://127.0.0.1:8080',
    [int]$ChromeDriverPort = 4444,
    [string]$ChromeDriver = ''
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

$apps = [ordered]@{
    technician = @{ Dir = 'client/apps/technician_app'; Suite = 'technician_edges_test.dart' }
    workshop   = @{ Dir = 'client/apps/workshop_admin_app'; Suite = 'workshop_edges_test.dart' }
    platform   = @{ Dir = 'client/apps/platform_admin_app'; Suite = 'platform_edges_test.dart' }
}

$selected = if ($App -eq 'all') { $apps.Keys } else { @($App) }

# Password never leaves this process: read from the gitignored env file.
# CI sets DEV_SEED_PASSWORD directly; locally it comes from the gitignored file.
$password = $env:DEV_SEED_PASSWORD
if (-not $password) {
    $envFile = Join-Path $repo 'server/.env.local'
    if (-not (Test-Path $envFile)) { throw "Missing $envFile (DEV_SEED_PASSWORD)." }
    $passwordLine = (Select-String -Path $envFile -Pattern '^DEV_SEED_PASSWORD=').Line
    if (-not $passwordLine) { throw 'DEV_SEED_PASSWORD is not set in server/.env.local' }
    $password = $passwordLine.Substring('DEV_SEED_PASSWORD='.Length).Trim().Trim('"').Trim("'")
}

$driver = if ($ChromeDriver) {
    $ChromeDriver
} elseif ($env:CHROMEDRIVER) {
    $env:CHROMEDRIVER
} else {
    $onPath = Get-Command chromedriver -ErrorAction SilentlyContinue
    if ($onPath) { $onPath.Source }
}
if (-not $driver -or -not (Test-Path $driver)) {
    throw 'chromedriver not found: pass -ChromeDriver, set CHROMEDRIVER, or put it on PATH.'
}

function Get-FreePort {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    try { return ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port }
    finally { $listener.Stop() }
}

function Test-Port([int]$port) {
    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $connect = $client.ConnectAsync('127.0.0.1', $port)
        return $connect.Wait(500) -and $client.Connected
    } catch {
        return $false
    } finally {
        $client.Dispose()
    }
}

if (-not (Test-Port $ChromeDriverPort)) {
    Write-Host "Starting chromedriver on port $ChromeDriverPort..."
    $startArgs = @{
        FilePath = $driver
        ArgumentList = "--port=$ChromeDriverPort"
        PassThru = $true
    }
    if (-not $IsLinux -and -not $IsMacOS) { $startArgs.WindowStyle = 'Hidden' }
    $driverProcess = Start-Process @startArgs
} else {
    Write-Host "Reusing chromedriver already on port $ChromeDriverPort."
    $driverProcess = $null
}

try {
    $apiPort = ([Uri]$ApiBaseUrl).Port
    if ($apiPort -gt 0 -and -not (Test-Port $apiPort)) {
        Write-Warning "Nothing is listening on port $apiPort - start the backend (.\run-backend.ps1) first."
    }

    $logDir = Join-Path $repo 'tools/e2e/integration-logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $failed = @()
    foreach ($name in $selected) {
        $entry = $apps[$name]
        $suiteName = if ($Suite) { $Suite } else { $entry.Suite }
        $suitePath = Join-Path $repo (Join-Path $entry.Dir "integration_test/$suiteName")
        if (-not (Test-Path $suitePath)) {
            Write-Warning "[$name] no suite at integration_test/$suiteName - skipped."
            continue
        }
        $port = Get-FreePort
        Write-Host "`n=== $name :: $suiteName (web-server :$port) ==="
        $logPath = Join-Path $logDir "$name-$suiteName.log"
        Push-Location (Join-Path $repo $entry.Dir)
        try {
            & flutter drive `
                --driver=test_driver/integration_test.dart `
                --target="integration_test/$suiteName" `
                -d web-server `
                --web-port=$port `
                --dart-define=API_BASE_URL=$ApiBaseUrl `
                --dart-define=E2E_PASSWORD=$password `
                --dart-define=E2E_FAKE_PICKER=true 2>&1 | Tee-Object -FilePath $logPath
            if ($LASTEXITCODE -ne 0) { $failed += "$name/$suiteName" }
        } finally {
            Pop-Location
        }
    }
    if ($failed.Count -gt 0) { throw "Integration suites failed: $($failed -join ', ')" }
    Write-Host "`nAll selected integration suites passed."
} finally {
    if ($driverProcess) {
        Write-Host 'Stopping chromedriver...'
        Stop-Process -Id $driverProcess.Id -ErrorAction SilentlyContinue
    }
}
