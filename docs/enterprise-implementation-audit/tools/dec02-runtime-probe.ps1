# DEC-02 runtime probe: can a TECHNICIAN session select organisation / branch?
# Prints HTTP status codes and scope fields only - never tokens or secrets.
# Prerequisite: backend running on $BaseUrl with the dev profile and dev seed.
param([string]$BaseUrl = 'http://127.0.0.1:8080')

$envFile = Join-Path $PSScriptRoot '..\..\..\server\.env.local'
if (-not (Test-Path $envFile)) { throw "Missing $envFile" }
foreach ($line in Get-Content $envFile) {
    $t = $line.Trim()
    if ($t -eq '' -or $t.StartsWith('#')) { continue }
    if ($t -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
        Set-Item -Path "Env:$($Matches[1])" -Value $Matches[2].Trim().Trim('"').Trim("'")
    }
}
if ([string]::IsNullOrWhiteSpace($env:DEV_SEED_PASSWORD)) { throw 'DEV_SEED_PASSWORD missing' }

# Wait for the backend to become reachable (bounded).
$ready = $false
for ($i = 0; $i -lt 90; $i++) {
    try {
        $health = Invoke-RestMethod -Uri "$BaseUrl/actuator/health" -TimeoutSec 2
        if ($health.status -eq 'UP') { $ready = $true; break }
    } catch { }
    Start-Sleep -Seconds 2
}
if (-not $ready) { Write-Output 'backend not reachable on the health endpoint'; exit 2 }
Write-Output 'backend health: UP'

function Invoke-Probe {
    param([string]$Method, [string]$Path, [string]$Token, $Body)
    $headers = @{}
    if ($Token) { $headers['Authorization'] = "Bearer $Token" }
    $params = @{ Method = $Method; Uri = "$BaseUrl$Path"; Headers = $headers; ContentType = 'application/json' }
    if ($null -ne $Body) { $params['Body'] = ($Body | ConvertTo-Json -Depth 5) }
    try {
        $response = Invoke-RestMethod @params
        return [pscustomobject]@{ Status = 200; Body = $response }
    } catch {
        $status = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
        return [pscustomobject]@{ Status = $status; Body = $null }
    }
}

function Show-Selection {
    param([string]$Label, $Result)
    if ($Result.Body -and $Result.Body.accessToken) {
        $b = $Result.Body
        Write-Output ("{0}: HTTP {1} scope={2} role={3} oid={4} wid={5}" -f $Label, $Result.Status, $b.scope, $b.user.role, $b.activeOrganisationId, $b.activeWorkshopId)
    } else {
        Write-Output ("{0}: HTTP {1}" -f $Label, $Result.Status)
    }
}

# 1) TECH A
$tech = Invoke-Probe POST '/api/v1/auth/login' $null @{ email = 'tech.a@truereport.test'; password = $env:DEV_SEED_PASSWORD }
if (-not $tech.Body.accessToken) { Write-Output "TECH login: HTTP $($tech.Status) - cannot continue"; exit 1 }
Show-Selection 'TECH login' $tech
$techToken = $tech.Body.accessToken
$orgId = $tech.Body.memberships[0].organisationId
$branchId = $tech.Body.memberships[0].workshopId
Write-Output "TECH memberships=$($tech.Body.memberships.Count) organisations=$($tech.Body.organisations.Count)"

if ($orgId) {
    $loginToken = $techToken
    $selOrg = Invoke-Probe POST '/api/v1/auth/select-organisation' $techToken @{ organisationId = $orgId }
    Show-Selection 'TECH select-organisation (own org)' $selOrg
    $meOld = Invoke-Probe GET '/api/v1/auth/me' $loginToken
    Write-Output ("TECH previous access token after select: HTTP {0} (401 expected - stored-selection consistency)" -f $meOld.Status)
    if ($selOrg.Body.accessToken) { $techToken = $selOrg.Body.accessToken }
}
$selBranch = Invoke-Probe POST '/api/v1/auth/select-workshop' $techToken @{ workshopId = $branchId }
Show-Selection 'TECH select-workshop (own branch)' $selBranch
$foreign = Invoke-Probe POST '/api/v1/auth/select-workshop' $techToken @{ workshopId = [guid]::NewGuid().ToString() }
Write-Output ("TECH select-workshop (random branch): HTTP {0} (neutral 404 expected)" -f $foreign.Status)

# 2) Workshop admin A (authorised management must keep working)
$admin = Invoke-Probe POST '/api/v1/auth/login' $null @{ email = 'admin.a@truereport.test'; password = $env:DEV_SEED_PASSWORD }
Show-Selection 'ADMIN login' $admin
if ($admin.Body.accessToken) {
    $adminBranch = $admin.Body.memberships[0].workshopId
    $adminSel = Invoke-Probe POST '/api/v1/auth/select-workshop' $admin.Body.accessToken @{ workshopId = $adminBranch }
    Show-Selection 'ADMIN select-workshop (own branch)' $adminSel
}

# 3) Platform owner (management above orgs)
$platform = Invoke-Probe POST '/api/v1/auth/login' $null @{ email = 'platform@truereport.test'; password = $env:DEV_SEED_PASSWORD }
Show-Selection 'PLATFORM login' $platform
