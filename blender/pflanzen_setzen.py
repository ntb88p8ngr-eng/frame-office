"""Verteilt die Pflanzen und Bonsais: nimmt die alten, eingebackenen Pflanzen aus den Räumen und schreibt pflanzen.json.

Aufruf: python3 pflanzen_setzen.py ORTE.json ../app/assets       (ORTE.json von pflanzen_orte.py)
Das Licht der alten Pflanzen ist ausgerechnet; daraus kommt, wie hell es an jeder Stelle im Vergleich zum Raum ist.
"""
import json
import os
import sys

import numpy as np

import netze

ORTE, ZIEL = sys.argv[1:3]
GLB = {"chef": ["raum_chef.glb", "raum_lobby.glb"], **{r: [f"raum_{r}.glb"] for r in ("gang", "team", "leiter", "gym", "archiv", "treff", "kantine", "wc")}}
r = np.random.default_rng(3)
liste = [x for x in json.load(open(ORTE)) if not (x["raum"] == "chef" and x["ort"][0] > 6 and (x["art"] in ("palme", "geigenfeige")))]

# Bonsai statt einer alten Pflanze: (Raum, x, z) -> Art, Größe
STATT = {("chef", -2.35, -3.65): ("bonsai_hain", 1.45), ("chef", -3.15, -3.61): ("bonsai_wacholder", 1.5), ("chef", -1.15, -3.62): ("bonsai_ahorn", 1.5),
         ("chef", 8.68, 3.01): ("bonsai_ficus", 1.7), ("chef", 8.73, -2.35): ("bonsai_wacholder", 1.8),
         ("gang", 7.2, 7.5): ("bonsai_hain", 1.5), ("gang", 7.2, 14.6): ("bonsai_ahorn", 1.7), ("gang", 7.2, 21.0): ("bonsai_ficus", 1.6), ("gang", 7.2, 28.2): ("bonsai_wacholder", 1.7),
         ("team", -1.08, 8.7): ("bonsai_wacholder", 1.2), ("team", -1.08, 11.0): ("bonsai_ahorn", 1.25), ("team", -1.08, 13.3): ("bonsai_ficus", 1.1),
         ("kantine", 8.92, -18.1): ("bonsai_wacholder", 1.5)}
DAZU = [("archiv", "bonsai_hain", (1.39, .398, 28.35), 1.0), ("archiv", "bonsai_ficus", (3.27, 1.196, 29.43), 1.0), ("archiv", "bonsai_wacholder", (-.05, 1.282, 23.87), 1.0),
        ("archiv", "bonsai_ahorn", (2.23, 1.282, 23.87), 1.0), ("treff", "bonsai_hain", (12.89, .762, 27.1), 1.1), ("treff", "bonsai_kaskade", (9.61, 1.282, 27.79), 1.0),
        ("treff", "bonsai_wacholder", (9.61, 1.282, 28.75), .9), ("kantine", "bonsai_ahorn", (10.59, .742, -16.5), .9), ("kantine", "bonsai_ficus", (7.19, .742, -12.98), .85),
        ("kantine", "bonsai_wacholder", (14.55, 1.088, -12.62), 1.1), ("leiter", "bonsai_ahorn", (3.82, .742, 21.88), 1.0), ("leiter", "bonsai_kaskade", (.62, .765, 20.75), .8),
        ("wc", "bonsai_ficus", (12.72, .868, -6.52), .7), ("gym", "bonsai_wacholder", (15.95, 0.0, 22.75), 2.6), ("gym", "bonsai_ahorn", (9.8, 0.0, 20.6), 2.4)]
MASS = {"monstera": 1.05, "geigenfeige": 1.0, "ficus": 1.0, "palme": 1.0, "bogenhanf": 1.0, "farn": 1.45, "ranke": 1.12, "busch": 1.15}


def licht(raum):
    """Alte Blattecken mit ihrem gebackenen Licht (a: Lampen, b: Linien, c: Stadt)"""
    P, L = [], []
    for d in GLB[raum]:
        n = netze.lesen(os.path.join(ZIEL, d))
        for ps in n.values():
            for p in ps:
                if p["mat"] == "blatt":
                    P.append(p["POSITION"])
                    a = (p["COLOR_0"][:, :3] ** 2.2 * 4) @ (1 / 3, 1 / 3, 1 / 3)
                    L.append(np.stack([a, p["TEXCOORD_1"][:, 0], p["TEXCOORD_1"][:, 1]], 1))
    return (np.concatenate(P), np.concatenate(L)) if P else (np.zeros((0, 3)), np.zeros((0, 3)))


erg = []
for raum in GLB:
    P, L = licht(raum)
    mitte = np.maximum(np.median(L, 0), 1e-4) if len(L) else np.ones(3)
    alle = [(x["art"], x["ort"], x["gr"], x) for x in liste if x["raum"] == raum] + [(a, o, g, None) for q, a, o, g in DAZU if q == raum]
    for art, ort, gr, x in alle:
        ersatz = next((v for (q, a, b), v in STATT.items() if q == raum and abs(a - ort[0]) < .06 and abs(b - ort[2]) < .06), None)
        ort = [float(v) for v in ort]
        k = {}
        dreh = float(r.uniform(0, 6.283))
        if ersatz:
            art, mass = ersatz
            dreh = float(r.uniform(-.4, .4))
        elif x is None:
            mass = gr
            dreh = 0.0 if art == "bonsai_kaskade" else float(r.uniform(-.6, .6))
        else:
            mass = gr * MASS[art] * float(r.uniform(.94, 1.06))
            if art == "ranke" and "seite" in x:
                art, dreh = "ranke_wand", 3.1416
            if art == "ficus":
                art = "geigenfeige"
            if art == "busch":
                art = "busch1" if gr > .2 else ("busch0", "busch2", "busch1")[len(erg) % 3]
        d = np.linalg.norm(P - np.array([ort[0], ort[1] + .15, ort[2]]), axis=1) if len(P) else np.zeros(0)
        nah = np.argsort(d)[:400]
        f = np.clip(L[nah].mean(0) / mitte, .45, 2.2) if len(nah) and d[nah[0]] < 1.2 else np.ones(3)
        if len(nah) and d[nah[0]] >= 1.2:
            f = np.clip(L[nah].mean(0) / mitte, .8, 1.3)
        erg.append({"raum": raum, "art": art, "ort": [round(v, 3) for v in ort], "mass": round(mass, 3), "dreh": round(dreh, 3), "licht": [round(float(v), 2) for v in f]})
json.dump(erg, open(os.path.join(ZIEL, "pflanzen.json"), "w"), separators=(",", ":"))
print(len(erg), "Pflanzen, davon", sum(e["art"].startswith("bonsai") for e in erg), "Bonsais")
for ds in GLB.values():
    for d in ds:
        p = os.path.join(ZIEL, d)
        n = netze.lesen(p)
        vorher = sum(len(q["idx"]) for ps in n.values() for q in ps)
        n = {k: [q for q in ps if q["mat"] not in ("blatt", "stamm")] for k, ps in n.items()}
        n = {k: v for k, v in n.items() if v}
        netze.schreiben(p, n)
        print(d, vorher, "->", sum(len(q["idx"]) for ps in n.values() for q in ps))
