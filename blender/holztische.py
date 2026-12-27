"""Macht aus den lackierten Schreibtischplatten dunkles, mattes Holz. Ändert nur Material und Farbe, das Licht bleibt gültig.

Aufruf: python3 holztische.py modell.glb [weitere.glb ...]    (überschreibt die Dateien)
"""
import sys

import numpy as np

import netze

DUNKEL = np.array([.030, .0155, .0095]) ** (1 / 2.2)
# Netz, Material, kleinste und größte Ecke in Blender-Koordinaten
PLATTEN = [
    ("tisch", "gloss", (-1.76, -1.12, .715), (-.68, 1.42, .755)), ("tisch", "holz", (-1.80, -1.20, .30), (-.60, 1.50, .73)),
    ("studio", "holz", (.70, -1.45, .70), (3.80, -.40, .76)),
    ("r_team", "holz", (-1.50, -15.5, .71), (-.55, -6.5, .76)), ("r_leiter", "holz", (-.20, -21.4, .71), (.90, -18.6, .76)),
    ("r_treff", "gloss", (12.2, -28.7, .71), (13.6, -25.3, .76)),
]
for pfad in sys.argv[1:]:
    alle = netze.lesen(pfad)
    n = 0
    for name, prims in alle.items():
        for netz, mat, lo, hi in PLATTEN:
            if name != netz:
                continue
            for p in list(prims):
                if p["mat"] != mat:
                    continue
                q = p["POSITION"]
                b = np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1)
                drin = ((b >= np.array(lo)) & (b <= np.array(hi))).all(1)[p["idx"]].all(1)
                if not drin.any():
                    continue
                neu = netze.straffen({**p, "idx": p["idx"][drin], "mat": "tischholz"})
                neu["COLOR_0"] = neu["COLOR_0"].copy()
                neu["COLOR_0"][:, :3] = DUNKEL
                prims.append(neu)
                p["idx"] = p["idx"][~drin]
                n += int(drin.sum())
    if n:
        netze.schreiben(pfad, alle)
    print(pfad, n, "Dreiecke")
