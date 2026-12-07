#!/usr/bin/env python3
"""Long-lived device-session daemon over the Xcode MCP bridge.

Keeps one mcpbridge stdio connection (and its device interaction session) alive so
the session does not evaporate between capture calls.

Request files:  recreation/evidence/device/.driver/req/*.json
  {"label": "02-plus-menu", "command": "t 40 700", "activate": true}
Response files: recreation/evidence/device/.driver/resp/<label>.json  (raw MCP result)

Usage: device_daemon.py [baseSessionName]
"""
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
DRIVER = os.path.join(ROOT, "recreation/evidence/device/.driver")
REQ = os.path.join(DRIVER, "req")
RESP = os.path.join(DRIVER, "resp")
STATE = os.path.join(DRIVER, "state.json")
LOG = os.path.join(DRIVER, "daemon.log")
BUNDLE = "local.sloplang.TraceProbe"
DEVICE = os.environ.get('SIM', '64A86C9F-43BB-4879-97AD-AE2208A7DC11')
sys.path.insert(0, HERE)
from mcp_client import Client  # noqa: E402

state = {}


def log(*parts):
    line = time.strftime("%H:%M:%S ") + " ".join(str(p) for p in parts)
    print(line, flush=True)
    with open(LOG, "a") as fh:
        fh.write(line + "\n")


def write_state(**kw):
    state.update(kw)
    state["updated"] = time.strftime("%Y-%m-%d %H:%M:%S")
    tmp = STATE + ".tmp"
    with open(tmp, "w") as fh:
        json.dump(state, fh, indent=1)
    os.replace(tmp, STATE)


def tool(c, name, args, timeout=180):
    return c.request("tools/call", {"name": name, "arguments": args}, timeout=timeout)


def err_text(res):
    try:
        return json.loads(res["content"][0]["text"]).get("data") or ""
    except Exception:
        return json.dumps(res)[:300]


def stale_key(res):
    txt = err_text(res)
    if "already in use by a different session with key" in txt:
        return txt.split("key '")[1].rsplit("'", 1)[0]
    return None


def acquire(c, base, counter):
    """Try to start a session, clearing stale locks. Returns (key, start_result)."""
    for attempt in range(120):
        for name in (base if counter[0] == 0 else base + " " + str(counter[0]),
                     base + " " + str(counter[0] + 1) if counter[0] else base + " 2"):
            res = tool(c, "DeviceInteractionStartSession",
                       {"deviceIdentifier": DEVICE, "sessionIdentifier": name})
            if not res.get("isError"):
                counter[0] += 1
                return name, res
            txt = err_text(res)
            other = stale_key(res)
            if other:
                log("device locked by", other, "- checking")
                probe = tool(c, "DeviceInteractionSynthesize", {"interactSessionKey": other})
                if probe.get("isError") and "Session not found" in err_text(probe):
                    log("stale lock, ending", other)
                    tool(c, "DeviceInteractionEndSession", {"interactionSessionKey": other})
                else:
                    log("lock is live (or unexpected), waiting")
                    time.sleep(3)
                break
            if "recently used" in txt or "currently in use" in txt:
                log("name reserved:", name, "- trying next")
                counter[0] += 1
                continue
            log("start failed:", txt)
            time.sleep(2)
        time.sleep(2)
    return None, None


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else "Bridge Probe"
    for d in (REQ, RESP):
        os.makedirs(d, exist_ok=True)
    if os.path.exists(os.path.join(DRIVER, "quit.flag")):
        os.remove(os.path.join(DRIVER, "quit.flag"))

    c = Client()
    write_state(pid=os.getpid(), phase="connecting", sessionKey=None)
    counter = [0]
    key, start = acquire(c, base, counter)
    if not key:
        log("could not acquire session")
        return 1
    state["start"] = start
    write_state(sessionKey=key, phase="ready")
    log("READY", key)
    while True:
        if os.path.exists(os.path.join(DRIVER, "quit.flag")):
            log("QUIT requested (session left open)")
            write_state(phase="quit")
            return 0
        names = sorted(n for n in os.listdir(REQ) if n.endswith(".json"))
        if not names:
            time.sleep(0.15)
            continue
        name = names[0]
        path = os.path.join(REQ, name)
        try:
            with open(path) as fh:
                req = json.load(fh)
        except Exception as exc:
            log("BAD REQ", name, exc)
            os.replace(path, path + ".bad")
            continue
        os.replace(path, path + ".taken")
        args = {"interactSessionKey": state["sessionKey"]}
        if req.get("command"):
            args["interactionCommand"] = req["command"]
        if req.get("activate"):
            args["activationBundleId"] = BUNDLE
        write_state(phase="busy:" + req.get("label", name))
        res = tool(c, "DeviceInteractionSynthesize", args)
        if res.get("isError") and "Session not found" in err_text(res):
            log("session lost, re-acquiring")
            key, start = acquire(c, base, counter)
            if key:
                state["start"] = start
                write_state(sessionKey=key)
                args["interactSessionKey"] = key
                log("retry on", key)
                res = tool(c, "DeviceInteractionSynthesize", args)
        resp_path = os.path.join(RESP, req.get("label", name) + ".json")
        tmp = resp_path + ".tmp"
        with open(tmp, "w") as fh:
            json.dump(res, fh, indent=1)
        os.replace(tmp, resp_path)
        write_state(phase="ready", last=req.get("label", name))
        log("DONE", req.get("label", name), "err" if res.get("isError") else "ok")
    c.close()


if __name__ == "__main__":
    raise SystemExit(main())
