import json, os, sys, collections
BASE = sys.argv[1]
d = json.load(open(os.path.join(BASE, "json-raw/chatkit-assetutil.json")))[1:]
recs = {}
seq = 0
for r in d:
    t = r.get("AssetType")
    if t not in ("Image", "PackedImage", "Vector", "Vector Glyph"):
        continue
    recs[seq] = r
    seq += 1
nil = collections.Counter()
okn = collections.Counter()
names_nil = collections.Counter()
for line in open(os.path.join(BASE, "json-raw/chatkit-export-results.tsv")):
    f = line.rstrip("\n").split("\t")
    if len(f) < 9:
        continue
    s = int(f[0])
    r = recs.get(s, {})
    t = r.get("AssetType", "?")
    if f[8] == "NIL":
        nil[t] += 1
        if t != "PackedImage":
            names_nil[r.get("Name")] += 1
    else:
        okn[t] += 1
print("OK by type:", dict(okn))
print("NIL by type:", dict(nil))
print("non-packed NIL names:", names_nil.most_common(25))
print("total non-packed NIL:", sum(names_nil.values()))
