"""Integrationstest nach dem Build gegen den laufenden Container."""
import json
import os
import sys
import urllib.request

BASE = os.environ.get("BASE_URL", "http://127.0.0.1:18080")
EXPECTED = os.environ.get("EXPECTED_VERSION", "v1")


def get(path):
    with urllib.request.urlopen(BASE + path, timeout=5) as resp:
        return resp.status, resp.read().decode()


def main():
    status, body = get("/")
    print(f"GET / -> {status} {body!r}")
    assert status == 200 and body == f"Hallo Welt ({EXPECTED})", body
    status, body = get("/health")
    data = json.loads(body)
    print(f"GET /health -> {status} {data}")
    assert status == 200 and data == {"status": "ok", "version": EXPECTED}, data
    print(f"INTEGRATION OK version={EXPECTED}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
