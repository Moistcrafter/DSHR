import json, os, sys, hashlib, struct, collections

BASE = sys.argv[1]
carjson = sys.argv[2]
jobsfile = sys.argv[3]
pass1 = sys.argv[4]
retry = sys.argv[5]
imgdir = sys.argv[6]
outfile = sys.argv[7]

d = json.load(open(os.path.join(BASE, carjson)))[1:]
recs = {}
seq = 0
for r in d:
    if r.get("AssetType") in ("Image", "PackedImage", "Vector", "Vector Glyph"):
        recs[seq] = r
        seq += 1
jobs = [l.rstrip("\n").split("\t") for l in open(os.path.join(BASE, jobsfile))]

def load_res(path):
    m = {}
    p = os.path.join(BASE, path)
    if not os.path.exists(p):
        return m
    for line in open(p):
        f = line.rstrip("\n").split("\t")
        if len(f) >= 9 and f[0].isdigit():
            m[int(f[0])] = f
    return m

p1 = load_res(pass1)
rt = load_res(retry)

def check_png(path):
    try:
        with open(path, "rb") as f:
            head = f.read(33)
            if head[:8] != b"\x89PNG\r\n\x1a\n":
                return False, 0, 0
            w, h = struct.unpack(">II", head[16:24])
        with open(path, "rb") as f:
            f.seek(-8, 2)
            tail = f.read(8)
        return tail[0:4] == b"IEND", w, h
    except Exception:
        return False, 0, 0

rows = []
status_counts = collections.Counter()
type_counts = collections.Counter()
digests = collections.Counter()
badfiles = []
missing = []
for j in jobs:
    s = int(j[0])
    row = rt.get(s) or p1.get(s)
    r = recs.get(s, {})
    atype = r.get("AssetType", "")
    if not row:
        missing.append(s)
        continue
    status = row[8]
    status_counts[status] += 1
    type_counts[atype] += 1
    f = os.path.join(BASE, imgdir, row[13]) if len(row) > 13 and row[13] else ""
    size = os.path.getsize(f) if f and os.path.exists(f) else 0
    sha = ""
    png_ok = ""
    iw = ih = ""
    if f and size:
        h = hashlib.sha1()
        with open(f, "rb") as fh:
            for chunk in iter(lambda: fh.read(1 << 20), b""):
                h.update(chunk)
        sha = h.hexdigest()
        digests[sha] += 1
        ok, iw, ih = check_png(f)
        png_ok = "1" if ok else "0"
        if not ok:
            badfiles.append(f)
    rows.append([
        str(s), j[1], j[2], j[3], j[4], j[5], j[6], j[7], status,
        row[9] if len(row) > 9 else "", row[10] if len(row) > 10 else "",
        row[13] if len(row) > 13 else "", str(size), sha, png_ok, str(iw), str(ih),
        atype,
        r.get("RenditionName", ""), r.get("Encoding", ""), r.get("Compression", ""),
        r.get("Colorspace", ""), r.get("ColorModel", ""), r.get("Template Mode", ""),
        str(r.get("Opaque", "")), str(r.get("NameIdentifier", "")),
        r.get("SHA1Digest", ""), str(r.get("SizeOnDisk", "")),
    ])

hdr = ["seq", "name", "scale", "gamut", "appearance", "idiom", "exp_w", "exp_h", "status",
       "actual_w", "actual_h", "file", "bytes", "sha1", "png_ok", "ihdr_w", "ihdr_h",
       "asset_type", "rendition_name", "encoding", "compression", "colorspace", "color_model",
       "template_mode", "opaque", "name_identifier", "stored_sha1", "stored_bytes"]
with open(os.path.join(BASE, outfile), "w") as fh:
    fh.write("\t".join(hdr) + "\n")
    for r in rows:
        fh.write("\t".join(str(x) for x in r) + "\n")

print("jobs:", len(jobs), "rows written:", len(rows), "missing:", len(missing))
print("statuses:", dict(status_counts))
print("by asset type:", dict(type_counts))
print("unique sha1:", len(digests), "duplicate renditions:", sum(c - 1 for c in digests.values() if c > 1))
print("bad PNGs:", len(badfiles))
for b in badfiles[:10]:
    print("  BAD", b)
