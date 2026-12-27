"""Teilt das gebaute Büro in Chefzimmer und Lobby, öffnet die Durchgänge und berechnet die Karte zum Gehen.

Aufruf: python3 teilen.py buero.glb ORDNER_MIT_RAUM_GLBS app/assets
"""
import json
import os
import re
import sys

import cv2
import numpy as np

import netze

BUERO, RAEUME, ZIEL = sys.argv[1:4]
q = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "szene.py")).read()
OEFFNUNGEN = eval(re.search(r"OEFFNUNGEN = (\[.*?\n\])", q, re.S).group(1))
b = netze.lesen(BUERO)
chef, lobby = {}, {}
for name, prims in b.items():
    k = [(lo, hi) for n, lo, hi in OEFFNUNGEN if n == name]
    for p in prims:
        p = netze.raus(p, k) if k else p
        w = netze.schnitt(p, 0, 5.06, -1)
        mitte = netze.schnitt(netze.schnitt(w, 2, -4.1, 1), 2, 4.1, -1)
        chef.setdefault(name, []).append(mitte)
        o = netze.schnitt(p, 0, 5.06, 1)
        rand = netze.schnitt(w, 0, 4.95, 1)
        for s in (1, -1):
            o = netze.zusammen(o, netze.schnitt(rand, 2, s * 4.1, s))
        lobby.setdefault(name, []).append(o)
netze.schreiben(os.path.join(ZIEL, "raum_chef.glb"), chef)
netze.schreiben(os.path.join(ZIEL, "raum_lobby.glb"), lobby)
zahl = lambda d: {n: sum(len(p["idx"]) for p in ps) for n, ps in d.items()}
print("Chef", zahl(chef), "\nLobby", zahl(lobby))

# ---- Karte: Abstand zum nächsten Hindernis, 5 cm je Bildpunkt
X0, Z0, B, T, S = -6.0, -20.0, 23.6, 62.0, 20
voll = np.zeros((int(T * S), int(B * S)), np.uint8)
F = 16


def eintragen(prims, M=None):
    for p in prims:
        if p["mat"] in ("blatt", "stamm"):
            continue
        v = p["POSITION"].astype(np.float64)
        if M is not None:
            v = v @ M[0].T + M[1]
        t = v[p["idx"]]
        for d in t[(t[:, :, 1].max(1) > .13) & (t[:, :, 1].min(1) < 1.75)]:
            # auf das Band zwischen Knie und Kopf beschneiden
            e = list(d)
            for h, s in ((.13, 1), (1.75, -1)):
                n = []
                for i in range(len(e)):
                    a, c = e[i], e[(i + 1) % len(e)]
                    da, dc = s * (a[1] - h), s * (c[1] - h)
                    if da >= 0:
                        n.append(a)
                    if da * dc < 0:
                        n.append(a + (c - a) * da / (da - dc))
                e = n
                if not e:
                    break
            if e:
                e = np.array(e)
                pkt = np.round(np.stack([(e[:, 0] - X0) * S - .5, (e[:, 2] - Z0) * S - .5], 1) * F).astype(np.int32)
                cv2.fillConvexPoly(voll, cv2.convexHull(pkt), 255, cv2.LINE_8, 4)
                cv2.polylines(voll, [pkt], True, 255, 1, cv2.LINE_8, 4)


OST = (np.diag([-1., 1., -1.]), np.array([14.4, 0, 22.0]))
ZWEI = (np.array([[0., 0, 1], [0, 1, 0], [-1, 0, 0]]), np.array([3.2, 0, 36.0]))
for d, m in ((chef, None), (lobby, None), (chef, ZWEI)):
    for n, ps in d.items():
        if n not in ("pflanze", "boden"):
            eintragen(ps, m)
for f in sorted(os.listdir(RAEUME)):
    if f.startswith("raum_") and f.endswith(".glb") and f not in ("raum_chef.glb", "raum_lobby.glb"):
        d = netze.lesen(os.path.join(RAEUME, f))
        for n, ps in d.items():
            if not n.startswith("pfl_"):
                eintragen(ps)
                if "team" in f:
                    eintragen(ps, OST)
                if "deko" in f:
                    eintragen(ps, ZWEI)
# Flipper stellt die App selbst auf
for x0, z0, x1, z1 in ((-4.7, -.93, -3.22, -.17), (2.27, 39.22, 3.03, 40.7)):
    cv2.rectangle(voll, (int((x0 - X0) * S), int((z0 - Z0) * S)), (int((x1 - X0) * S), int((z1 - Z0) * S)), 255, -1)
frei = (voll == 0).astype(np.uint8)
start = (int((7.8 - X0) * S), int((0 - Z0) * S))
abst = cv2.distanceTransform(frei, cv2.DIST_L2, 5) / S
gehbar = (abst > .14).astype(np.uint8)
_, teile = cv2.connectedComponents(gehbar)
drin = teile == teile[start[1], start[0]]
drin = cv2.dilate(drin.astype(np.uint8), np.ones((7, 7))) > 0
aus = np.where(drin, np.clip(abst * 100, 0, 254), 0).astype(np.uint8)
cv2.imwrite(os.path.join(ZIEL, "karte.png"), aus)
json.dump({"x": X0, "z": Z0, "je_meter": S}, open(os.path.join(ZIEL, "karte.json"), "w"))
print("Karte", aus.shape, "begehbar %.0f m²" % ((aus > 18).sum() / S / S))
