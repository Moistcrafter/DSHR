import sys, os
BASE = sys.argv[1]
jobs = [l.rstrip("\n").split("\t") for l in open(os.path.join(BASE, "json-raw/chatkit-jobs.tsv"))]
have = {}
for line in open(os.path.join(BASE, "json-raw/chatkit-export-results.tsv")):
    f = line.rstrip("\n").split("\t")
    if len(f) >= 9 and f[0].isdigit():
        have[int(f[0])] = f[8]
want = set(s for s, st in have.items() if st != "OK")
want |= set(range(len(jobs))) - set(have)
with open(os.path.join(BASE, "json-raw/chatkit-retry-jobs.tsv"), "w") as out:
    for s in sorted(want):
        out.write("\t".join(jobs[s]) + "\n")
print("retry jobs:", len(want))
