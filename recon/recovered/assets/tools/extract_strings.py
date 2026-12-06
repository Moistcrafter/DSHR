import os, subprocess, json, sys, collections

ROOT = sys.argv[1]
car = sys.argv[2]
outfile = sys.argv[3]
fails = []
rows = []
per_locale = collections.Counter()
per_file = collections.Counter()
for lproj in sorted(os.listdir(ROOT)):
    if not lproj.endswith(".lproj"):
        continue
    d = os.path.join(ROOT, lproj)
    if not os.path.isdir(d):
        continue
    for fn in sorted(os.listdir(d)):
        p = os.path.join(d, fn)
        if not os.path.isfile(p):
            continue
        if not (fn.endswith(".strings") or fn.endswith(".stringsdict")):
            continue
        try:
            out = subprocess.run(["/usr/bin/plutil", "-convert", "json", "-o", "-", p], capture_output=True)
            if out.returncode != 0:
                raise RuntimeError(out.stderr.decode("utf-8", "replace").strip()[:200])
            data = json.loads(out.stdout)
        except Exception as e:
            fails.append((lproj, fn, str(e)))
            continue
        if not isinstance(data, dict):
            fails.append((lproj, fn, "root is not dict"))
            continue
        kind = "stringsdict" if fn.endswith(".stringsdict") else "strings"
        loc = lproj[: -len(".lproj")]
        for k, v in data.items():
            if isinstance(v, str):
                val = v
            else:
                val = json.dumps(v, ensure_ascii=False, sort_keys=True)
            esc = lambda s: s.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n").replace("\r", "\\r")
            rows.append((car, fn, loc, esc(k), esc(val), kind))
            per_locale[loc] += 1
            per_file[fn] += 1

with open(outfile, "w") as f:
    f.write("car\tfile\tlocale\tkey\tvalue\tkind\n")
    for r in rows:
        f.write("\t".join(r) + "\n")

print("car:", car, "rows:", len(rows), "locales:", len(per_locale), "files:", len(per_file))
print("top files:", per_file.most_common(8))
print("failures:", len(fails))
for x in fails[:12]:
    print("  FAIL", x)
with open(outfile + ".failures.tsv", "w") as f:
    for lproj, fn, err in fails:
        f.write("%s\t%s\t%s\n" % (lproj, fn, err.replace("\n", " ")[:300]))
