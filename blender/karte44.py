"""Erweitert die Karte zum Gehen um Etage 44 (z 103 bis 125). Nach karte43.py aufrufen, das die Karte sonst wieder kürzt.

Aufruf: python3 karte44.py ORDNER_MIT_RAUM_GLBS app/assets
"""
import json
import os
import sys

import cv2
import numpy as np

import netze

RAEUME, ZIEL = sys.argv[1:3]
quelle = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "teilen.py")).read()
d = json.load(open(os.path.join(ZIEL, "karte.json")))
X0, Z0, S, F = d["x"], d["z"], d["je_meter"], 16
alt = cv2.imread(os.path.join(ZIEL, "karte.png"), 0)
AB = int((90 - Z0) * S)                                     # ab hier ist nur noch Etage 44
karte = np.zeros((int((126 - Z0) * S), alt.shape[1]), np.uint8)
karte[:min(AB, alt.shape[0])] = alt[:AB]
voll = np.zeros_like(karte)
exec(quelle[quelle.index("def eintragen"):quelle.index("OST = (")])
for r in ("filmfoyer", "kino", "atelier", "galerie"):
    for n, ps in netze.lesen(os.path.join(RAEUME, f"raum_{r}.glb")).items():
        if not n.startswith("pfl_"):
            eintragen(ps)
frei = (voll == 0).astype(np.uint8)
frei[:AB] = 0
abst = cv2.distanceTransform(frei, cv2.DIST_L2, 5) / S
_, teile = cv2.connectedComponents((abst > .14).astype(np.uint8))
drin = teile == teile[int((119.5 - Z0) * S), int((8.4 - X0) * S)]
drin = cv2.dilate(drin.astype(np.uint8), np.ones((7, 7))) > 0
neu = np.where(drin, np.clip(abst * 100, 0, 254), 0).astype(np.uint8)
karte = np.maximum(karte, neu)
cv2.imwrite(os.path.join(ZIEL, "karte.png"), karte)
for n, x, z in (("Foyer", 7.2, 117), ("Kino", 4.2, 121.7), ("Kino vorn", -4.5, 119.5), ("Studio", 7.2, 112.4), ("Bühne", .2, 109.0), ("Fenster", 5.0, 105.3), ("Galerie", 11.75, 117.72), ("Galerie Süd", 14.1, 122.3)):
    print(n, karte[int((z - Z0) * S), int((x - X0) * S)], "cm frei")
print("Karte", karte.shape, "Etage 44 begehbar %.0f m²" % ((neu > 18).sum() / S / S))
