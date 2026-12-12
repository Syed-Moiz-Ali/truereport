"""Ensure LibreTranslate has an Argos model for every LIVE language.

Reads the live language list from MySQL (platform_languages) and installs
any missing translate-en_XX / translate-XX_en packages via argospm.

Best-effort: on any error it prints a warning and exits 0 with a fallback
language list, so backend startup is never blocked by model sync. Run it
again after fixing the cause.

Usage:
    python tools/sync-libretranslate-models.py [--venv DIR] [--check]

--check only prints the live codes and missing models without installing.
"""

import os
import re
import subprocess
import sys

FALLBACK = ["en", "es", "fr", "ar", "de"]


def repo_root() -> str:
    return os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def venv_dir(explicit: str | None) -> str:
    if explicit:
        return explicit
    return os.path.join(repo_root(), "tools", ".libretranslate-venv")


def parse_db_url(url: str):
    # jdbc:mysql://host:port/db?...  -> (host, port, db)
    m = re.match(r"jdbc:mysql://([^/:]+)(?::(\d+))?/([^?;]+)", url or "")
    if not m:
        return None
    return m.group(1), int(m.group(2) or 3306), m.group(3)


def live_languages() -> list[str]:
    """LIVE codes from the DB; falls back to a static list when unreachable."""
    try:
        import pymysql  # type: ignore
    except ImportError:
        print("sync-models: pymysql not available, using fallback list")
        return list(FALLBACK)
    url = os.environ.get(
        "DB_URL",
        "jdbc:mysql://localhost:3306/truereport"
        "?useSSL=false&allowPublicKeyRetrieval=true",
    )
    parsed = parse_db_url(url)
    if parsed is None:
        print("sync-models: cannot parse DB_URL, using fallback list")
        return list(FALLBACK)
    host, port, db = parsed
    user = os.environ.get("DB_USER", "truereport")
    password = os.environ.get("DB_PASSWORD", "truereport123")
    try:
        conn = pymysql.connect(
            host=host,
            port=port,
            user=user,
            password=password,
            database=db,
            connect_timeout=10,
        )
        try:
            with conn.cursor() as cur:
                cur.execute(
                    "SELECT code FROM platform_languages "
                    "WHERE active = TRUE AND status = 'LIVE' "
                    "ORDER BY sort_order, code"
                )
                codes = [
                    row[0].strip().lower()
                    for row in cur.fetchall()
                    if row[0] and row[0].strip()
                ]
        finally:
            conn.close()
        if not codes:
            print("sync-models: no LIVE languages found, using fallback list")
            return list(FALLBACK)
        print("sync-models: LIVE languages: " + ",".join(codes))
        return codes
    except Exception as exc:  # never block backend startup
        print(f"sync-models: DB unreachable ({exc}), using fallback list")
        return list(FALLBACK)


def installed_packages(argospm: str) -> set[str]:
    try:
        out = subprocess.run(
            [argospm, "list"], capture_output=True, text=True, timeout=60
        )
        return {line.strip() for line in out.stdout.splitlines() if line.strip()}
    except Exception as exc:
        print(f"sync-models: cannot list installed packages ({exc})")
        return set()


def install(argospm: str, package: str) -> bool:
    print(f"sync-models: installing {package} ...")
    try:
        result = subprocess.run(
            [argospm, "update"], capture_output=True, text=True, timeout=300
        )
        if result.returncode != 0:
            print(f"sync-models: argospm update failed: {result.stderr[-2000:]}")
    except Exception as exc:
        print(f"sync-models: argospm update failed ({exc})")
    try:
        result = subprocess.run(
            [argospm, "install", package], capture_output=True, text=True, timeout=1800
        )
        if result.returncode == 0:
            print(f"sync-models: installed {package}")
            return True
        print(
            f"sync-models: FAILED {package}: {(result.stderr or result.stdout)[-2000:]}"
        )
        return False
    except Exception as exc:
        print(f"sync-models: FAILED {package} ({exc})")
        return False


def main(argv: list[str]) -> int:
    check_only = "--check" in argv
    venv = venv_dir(None)
    for i, arg in enumerate(argv):
        if arg == "--venv" and i + 1 < len(argv):
            venv = argv[i + 1]
    scripts = os.path.join(venv, "Scripts")
    argospm = os.path.join(scripts, "argospm.exe")
    if not os.path.exists(argospm):
        argospm = os.path.join(venv, "bin", "argospm")
    if not os.path.exists(argospm):
        print(f"sync-models: argospm not found in {venv} (translator never installed?)")
        return 0  # best-effort: let ensure-libretranslate create the venv

    codes = live_languages()
    wanted: dict[str, None] = {}
    for code in codes:
        if code == "en":
            continue
        base = code.split("-")[0].split("_")[0]
        if not base:
            continue
        wanted[f"translate-en_{base}"] = None
        wanted[f"translate-{base}_en"] = None

    installed = installed_packages(argospm)
    missing = [p for p in wanted if p not in installed]
    if not missing:
        print(f"sync-models: all models present ({len(installed)} installed)")
        return 0
    print("sync-models: missing models: " + ",".join(missing))
    if check_only:
        return 0
    failed: list[str] = []
    for package in missing:
        if not install(argospm, package):
            failed.append(package)
    if failed:
        print(
            "sync-models: WARNING, still missing: "
            + ",".join(failed)
            + " (restart the translator after installing them; "
            "jobs for those languages stay queued until then)"
        )
    else:
        print(
            "sync-models: installed new models "
            "(exit 2: restart LibreTranslate to load them)"
        )
        return 2
    return 0  # best-effort: never fail backend startup


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
