#!/usr/bin/env python3
"""FULLTEST S11: resilience probes on a fresh-database instance.

1. Provider down: boot with LibreTranslate pointed at a dead port, enqueue
   a real FROM_CANONICAL job directly in the DB, and observe the worker
   retrying with backoff and terminating FAILED — never crashing the app
   or stranding the job in RUNNING.
2. Restart survival: kill and reboot the instance on the same database;
   health returns UP, seeded login works, and the job row persists.

Usage: python tools/qa/s11_resilience.py
"""

import json
import os
import pathlib
import re
import subprocess
import time
import urllib.request
import uuid

import pymysql

ROOT = pathlib.Path(__file__).resolve().parents[2]
PORT = 18081
DB_NAME = "truereport_fulltest_resil"
EXE = r"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"


def env_values():
    text = (ROOT / "server" / ".env.local").read_text(encoding="utf-8")
    values = {}
    for line in text.splitlines():
        m = re.match(r"\s*([^#=\s]+)=(.*)", line)
        if m:
            values[m.group(1)] = m.group(2).strip().strip('"').strip("'")
    return values


def mysql_exec(root_pw, sql):
    proc = subprocess.run(
        [EXE, "-uroot", f"-p{root_pw}", "-e", sql],
        capture_output=True,
        text=True,
        timeout=60,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"mysql failed: {proc.stderr[:400]}")


def boot(env, jar, tag):
    full_env = dict(os.environ)
    full_env.update(env)
    log_path = pathlib.Path(os.environ.get("TEMP", ".")) / f"s11-boot-{tag}.log"
    log = open(log_path, "w", encoding="utf-8")
    proc = subprocess.Popen(
        ["java", "-jar", str(jar)],
        cwd=str(ROOT / "server"),
        env=full_env,
        stdout=log,
        stderr=subprocess.STDOUT,
    )
    # Liveness (not aggregate health) is the started criterion: with the
    # provider dead the aggregate /actuator/health reads DOWN (503) from
    # the provider indicator while liveness/readiness stay UP and the app
    # keeps serving — that degradation is part of the observation.
    deadline = time.time() + 240
    while time.time() < deadline:
        if proc.poll() is not None:
            break
        try:
            with urllib.request.urlopen(
                f"http://127.0.0.1:{PORT}/actuator/health/liveness", timeout=5
            ) as resp:
                if json.loads(resp.read()).get("status") == "UP":
                    return proc
        except Exception:
            time.sleep(3)
    stop(proc)
    raise RuntimeError(f"boot {tag} never healthy; see {log_path}")


def stop(proc):
    if proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=20)
        except subprocess.TimeoutExpired:
            proc.kill()


def health():
    """(liveness, aggregate) pair — aggregate may be DOWN under the
    provider-down condition while liveness stays UP."""

    def probe(path):
        try:
            with urllib.request.urlopen(
                f"http://127.0.0.1:{PORT}{path}", timeout=10
            ) as resp:
                return json.loads(resp.read()).get("status")
        except Exception:
            return "DOWN"

    return probe("/actuator/health/liveness"), probe("/actuator/health")


