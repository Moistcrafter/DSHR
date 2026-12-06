#!/usr/bin/env python3
"""Compare the recovered UIKit composer subtree and the matching AX menu capture."""
import re
from collections import Counter
from difflib import unified_diff
from pathlib import Path

here = Path(__file__).resolve().parent
repo = here.parent.parent
reference = repo / "recon/reference/capture"
native_node = re.compile(r"^(?P<indent>(?:\s*\|)+)\s*<+([\w.$]+):\s+0x")
frame = re.compile(r"frame = \(([-\d.]+) ([-\d.]+); ([-\d.]+) ([-\d.]+)\)")
custom_frame = re.compile(r"frame: \{\{([-\d.]+), ([-\d.]+)\}, \{([-\d.]+), ([-\d.]+)\}\}")
ax_node = re.compile(r"^(\s*)(\w+)(?: \(Main\))?, (?:0x[\da-f]+, )?\{\{([-\d.]+), ([-\d.]+)\}, \{([-\d.]+), ([-\d.]+)\}\}")
identity = re.compile(r"(?:identifier|label|placeholderValue): '[^']*'")
core = {
    "CKMessageEntryViewContainerView", "CKMessageEntryView", "CKMessageEntryViewButtonContainerView",
    "CKGlassSendMenuButton", "CKMessageEntryClipView", "CKMessageEntryContentView",
    "CKMessageEntryRichTextView", "CKGlassSendButton",
}

def read_uikit(path):
    rows = []
    root = None
    for line in path.read_text().splitlines():
        match = native_node.search(line)
        if not match:
            continue
        depth = match.group("indent").count("|")
        name = match[2].removeprefix("ChatKit.").removeprefix("ComposerToolbar.")
        if root is None:
            if name != "CKMessageEntryViewContainerView":
                continue
            root = depth
        elif depth <= root:
            break
        geometry = frame.search(line) or custom_frame.search(line)
        coords = tuple(round(float(v), 3) for v in geometry.groups()) if geometry else None
        symbol = re.search(r'image = <UIImage:[^>]+symbol "(.*?)"', line)
        if symbol:
            name += "/" + symbol[1]
        rows.append((depth - root, name, coords))
    return rows

def read_ax(path, root):
    rows = []
    base = None
    parents = []
    for line in path.read_text().splitlines():
        match = ax_node.match(line)
        if not match:
            continue
        level = len(match[1])
        kind = match[2]
        if base is None:
            if root != kind and f"identifier: '{root}'" not in line:
                continue
            base = level
        elif level <= base:
            break
        while parents and parents[-1][0] >= level:
            parents.pop()
        info = ", ".join(identity.findall(line))
        parents.append((level, kind))
        rows.append((len(parents) - 1, kind, tuple(map(float, match.groups()[2:])), info))
    return rows

def compare(label, original, candidate):
    print(f"\n## {label}")
    print(f"Reference nodes = {len(original)}, app nodes = {len(candidate)}")
    print(f"Matching entries = {sum((Counter(original) & Counter(candidate)).values())}")
    for line in unified_diff([str(x) for x in original], [str(x) for x in candidate],
                             fromfile="reference", tofile="composer", lineterm=""):
        print(line)
    return bool(original) and original == candidate

original = read_uikit(reference / "hierarchy-scenario.txt")
candidate = read_uikit(here / "empty.txt")
# UIKit prints some fractional frames to only six significant digits.
# Round both sides to 0.001 pt before checking the eight classes and two SF Symbols.
core_matches = compare("UIKit composer core and symbols", [row for row in original if row[1] in core or row[1] in {"UIImageView/plus", "UIImageView/arrow.up"}],
        [row for row in candidate if row[1] in core or row[1] in {"UIImageView/plus", "UIImageView/arrow.up"}])
compare("Full UIKit composer subtree", original, candidate)
settled_matches = compare("Settled empty UIKit composer subtree",
                          (here / "settled-empty-reference.txt").read_text().splitlines(),
                          (here / "settled-empty-demo.txt").read_text().splitlines())
typed_uikit_matches = compare("Settled typed UIKit composer subtree",
                              (here / "settled-typed-reference.txt").read_text().splitlines(),
                              (here / "settled-typed-demo.txt").read_text().splitlines())
multiline_matches = compare("Multiline UIKit composer subtree after layout",
        (here / "settled-multiline-reference.txt").read_text().splitlines(),
        (here / "settled-multiline-demo.txt").read_text().splitlines())
typed_ax_matches = compare("Typed composer accessibility", read_ax(here / "paired-typed-ax-reference.txt", "MessageEntryView"),
        read_ax(here / "paired-typed-ax-demo.txt", "MessageEntryView"))
menu_matches = compare("Balloon menu accessibility", read_ax(repo / "recreation/evidence/runtime/xcode-device/messages-plus-menu.hierarchy.txt", "Popover"),
        read_ax(here / "menu-accessibility.txt", "Popover"))

raise SystemExit(0 if all((core_matches, menu_matches, settled_matches, typed_uikit_matches,
                           multiline_matches, typed_ax_matches)) else 1)
