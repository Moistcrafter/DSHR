import os, sys
BASE = sys.argv[1]
jobs = [l.rstrip("\n").split("\t") for l in open(os.path.join(BASE, "json-raw/chatkit-jobs.tsv"))]
present = set()
for root, dirs, files in os.walk(os.path.join(BASE, "images")):
    for f in files:
        p = os.path.join(root, f)
        present.add(os.path.relpath(p, os.path.join(BASE, "images")))
missing = [j for j in jobs[:700] if j[8] not in present]
print("present:", len(present), "missing in first 700:", len(missing))
for m in missing[:6]:
    print(m)