def main():
    values = env_values()
    root_pw = values["MYSQL_ROOT_PASSWORD"]
    jar = next((ROOT / "server" / "target").glob("truereport-server-*.jar"))

    mysql_exec(
        root_pw,
        f"DROP DATABASE IF EXISTS {DB_NAME}; CREATE DATABASE {DB_NAME};"
        f" GRANT ALL PRIVILEGES ON {DB_NAME}.* TO 'truereport'@'localhost';"
        f" GRANT ALL PRIVILEGES ON {DB_NAME}.* TO 'truereport'@'%';"
        " SET GLOBAL log_bin_trust_function_creators = 1;",
    )

    env = dict(values)
    env.update(
        {
            "SPRING_PROFILES_ACTIVE": "dev",
            "DB_URL": (
                f"jdbc:mysql://localhost:3306/{DB_NAME}?useSSL=false"
                "&allowPublicKeyRetrieval=true&serverTimezone=UTC&characterEncoding=utf8"
            ),
            "DB_USER": "truereport",
            "SERVER_PORT": str(PORT),
            "MANAGEMENT_HEALTH_MAIL_ENABLED": "false",
            "DEV_SEED_ENABLED": "true",
            "PUBLIC_BASE_URL": "http://127.0.0.1:8090",
            # Provider-down condition: LibreTranslate configured but unreachable.
            "I18N_TRANSLATION_PROVIDER": "libretranslate",
            "LIBRETRANSLATE_URL": "http://127.0.0.1:59999",
        }
    )

    evidence = {"provider_down": {}, "restart": {}}
    conn = pymysql.connect(
        host="127.0.0.1",
        user="truereport",
        password=values["DB_PASSWORD"],
        database=DB_NAME,
        autocommit=True,
    )
    try:
        proc = boot(env, jar, "provider-down")
        try:
            # Seed the default checklist so a real item version exists for
            # the worker to translate (fresh DBs start empty).
            login_body = json.dumps(
                {
                    "email": "platform@truereport.test",
                    "password": values["DEV_SEED_PASSWORD"],
                }
            ).encode()
            login_req = urllib.request.Request(
                f"http://127.0.0.1:{PORT}/api/v1/auth/login",
                data=login_body,
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urllib.request.urlopen(login_req, timeout=15) as resp:
                seed_token = json.loads(resp.read())["accessToken"]
            seed_req = urllib.request.Request(
                f"http://127.0.0.1:{PORT}/api/v1/platform/seed/default-checklist",
                data=b"{}",
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {seed_token}",
                },
                method="POST",
            )
            with urllib.request.urlopen(seed_req, timeout=60) as resp:
                print(f"seed default checklist -> {resp.status}")
            with conn.cursor() as cur:
                cur.execute("SELECT id FROM platform_item_versions LIMIT 1")
                version_id = cur.fetchone()[0]
            job_id = str(uuid.uuid4())
            with conn.cursor() as cur:
                cur.execute(
                    "INSERT INTO content_translation_job"
                    " (id, entity_type, entity_id, field_name, lang, direction,"
                    "  state, attempts, created_at, updated_at)"
                    " VALUES (%s,'ITEM',%s,'label','es','FROM_CANONICAL','PENDING',0,"
                    " NOW(6), NOW(6))",
                    (job_id, version_id),
                )
            print(f"enqueued {job_id} for item version {version_id}")

            observed = []
            deadline = time.time() + 240
            while time.time() < deadline:
                with conn.cursor() as cur:
                    cur.execute(
                        "SELECT state, attempts, error FROM content_translation_job WHERE id = %s",
                        (job_id,),
                    )
                    row = cur.fetchone()
                live, agg = health()
                observed.append(
                    {
                        "state": row[0],
                        "attempts": row[1],
                        "error": (row[2] or "")[:120],
                        "liveness": live,
                        "aggregate_health": agg,
                    }
                )
                print(
                    f"  t+poll: state={row[0]} attempts={row[1]} liveness={live} aggregate={agg}"
                )
                if row[0] == "FAILED" and row[1] >= 1:
                    break
                if row[0] == "PENDING" and row[1] >= 1 and row[2]:
                    # Retrying with backoff recorded; keep watching for FAILED
                    # but progress is proven.
                    if time.time() > deadline - 120:
                        break
                time.sleep(15)
            evidence["provider_down"] = {
                "job_id": job_id,
                "observations": observed,
                "final": observed[-1] if observed else None,
                "liveness_stayed_up": all(o["liveness"] == "UP" for o in observed),
            }
        finally:
            stop(proc)

        # Restart survival on the same database.
        proc = boot(env, jar, "restart")
        try:
            with conn.cursor() as cur:
                cur.execute(
                    "SELECT state, attempts FROM content_translation_job WHERE id = %s",
                    (job_id,),
                )
                row = cur.fetchone()
            payload = json.dumps(
                {
                    "email": "platform@truereport.test",
                    "password": values["DEV_SEED_PASSWORD"],
                }
            ).encode()
            req = urllib.request.Request(
                f"http://127.0.0.1:{PORT}/api/v1/auth/login",
                data=payload,
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=15) as resp:
                login_status = resp.status
            live, agg = health()
            evidence["restart"] = {
                "liveness": live,
                "aggregate_health": agg,
                "login_status": login_status,
                "job_after_restart": {"state": row[0], "attempts": row[1]},
            }
            print(
                f"restart: liveness={live} aggregate={agg} "
                f"login={login_status} job={row}"
            )
        finally:
            stop(proc)
    finally:
        conn.close()
        mysql_exec(root_pw, f"DROP DATABASE IF EXISTS {DB_NAME};")

    out = ROOT / "evidence" / "fulltest" / "s11-resilience.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(evidence, indent=1), encoding="utf-8")
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
