# Safe API start for the remediation program (seed disabled, :8090).
# Detached launch: Start-Process powershell -File tools/qa/api_up.ps1
$env:JAVA_HOME = 'C:\Users\sanja\jdk-25.0.5+8'
$env:DB_URL = 'jdbc:mysql://localhost:3306/truereport?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8'
$env:DB_USER = 'truereport'
$env:DB_PASSWORD = 'truereport123'
$env:JWT_SECRET = 'IIKCjRAxRM0EzKjMi1rPIHZLLvo27SEw/TMYaGAqs7g='
$env:APP_ENCRYPTION_KEY = 'FkT7VyjXoZ+0Wv7lyjPBM8QYjiYFE2ZraqpAqyoSZsQ='
$env:DEV_SEED_ENABLED = 'false'
$env:DEV_SEED_PASSWORD = ''
$env:SPRING_PROFILES_ACTIVE = 'dev'
$env:MANAGEMENT_HEALTH_MAIL_ENABLED = 'false'
$env:I18N_TRANSLATION_PROVIDER = 'fake'
$env:SERVER_PORT = '8090'
$env:PUBLIC_BASE_URL = 'http://localhost:8090'
Set-Location E:\syed_moiz_ali\bitlogix\truereport\server
mvn spring-boot:run *> E:\syed_moiz_ali\bitlogix\truereport\server\log_api_detached.log
