"""Sorgt dafür, dass keine Pflanze durch Wände, Glas, Möbel oder ihren Topf ragt.

1. Godot --path app -s res://werkzeuge/welt_schreiben.gd -- --flach        schreibt die ganze Welt nach /tmp/welt.json und /tmp/welt.bin
2. python3 pflanzen_platz.py ../app/assets/pflanzen.json                   sucht je Pflanze Drehung, Größe und Grenzen, schreibt sie hinein
   python3 pflanzen_platz.py ../app/assets/pflanzen.json --pruefen         zählt nur, wie viele Blattkanten noch etwas schneiden

Je Pflanze entstehen (alles im Maß des Raums, gemessen vom Fuß der Pflanze):
   grenze  [x-, x+, y-, y+, z-, z+]   so weit reichen die Blätter; davor biegen sie sich, siehe shader/pflanze_neu.gdshader
   topf    [kante_x, kante_z, r, rand]   Topf mit Halbmesser r, dessen Rand so hoch über dem Fuß liegt: Blätter gehen darüber, nicht
           durch die Wand. Hängendes geht außerdem erst über die Kante des Bretts und dann nach unten.
"""
import json
import sys

import numpy as np
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh

DATEI = sys.argv[1]
NUR = "--pruefen" in sys.argv
RAUM = next((a[7:] for a in sys.argv if a.startswith("--raum=")), "")      # nur die Pflanzen dieses Raums anfassen
WEIT = 99.0
LUFT = .022                       # Abstand zur Wand, darin ist auch das Wehen
L = json.load(open("/tmp/welt.json"))
B = open("/tmp/welt.bin", "rb").read()
LISTE = json.load(open(DATEI))

# Pflanzen, die neben ihrem Topf oder mitten in Büchern standen: Raum, Art, alter Ort -> neuer Ort, None nimmt sie weg
VERSETZT = [("team", "busch0", (4.17, 6.4, .12), (3.45, .125, 6.4)), ("team", "busch2", (3.45, 6.4, .62), (3.819, .615, 6.4)), ("team", "busch1", (3.45, 6.4, 1.1), None),
            ("team", "busch0", (4.39, 6.4, 1.1), None), ("team", "busch2", (4.41, 6.4, 1.6), None),
            ("treff", "busch2", (9.62, 28.65, .12), (9.62, .528, 28.65)), ("treff", "busch1", (9.62, 28.03, .12), (9.62, .528, 28.048)), ("treff", "busch0", (9.62, 28.41, .53), (9.62, .932, 28.09)),
            ("archiv", "bonsai_wacholder", (-.05, 23.87, 1.28), (.40, 1.282, 23.87)), ("gym", "bonsai_wacholder", (15.95, 22.75, 0), (15.85, 0, 19.05))]


def netz(x):
    v = np.frombuffer(B, np.float32, x["nv"] * 3, x["ov"]).reshape(-1, 3)
    i = np.frombuffer(B, np.int32, x["ni"], x["ov"] + x["nv"] * 12).reshape(-1, 3)
    return v, i


V, I, W, n = [], [], [], 0
for k, x in enumerate(L):
    if x["pflanze"] or not x["sichtbar"]:
        continue
    v, i = netz(x)
    V.append(v)
    I.append(i + n)
    W.append(np.full(len(i), k))
    n += len(v)
V, I, W = np.concatenate(V), np.concatenate(I), np.concatenate(W)
SZENE = rtcs.EmbreeScene()
NETZ = TriangleMesh(SZENE, V[I].astype(np.float32))
TN = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]])
TN /= np.maximum(np.linalg.norm(TN, axis=1, keepdims=True), 1e-12)


