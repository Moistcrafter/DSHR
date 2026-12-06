#!/usr/bin/env python3
"""Probe a DeviceInteractionSynthesize call and print its structure."""
import json
import sys
sys.path.insert(0, "/Users/user/Documents/ChatGPT/sloplang/recreation/lldb")
from mcp_client import Client


def summarize(node, depth=0, maxdepth=4):
    pad = "  " * depth
    if isinstance(node, dict):
        print(pad + "{")
        for k, v in node.items():
            if isinstance(v, (dict, list)):
                print(pad + "  " + k + ":")
                if depth < maxdepth:
                    summarize(v, depth + 2, maxdepth)
                else:
                    print(pad + "    <" + type(v).__name__ + " len " + str(len(v)) + ">")
            elif isinstance(v, str):
                print(pad + "  " + k + ": str len " + str(len(v)) + " :: " + v[:200].replace("\n", "\\n"))
            else:
                print(pad + "  " + k + ": " + repr(v))
        print(pad + "}")
    elif isinstance(node, list):
        print(pad + "[list len " + str(len(node)) + "]")
        for i, v in enumerate(node[:5]):
            print(pad + "  [" + str(i) + "]")
            if depth < maxdepth:
                summarize(v, depth + 2, maxdepth)
    else:
        print(pad + repr(node))


def main():
    c = Client()
    try:
        args = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
        result = c.request("tools/call", {"name": sys.argv[1], "arguments": args}, timeout=180)
        summarize(result, 0, 6)
    finally:
        c.close()


if __name__ == "__main__":
    main()
