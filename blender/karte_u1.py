"""Erweitert die Karte zum Gehen um die Tiefgarage (z 171 bis 189) und das Apartment (z 234 bis 244). Nach karte44.py aufrufen.

Aufruf: python3 karte_u1.py ORDNER_MIT_RAUM_GLBS app/assets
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
AB = int((150 - Z0) * S)                                    # ab hier ist alles neu
karte = np.zeros((int((245 - Z0) * S), alt.shape[1]), np.uint8)
karte[:min(AB, alt.shape[0])] = alt[:AB]
voll = np.zeros_like(karte)
exec(quelle[quelle.index("def eintragen"):quelle.index("OST = (")])
for r in ("garage", "wohnen", "schlafen", "bad", "balkon"):
    for n, ps in netze.lesen(os.path.join(RAEUME, f"raum_{r}.glb")).items():
        eintragen([p for p in ps if p["mat"] not in ("atelier_punkt_zwei", "atelier_schrift", "huelle")])      # durch Blätter geht man hindurch
frei = (voll == 0).astype(np.uint8)
frei[:AB] = 0
abst = cv2.distanceTransform(frei, cv2.DIST_L2, 5) / S
_, teile = cv2.connectedComponents((abst > .14).astype(np.uint8))
px = lambda x, z: (int((z - Z0) * S), int((x - X0) * S))
for name, x, z in (("Garage", 7.7, 179.6), ("Apartment", 5.6, 240.6)):
    drin = teile == teile[px(x, z)]
    drin = cv2.dilate(drin.astype(np.uint8), np.ones((7, 7))) > 0
    neu = np.where(drin, np.clip(abst * 100, 0, 254), 0).astype(np.uint8)
    karte = np.maximum(karte, neu)
    print(name, "begehbar %.1f m²" % ((neu > 18).sum() / S / S))
cv2.imwrite(os.path.join(ZIEL, "karte.png"), karte)
for n, x, z in (("Aufzug", 8.6, 180.72), ("Wagen", 1.35, 177.55), ("Tor", -6.5, 180), ("Eingang", 6.0, 242.35), ("Küche", 3.4, 242.75), ("Sofa vorn", 5.0, 238.6), ("Schlafzimmer", 8.1, 240.2), ("Fußende", 8.7, 238.9), ("Bad", 8.3, 242.5), ("Dusche", 10.6, 242.3),
                ("Balkontür", 4.8, 235.8), ("Balkon", 4.9, 235.0), ("Balkon West", 2.3, 235.3)):
    print(f"{n:14}", karte[px(x, z)], "cm frei")
print("Karte", karte.shape)
