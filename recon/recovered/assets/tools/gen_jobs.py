import json, collections, os, sys

OUT = sys.argv[1]

def san(s):
    out = []
    for ch in s:
        if ch.isalnum() or ch in "-_.":
            out.append(ch)
        elif ch in "/ ":
            out.append("__")
        else:
            out.append("-")
    return "".join(out)[:140]

def jobs_for(carjson, cat_name, skip_packed=False):
    d = json.load(open(carjson))[1:]
    jobs = []
    seq = 0
    used = set()
    for r in d:
        t = r.get("AssetType")
        if t not in ("Image", "PackedImage", "Vector", "Vector Glyph"):
            continue
        name = r.get("Name") or ""
        scale = r.get("Scale")
        if scale is None:
            scale = 1
        gamut = 1 if r.get("DisplayGamut") == "P3" else 0
        appear = r.get("Appearance") or ""
        idiom = r.get("Idiom") or "universal"
        w = r.get("PixelWidth") or r.get("Width") or ""
        h = r.get("PixelHeight") or r.get("Height") or ""
        base = san(name)
        parts = [base, "s%d" % int(scale)]
        if gamut:
            parts.append("gP3")
        if appear:
            parts.append(appear.replace("UIAppearance", "app"))
        rel = "/".join(parts) + ".png"
        n = 2
        while rel in used:
            rel = "/".join(parts) + "-dup%d" % n + ".png"
            n += 1
        used.add(rel)
        jobs.append((seq, name, int(scale), gamut, appear, idiom, w, h, rel))
        seq += 1
    with open(os.path.join(os.path.dirname(carjson), "%s-jobs.tsv" % cat_name), "w") as f:
        for j in jobs:
            f.write("\t".join(str(x) for x in j) + "\n")
    print(cat_name, "jobs:", len(jobs))
    return jobs

ck = jobs_for(os.path.join(OUT, "json-raw/chatkit-assetutil.json"), "chatkit")
ms = jobs_for(os.path.join(OUT, "json-raw/messages-assetutil.json"), "messages")
print("ck sample first:", ck[0])
print("ck sample last:", ck[-1])
print("ck gamut dist:", collections.Counter(j[3] for j in ck))
print("ms sample first:", ms[0])
