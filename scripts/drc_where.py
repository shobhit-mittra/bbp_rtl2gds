#!/usr/bin/env python3
# Bins DRC markers by where they sit relative to the SRAM macro.
#   python3 drc_where.py <report>   (KLayout .lyrdb/.xml, or Magic .rpt)
# SRAM footprint in top-level coords: [10,10] S, LEF size 689.9 x 666.1 um
import sys, re
import xml.etree.ElementTree as ET
from collections import Counter

X0, Y0, X1, Y1 = 10.0, 10.0, 699.9, 676.1
EDGE = 20.0   # ring + PDN stitch zone, um from the macro boundary

def where(xs, ys):
    xa, xb, ya, yb = min(xs), max(xs), min(ys), max(ys)
    if xb < X0 - 5 or xa > X1 + 5 or yb < Y0 - 5 or ya > Y1 + 5:
        return "core (outside macro)"
    d = min(xa - X0, X1 - xb, ya - Y0, Y1 - yb)
    return "macro edge band" if d < EDGE else "deep inside macro"

def nums(t):
    return [float(v) for v in re.findall(r"-?\d+\.?\d*", t)]

rows = []
f = sys.argv[1]
if f.endswith((".lyrdb", ".xml")):
    for it in ET.parse(f).getroot().iter("item"):
        cat = (it.findtext("category") or "").strip("'")
        cell = it.findtext("cell") or ""
        v = " ".join(x.text or "" for x in it.iter("value"))
        n = nums(v)
        xs, ys = n[0::2], n[1::2]
        if cell != "top":
            loc = "inside cell " + cell
        else:
            loc = where(xs, ys) if xs else "?"
        rows.append((cat, loc))
        print(f"{cat:10} {loc:24} {v[:90]}")
else:
    rule = "?"
    for line in open(f):
        s = line.strip()
        n = nums(s)
        if len(n) == 4 and ("um" in s or re.fullmatch(r"[-\d.\s]+", s)):
            rows.append((rule, where(n[0::2], n[1::2])))
        elif s and not s.startswith(("---", "[INFO]")) and len(n) != 4:
            rule = s

print("\n--- summary ---")
for (r, l), c in sorted(Counter(rows).items(), key=lambda x: -x[1]):
    print(f"{c:6}  {l:24} {r}")
