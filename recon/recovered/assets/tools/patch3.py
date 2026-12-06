p = "tools/exporter3.m"
s = open(p).read()
old = "                CGImageRef cg = ((CGGetter)objc_msgSend)(named, @selector(image));"
new = "                CGImageRef cg0 = ((CGGetter)objc_msgSend)(named, @selector(image));\n                CGImageRef cg = cg0 ? (CGImageRef)CFRetain(cg0) : NULL;"
assert old in s, "anchor missing"
s = s.replace(old, new)
open(p, "w").write(s)
print("patched")
