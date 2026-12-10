#!/usr/bin/env python3
"""Minimal openGym token API client for agent skills.

Reads OPENGYM_URL and OPENGYM_TOKEN from the environment. Never prints the token.

  opengym.py get [FILE]          dump {state, rev, wid} as JSON (stdout or FILE)
  opengym.py put PATCH.py        GET, run PATCH.py with `s` = state, PUT; retries on 409
  opengym.py put                 same, patch code base64-encoded in OPENGYM_PATCH

Run it where the openGym host resolves. Over ssh the script itself can come on stdin:
  ssh HOST "OPENGYM_URL=... OPENGYM_TOKEN=... OPENGYM_PATCH=$(base64 -w0 p.py) python3 - put" < opengym.py

PATCH.py is plain Python that mutates `s` in place (routines, programmes, workouts...).
The whole document goes back on PUT: openGym stores the profile as one state blob.
"""
import base64
import json
import os
import sys
import urllib.error
import urllib.request

URL = os.environ.get("OPENGYM_URL", "").rstrip("/") + "/api/token/data"
HDR = {"Authorization": "Bearer " + os.environ.get("OPENGYM_TOKEN", ""), "Content-Type": "application/json"}


def get():
    with urllib.request.urlopen(urllib.request.Request(URL, headers=HDR), timeout=30) as r:
        return json.loads(r.read())


def put(doc, state):
    body = json.dumps({"state": state, "baseRev": doc.get("rev"), "baseWid": doc.get("wid")}).encode()
    req = urllib.request.Request(URL, data=body, headers=HDR, method="PUT")
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.status


def main():
    if not os.environ.get("OPENGYM_URL") or not os.environ.get("OPENGYM_TOKEN"):
        sys.exit("OPENGYM_URL and OPENGYM_TOKEN must be set")
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "get":
        out = json.dumps(get(), ensure_ascii=False)
        if len(sys.argv) > 2:
            with open(sys.argv[2], "w") as f:
                f.write(out)
        else:
            print(out)
    elif cmd == "put" and (len(sys.argv) > 2 or os.environ.get("OPENGYM_PATCH")):
        code = open(sys.argv[2]).read() if len(sys.argv) > 2 else base64.b64decode(os.environ["OPENGYM_PATCH"]).decode()
        for attempt in range(5):
            doc = get()
            s = doc["state"]
            exec(code, {"s": s, "json": json})
            try:
                print("PUT", put(doc, s))
                return
            except urllib.error.HTTPError as e:
                msg = e.read()[:200].decode(errors="replace")
                # not-synced: the profile must sync from a device once before token writes work.
                if e.code != 409 or "not-synced" in msg:
                    sys.exit(f"PUT failed {e.code}: {msg}")
                print(f"409 conflict, retry {attempt + 1}", file=sys.stderr)
        sys.exit("PUT failed: too many conflicts")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
