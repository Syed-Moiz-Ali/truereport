# Runs every Flutter test file that bulk discovery silently dropped, one file at
# a time, appending results to an individual-run log. Read-only for sources.
param([string]$App = 'technician_app')
$ErrorActionPreference = 'Continue'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$appDir = Join-Path $root "client\apps\$App"
Set-Location $appDir
$evid = Join-Path $root 'docs\enterprise-implementation-audit\evidence'
$knownLogs = @(
    (Join-Path $evid "flutter-$App-test-expanded.log"),
    (Join-Path $evid "flutter-$App-test-explicit-missing.log"),
    (Join-Path $evid "flutter-$App-test-individual.log")
)
$known = ''
foreach ($l in $knownLogs) { if (Test-Path $l) { $known += (Get-Content $l -Raw) } }
$log = Join-Path $evid "flutter-$App-test-individual.log"
$files = Get-ChildItem test -Recurse -Filter *_test.dart |
    ForEach-Object { $_.FullName.Replace("$appDir\test\", '').Replace('\', '/') } |
    Sort-Object
$missing = $files | Where-Object { $known -notmatch [regex]::Escape($_) }
Write-Output "${App}: $($missing.Count) file(s) to run individually"
foreach ($f in $missing) {
    $path = "test/$f"
    flutter test $path --reporter expanded *>> $log
    if ($LASTEXITCODE -ne 0) { Add-Content $log "FAILED: $path" }
}
Write-Output "${App}: individual runs complete"
