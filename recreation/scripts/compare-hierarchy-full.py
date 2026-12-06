#!/usr/bin/env python3
"""Node-by-node AX hierarchy comparison for reference vs reconstruction.

Usage: compare-hierarchy-full.py <reference.txt> <reconstruction.txt> [out.txt]
"""
import re
import sys
from collections import Counter

NODE = re.compile(r"^(\s*)([A-Za-z][A-Za-z0-9]+), \{\{([-0-9.]+), ([-0-9.]+)\}, \{([-0-9.]+), ([-0-9.]+)\}\}")
IDENT = re.compile(r"identifier: '([^']*)'")
LABEL = re.compile(r"label: '((?:[^'\\]|\\.)*)'")
VALUE = re.compile(r"value: ((?:[^,\n]|, )+?)(?:, hitPoint|$)")


def parse(path):
    nodes = []
    with open(path, errors="replace") as fh:
        for line in fh:
            m = NODE.search(line)
            if not m:
                continue
            depth = len(m.group(1)) // 4
            cls = m.group(2)
            frame = tuple(round(float(x), 1) for x in m.group(3, 4, 5, 6))
            ident = IDENT.search(line)
            label = LABEL.search(line)
            value = VALUE.search(line)
            nodes.append({
                "depth": depth,
                "class": cls,
                "frame": frame,
                "identifier": ident.group(1) if ident else "",
                "label": label.group(1)[:80] if label else "",
                "value": (value.group(1).strip()[:80] if value else ""),
                "line": line.rstrip(),
            })
    return nodes


def structural(node):
    return (node["class"], node["frame"], node["identifier"])


def main():
    ref_path, app_path = sys.argv[1], sys.argv[2]
    out_path = sys.argv[3] if len(sys.argv) > 3 else None
    ref = parse(ref_path)
    app = parse(app_path)
    ref_struct = Counter(structural(n) for n in ref)
    app_struct = Counter(structural(n) for n in app)
    common = ref_struct & app_struct
    ref_only = list((ref_struct - app_struct).elements())
    app_only = list((app_struct - ref_struct).elements())
    exact = sum(common.values())

    ref_ids = {n["identifier"]: n for n in ref if n["identifier"]}
    app_ids = {n["identifier"]: n for n in app if n["identifier"]}
    ids_common = set(ref_ids) & set(app_ids)
    ids_ref_only = sorted(set(ref_ids) - set(app_ids))
    ids_app_only = sorted(set(app_ids) - set(ref_ids))
    id_frame_deltas = []
    for name in sorted(ids_common):
        rf, af = ref_ids[name]["frame"], app_ids[name]["frame"]
        delta = tuple(round(a - r, 1) for a, r in zip(af, rf))
        id_frame_deltas.append((name, rf, af, delta))

    lines = []
    lines.append("REFERENCE: %s" % ref_path)
    lines.append("RECONSTRUCTION: %s" % app_path)
    lines.append("")
    lines.append("NODE COUNTS: ref=%d app=%d" % (len(ref), len(app)))
    lines.append("EXACT STRUCTURAL NODES (class+frame+identifier multiset): %d" % exact)
    lines.append("PARITY: %.1f%% of reference nodes" % (100.0 * exact / max(1, len(ref))))
    lines.append("REF-ONLY: %d" % len(ref_only))
    lines.append("APP-ONLY: %d" % len(app_only))
    lines.append("")
    lines.append("IDENTIFIERS: ref=%d app=%d common=%d" % (len(ref_ids), len(app_ids), len(ids_common)))
    lines.append("REF-ONLY IDS: %s" % ids_ref_only)
    lines.append("APP-ONLY IDS: %s" % ids_app_only)
    for name, rf, af, delta in id_frame_deltas:
        state = "EXACT" if delta == (0.0, 0.0, 0.0, 0.0) else "DELTA"
        lines.append("  %-24s %-5s ref=%s app=%s delta=%s" % (name, state, rf, af, delta))
    lines.append("")
    ref_cls = Counter(n["class"] for n in ref)
    app_cls = Counter(n["class"] for n in app)
    lines.append("CLASS COUNTS")
    for cls in sorted(set(ref_cls) | set(app_cls)):
        lines.append("  %-24s ref=%d app=%d" % (cls, ref_cls.get(cls, 0), app_cls.get(cls, 0)))
    lines.append("")
    lines.append("DEPTH COUNTS")
    ref_depth = Counter(n["depth"] for n in ref)
    app_depth = Counter(n["depth"] for n in app)
    for depth in sorted(set(ref_depth) | set(app_depth)):
        lines.append("  depth %-2d ref=%d app=%d" % (depth, ref_depth.get(depth, 0), app_depth.get(depth, 0)))
    lines.append("")
    lines.append("REF-ONLY STRUCTURAL NODES (first 60)")
    for item in ref_only[:60]:
        lines.append("  %s %s id=%r" % (item[0], item[1], item[2]))
    lines.append("")
    lines.append("APP-ONLY STRUCTURAL NODES (first 60)")
    for item in app_only[:60]:
        lines.append("  %s %s id=%r" % (item[0], item[1], item[2]))
    text = "\n".join(lines) + "\n"
    print(text)
    if out_path:
        with open(out_path, "w") as fh:
            fh.write(text)


if __name__ == "__main__":
    main()
