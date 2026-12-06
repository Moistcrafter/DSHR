#!/usr/bin/env python3
"""Minimal MCP stdio client for Xcode's mcpbridge.

Usage: mcp_client.py tools
       mcp_client.py call <tool> '<json>'
       mcp_client.py raw '<json>'
"""
import json
import subprocess
import sys
import threading
import time

BRIDGE = ["xcrun", "mcpbridge"]


class Client:
    def __init__(self):
        self.p = subprocess.Popen(BRIDGE, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE, bufsize=0)
        self.next_id = 1
        self.responses = {}
        self.lock = threading.Condition()
        self.stderr = []
        threading.Thread(target=self._reader, daemon=True).start()
        threading.Thread(target=self._err_reader, daemon=True).start()
        self.request("initialize", {
            "protocolVersion": "2024-11-05",
            "capabilities": {},
            "clientInfo": {"name": "dsh-recovery", "version": "1.0"},
        })
        self.notify("notifications/initialized", {})

    def _reader(self):
        for line in self.p.stdout:
            line = line.strip()
            if not line:
                continue
            try:
                msg = json.loads(line)
            except Exception:
                continue
            if "id" in msg:
                with self.lock:
                    self.responses[msg["id"]] = msg
                    self.lock.notify_all()

    def _err_reader(self):
        for line in self.p.stderr:
            self.stderr.append(line.decode(errors="replace"))

    def _send(self, obj):
        data = (json.dumps(obj) + "\n").encode()
        self.p.stdin.write(data)
        self.p.stdin.flush()

    def request(self, method, params, timeout=30):
        self.next_id += 1
        rid = self.next_id
        self._send({"jsonrpc": "2.0", "id": rid, "method": method, "params": params})
        deadline = time.time() + timeout
        with self.lock:
            while rid not in self.responses:
                remaining = deadline - time.time()
                if remaining <= 0:
                    raise TimeoutError("no response for " + method)
                self.lock.wait(remaining)
            msg = self.responses.pop(rid)
        if "error" in msg:
            raise RuntimeError(json.dumps(msg["error"]))
        return msg.get("result", msg)

    def notify(self, method, params):
        self._send({"jsonrpc": "2.0", "method": method, "params": params})

    def close(self):
        try:
            self.p.stdin.close()
        except Exception:
            pass
        self.p.terminate()


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    c = Client()
    try:
        if sys.argv[1] == "tools":
            result = c.request("tools/list", {})
            for tool in result.get("tools", []):
                print(tool.get("name"), "-", (tool.get("description") or "").split("\n")[0][:120])
        elif sys.argv[1] == "call":
            name = sys.argv[2]
            args = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
            result = c.request("tools/call", {"name": name, "arguments": args}, timeout=120)
            print(json.dumps(result, indent=2)[:20000])
        elif sys.argv[1] == "synth":
            session = sys.argv[2]
            command = sys.argv[3] if len(sys.argv) > 3 else ""
            outdir = sys.argv[4]
            bundle = sys.argv[5] if len(sys.argv) > 5 else None
            args = {"interactSessionKey": session}
            if command:
                args["interactionCommand"] = command
            if bundle:
                args["activationBundleId"] = bundle
            result = c.request("tools/call", {"name": "DeviceInteractionSynthesize", "arguments": args}, timeout=120)
            import os, shutil
            os.makedirs(outdir, exist_ok=True)
            meta = result.get("structuredContent", {})
            with open(os.path.join(outdir, "response.json"), "w") as fh:
                json.dump(result, fh, indent=1)
            for key, suffix in (("hierarchyPath", "hierarchy.txt"), ("logsPath", "logs.txt"),
                                ("screenshotPath", "screenshot.png")):
                src = meta.get(key)
                if src and os.path.exists(src):
                    shutil.copy(src, os.path.join(outdir, suffix))
            with open(os.path.join(outdir, "state.txt"), "w") as fh:
                fh.write(str(meta.get("applicationState", "unknown")) + "\n")
            print("state", meta.get("applicationState", "unknown"), "->", outdir)
        elif sys.argv[1] == "call-save":
            name = sys.argv[2]
            args = json.loads(sys.argv[3]) if len(sys.argv) > 3 else {}
            outdir = sys.argv[4]
            result = c.request("tools/call", {"name": name, "arguments": args}, timeout=120)
            import os, base64
            os.makedirs(outdir, exist_ok=True)
            with open(os.path.join(outdir, "response.json"), "w") as fh:
                json.dump(result, fh, indent=1)
            texts, images = [], 0
            for item in result.get("content", []):
                if item.get("type") == "text":
                    texts.append(item.get("text", ""))
                elif item.get("type") == "image" and item.get("data"):
                    images += 1
                    with open(os.path.join(outdir, "image-%02d.png" % images), "wb") as fh:
                        fh.write(base64.b64decode(item["data"]))
            if texts:
                with open(os.path.join(outdir, "hierarchy.txt"), "w") as fh:
                    fh.write("\n".join(texts))
            print("saved", outdir, "texts", len(texts), "images", images)
        elif sys.argv[1] == "raw":
            print(json.dumps(c.request(sys.argv[2], json.loads(sys.argv[3])), indent=2))
        else:
            print(__doc__)
            return 2
    except Exception as exc:
        print("ERROR:", exc)
        for line in c.stderr[-10:]:
            print("STDERR:", line)
        return 1
    finally:
        c.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
