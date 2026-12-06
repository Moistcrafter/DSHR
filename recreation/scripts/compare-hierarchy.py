#!/usr/bin/env python3
"""Compare two AX hierarchy dumps for structural parity.

Usage: compare-hierarchy.py <reference.txt> <reconstruction.txt> [out.txt]
"""
import re
import sys

IDENT = re.compile(r"identifier: '([^']+)'")
FRAME = re.compile(r"\{\{([-0-9.]+), ([-0-9.]+)\}, \{([-0-9.]+), ([-0-9.]+)\}\}")
CLASS = re.compile(r"^\s*([A-Z][A-Za-z0-9]+), ")
APP = re.compile(r"Application, pid: (\d+)")


def parse(path):
    ids, classes, rows = {}, {}, []
    with open(path, errors="replace") as fh:
        for line in fh:
            cm = CLASS.search(line)
            if cm:
                classes[cm.group(1)] = classes.get(cm.group(1), 0) + 1
            im = IDENT.search(line)
            fm = FRAME.search(line)
            if im and fm:
                ids[im.group(1)] = tuple(float(x) for x in fm.groups())
            if im or cm:
                rows.append(line.rstrip())
    return ids, classes, rows


def main():
    ref_path, app_path = sys.argv[1], sys.argv[2]
    out_path = sys.argv[3] if len(sys.argv) > 3 else None
    ref_ids, ref_classes, ref_rows = parse(ref_path)
    app_ids, app_classes, app_rows = parse(app_path)

    key = ["CKChat", "ConversationTitle", "BackButton", "MessageEntryView",
           "entryView", "TranscriptCollectionView", "messageBodyField",
           "SystemInputAssistantView", "CenterPageView"]
    lines = []
    lines.append("REFERENCE: %s" % ref_path)
    lines.append("RECONSTRUCTION: %s" % app_path)
    lines.append("")
    lines.append("KEY IDENTIFIERS")
    for name in key:
        r = ref_ids.get(name)
        a = app_ids.get(name)
        state = "MATCH" if r and a else ("REF ONLY" if r else ("APP ONLY" if a else "ABSENT"))
        lines.append("  %-26s %-10s ref=%s app=%s" % (name, state, r, a))
    lines.append("")
    lines.append("IDENTIFIER PARITY: ref=%d app=%d common=%d" % (
        len(ref_ids), len(app_ids), len(set(ref_ids) & set(app_ids))))
    lines.append("  ref-only: %s" % sorted(set(ref_ids) - set(app_ids)))
    lines.append("  app-only: %s" % sorted(set(app_ids) - set(ref_ids)))
    lines.append("")
    lines.append("CLASS COUNTS")
    for name in sorted(set(ref_classes) | set(app_classes)):
        if name in ("Other", "Window", "Application"):
            continue
        lines.append("  %-28s ref=%d app=%d" % (name, ref_classes.get(name, 0), app_classes.get(name, 0)))
    lines.append("")
    entry_name = "MessageEntryView" if "MessageEntryView" in app_ids else "entryView"
    if entry_name in ref_ids and entry_name in app_ids:
        ref_frame = ref_ids[entry_name]
        app_frame = app_ids[entry_name]
        diff = tuple(round(a - r, 1) for a, r in zip(app_frame, ref_frame))
        lines.append("ENTRY VIEW FRAME: ref=%s app=%s delta=%s" % (ref_frame, app_frame, diff))
        lines.append("ENTRY VIEW SIZE MATCH: %s" % ("YES" if ref_frame[2:] == app_frame[2:] else "NO"))
    text = "\n".join(lines) + "\n"
    print(text)
    if out_path:
        with open(out_path, "w") as fh:
            fh.write(text)


if __name__ == "__main__":
    main()
