#!/usr/bin/env python3
"""FULLTEST S9: clean-install proof.

Creates a brand-new empty database, boots the packaged server against it
twice (first boot: Flyway migrates + dev seeders run; second boot: restart
on the migrated schema), verifies health and seeded login on both boots,
then drops the database. Mirrors the CI boot-twice job locally.

Usage: python tools/qa/s9_clean_install.py
Requires server/target/truereport-server-*.jar (mvn -DskipTests package).
Secrets are read from server/.env.local and never printed.
"""

import json
import os
import pathlib
import re
import subprocess
import sys
import time
import urllib.request
import urllib.error

ROOT = pathlib.Path(__file__).resolve().parents[2]
PORT = 18080
DB_NAME = "truereport_fulltest_fresh"


def env_values():
    text = (ROOT / "server" / ".env.local").read_text(encoding="utf-8")
    values = {}
    for line in text.splitlines():
        m = re.match(r"\s*([^#=\s]+)=(.*)", line)
        if m:
            values[m.group(1)] = m.group(2).strip().strip('"').strip("'")
    return values


def mysql_exec(root_pw, sql):
    exe = r"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
    proc = subprocess.run(
        [exe, "-uroot", f"-p{root_pw}", "-e", sql],
        capture_output=True,
        text=True,
        timeout=60,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"mysql failed: {proc.stderr[:400]}")


def boot(env, jar, tag):
    full_env = dict(os.environ)
    full_env.update(env)
    log_path = pathlib.Path(os.environ.get("TEMP", ".")) / f"s9-boot-{tag}.log"
    log = open(log_path, "w", encoding="utf-8")
    proc = subprocess.Popen(
        ["java", "-jar", str(jar)],
        cwd=str(ROOT / "server"),
        env=full_env,
        stdout=log,
        stderr=subprocess.STDOUT,
    )
    deadline = time.time() + 240
    try:
        while time.time() < deadline:
            if proc.poll() is not None:
                break
            try:
                with urllib.request.urlopen(
                    f"http://127.0.0.1:{PORT}/actuator/health", timeout=5
                ) as resp:
                    body = json.loads(resp.read())
                    if body.get("status") == "UP":
                        return proc, log_path
            except Exception:
                time.sleep(3)
        tail = log_path.read_text(encoding="utf-8", errors="replace")[-3000:]
        raise RuntimeError(f"boot {tag} never became healthy:\n{tail}")
    except Exception:
        stop(proc)
        raise


def stop(proc):
    if proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=20)
        except subprocess.TimeoutExpired:
            proc.kill()


def login_check(env):
    payload = json.dumps(
        {
            "email": "platform@truereport.test",
            "password": env["DEV_SEED_PASSWORD"],
        }
    ).encode()
    req = urllib.request.Request(
        f"http://127.0.0.1:{PORT}/api/v1/auth/login",
        data=payload,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        return resp.status


def main():
    values = env_values()
    jar = next((ROOT / "server" / "target").glob("truereport-server-*.jar"))
    root_pw = values["MYSQL_ROOT_PASSWORD"]

    mysql_exec(
        root_pw,
        f"DROP DATABASE IF EXISTS {DB_NAME}; CREATE DATABASE {DB_NAME};"
        f" GRANT ALL PRIVILEGES ON {DB_NAME}.* TO 'truereport'@'localhost';"
        f" GRANT ALL PRIVILEGES ON {DB_NAME}.* TO 'truereport'@'%';"
        # Trigger-creating migrations need this on a binlogging MySQL
        # (CI grants SUPER instead; same effect for the app user).
        " SET GLOBAL log_bin_trust_function_creators = 1;",
    )
    print(f"fresh database {DB_NAME} created")

    # Inherit the whole dev env (SMTP etc.) like run-backend.ps1 does; the
    # mail health indicator otherwise drags /actuator/health DOWN.
    env = dict(values)
    env.update(
        {
            "SPRING_PROFILES_ACTIVE": "dev",
            "DB_URL": (
                f"jdbc:mysql://localhost:3306/{DB_NAME}?useSSL=false"
                "&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8"
            ),
            "DB_USER": "truereport",
            "DB_PASSWORD": values["DB_PASSWORD"],
            "JWT_SECRET": values["JWT_SECRET"],
            "APP_ENCRYPTION_KEY": values.get("APP_ENCRYPTION_KEY", ""),
            "APP_PII_KEYS": values.get("APP_PII_KEYS", ""),
            "APP_PII_ACTIVE_KEY_ID": values.get("APP_PII_ACTIVE_KEY_ID", "v1"),
            "DEV_SEED_PASSWORD": values["DEV_SEED_PASSWORD"],
            "PUBLIC_BASE_URL": "http://127.0.0.1:8090",
            "SERVER_PORT": str(PORT),
            # Mirrors run-backend.ps1: no SMTP server exists in dev, and
            # the mail indicator would otherwise drag health DOWN.
            "MANAGEMENT_HEALTH_MAIL_ENABLED": "false",
            "DEV_SEED_ENABLED": "true",
        }
    )

    results = {}
    try:
        for tag in ("first", "second"):
            proc, log_path = boot(env, jar, tag)
            try:
                status = login_check(env)
                results[tag] = {"health": "UP", "login_status": status}
                print(
                    f"boot {tag}: health UP, platform login -> {status} (log {log_path})"
                )
            finally:
                stop(proc)
    finally:
        mysql_exec(root_pw, f"DROP DATABASE IF EXISTS {DB_NAME};")
        print(f"database {DB_NAME} dropped")

    out = ROOT / "evidence" / "fulltest" / "s9-clean-install.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(
        json.dumps({"database": DB_NAME, "boots": results}, indent=1), encoding="utf-8"
    )
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
