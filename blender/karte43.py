"""Erweitert die Karte zum Gehen um Etage 43 (z 47 bis 75). Nach teilen.py aufrufen, danach karte44.py.

Aufruf: python3 karte43.py ORDNER_MIT_RAUM_GLBS app/assets
"""
import json
import os
import sys

import cv2
import numpy as np

import netze

RAEUME, ZIEL = sys.argv[1:3]
quelle = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "teilen.py")).read()
X0, Z0, B, S, F = -6.0, -20.0, 23.6, 20, 16
alt = cv2.imread(os.path.join(ZIEL, "karte.png"), 0)[:int(62 * S), :]     # z -20 bis 42: Etage 42
alt_x = json.load(open(os.path.join(ZIEL, "karte.json")))["x"]
if alt_x != X0:                                             # schon einmal verbreitert
    alt = alt[:, int(round((X0 - alt_x) * S)):]
# Der Statistikraum reicht weiter nach Westen als das Büro: Karte links verbreitern
XN, T = -8.4, 95.0
links = int(round((X0 - XN) * S))
karte = np.zeros((int(T * S), alt.shape[1] + links), np.uint8)
karte[:alt.shape[0], links:] = alt
voll = np.zeros_like(karte)
a, b = quelle.index("def eintragen"), quelle.index("OST = (")
X0 = XN
exec(quelle[a:b])
for r in ("foyer", "statistik", "medi", "kammer", "test"):
    for n, ps in netze.lesen(os.path.join(RAEUME, f"raum_{r}.glb")).items():
        if not n.startswith("pfl_"):
            eintragen(ps)
voll[int((63.85 - Z0) * S):int((64.65 - Z0) * S), int((6.70 - X0) * S):int((7.70 - X0) * S)] = 0        # durch den Perlenvorhang geht man einfach durch
frei = (voll == 0).astype(np.uint8)
frei[:int((46 - Z0) * S)] = 0
abst = cv2.distanceTransform(frei, cv2.DIST_L2, 5) / S
_, teile = cv2.connectedComponents((abst > .14).astype(np.uint8))
drin = teile == teile[int((60 - Z0) * S), int((7.2 - X0) * S)]
drin = cv2.dilate(drin.astype(np.uint8), np.ones((7, 7))) > 0
neu = np.where(drin, np.clip(abst * 100, 0, 254), 0).astype(np.uint8)
karte[int((46 - Z0) * S):] = 0                             # Etage 43 immer ganz neu, sonst bleiben alte Möbel oder Lücken stehen
karte = np.maximum(karte, neu)
cv2.imwrite(os.path.join(ZIEL, "karte.png"), karte)
json.dump({"x": XN, "z": Z0, "je_meter": S}, open(os.path.join(ZIEL, "karte.json"), "w"))
print("Karte", karte.shape, "Etage 43 begehbar %.0f m²" % ((neu > 18).sum() / S / S))
