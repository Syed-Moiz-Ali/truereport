#Requires -Version 5.1
<#
.SYNOPSIS
  Promotes one digest-pinned API image to staging or production (M6-04).

.DESCRIPTION
  Writes TRUEREPORT_API_IMAGE into the target env file (deploy/.env for
  production, deploy/staging.env for staging), records the previous reference
  for rollback, then pulls and recreates ONLY the api service and waits for its
  Docker healthcheck.

  Promotion is digest-pinned: pass a reference containing @sha256:... . A tag
  is resolved to its manifest digest first, and `latest` is refused.

  Runbook: deploy/IMAGE-PIPELINE.md

.EXAMPLE
  ./promote.ps1 -EnvFile staging.env -Image registry.example/truereport-api@sha256:<digest>

.EXAMPLE
  ./promote.ps1 -EnvFile .env -Image registry.example/truereport-api:v1.2.3

.EXAMPLE
  ./promote.ps1 -EnvFile .env -Rollback
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$EnvFile,
  [string]$Image = '',
  [switch]$Rollback,
  [switch]$Yes,
  [switch]$EnvOnly,
  [int]$TimeoutSeconds = 180
)

$ErrorActionPreference = 'Stop'
$DeployDir = Split-Path -Parent $PSCommandPath
$PromotionDir = Join-Path $DeployDir '.promotion'

function Fail([string]$Message) {
  [Console]::Error.WriteLine("error: $Message")
  exit 1
}

$EnvFile = (Resolve-Path -LiteralPath $EnvFile -ErrorAction Stop).Path
if (-not (Test-Path -LiteralPath $EnvFile -PathType Leaf)) { Fail "Env file not found: $EnvFile" }
$EnvName = Split-Path -Leaf $EnvFile
$IsStaging = ($EnvName -eq 'staging.env') -or [bool]((Get-Content -LiteralPath $EnvFile) -match '^COMPOSE_PROJECT_NAME=truereport-staging$')
$PrevFile = Join-Path $PromotionDir ($EnvName + '.previous')

function Get-CurrentImage {
  $line = Get-Content -LiteralPath $EnvFile | Where-Object { $_ -match '^TRUEREPORT_API_IMAGE=' } | Select-Object -First 1
  if ($line) { return ($line -replace '^TRUEREPORT_API_IMAGE=', '').Trim() }
  if ($IsStaging) { return 'truereport-api:staging' }
  return 'truereport-api:local'
}

$Current = Get-CurrentImage

if ($Rollback) {
  if (-not (Test-Path -LiteralPath $PrevFile)) { Fail "No previous image recorded at $PrevFile - nothing to roll back to." }
  $Image = (Get-Content -LiteralPath $PrevFile | Where-Object { $_ -notmatch '^#' } | Select-Object -First 1).Trim()
  if (-not $Image) { Fail "Rollback record is empty: $PrevFile" }
}

if (-not $Image) { Fail 'Pass -Image <reference> or -Rollback. See deploy/IMAGE-PIPELINE.md.' }
if ($Image -match ':latest$') { Fail "Refusing ':latest' - promotion is digest-pinned." }

if ($Image -notmatch '@sha256:[0-9a-f]{64}$') {
  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { Fail "docker is required to resolve $Image to a digest." }
  Write-Host "Resolving digest for $Image ..."
  $Digest = (& docker buildx imagetools inspect $Image --format '{{.Manifest.Digest}}' 2>$null | Select-Object -First 1)
  if (-not $Digest) { Fail "Could not resolve $Image to a digest (docker unavailable or image not pushed). Pass @sha256:<digest>." }
  $Image = ($Image -split '@')[0] + '@' + $Digest.Trim()
}
if ($Image -notmatch '@sha256:[0-9a-f]{64}$') { Fail "Not digest-pinned: $Image" }

Write-Host ''
Write-Host "Environment : $EnvFile"
Write-Host "Current     : $Current"
Write-Host "New         : $Image"
Write-Host ''

if (-not $Yes) {
  $Answer = Read-Host 'Promote this image? [y/N]'
  if ($Answer -notmatch '^(y|yes)$') { Write-Host 'Aborted.'; exit 1 }
}

New-Item -ItemType Directory -Force -Path $PromotionDir | Out-Null
Set-Content -LiteralPath $PrevFile -Value $Current -Encoding Ascii

$Text = [IO.File]::ReadAllText($EnvFile)
if ($Text -match '(?m)^TRUEREPORT_API_IMAGE=') {
  $Text = [regex]::Replace($Text, '(?m)^TRUEREPORT_API_IMAGE=[^\r\n]*', "TRUEREPORT_API_IMAGE=$Image")
} else {
  $Newline = if ($Text -match "`r`n") { "`r`n" } else { "`n" }
  if ($Text -and -not $Text.EndsWith("`n")) { $Text += $Newline }
  $Text += "TRUEREPORT_API_IMAGE=$Image$Newline"
}
[IO.File]::WriteAllText($EnvFile, $Text)
Write-Host "Wrote TRUEREPORT_API_IMAGE to $EnvFile (previous: $Current)"

if ($EnvOnly) {
  Write-Host 'Env only (-EnvOnly): pull and recreate the api service yourself.'
  exit 0
}

$ComposeArgs = @('--env-file', $EnvFile, '-f', (Join-Path $DeployDir 'docker-compose.yml'))
if ($IsStaging) { $ComposeArgs += @('-f', (Join-Path $DeployDir 'docker-compose.staging.yml')) }

Push-Location $DeployDir
try {
  Write-Host 'Pulling the api image ...'
  & docker compose @ComposeArgs pull api
  if ($LASTEXITCODE -ne 0) { Fail "docker compose pull failed - env updated; rollback: ./promote.ps1 -EnvFile `"$EnvFile`" -Rollback" }

  Write-Host 'Recreating the api service ...'
  & docker compose @ComposeArgs up -d --no-build api
  if ($LASTEXITCODE -ne 0) { Fail "docker compose up failed - rollback: ./promote.ps1 -EnvFile `"$EnvFile`" -Rollback" }

  $ContainerId = (& docker compose @ComposeArgs ps -q api | Select-Object -First 1)
  if (-not $ContainerId) { Fail 'api container not found after up.' }

  $Deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  $Status = 'unknown'
  do {
    Start-Sleep -Seconds 5
    $Status = (& docker inspect --format '{{.State.Health.Status}}' $ContainerId 2>$null | Select-Object -First 1)
    Write-Host "  api health: $Status"
  } while ($Status -ne 'healthy' -and (Get-Date) -lt $Deadline)

  if ($Status -ne 'healthy') {
    Fail "api did not become healthy within $TimeoutSeconds s (last: $Status). Rollback: ./promote.ps1 -EnvFile `"$EnvFile`" -Rollback"
  }
  Write-Host "Promotion complete: $Image is healthy."
} finally {
  Pop-Location
}
