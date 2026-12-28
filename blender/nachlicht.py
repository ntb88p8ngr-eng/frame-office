"""Trennt im Chefbüro das Stadtlicht von den Lampen und schreibt die mittlere Helligkeit je Raum.

Aufruf: python3 nachlicht.py CHEF_RAW ZIEL_RAW raumlicht.json
"""
import glob
import json
import os
import sys

import cv2
import numpy as np

CHEF, ZIEL, JS = sys.argv[1:4]


def lesen(p):
    g = int(p.rsplit("_", 1)[1].split("x")[0])
    return np.fromfile(p, np.float16).reshape(g, g, 3).astype(np.float32)


mittel, teile = {}, {}
for p in sorted(glob.glob(os.path.join(CHEF, "licht_*_a_*.raw"))):
    n = os.path.basename(p).split("_")[1]
    a, b, c = (lesen(glob.glob(os.path.join(CHEF, f"licht_{n}_{k}_*.raw"))[0]) for k in "abc")
    a = np.clip(a - cv2.resize(c, a.shape[:2][::-1], interpolation=cv2.INTER_LINEAR), 0, None)
    for k, x in zip("abc", (a, b, c)):
        x.astype(np.float16).tofile(os.path.join(ZIEL, f"licht_{n}_{k}_{x.shape[0]}x{x.shape[0]}.raw"))
    teile[n] = [x.mean((0, 1)) for x in (a, b, c)]
    print(n, "Lampen %.4f Akzent %.4f Stadt %.4f" % tuple(float(x.mean()) for x in teile[n]))
# Dinge stehen auf Möbeln und Boden, deshalb zählen diese Karten
mittel["chef"] = {k: np.mean([teile[n][i] for n in ("boden", "moebel", "tisch")], 0).round(5).tolist() for i, k in enumerate("abc")}
for p in sorted(glob.glob(os.path.join(ZIEL, "licht_*_a_*.raw"))):
    n = os.path.basename(p).split("_")[1]
    if n not in teile and n not in ("deko", "seite", "nische"):
        mittel[n] = {k: lesen(glob.glob(os.path.join(ZIEL, f"licht_{n}_{k}_*.raw"))[0]).mean((0, 1)).astype(float).round(5).tolist() for k in "abc"}
json.dump(mittel, open(JS, "w"), indent=0)
print(json.dumps(mittel)[:600])
