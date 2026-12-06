p = "tools/build_manifest.py"
s = open(p).read()
old = '        return tail[4:8] == b"IEND", w, h'
new = '        return tail[0:4] == b"IEND", w, h'
assert old in s
s = s.replace(old, new)
open(p, "w").write(s)
print("patched check_png")
