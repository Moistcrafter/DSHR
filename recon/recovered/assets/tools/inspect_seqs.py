import json, sys, os
BASE = sys.argv[1]
d = json.load(open(os.path.join(BASE, "json-raw/chatkit-assetutil.json")))[1:]
jobs = [l.rstrip("\n").split("\t") for l in open(os.path.join(BASE, "json-raw/chatkit-reexport.tsv"))]
seqs = {int(j[0]) for j in jobs}
# rebuild seq->record mapping exactly as generator did
seq = 0
for r in d:
    t = r.get("AssetType")
    if t not in ("Image", "PackedImage", "Vector", "Vector Glyph"):
        continue
    if seq in seqs:
        print(seq, "|", t, "|", r.get("Name"), "| idiom", r.get("Idiom"), "| scale", r.get("Scale"), "| gamut", r.get("DisplayGamut"), "| appear", r.get("Appearance"), "| wh", r.get("PixelWidth"), r.get("PixelHeight"), r.get("Width"), r.get("Height"), "| dims", r.get("Dimension1"), r.get("Dimension2"), "| enc", r.get("Encoding"), "| comp", r.get("Compression"))
    seq += 1
print("--- all Vector Glyph records ---")
for r in d:
    if r.get("AssetType") == "Vector Glyph":
        print(r.get("Name"), r.get("Idiom"), r.get("Scale"), r.get("Appearance"), r.get("Width"), r.get("Height"), r.get("NameIdentifier"))
print("--- Vector sample names ---")
v = [r for r in d if r.get("AssetType") == "Vector"]
print(len(v), [r.get("Name") for r in v[:10]])
