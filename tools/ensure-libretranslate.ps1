# Ensures a local LibreTranslate is listening on 127.0.0.1:5000 with a model
# for every LIVE language.
#
# Called by run-backend.ps1, run-local.bat and start-mysql-backend.ps1 so the
# backend never silently falls back to the fake translation provider.
#
# First run installs LibreTranslate into tools/.libretranslate-venv (see
# run-libretranslate.ps1). Every start syncs Argos models for the LIVE
# languages in the DB (see sync-libretranslate-models.py), so adding a
# language in Platform Admin only needs a backend restart — no manual
# argospm install, no list to edit.

$ErrorActionPreference = 'Stop'

$port = 5000

function Test-LibreTranslatePort {
    try {
        $client = New-Object Net.Sockets.TcpClient
        $client.Connect('127.0.0.1', $port)
        $client.Close()
        return $true
    } catch {
        return $false
    }
}

# Best-effort model sync first: a language that went LIVE while the
# translator was down (or on another machine) gets its Argos model now.
# Exit code 2 = new models installed -> the translator must (re)start to
# load them (handled below).
$modelsInstalled = $false
$syncer = Join-Path $PSScriptRoot 'sync-libretranslate-models.py'
if (Test-Path $syncer) {
    try {
        python $syncer
        if ($LASTEXITCODE -eq 2) { $modelsInstalled = $true }
    } catch {
        Write-Host "Model sync skipped: $($_.Exception.Message)"
    }
} else {
    Write-Host "Model sync skipped: missing $syncer"
}

if ((Test-LibreTranslatePort) -and (-not $modelsInstalled)) {
    Write-Host "LibreTranslate is already running on 127.0.0.1:$port"
    exit 0
}

if ($modelsInstalled -and (Test-LibreTranslatePort)) {
    # New pairs only load on (re)start: bounce the running translator, then
    # fall through to the normal start/wait below.
    Write-Host "New translation models installed: restarting LibreTranslate ..."
    Get-CimInstance Win32_Process |
        Where-Object { $_.CommandLine -like '*libretranslate*--port*5000*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
    Start-Sleep -Seconds 3
}

Write-Host "Starting LibreTranslate on 127.0.0.1:$port ..."
$runner = Join-Path $PSScriptRoot 'run-libretranslate.ps1'
if (-not (Test-Path $runner)) {
    throw "Missing $runner"
}
Start-Process -FilePath 'powershell.exe' `
    -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$runner`"") `
    -WorkingDirectory $PSScriptRoot `
    -WindowStyle Minimized

for ($i = 0; $i -lt 300; $i++) {
    Start-Sleep -Seconds 1
    if (Test-LibreTranslatePort) {
        Write-Host "LibreTranslate is up on 127.0.0.1:$port"
        exit 0
    }
}

Write-Error "LibreTranslate did not start within 300 seconds. Run tools\run-libretranslate.ps1 to see the error."
exit 1
