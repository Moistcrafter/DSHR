import json, os, sys, collections
BASE = sys.argv[1]
for car, f in (("ChatKit", "json-raw/chatkit-assetutil.json"), ("MobileSMS", "json-raw/messages-assetutil.json")):
    d = json.load(open(os.path.join(BASE, f)))[1:]
    cols = [r for r in d if r.get("AssetType") == "Color"]
    print("#####", car, "color records:", len(cols), "unique names:", len(set(r["Name"] for r in cols)))
    print("  colorspaces:", collections.Counter(r.get("Colorspace") for r in cols))
    print("  components len:", collections.Counter(len(r.get("Color components", [])) for r in cols))
    print("  appearances:", collections.Counter(r.get("Appearance", "Any") for r in cols))
    print("  idioms:", collections.Counter(r.get("Idiom") for r in cols))
    print("  gamut key:", sum(1 for r in cols if "DisplayGamut" in r))
    print("  scale values:", collections.Counter(r.get("Scale") for r in cols))
    imgs = collections.Counter(r["Name"] for r in d if r.get("AssetType") in ("Image", "PackedImage", "Vector", "Vector Glyph"))
    overlap = sorted(set(r["Name"] for r in cols) & set(imgs))
    print("  color names that ALSO have image renditions:", len(overlap), overlap[:8])
    print("  sample:", {k: cols[0].get(k) for k in ("Name", "NameIdentifier", "Colorspace", "Color components", "Idiom", "Scale", "State", "SizeOnDisk")})
