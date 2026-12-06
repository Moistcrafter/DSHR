import json, os, sys, collections
BASE = sys.argv[1]
d = json.load(open(os.path.join(BASE, "json-raw/chatkit-assetutil.json")))[1:]
recs = {}
seq = 0
for r in d:
    if r.get("AssetType") in ("Image", "PackedImage", "Vector", "Vector Glyph"):
        recs[seq] = r
        seq += 1
bytype = collections.Counter()
mismatch = collections.Counter()
examples = []
for line in open(os.path.join(BASE, "json-raw/chatkit-retry-results.tsv")):
    f = line.rstrip("\n").split("\t")
    if len(f) < 9:
        continue
    s = int(f[0])
    r = recs.get(s, {})
    t = r.get("AssetType", "?")
    bytype[t] += 1
    ok = f[8] == "OK"
    if ok:
        try:
            aw, ah = int(f[9]), int(f[10])
        except Exception:
            aw = ah = -1
        ew = int(f[6]) if f[6] else 0
        eh = int(f[7]) if f[7] else 0
        if ew and eh and (aw != ew or ah != eh):
            mismatch[t] += 1
            if len(examples) < 12:
                examples.append((s, t, r.get("Name"), f[2], ew, eh, aw, ah))
print("retry rows by type:", dict(bytype))
print("dimension mismatches by type:", dict(mismatch))
for e in examples:
    print("  mismatch:", e)