def treffer(a, b):
    """Schnittpunkte der Strecken a-b mit der Welt: Punkt und Dreieck"""
    d = b - a
    l = np.linalg.norm(d, axis=1)
    ok = l > 1e-5
    a, d, l = a[ok], d[ok] / l[ok][:, None], l[ok]
    r = SZENE.run(a.astype(np.float32), d.astype(np.float32), query="INTERSECT", output=True, dists=l.astype(np.float32))
    h = r["primID"] >= 0
    return a[h] + d[h] * r["tfar"][h][:, None], r["primID"][h]


def weich(u, w):
    """0 bis halbe Grenze unverändert, dahinter sanft gestaucht, nie über die Grenze"""
    a = .5 * w
    return np.where(u > a, a + (w - a) * (1 - np.exp(-(u - a) / np.maximum(w - a, 1e-4))), u)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def toepfe():
    """Töpfe in den Räumen: runde, nach oben weitere Teile. Liefert Mitte des Rands und Halbmesser."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    gef = []
    for x in L:
        teile = x["name"].split("/")
        if x["pflanze"] or len(teile) < 3 or teile[1] in ("team_ost", "chef2", "deko2") or not (teile[2].startswith("r_") or teile[2] in ("moebel", "tisch", "studio")):
            continue
        v, i = netz(x)
        u, inv = np.unique(np.round(v, 4), axis=0, return_inverse=True)
        k = inv[i]
        n, l = connected_components(coo_matrix((np.ones(len(k) * 2), (np.r_[k[:, 0], k[:, 1]], np.r_[k[:, 1], k[:, 2]])), shape=(len(u), len(u))), directed=False)
        for q in np.split(np.argsort(l), np.cumsum(np.bincount(l))[:-1]):
            w = u[q]
            lo, hi = w.min(0), w.max(0)
            d = hi - lo
            if not 30 < len(q) < 1500 or abs(d[0] - d[2]) > .04 * d[0] or not .08 < d[0] < .75 or not .04 < d[1] < .8 or not .3 < d[1] / d[0] < 1.6:
                continue
            gef.append(((lo[0] + hi[0]) / 2, hi[1], (lo[2] + hi[2]) / 2, d[0] / 2))
    return np.array(gef)


def biegen(o, grenze, topf, heben):
    """dieselbe Rechnung wie im Shader: o sind Versätze vom Fuß"""
    o = o.copy()
    kx, kz, halb, rand = topf
    unten = smooth(-.004, -.035, o[:, 1])
    d = np.hypot(kx, kz)
    if d > 0:
        e = np.array([kx, kz]) / d
        f = o[:, [0, 2]] @ e
        o[:, [0, 2]] += e * (np.maximum(d - f, 0) * unten)[:, None]
    if halb > 0:
        r = np.maximum(np.linalg.norm(o[:, [0, 2]], axis=1), 1e-3)
        if rand < .03 or d > 0:                      # Hängendes: unter dem Rand bleibt es außerhalb des Topfs
            f = np.minimum(1 + (np.maximum((halb + .02) / r, 1) - 1) * unten, 60)
            o[:, 0] *= f
            o[:, 2] *= f
            r = r * f
        tief = (rand + .010) * smooth(.45 * halb, .90 * halb, r)
        if rand < .03 or d > 0:
            tief = np.where(r < halb + .012, tief, -9)
        else:
            tief = tief - 3 * np.maximum(r - halb - .012, 0)
        o[:, 1] = np.where(r > .45 * halb, np.maximum(o[:, 1], tief), o[:, 1])
    for q in (0, 2):
        vor = np.abs(o[:, q])
        neu = np.where(o[:, q] < 0, weich(vor, grenze[2 * q]), weich(vor, grenze[2 * q + 1]))
        o[:, 1] += heben * (vor - neu)
        o[:, q] = np.sign(o[:, q]) * neu
    o[:, 1] = np.where(o[:, 1] < 0, -weich(-o[:, 1], grenze[2]), weich(o[:, 1], grenze[3]))
    return o


def zwillinge(raum, ort):
    if raum == "team":
        return [(np.eye(3), np.zeros(3)), (np.diag([-1., 1, -1]), np.array([14.4, 0, 22]))]
    if raum == "chef" and ort[0] <= 5:
        return [(np.eye(3), np.zeros(3)), (np.array([[0., 0, 1], [0, 1, 0], [-1, 0, 0]]), np.array([3.2, 0, 36]))]
    return [(np.eye(3), np.zeros(3))]


def dreh(w):
    c, s = np.cos(w), np.sin(w)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


# Modelle ohne Lage: aus der ersten Pflanze jeder Art zurückgerechnet
PFL = json.load(open("/tmp/pfl.json"))
alt = json.load(open("/tmp/pflanzen_stand.json"))
nach_name = {x["name"]: x for x in L if x["pflanze"]}
MODELL = {}
for raum, name, nr in PFL:
    p = alt[nr]
    if p["art"] in MODELL or raum in ("team_ost", "chef2"):
        continue
    v, i = netz(nach_name[name])
    MODELL[p["art"]] = ((v - np.array(p["ort"])) @ dreh(p["dreh"]) / p["mass"], np.unique(np.sort(np.concatenate([i[:, [0, 1]], i[:, [1, 2]], i[:, [2, 0]]]), 1), axis=0), i)
HAENGT = ("ranke", "ranke_wand")
GROSS = ("palme", "geigenfeige", "monstera")


def lage(p):
    v, e, i = MODELL[p["art"]]
    return v @ dreh(p["dreh"]).T * p["mass"], (e, i)


# Kanten der Welt, für die Gegenprobe: Schneidet eine Kante von Regal, Kasten oder Rahmen ein Blatt oder eine Schale?
_u, _inv = np.unique(np.round(V, 4), axis=0, return_inverse=True)
_k = _inv[I]
_k = np.unique(np.sort(np.concatenate([_k[:, [0, 1]], _k[:, [1, 2]], _k[:, [2, 0]]]), 1), axis=0)
KA, KB = _u[_k[:, 0]], _u[_k[:, 1]]
_nah = {}


def kanten_nah(mitte):
    k = tuple(np.round(mitte, 1))
    if k not in _nah:
        lo, hi = np.array(k) - 1.6, np.array(k) + 1.6
        _nah[k] = np.where(((np.minimum(KA, KB) < hi) & (np.maximum(KA, KB) > lo)).all(1))[0]
    return _nah[k]


def gegenprobe(w, i):
    lo, hi = w.min(0), w.max(0)
    k = kanten_nah((lo + hi) / 2)
    k = k[((np.minimum(KA[k], KB[k]) < hi) & (np.maximum(KA[k], KB[k]) > lo)).all(1)]
    if len(k) == 0:
        return np.zeros((0, 3))
    s = rtcs.EmbreeScene()
    m = TriangleMesh(s, w[i].astype(np.float32))
    d = KB[k] - KA[k]
    l = np.linalg.norm(d, axis=1)
    ok = l > 1e-4
    a, d, l = KA[k][ok], d[ok] / l[ok][:, None], l[ok]
    r = s.run(a.astype(np.float32), d.astype(np.float32), query="INTERSECT", output=True, dists=l.astype(np.float32))
    h = r["primID"] >= 0
    return a[h] + d[h] * r["tfar"][h][:, None]


def schnitte(p, o, e):
    """Alle störenden Schnitte über beide Zwillinge: Punkte als Versatz im Raummaß, Normalen, Name"""
    P, N, T = [], [], []
    ort = np.array(p["ort"])
    for R, t in zwillinge(p["raum"], ort):
        w = (o + ort) @ R.T + t
        q, tri = treffer(w[e[0][:, 0]], w[e[0][:, 1]])
        g = gegenprobe(w, e[1])
        P += [(q - t) @ R - ort, (g - t) @ R - ort]
        N += [TN[tri] @ R, np.zeros((len(g), 3))]
        T += [W[tri], np.full(len(g), -1)]
    P, N, T = np.concatenate(P), np.abs(np.concatenate(N)), np.concatenate(T)
    r = np.linalg.norm(P[:, [0, 2]], axis=1)
    # Der Fuß steckt in der Erde, Blätter dürfen auf ihr und auf dem Tisch liegen
    fuss = ((N[:, 1] > .7) & (np.abs(P[:, 1]) < .10) & ((p["art"] not in HAENGT) | (r < .13))) | ((r < (.05 if p["mass"] < 1 else .10)) & (np.abs(P[:, 1]) < .10))
    return P[~fuss], N[~fuss], T[~fuss]


def grenzen(p, o, e, topf, heben):
    g = [WEIT] * 6
    ex = np.abs(o).max(0)
    if p["art"].startswith("bonsai"):                 # Schale und Stamm sind steif: verschieben oder kleiner, nicht biegen
        P, N, T = schnitte(p, o, e)
        return g, len(P), o, T
    for _ in range(7):
        P, N, T = schnitte(p, biegen(o, g, topf, heben), e)
        if len(P) == 0:
            break
        neu = False
        for ax in (0, 2, 1):
            for s in (0, 1):
                d = P[:, ax] * (1 if s else -1)
                m = (N[:, ax] > .7) & (d > 0)
                if ax == 1:
                    m &= d > (.12 if s else .02)
                    if not s and p["art"] in HAENGT:
                        continue
                if m.sum() < 1:
                    continue
                u, z = np.unique(np.round(d[m] / .02), return_counts=True)
                u = u[z >= max(1, .10 * m.sum())]
                w = u.min() * .02 - LUFT - .01
                if w < (.20 if p["art"] == "ranke" else max(.045, .10 * ex[ax])) and ax != 1:
                    continue
                w = max(w, .03)
                if w < g[2 * ax + s] - 1e-6:
                    g[2 * ax + s] = float(w)
                    neu = True
        if not neu:
            break
    b = biegen(o, g, topf, heben)
    P, N, T = schnitte(p, b, e)
    return g, len(P), b, T


def passt(p, v):
    return p["raum"] == v[0] and p["art"] == v[1] and np.hypot(p["ort"][0] - v[2][0], p["ort"][2] - v[2][1]) < .03 and abs(p["ort"][1] - v[2][2]) < .06


TOEPFE = toepfe()
gesamt = [0, 0]
schlimm = []
for nr, p in enumerate(LISTE):
    if RAUM and p["raum"] != RAUM:
        continue
    v = next((v for v in VERSETZT if passt(p, v)), None) if not NUR else None
    if v and v[3] is None:
        LISTE[nr] = None
        continue
    if v:
        p["ort"] = list(v[3])
    heben = .35 if p["art"] in GROSS else .15 if p["art"] not in HAENGT else 0.0
    o, e = lage(p)
    vorher = len(schnitte(p, biegen(o, p.get("grenze", [WEIT] * 6), p.get("topf", [0, 0, 0, 0]), heben), e)[0])
    gesamt[0] += vorher
    if NUR:
        if vorher:
            schlimm.append((vorher, nr, p["raum"], p["art"]))
        continue
    start = {k: (list(v) if isinstance(v, list) else v) for k, v in p.items() if k not in ("grenze", "topf")}
    ist = None
    fest = p["art"].startswith("bonsai")
    drehungen = [start["dreh"]] + ([] if fest else [start["dreh"] + d for d in np.linspace(0, 2 * np.pi, 15)[1:-1]])
    if p["art"] == "ranke_wand":              # hängt nur nach vorn
        drehungen = [start["dreh"] + d for d in (0, -.25, .25)]
    d = np.hypot(TOEPFE[:, 0] - p["ort"][0], TOEPFE[:, 2] - p["ort"][2]) + 9 * (np.abs(TOEPFE[:, 1] - p["ort"][1]) > .12)
    eigen = TOEPFE[d.argmin()] if d.min() < .06 else None
    raender = [(0.0, 0.0)] + ([(eigen[3], eigen[1] - p["ort"][1])] if eigen is not None and not fest else [])
    if p["art"] == "ranke" and eigen is not None:
        raender += [(eigen[3] + k, eigen[1] - p["ort"][1]) for k in (.015, .03)]
    kanten = [(0.0, k if np.cos(start["dreh"]) > 0 else -k) for k in (.11, .14, .17, .20)] if p["art"] == "ranke_wand" else [(0.0, 0.0)]
    rucken = [(0.0, 0.0)] + ([(x * k, z * k) for k in (.03, .06, .09, .13) for x in (-1, 0, 1) for z in (-1, 0, 1) if x or z] if fest else [])
    for kl in (1.0, .88, .76, .62):
        for dy in ((0.0, .015, .03, .045) if p["art"] == "ranke" else (0.0, .015, .03) if not fest else (0.0, .012, .024, .036)):
            for w in drehungen:
                for rand in raender:
                    for ka, ru in [(k, r) for k in kanten for r in rucken]:
                        q = dict(start, dreh=float(w), mass=start["mass"] * kl, ort=[start["ort"][0] + ru[0], start["ort"][1] + dy, start["ort"][2] + ru[1]])
                        o, e = lage(q)
                        topf = [ka[0], ka[1], float(rand[0]), float(rand[1])]
                        g, c, b, T = grenzen(q, o, e, topf, heben)
                        druck = np.linalg.norm(o - b, axis=1).mean() / np.abs(o).max()
                        kosten = c * (10.0 if fest else 1.0) + druck * 120 + (1 - kl) * 60 + dy * 100 + (rand[0] > 0) * .5 + np.hypot(*ru) * 40
                        if ist is None or kosten < ist[0]:
                            ist = (kosten, c, q, g, topf, druck)
                if ist[1] == 0 and ist[0] < 1.0:
                    break
            if ist[1] == 0 and ist[0] < 8:
                break
        if ist[1] <= 1 and ist[0] < 25:
            break
    kosten, c, q, g, topf, druck = ist
    neu = {k: (round(v, 3) if isinstance(v, float) else v) for k, v in q.items() if k not in ("grenze", "topf")}
    neu["ort"] = [round(v, 3) for v in q["ort"]]
    if min(g) < WEIT:
        neu["grenze"] = [round(v, 3) for v in g]
    if any(topf):
        neu["topf"] = [round(float(v), 3) for v in topf]
    LISTE[nr] = neu
    gesamt[1] += c
    if vorher or c:
        if c > 5 and "-v" in sys.argv:
            o, e = lage(q)
            P, N, T = schnitte(q, biegen(o, g, topf, heben), e)
            for ax in range(3):
                m = N[:, ax] > .7
                if m.any():
                    print("      ", "xyz"[ax], m.sum(), "dx", np.percentile(P[m], [5, 50, 95], axis=0).round(3).tolist(), {L[t]["name"].split("/")[-1][:14] for t in T[m]})
            m = T < 0
            if m.any():
                print("       Gegenprobe", m.sum(), np.percentile(P[m], [5, 50, 95], axis=0).round(3).tolist())
        print(f"{nr:3d} {p['raum']:9s} {p['art']:16s} {vorher:5d} -> {c:4d}  Größe {q['mass'] / start['mass']:.2f}  gebogen {druck:.3f}  {[v for v in neu.get('grenze', [])]} {neu.get('topf', '')}", flush=True)
if NUR:
    schlimm.sort(reverse=True)
    print("Schnitte:", gesamt[0], "in", len(schlimm), "Pflanzen", schlimm[:25])
    sys.exit(1 if gesamt[0] > 60 else 0)
LISTE = [x for x in LISTE if x]
json.dump(LISTE, open(DATEI, "w"), separators=(",", ":"))
print("Schnitte vorher", gesamt[0], "nachher", gesamt[1])
