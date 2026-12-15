-- M0-09: runs as root during container init (docker-entrypoint-initdb.d).
-- The test user needs CREATE DATABASE for MigrationIntegrityTest's
-- isolated schemas and SUPER-equivalent rights for Flyway V6 triggers
-- (the container also starts with --log-bin-trust-function-creators=1).
GRANT ALL PRIVILEGES ON *.* TO 'truereport'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
