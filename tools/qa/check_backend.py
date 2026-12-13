import os
"""Verify DB + API state after external backend restart."""

import json, urllib.request, urllib.error

BASE = "http://127.0.0.1:8080"


def call(method, path, body=None, query=""):
    import json as j

    url = BASE + path + query
    data = j.dumps(body).encode() if body is not None else None
    h = {"Accept": "application/json"}
    if body is not None:
        h["Content-Type"] = "application/json"
    r = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=20) as resp:
            return resp.status, resp.read().decode()[:300]
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]
    except Exception as e:
        return -1, str(e)[:150]


for p in ["/actuator/health", "/v3/api-docs"]:
    print(p, call("GET", p))
print(
    "login platform:",
    call(
        "POST",
        "/api/v1/auth/login",
        body={"email": "platform@truereport.test", "password": "Truereport#Local123"},
    ),
)
import pymysql

c = pymysql.connect(
    host="localhost", user="truereport", password=os.environ["DB_PASSWORD"], db="truereport"
)
cur = c.cursor()
cur.execute("SELECT COUNT(*) FROM users")
print("users:", cur.fetchone())
cur.execute("SELECT COUNT(*) FROM platform_jobs")
print("platform_jobs:", cur.fetchone())
