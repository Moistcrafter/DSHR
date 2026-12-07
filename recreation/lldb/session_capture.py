#!/usr/bin/env python3
"""Send a capture/interaction request to the running device_daemon and collect artifacts.

Usage: session_capture.py <label> [interactionCommand] [--activate]
Saves <label>.json/.txt/.png/.thumb.png/.logs.txt under recreation/evidence/device/.
"""
import json
import os
import shutil
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
OUT = os.path.join(ROOT, "recreation/evidence/device")
DRIVER = os.path.join(OUT, ".driver")
REQ = os.path.join(DRIVER, "req")
RESP = os.path.join(DRIVER, "resp")


def main():
    label = sys.argv[1]
    command = ""
    activate = False
    for arg in sys.argv[2:]:
        if arg == "--activate":
            activate = True
        else:
            command = arg
    os.makedirs(REQ, exist_ok=True)
    resp_path = os.path.join(RESP, label + ".json")
    if os.path.exists(resp_path):
        os.replace(resp_path, resp_path + ".old")
    req = {"label": label, "command": command, "activate": activate}
    tmp = os.path.join(REQ, label + ".json.tmp")
    with open(tmp, "w") as fh:
        json.dump(req, fh)
    os.replace(tmp, os.path.join(REQ, label + ".json"))
    deadline = time.time() + 180
    while not os.path.exists(resp_path):
        if time.time() > deadline:
            print("TIMEOUT waiting for", label)
            return 1
        time.sleep(0.25)
    with open(resp_path) as fh:
        res = json.load(fh)

    with open(os.path.join(OUT, label + ".json"), "w") as fh:
        json.dump(res, fh, indent=1)
    structured = res.get("structuredContent") or {}
    if res.get("isError") or "hierarchyPath" not in structured:
        print("ERROR RESPONSE:", json.dumps(res)[:1500])
        return 1
    for key, suffix in (("hierarchyPath", ".txt"), ("screenshotPath", ".png"),
                        ("thumbnailScreenshotPath", ".thumb.png"), ("logsPath", ".logs.txt")):
        src = structured.get(key)
        if src and os.path.exists(src):
            shutil.copyfile(src, os.path.join(OUT, label + suffix))
    print("label:", label)
    print("command:", command or "(capture only)", "activate:", activate)
    print("applicationState:", structured.get("applicationState"))
    for suffix in (".txt", ".png", ".thumb.png", ".logs.txt"):
        p = os.path.join(OUT, label + suffix)
        print(suffix, os.path.getsize(p) if os.path.exists(p) else "MISSING")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
