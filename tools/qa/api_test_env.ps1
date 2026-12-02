# Batch 5 E2E env: real LibreTranslate + allowlisted delivery recipient.
# (Baseline api_up.ps1 stays the release-like config.)
# Detached: Start-Process powershell -File tools/qa/api_test_env.ps1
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
$env:I18N_TRANSLATION_PROVIDER = 'libretranslate'
$env:LIBRETRANSLATE_URL = 'https://56zk48dj-5000.inc1.devtunnels.ms'
$env:LIBRETRANSLATE_TIMEOUT = '30s'
$env:DELIVERY_ALLOWED_EMAIL_RECIPIENTS = 'qa.delivery@truereport.test'
$env:DELIVERY_EMAIL_PROVIDER = 'fake'
$env:SERVER_PORT = '8090'
$env:PUBLIC_BASE_URL = 'http://localhost:8090'
Set-Location E:\syed_moiz_ali\bitlogix\truereport\server
mvn spring-boot:run *> E:\syed_moiz_ali\bitlogix\truereport\server\log_api_test_env.log
