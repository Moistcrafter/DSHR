#!/usr/bin/env python3
"""Sample dominant colors from reconstruction screenshots.

Usage: sample-colors.py <evidence-root>
"""
import os
import sys
from collections import Counter
from PIL import Image

SAMPLES = [
    ("outgoing bubble (blue)", "device-recreation/84-send-animation/122-bubble-landed.png", (700, 900, 1160, 1500)),
    ("typing bubble (gray)", "device-recreation/131-typing-reload/screenshot.png", (10, 160, 120, 210)),
    ("photo bubble (green gradient)", "device-recreation/115-collage-send/screenshot.png", (130, 160, 386, 500)),
    ("entry bar", "device-recreation/139-retraction4/screenshot.png", (80, 800, 380, 850)),
    ("background", "device-recreation/139-retraction4/screenshot.png", (200, 400, 380, 600)),
]


def dominant(image, box, min_count=20):
    crop = image.crop(box).convert("RGB")
    counter = Counter(crop.getdata())
    return [color for color, count in counter.most_common(6) if count >= min_count][:4]


def main():
    root = sys.argv[1]
    lines = []
    for label, rel, box in SAMPLES:
        path = os.path.join(root, rel)
        if not os.path.exists(path):
            lines.append("%s: MISSING %s" % (label, path))
            continue
        image = Image.open(path)
        colors = dominant(image, box)
        lines.append("%s: %s" % (label, colors))
    text = "\n".join(lines) + "\n"
    print(text)
    out = os.path.join(root, "comparison/colors.txt")
    with open(out, "w") as fh:
        fh.write(text)


if __name__ == "__main__":
    main()
