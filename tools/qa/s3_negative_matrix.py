#!/usr/bin/env python3
"""FULLTEST S3: negative authorization/validation matrix over every OpenAPI op.

Happy-path coverage for all operations is provided by the 593-test server
suite. This probe adds the systematic negative half required by S3:
unauthenticated (401), wrong-role (403), unknown-id (404), malformed JSON
(400), and invalid pagination, executed against the live local stack.

Usage: python tools/qa/s3_negative_matrix.py [--base http://127.0.0.1:8080]
Writes evidence/fulltest/s3-negative-matrix.json (statuses only, no tokens).
"""

import argparse
import json
import pathlib
import re
import sys
import urllib.request
import urllib.error
import uuid

ROOT = pathlib.Path(__file__).resolve().parents[2]


def load_password() -> str:
    env_text = (ROOT / "server" / ".env.local").read_text(encoding="utf-8")
    match = re.search(r"DEV_SEED_PASSWORD=([^\r\n]+)", env_text)
    if not match:
        sys.exit("DEV_SEED_PASSWORD not found in server/.env.local")
    return match.group(1).strip().strip('"').strip("'")


def call(base, method, path, token=None, body=None, raw=False, timeout=15):
    url = base + path
    data = None
    headers = {}
    if body is not None:
        data = body.encode() if raw else json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return resp.status
    except urllib.error.HTTPError as e:
        return e.code
    except Exception as e:  # noqa: BLE001
        return f"ERR:{type(e).__name__}"


def login(base, email, password):
    status_body = json.dumps({"email": email, "password": password}).encode()
    req = urllib.request.Request(
        base + "/api/v1/auth/login",
        data=status_body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=15) as resp:
        return json.loads(resp.read())["accessToken"]


class Session:
    """Tokens with re-login on 401-with-token.

    The matrix deliberately probes /auth/logout and /auth/logout-all,
    which invalidate the shared probe sessions mid-run; without refresh
    every later probe would record a misleading 401 (observed in the
    first run: 64 false 401s after the logout probes).
    """

    EMAILS = {
        "platform": "platform@truereport.test",
        "workshop": "admin.a@truereport.test",
        "technician": "tech.a@truereport.test",
    }

    def __init__(self, base, password):
        self.base = base
        self.password = password
        self.tokens = {
            role: login(base, email, password) for role, email in self.EMAILS.items()
        }

    def call_as(self, role, method, path, body=None, raw=False):
        status = call(
            self.base, method, path, token=self.tokens[role], body=body, raw=raw
        )
        if status == 401:
            self.tokens[role] = login(self.base, self.EMAILS[role], self.password)
            status = call(
                self.base, method, path, token=self.tokens[role], body=body, raw=raw
            )
        return status


def substitute(path, mode):
    def repl(match):
        name = match.group(1)
        if mode == "unknown":
            if "id" in name.lower():
                return str(uuid.uuid4())
            return "nonexistent-probe-xyz"
        return "probe"

    return re.sub(r"\{([^}]+)\}", repl, path)


def role_for(path):
    parts = [p for p in path.split("/") if p]
    # /api/v1/<role>/...
    if len(parts) >= 3 and parts[0] == "api":
        return parts[2]
    return parts[0] if parts else ""


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", default="http://127.0.0.1:8080")
    args = parser.parse_args()
    base = args.base.rstrip("/")

    password = load_password()
    session = Session(base, password)
    print(f"logged in: {list(session.tokens)}")

    with urllib.request.urlopen(base + "/v3/api-docs", timeout=30) as resp:
        spec = json.loads(resp.read())

    ops = []
    for path, methods in sorted(spec["paths"].items()):
        for method in sorted(
            m for m in methods if m.lower() in ("get", "post", "put", "patch", "delete")
        ):
            ops.append((method.upper(), path, methods[method]))
    print(f"operations: {len(ops)}")

    results = {"base": base, "operations": len(ops), "probes": []}
    public_prefixes = (
        "/r/",
        "/actuator",
        "/v3/api-docs",
        "/api/v1/auth/login",
        "/api/v1/auth/refresh",
        "/api/v1/public",
    )

    for method, path, op in ops:
        role = role_for(path)
        correct_role = role if role in session.tokens else "platform"
        wrong_role = "technician" if role in ("platform", "workshop") else "workshop"
        params = [
            p.get("name") for p in op.get("parameters", []) if p.get("in") == "query"
        ]
        has_path_params = "{" in path
        probe_path = substitute(path, "unknown")

        entry = {"method": method, "path": path, "role": role}

        if not path.startswith(public_prefixes):
            entry["unauthenticated"] = call(base, method, probe_path)
        entry["wrong_role"] = session.call_as(wrong_role, method, probe_path)
        if has_path_params:
            # An empty JSON body keeps bean validation from masking the
            # existence check on ops that accept partial bodies; ops with
            # required fields still answer 400 (validation precedes
            # existence), which the report classifies as such.
            body = {} if method in ("POST", "PUT", "PATCH") else None
            entry["unknown_id"] = session.call_as(
                correct_role, method, probe_path, body=body
            )
        if method in ("POST", "PUT", "PATCH"):
            entry["malformed"] = session.call_as(
                correct_role, method, probe_path, body="{invalid json", raw=True
            )
        if "page" in params:
            entry["pagination"] = session.call_as(
                correct_role, method, probe_path + "?page=-1&size=0"
            )
        results["probes"].append(entry)

    def tally(key, expected):
        ok = sum(1 for p in results["probes"] if p.get(key) == expected)
        ran = sum(1 for p in results["probes"] if key in p)
        return ok, ran

    summary = {}
    for key, expected in [
        ("unauthenticated", 401),
        ("wrong_role", 403),
        ("unknown_id", 404),
        ("malformed", 400),
        ("pagination", 400),
    ]:
        ok, ran = tally(key, expected)
        summary[key] = {"expected": expected, "matched": ok, "ran": ran}
        misses = [
            f"{p['method']} {p['path']} -> {p[key]}"
            for p in results["probes"]
            if key in p and p[key] != expected
        ]
        summary[key]["mismatches"] = misses
        print(f"{key}: {ok}/{ran} matched {expected}")
        for miss in misses[:12]:
            print(f"  MISMATCH {miss}")
        if len(misses) > 12:
            print(f"  ... and {len(misses) - 12} more (see JSON)")

    results["summary"] = summary
    out = ROOT / "evidence" / "fulltest" / "s3-negative-matrix.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(results, indent=1), encoding="utf-8")
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
