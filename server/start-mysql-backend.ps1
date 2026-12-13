Set-Location "E:\syed_moiz_ali\bitlogix\truereport\server"

$env:JAVA_HOME = "C:\Users\sanja\jdk-25.0.5+8"
# Secrets from gitignored server/.env.local (FIX.1/A-FF-10) — fail loudly if missing.
$envFile = Join-Path $PSScriptRoot '.env.local'
if (-not (Test-Path $envFile)) { throw "Missing $envFile (gitignored secrets). See server/.env.example." }
foreach ($line in Get-Content $envFile) {
    $trimmed = $line.Trim()
    if ($trimmed -eq '' -or $trimmed.StartsWith('#')) { continue }
    if ($trimmed -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') { Set-Item -Path "Env:$($Matches[1])" -Value $Matches[2].Trim().Trim('"').Trim("'") }
}
foreach ($req in @('DB_PASSWORD','JWT_SECRET','APP_ENCRYPTION_KEY')) {
    if ([string]::IsNullOrWhiteSpace((Get-Item -Path "Env:$req" -ErrorAction SilentlyContinue).Value)) { throw "Missing required secret $req in $envFile" }
}
$env:DB_USER = "truereport"
$env:DB_URL = "jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8"
$env:DEV_SEED_ENABLED = "true"
$env:MANAGEMENT_HEALTH_MAIL_ENABLED = "false"
$env:SPRING_PROFILES_ACTIVE = "dev"
if (-not $env:PUBLIC_BASE_URL) { $env:PUBLIC_BASE_URL = "http://localhost:8080" }

& (Join-Path $PSScriptRoot '..\tools\ensure-libretranslate.ps1')
if ($LASTEXITCODE -ne 0) {
    throw 'LibreTranslate is required for content translation and could not be started.'
}
$env:I18N_TRANSLATION_PROVIDER = "libretranslate"
$env:LIBRETRANSLATE_URL = "http://localhost:5000"
$env:LIBRETRANSLATE_TIMEOUT = "30s"

mvn spring-boot:run
