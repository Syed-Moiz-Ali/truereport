$env:JAVA_HOME='C:\Users\sanja\jdk-25.0.5+8'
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
$env:DB_URL='jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8'
$env:DB_USER='truereport'
$env:DEV_SEED_ENABLED='true'
$env:SPRING_PROFILES_ACTIVE='dev'
$env:I18N_TRANSLATION_PROVIDER='fake'
$env:MANAGEMENT_HEALTH_MAIL_ENABLED='false'
Set-Location 'E:\syed_moiz_ali\bitlogix\truereport\server'
mvn spring-boot:run
