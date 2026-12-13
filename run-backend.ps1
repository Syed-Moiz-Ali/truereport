$env:JAVA_HOME='C:\Users\sanja\jdk-25.0.5+8'
$env:DB_URL='jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8'
$env:DB_USER='truereport'
$env:DEV_SEED_ENABLED='true'
$env:SPRING_PROFILES_ACTIVE='dev'
$env:MANAGEMENT_HEALTH_MAIL_ENABLED='false'
if (-not $env:PUBLIC_BASE_URL) { $env:PUBLIC_BASE_URL = 'http://localhost:8080' }

# Secrets come from the gitignored server/.env.local (FIX.1 / A-FF-10).
# Required keys: DB_PASSWORD, JWT_SECRET, APP_ENCRYPTION_KEY, DEV_SEED_PASSWORD.
# Optional: APP_ENCRYPTION_KEY_PREVIOUS, APP_PII_KEYS, APP_PII_ACTIVE_KEY_ID,
# JWT_ACCESS_TTL, JWT_REFRESH_TTL.
$envFile = Join-Path $PSScriptRoot 'server\.env.local'
if (-not (Test-Path $envFile)) {
    throw "Missing $envFile. Create it (gitignored) with DB_PASSWORD, JWT_SECRET, APP_ENCRYPTION_KEY, DEV_SEED_PASSWORD. See server/.env.example."
}
foreach ($line in Get-Content $envFile) {
    $trimmed = $line.Trim()
    if ($trimmed -eq '' -or $trimmed.StartsWith('#')) { continue }
    if ($trimmed -notmatch '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
        throw "Invalid line in $envFile : $line"
    }
    Set-Item -Path "Env:$($Matches[1])" -Value $Matches[2].Trim().Trim('"').Trim("'")
}
foreach ($required in @('DB_PASSWORD', 'JWT_SECRET', 'APP_ENCRYPTION_KEY', 'DEV_SEED_PASSWORD')) {
    if ([string]::IsNullOrWhiteSpace((Get-Item -Path "Env:$required" -ErrorAction SilentlyContinue).Value)) {
        throw "Required secret $required is missing or empty in $envFile. Refusing to start with defaults."
    }
}

# Content translation requires LibreTranslate. Start/reuse it before the API so
# the worker never falls back to the fake provider.
& (Join-Path $PSScriptRoot 'tools\ensure-libretranslate.ps1')
if ($LASTEXITCODE -ne 0) {
    throw 'LibreTranslate is required for content translation and could not be started.'
}
$env:I18N_TRANSLATION_PROVIDER='libretranslate'
$env:LIBRETRANSLATE_URL='http://localhost:5000'
$env:LIBRETRANSLATE_TIMEOUT='30s'

Set-Location 'E:\syed_moiz_ali\bitlogix\truereport\server'
mvn spring-boot:run
