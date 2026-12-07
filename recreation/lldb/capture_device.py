#!/usr/bin/env python3
"""Capture simulator screenshot + hierarchy via Xcode MCP device session.

Usage:
  capture_device.py <label> [interactionCommand]

Saves under recreation/evidence/device/:
  <label>.json        raw MCP response
  <label>.txt         accessibility hierarchy (copy of hierarchyPath)
  <label>.png         full screenshot (copy of screenshotPath)
  <label>.thumb.png   thumbnail screenshot
  <label>.logs.txt    device logs artifact
Session key comes from DEVICE_SESSION_KEY env (default "Bridge Probe").
"""
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
OUT = os.path.join(ROOT, "recreation/evidence/device")
sys.path.insert(0, HERE)
from mcp_client import Client  # noqa: E402

SESSION_KEY = os.environ.get("DEVICE_SESSION_KEY", "Bridge Probe")
BUNDLE = "local.sloplang.TraceProbe"


def main():
    label = sys.argv[1]
    command = sys.argv[2] if len(sys.argv) > 2 else ""
    args = {"interactSessionKey": SESSION_KEY}
    if command:
        args["interactionCommand"] = command
    if os.environ.get("DEVICE_ACTIVATE") == "1":
        args["activationBundleId"] = BUNDLE

    c = Client()
    try:
        res = c.request("tools/call", {"name": "DeviceInteractionSynthesize",
                                       "arguments": args}, timeout=180)
    finally:
        c.close()

    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, label + ".json"), "w") as fh:
        json.dump(res, fh, indent=1)

    structured = res.get("structuredContent") or {}
    if res.get("isError") or "hierarchyPath" not in structured:
        print("ERROR RESPONSE:", json.dumps(res)[:2000])
        return 1

    for key, suffix in (("hierarchyPath", ".txt"), ("screenshotPath", ".png"),
                        ("thumbnailScreenshotPath", ".thumb.png"), ("logsPath", ".logs.txt")):
        src = structured.get(key)
        if src and os.path.exists(src):
            shutil.copyfile(src, os.path.join(OUT, label + suffix))

    print("label:", label)
    print("command:", command or "(capture only)")
    print("applicationState:", structured.get("applicationState"))
    print("deviceUUID:", structured.get("deviceUUID"))
    print("hierarchy:", os.path.join(OUT, label + ".txt"))
    print("png:", os.path.join(OUT, label + ".png"))
    sizes = {}
    for suffix in (".txt", ".png", ".thumb.png", ".logs.txt"):
        p = os.path.join(OUT, label + suffix)
        sizes[suffix] = os.path.getsize(p) if os.path.exists(p) else None
    print("sizes:", json.dumps(sizes))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
