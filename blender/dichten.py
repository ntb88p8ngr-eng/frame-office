"""Letzter Schritt nach dem Backen: macht die fertigen Räume dicht. Kein neues Backen nötig, alle Lichtkarten bleiben gültig.

  python3 dichten.py ASSETS          liest raum_*.glb aus ASSETS und schreibt sie bereinigt zurück

Gesucht werden Flächen, die (fast) in derselben Ebene übereinander liegen. In der Brille flackern sie, weil der Tiefenpuffer nur 24 Bit hat.
  Abstand 0,25 bis 2,5 mm   die obere rückt auf 3 mm heraus (Aufkleber, Linien, Leuchtstreifen); ist sie Teil der Wand, wird die untere ausgeschnitten
  Abstand darunter          eine gewinnt (Leuchten vor allem anderen, sonst die kleinere), aus der anderen wird die gemeinsame Fläche
                            ausgeschnitten und 4 mm dahinter wieder eingesetzt. So bleibt auch an der Naht nie ein Loch.
Dazu kommen Teile, die beim Bau gefehlt haben (teile_dazu).

Braucht: pip install numpy numba scipy shapely mapbox_earcut embreex
"""
import collections
import glob
import json
import math
import os
import struct
import sys

import mapbox_earcut
import numba as nb
import numpy as np
import shapely
import shapely.ops
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

GLEICH, NAH, HERAUS, DAHINTER, SAUM = .00025, .0025, .003, .004, .0007
ART = {5126: np.float32, 5121: np.uint8, 5123: np.uint16, 5125: np.uint32}
BREIT = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
ZWEI = lambda mat, name: mat.startswith("licht_") or mat in ("kern", "atelier_zwei", "atelier_punkt_zwei", "atelier_schrift", "atelier_tastenschrift") or name.startswith("pfl")
DURCH = lambda mat: mat.startswith("glas")


# ------------------------------------------------------------------ GLB
class Glb:
    def __init__(self, pfad):
        self.pfad = pfad
        b = open(pfad, "rb").read()
        n = struct.unpack("<I", b[12:16])[0]
        self.j = json.loads(b[20:20 + n])
        q = memoryview(b)[28 + n:]
        self.teile = []
        for k in self.j["nodes"]:
            if "mesh" not in k:
                continue
            assert not set(k) & {"rotation", "scale", "matrix", "translation"}, (pfad, k)
            for p in self.j["meshes"][k["mesh"]]["primitives"]:
                def feld(i):
                    a = self.j["accessors"][i]
                    v = self.j["bufferViews"][a["bufferView"]]
                    assert "byteStride" not in v
                    return np.frombuffer(q, ART[a["componentType"]], a["count"] * BREIT[a["type"]], v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, BREIT[a["type"]]).copy()
                self.teile.append({"knoten": k["name"], "prim": p, "mat": self.j["materials"][p["material"]]["name"] if "material" in p else "",
                                   "felder": {n_: feld(i) for n_, i in p["attributes"].items()}, "norm": {n_: self.j["accessors"][i].get("normalized", False) for n_, i in p["attributes"].items()},
                                   "T": feld(p["indices"]).reshape(-1, 3).astype(np.int64)})

    def speichern(self, pfad=None):
        j, stuecke, ort = self.j, [], 0
        j["accessors"], j["bufferViews"] = [], []

        def dazu(a, art, ziel, norm=False):
            nonlocal ort
            b = a.tobytes()
            b += b"\0" * (-len(b) % 4)
            j["bufferViews"].append({"buffer": 0, "byteOffset": ort, "byteLength": len(b), "target": ziel})
            d = {"bufferView": len(j["bufferViews"]) - 1, "componentType": art, "count": len(a), "type": {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4"}[a.shape[1]]}
            if norm:
                d["normalized"] = True
            if ziel == 34962 and a.shape[1] == 3 and art == 5126:
                d["min"], d["max"] = [float(x) for x in a.min(0)], [float(x) for x in a.max(0)]
            j["accessors"].append(d)
            stuecke.append(b)
            ort += len(b)
            return len(j["accessors"]) - 1
        for t in self.teile:
            nutzt, neu = np.unique(t["T"], return_inverse=True)
            t["prim"]["attributes"] = {n: dazu(a[nutzt], {v: k for k, v in ART.items()}[a.dtype.type], 34962, t["norm"][n]) for n, a in t["felder"].items()}
            t["prim"]["indices"] = dazu(neu.reshape(-1, 1).astype(np.uint32), 5125, 34963)
        j["buffers"] = [{"byteLength": ort}]
        kopf = json.dumps(j, separators=(",", ":")).encode()
        kopf += b" " * (-len(kopf) % 4)
        with open(pfad or self.pfad, "wb") as f:
            f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(kopf) + ort, len(kopf), 0x4E4F534A) + kopf + struct.pack("<II", ort, 0x004E4942) + b"".join(stuecke))


# ------------------------------------------------------------------ Teile, die beim Bau gefehlt haben
def nehme(g, mat, knoten="r_"):
    return next(t for t in g.teile if t["knoten"].startswith(knoten) and t["mat"] == mat)


def licht_bei(g, mats, p, n):
    """Lichtkarte an der Stelle p auf einer Fläche mit Richtung n: So bekommt ein neues Teil das Licht seiner Umgebung"""
    best = (1e9, None)
    for t in g.teile:
        if t["mat"] not in mats or "TEXCOORD_1" not in t["felder"]:
            continue
        P = t["felder"]["POSITION"][t["T"]].astype(np.float64)
        N, _ = normalen(P)
        k = np.flatnonzero(N @ np.array(n, float) > .9)
        for i in k[np.argsort(np.abs(((p - P[k, 0]) * N[k]).sum(1)))[:60]]:
            M = np.linalg.lstsq(np.c_[P[i], np.ones(3)].T, np.r_[p, 1], rcond=None)[0]
            b = np.clip(M, 0, 1)
            b /= b.sum()
            d = np.linalg.norm(b @ P[i] - p)
            if d < best[0]:
                best = (d, b @ t["felder"]["TEXCOORD_1"][t["T"][i]])
    assert best[0] < .15, (g.pfad, mats, p, best)
    return best[1]


def flaeche_dazu(g, mat, ecken, n, farbe, uv2):
    """Ein Viereck, von der Seite n aus zu sehen. farbe linear wie in den Bauskripten, uv2 je Ecke oder einmal für alle"""
    t = nehme(g, mat)
    E = np.array(ecken, np.float32)
    n = np.array(n, float)
    if np.cross(E[1] - E[0], E[2] - E[0]) @ n < 0:
        E = E[::-1]
        uv2 = uv2[::-1] if np.ndim(uv2) == 2 else uv2
    q = len(t["felder"]["POSITION"])
    a = int(np.argmax(np.abs(n)))
    F = np.r_[np.array(farbe) ** (1 / 2.2), 1]
    neu = {"POSITION": E, "NORMAL": np.tile(n, (4, 1)), "TEXCOORD_0": np.delete(E, a, 1), "TEXCOORD_1": np.broadcast_to(uv2, (4, 2)), "COLOR_0": np.tile(np.round(F * 65535), (4, 1))}
    for k, v in t["felder"].items():
        t["felder"][k] = np.concatenate([v, np.asarray(neu[k]).astype(v.dtype)])
    t["T"] = np.concatenate([t["T"], [[q, q + 1, q + 2], [q, q + 2, q + 3]]])


def quader_dazu(g, mat, lo, hi, farbe, uv2):
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        for s, x in ((-1, lo[a]), (1, hi[a])):
            e = np.empty((4, 3))
            e[:, a] = x
            e[:, b] = [lo[b], hi[b], hi[b], lo[b]]
            e[:, c] = [lo[c], lo[c], hi[c], hi[c]]
            flaeche_dazu(g, mat, e, np.eye(3)[a] * s, farbe, uv2)


def ruecken(g, wahl, um, mats=None):
    """Verschiebt alle Ecken, für die wahl(P) stimmt"""
    z = 0
    for t in g.teile:
        if mats and t["mat"] not in mats or t["knoten"].startswith("Huelle"):
            continue
        P = t["felder"]["POSITION"]
        m = wahl(P)
        P[m] = um(P[m])
        z += int(m.sum())
    assert z, g.pfad
    return z


def teile_dazu(glbs):
    d = {os.path.basename(g.pfad)[5:-4]: g for g in glbs}
    oben, unten = (0, 1, 0), (0, -1, 0)
    for name, z0, rahmen in (("gang", 0, (.30, .13, .05)), ("foyer", 60, (.30, .13, .05)), ("filmfoyer", 120, (.30, .13, .05)), ("garage", 180, (.55, .24, .05))):
        g = d.get(name)
        if not g:
            continue
        for m in (-.72, .72):
            z = z0 + m
            # Schwelle über die Fuge zwischen Flur und Kabine
            uv = [licht_bei(g, ("gummi",), np.array([x, 0, z + s]), oben) for x, s in ((9.6, -.4), (9.75, -.4), (9.75, .4), (9.6, .4))]
            flaeche_dazu(g, "stahl", [(9.2, .006, z - .58), (9.41, .006, z - .58), (9.41, .006, z + .58), (9.2, .006, z + .58)], oben, (.30, .29, .28), np.array(uv))
            for x, s in ((9.2, -1), (9.41, 1)):
                flaeche_dazu(g, "stahl", [(x, 0, z - .58), (x, 0, z + .58), (x, .006, z + .58), (x, .006, z - .58)], (s, 0, 0), (.30, .29, .28), uv[0])
            # Sturz über der Tür, von innen
            uv = licht_bei(g, ("holz",), np.array([9.7, 2.05, z + .58]), (0, 0, -1))
            flaeche_dazu(g, "holz" if name != "garage" else "satin", [(9.394, 2.23, z - .58), (9.394, 2.23, z + .58), (9.394, 2.31, z + .58), (9.394, 2.31, z - .58)], (1, 0, 0), rahmen, uv)
            flaeche_dazu(g, "holz" if name != "garage" else "satin", [(9.205, 2.239, z - .58), (9.205, 2.239, z + .58), (9.394, 2.239, z + .58), (9.394, 2.239, z - .58)], unten, rahmen, uv)
        ruecken(g, lambda P: (abs(P[:, 0] - 9.4) < 1e-3) & (abs(P[:, 1] - 2.3) < 1e-3) & (abs(P[:, 2] - z0) < 1.4), lambda Q: Q * (0, 1, 1) + (9.382, 0, 0), ("stahl",))
        # Ruftafel: saß zwei Zentimeter vor dem Pfosten in der Luft
        ruecken(g, lambda P: (P[:, 0] > 9.165) & (P[:, 0] < 9.195) & (abs(P[:, 1] - 1.15) < .115) & (abs(P[:, 2] - z0) < .055), lambda Q: Q + (.021, 0, 0), ("chrom",))
    g = d.get("garage")
    if g:
        # Hinter dem Rolltor ist die Rampe dunkel: geschlossene Rückwand, der Boden läuft unter dem Tor durch, unten eine Gummilippe
        wand = licht_bei(g, ("beton",), np.array([-7.6, 1.5, 184.5]), (1, 0, 0))
        quader_dazu(g, "stahl", (-7.76, -.02, 176.7), (-7.698, 2.75, 183.3), (.012, .012, .013), wand)
        quader_dazu(g, "gummi", (-7.69, -.002, 176.99), (-7.652, .016, 183.01), (.014, .014, .015), wand)
        flaeche_dazu(g, "estrich", [(-7.6, 0, 176.9), (-7.72, 0, 176.9), (-7.72, 0, 183.1), (-7.6, 0, 183.1)], oben, (.066, .070, .076),
                     np.array([licht_bei(g, ("estrich",), np.array([x, 0, z]), oben) for x, z in ((-7.45, 176.9), (-7.55, 176.9), (-7.55, 183.1), (-7.45, 183.1))]))
    g = d.get("seite")
    if g:                                                             # Stirnseite der Lobbywand, zwei Millimeter Versatz zum Flur
        t = nehme(g, "matt")
        flaeche_dazu(g, "matt", [(4.98, 0, -6.0), (5.002, 0, -6.0), (5.002, 3.4, -6.0), (4.98, 3.4, -6.0)], (0, 0, -1), (.05, .05, .055), t["felder"]["TEXCOORD_1"][t["T"][0, 0]])
    g = d.get("test")
    if g:                                                             # sechs Zentimeter Luft bis zur Glaswand des Empfangs
        for mat, y, n, x0, x1 in (("estrich", 0, oben, 5, 12.5), ("beton", 3.4, unten, 5, 12.5)):
            farbe = nehme(g, mat)
            i = np.flatnonzero(np.abs(farbe["felder"]["POSITION"][:, 1] - y) < 1e-3)[0]
            c = (farbe["felder"]["COLOR_0"][i, :3] / 65535.0) ** 2.2
            flaeche_dazu(g, mat, [(x0, y, 55.94), (x1, y, 55.94), (x1, y, 56.0), (x0, y, 56.0)], n, c, np.array([licht_bei(g, (mat,), np.array([x, y, z]), n) for x, z in ((x0 + .1, 55.7), (x1 - .1, 55.7), (x1 - .1, 55.8), (x0 + .1, 55.8))]))
        for x, n, q in ((5.025, (1, 0, 0), (5.025, 1.5, 55.7)), (9.4, (-1, 0, 0), (9.6, 1.5, 55.94))):
            uv = licht_bei(g, ("matt",), np.array(q), (1, 0, 0) if x < 6 else (0, 0, -1))
            flaeche_dazu(g, "matt", [(x, 0, 55.94), (x, 0, 56.0), (x, 3.4, 56.0), (x, 3.4, 55.94)], n, (.05, .055, .066), uv)


# ------------------------------------------------------------------ Aufstellung wie in welt.gd
def lage(gier, x, y, z):
    c, s = math.cos(gier), math.sin(gier)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), np.array([x, y, z], float)


STEHT = {"raum_team": [lage(0, 0, 0, 0), lage(math.pi, 14.4, 0, 22.0)], "raum_chef": [lage(0, 0, 0, 0), lage(math.pi / 2, 3.2, 0, 36)], "raum_deko": [lage(0, 0, 0, 0), lage(math.pi / 2, 3.2, 0, 36)]}


# ------------------------------------------------------------------ Suche
@nb.njit(cache=True)
def schnitt(A, B, n):
    poly = np.empty((16, 3))
    m = 3
    for i in range(3):
        poly[i] = A[i]
    s = 1.0 if np.cross(B[1] - B[0], B[2] - B[0]) @ n > 0 else -1.0
    for e in range(3):
        a = B[e]
        q = np.cross(n, B[(e + 1) % 3] - a) * s
        aus = np.empty((16, 3))
        k = 0
        for i in range(m):
            p, r = poly[i], poly[(i + 1) % m]
            u, v = (p - a) @ q, (r - a) @ q
            if u >= 0:
                aus[k] = p
                k += 1
            if (u > 0 and v < 0) or (u < 0 and v > 0):
                aus[k] = p + (r - p) * (u / (u - v))
                k += 1
            if k >= 14:
                break
        m, poly = k, aus
        if m < 3:
            return 0, poly, 0.0
    f = np.zeros(3)
    for i in range(1, m - 1):
        f += np.cross(poly[i] - poly[0], poly[i + 1] - poly[0])
    return m, poly, abs(f @ n) / 2


@nb.njit(cache=True)
def zelle(P, N, Z, ids, lo, hi, zlo, zhi, tol, minf, raus, anz):
    for x in range(len(ids)):
        i = ids[x]
        n = N[i]
        for y in range(x + 1, len(ids)):
            j = ids[y]
            d = n @ N[j]
            if abs(d) < .9995 or (d < 0 and not (Z[i] or Z[j])) or abs((P[j, 0] - P[i, 0]) @ n) > .05:
                continue
            if (lo[i] > hi[j] + tol).any() or (lo[j] > hi[i] + tol).any():
                continue
            k, po, f = schnitt(P[i], P[j], n)
            if k < 3 or f < minf:
                continue
            c = np.zeros(3)
            g, kl = -1e9, 1e9
            for q in range(k):
                c += po[q] / k
                h = (po[q] - P[j, 0]) @ N[j] / d              # so hoch liegt i über j, entlang der Normalen von i
                g, kl = max(g, h), min(kl, h)
            if max(abs(g), abs(kl)) > tol or (c < zlo).any() or (c >= zhi).any():
                continue
            lang = 0.0
            for q in range(k):
                for r in range(q):
                    lang = max(lang, np.sqrt(((po[q] - po[r]) ** 2).sum()))
            if f / lang < max(.0012, 2.3 * abs(g + kl)):      # nur der Saum, den das Ausschneiden absichtlich stehen lässt
                continue
            if anz < len(raus):
                raus[anz] = np.array([float(i), float(j), f, (g + kl) / 2, c[0], c[1], c[2], d])
            anz += 1
    return anz


def normalen(P):
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    a = np.linalg.norm(n, axis=1)
    return n / np.maximum(a, 1e-30)[:, None], a / 2


def suche(P, Z, tol=NAH, minf=1e-5, weite=1.0):
    """Alle Paare übereinander liegender Dreiecke: i, j, Fläche, Höhe von i über j, Ort, Richtung"""
    N, A = normalen(P)
    gut = np.flatnonzero(A > minf)
    lo, hi = P.min(1), P.max(1)
    a = np.floor((lo[gut] - tol) / weite).astype(int)
    d = np.floor((hi[gut] + tol) / weite).astype(int) - a + 1
    n = d.prod(1)
    wer = np.repeat(gut, n)
    o = np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)
    dr = np.repeat(d, n, 0)
    z = np.stack([o // (dr[:, 1] * dr[:, 2]), o // dr[:, 2] % dr[:, 1], o % dr[:, 2]], 1) + np.repeat(a, n, 0)
    o = np.lexsort(z.T)
    z, wer = z[o], wer[o]
    g = np.flatnonzero(np.r_[True, (z[1:] != z[:-1]).any(1), True])
    raus, anz = np.empty((3000000, 8)), 0
    for u, v in zip(g[:-1], g[1:]):
        if v - u > 1:
            q = z[u] * weite
            anz = zelle(P, N, Z, wer[u:v], lo, hi, q.astype(float), q + weite, tol, minf, raus, anz)
    assert anz <= len(raus)
    return raus[:anz], N


def sichtbar(P, durch, C, n, strahlen=40):
    """Wie weit man von hier aus höchstens sieht: Verdecktes (Unterseiten, Rückwände) darf übereinander liegen"""
    from embreex import rtcore_scene as rs
    from embreex.mesh_construction import TriangleMesh
    s = rs.EmbreeScene()
    TriangleMesh(s, P[~durch].astype(np.float32))
    D = np.random.default_rng(1).normal(size=(strahlen, 3))
    D /= np.linalg.norm(D, axis=1)[:, None]
    weit = np.zeros(len(C))
    for d in D:
        q = np.where((n @ d)[:, None] < 0, -d, d) + n * .15
        q /= np.linalg.norm(q, axis=1)[:, None]
        weit = np.maximum(weit, np.minimum(np.asarray(s.run((C + n * .004).astype(np.float32), q.astype(np.float32), query="DISTANCE")), 50))
    return weit


# ------------------------------------------------------------------ Bereinigen
def dichten(glbs, runden=8, sag=print):
    for runde in range(runden):
        P, wo, Z, durch, teil = [], [], [], [], []
        for f, g in enumerate(glbs):
            for i, (B, v) in enumerate(STEHT.get(os.path.basename(g.pfad)[:-4], [lage(0, 0, 0, 0)])):
                for k, t in enumerate(g.teile):
                    if t["knoten"].startswith("Huelle"):
                        continue
                    n = len(t["T"])
                    P.append(t["felder"]["POSITION"][t["T"]].astype(np.float64) @ B.T + v)
                    wo.append(np.stack([np.full(n, f), np.full(n, k), np.arange(n), np.full(n, i)], 1))
                    Z.append(np.full(n, ZWEI(t["mat"], t["knoten"])))
                    durch.append(np.full(n, DURCH(t["mat"])))
                    teil.append(np.full(n, t["mat"].startswith("licht_")))
        P, wo, Z, durch, licht = (np.concatenate(x) for x in (P, wo, Z, durch, teil))
        R, N = suche(P, Z)
        i, j = R[:, 0].astype(int), R[:, 1].astype(int)
        R, i, j = (x[~durch[i] & ~durch[j]] for x in (R, i, j))
        beide = Z[i] | Z[j]
        weit = sichtbar(P, durch, R[:, 4:7], N[i])
        weit = np.where(beide, np.maximum(weit, sichtbar(P, durch, R[:, 4:7], -N[i])), weit)
        # gegenläufige Paare: nur die Seite zählt, auf die die einseitige Fläche schaut
        um = R[:, 7] < 0
        einseitig = um & ~Z[i]
        weit[einseitig] = sichtbar(P, durch, R[einseitig, 4:7], N[i[einseitig]]) if einseitig.any() else 0
        q = um & Z[i] & ~Z[j]
        weit[q] = sichtbar(P, durch, R[q, 4:7], N[j[q]]) if q.any() else 0
        s = weit > .3
        R, i, j = R[s], i[s], j[s]
        sag(f"Runde {runde}: {len(R)} sichtbare Überlagerungen, {R[:, 2].sum():.3f} m²")
        if os.environ.get("GENAU"):
            c = collections.Counter()
            for x, y, q in zip(i, j, R):
                c[tuple(sorted(f"{os.path.basename(glbs[wo[z_, 0]].pfad)[5:-4]}|{glbs[wo[z_, 0]].teile[wo[z_, 1]]['knoten']}|{glbs[wo[z_, 0]].teile[wo[z_, 1]]['mat']}" for z_ in (x, y)))] += q[2]
            for k, v in c.most_common(int(os.environ["GENAU"])):
                sag(f"     {v * 1e4:9.1f} cm²  {k[0]} <> {k[1]}")
        if not len(R):
            break
        # Inseln: zusammenhängende Dreiecke einer Ebene. Körper: alles, was an den Ecken zusammenhängt
        r = np.round(P.reshape(-1, 3) / 2e-5).astype(np.int64)
        _, ecke = np.unique(np.concatenate([r, np.repeat(wo[:, [0, 3]], 3, 0)], 1), axis=0, return_inverse=True)
        ecke = ecke.reshape(-1, 3)
        n = ecke.max() + 1
        _, k_ = connected_components(coo_matrix((np.ones(len(P) * 2), (np.r_[ecke[:, 0], ecke[:, 1]], np.r_[ecke[:, 1], ecke[:, 2]])), (n, n)), False)
        koerper = k_[ecke[:, 0]]
        A = normalen(P)[1]
        ebene = np.round(N / .004).astype(np.int64)
        d = np.round((N * (P[:, 0] - P[np.unique(koerper, return_index=True)[1]][koerper, 0])).sum(1) / 2e-4).astype(np.int64)
        _, insel = np.unique(np.c_[koerper, ebene, d], axis=0, return_inverse=True)
        insel = insel.ravel()
        gross = np.bincount(insel, A)
        lo, hi = np.full((koerper.max() + 1, 3), 1e9), np.full((koerper.max() + 1, 3), -1e9)
        for x in range(3):
            np.minimum.at(lo, koerper, P[:, x])
            np.maximum.at(hi, koerper, P[:, x])
        # Höhe von i über j aus Sicht der sichtbaren Seite
        h = R[:, 3].copy()
        kipp = um[s] & Z[i] & ~Z[j]
        h[kipp] = -h[kipp]
        mehrfach = np.array([len(STEHT.get(os.path.basename(g.pfad)[:-4], [0])) for g in glbs])
        oben = h > GLEICH
        tie = np.abs(h) <= GLEICH
        rang = lambda x: np.stack([mehrfach[wo[x, 0]] == 1, ~licht[x], gross[insel[x]], insel[x]], 1).astype(float)
        a, b = rang(i), rang(j)
        # kleinerer Rang gewinnt; aus Räumen, die zweimal stehen, wird möglichst nichts ausgeschnitten
        kl = np.zeros(len(i), bool)
        offen = np.ones(len(i), bool)
        for x in range(4):
            if x == 0:
                w = (wo[i, 0] != wo[j, 0]) & (a[:, 0] != b[:, 0])
            else:
                w = a[:, x] != b[:, x]
            kl[offen & w] = (a[:, x] < b[:, x])[offen & w]
            offen &= ~w
        oben = np.where(tie, kl, oben)
        o, u = np.where(oben, i, j), np.where(oben, j, i)
        abst = np.abs(h)
        richt = np.where(kipp[:, None], N[j], N[i])
        raus, schneiden = {}, collections.defaultdict(list)
        for x in range(len(o)):
            ko, ku = koerper[o[x]], koerper[u[x]]
            if abst[x] > GLEICH:
                nn = richt[x]
                g = hi[ko] - lo[ko]
                dick = np.abs(nn) @ g
                if ko != ku and (g.max() < 3.2 or dick < .03) and runde < runden - 2:
                    v = raus.get((ko, tuple(np.round(nn, 2))))
                    if v is None or HERAUS - abst[x] > v[0]:
                        raus[(ko, tuple(np.round(nn, 2)))] = (HERAUS - abst[x], nn, P[u[x], 0], abst[x])
                    continue
            schneiden[u[x]].append((o[x], abst[x]))
        sag(f"  {len(raus)} Teile rücken heraus, {len(schneiden)} Dreiecke werden beschnitten")
        # herausrücken: alle Ecken des Körpers oberhalb der unteren Fläche
        nach = np.argsort(koerper, kind="stable")
        ab = np.searchsorted(koerper[nach], np.arange(koerper.max() + 2))
        beweg = collections.defaultdict(dict)
        for (ko, _), (weg, nn, p0, hoch) in raus.items():
            alle = nach[ab[ko]:ab[ko + 1]]
            for f, k, inst in np.unique(wo[alle][:, [0, 1, 3]], axis=0):
                B, v = STEHT.get(os.path.basename(glbs[f].pfad)[:-4], [lage(0, 0, 0, 0)])[inst]
                q = alle[(wo[alle][:, [0, 1, 3]] == (f, k, inst)).all(1)]
                e = np.unique(glbs[f].teile[k]["T"][wo[q, 2]])
                p = glbs[f].teile[k]["felder"]["POSITION"][e] @ B.T + v
                for x in e[(p - p0) @ nn > hoch * .5 - 1e-6]:
                    beweg[(f, k)].setdefault(int(x), {})[tuple(np.round(nn, 2))] = (B.T @ nn) * weg
        for (f, k), l in beweg.items():
            pos = glbs[f].teile[k]["felder"]["POSITION"]
            for e, v in l.items():
                pos[e] += np.sum(list(v.values()), 0).astype(np.float32)
        # ausschneiden
        neu = collections.defaultdict(list)
        weg = collections.defaultdict(set)
        bewegt = {x for ko, _ in raus for x in nach[ab[ko]:ab[ko + 1]]}
        ebenen, formen = {}, {}
        for x, l in schneiden.items():
            if x in bewegt or any(w in bewegt for w, _ in l):
                continue                                              # nächste Runde, wenn alles steht
            f, k, t, inst = wo[x]
            if (f, k, t) in weg[(f, k)]:
                continue
            if insel[x] not in ebenen:                                # alle Dreiecke einer Insel rechnen in derselben Ebene
                e1 = P[x, 1] - P[x, 0]
                e1 /= np.linalg.norm(e1)
                ebenen[insel[x]] = (P[x, 0], np.stack([e1, np.cross(N[x], e1)]))
            mitte, E = ebenen[insel[x]]
            flach = lambda p: (p - mitte) @ E.T
            T2 = flach(P[x])
            dr = shapely.Polygon(T2)
            saum = max(SAUM, 4 * max(ab_ for _, ab_ in l) if max(ab_ for _, ab_ in l) > GLEICH else 0)
            # alle Dreiecke der Gewinnerinseln, damit an ihren inneren Kanten kein Steg stehen bleibt
            selbst = [z_ for z_, _ in l if insel[z_] == insel[x]]     # ein Strich, der sich selbst überdeckt: nur das obere Dreieck zählt, nicht der ganze Strich
            s_ = (insel[x], frozenset(insel[z_] for z_, _ in l), round(saum, 5), tuple(selbst))
            if s_ not in formen:
                y = np.unique(np.concatenate([insel_dreiecke(insel, z_) for z_, _ in l if insel[z_] != insel[x]] + [np.array(selbst, int)]))
                formen[s_] = shapely.union_all(shapely.buffer(shapely.polygons(flach(P[y])), 1e-6, join_style="mitre")).buffer(-saum, join_style="mitre")
            a_, b_ = T2.min(0) - .01, T2.max(0) + .01
            w = shapely.clip_by_rect(formen[s_], a_[0], a_[1], b_[0], b_[1])
            drin = dr.intersection(w)
            if drin.area < 4e-6:
                continue
            rest = dr.difference(w)
            weg[(f, k)].add((f, k, t))
            M = np.linalg.inv(np.c_[T2, np.ones(3)])
            for form, tief in ((rest, 0.0), (drin, DAHINTER)):
                for g in getattr(form, "geoms", [form]):
                    if g.geom_type != "Polygon" or g.area < 1e-8:
                        continue
                    ringe = [np.array(z_.coords)[:-1] for z_ in (g.exterior, *g.interiors)]
                    v2 = np.concatenate(ringe)
                    tri = mapbox_earcut.triangulate_float64(v2, np.cumsum([len(z_) for z_ in ringe]).astype(np.uint32)).reshape(-1, 3)
                    neu[(f, k)].append((t, np.c_[v2, np.ones(len(v2))] @ M, tri, tief))
        for (f, k), l in neu.items():
            t = glbs[f].teile[k]
            q = len(t["felder"]["POSITION"])
            felder, dazu = {n_: [a_] for n_, a_ in t["felder"].items()}, []
            for alt, B_, tri, tief in l:
                ec = t["T"][alt]
                pa = t["felder"]["POSITION"][ec].astype(np.float64)
                n3 = np.cross(pa[1] - pa[0], pa[2] - pa[0])
                n3 /= np.linalg.norm(n3)
                for n_, a_ in t["felder"].items():
                    v = B_ @ a_[ec].astype(np.float64)
                    if n_ == "TEXCOORD_1" and any(z_ in t["mat"] for z_ in ("punkt", "schrift", "tasten")) or n_ == "COLOR_0" and t["mat"].startswith("atelier"):
                        v = a_[ec][np.argmax(B_, 1)]                  # Nummern (Lichtpunkt, Stoff) lassen sich nicht mischen
                    if n_ == "POSITION":
                        v = v - n3 * tief
                    felder[n_].append(np.round(v).astype(a_.dtype) if a_.dtype.kind == "u" else v.astype(a_.dtype))
                p2 = B_ @ pa
                dreh = np.cross(p2[tri[:, 1]] - p2[tri[:, 0]], p2[tri[:, 2]] - p2[tri[:, 0]]) @ n3 if len(tri) else np.zeros(0)
                tri = np.where(dreh[:, None] < 0, tri[:, ::-1], tri)[np.abs(dreh) > 1e-10]
                dazu.append(tri.astype(np.int64) + q)
                q += len(B_)
            t["felder"] = {n_: np.concatenate(a_) for n_, a_ in felder.items()}
            bleibt = np.ones(len(t["T"]), bool)
            bleibt[[x[2] for x in weg[(f, k)]]] = False
            t["T"] = np.concatenate([t["T"][bleibt], *dazu])
        _inseln.clear()


_inseln = {}


def insel_dreiecke(insel, x):
    if not _inseln:
        o = np.argsort(insel, kind="stable")
        _inseln["o"], _inseln["ab"] = o, np.searchsorted(insel[o], np.arange(insel.max() + 2))
    k = insel[x]
    return _inseln["o"][_inseln["ab"][k]:_inseln["ab"][k + 1]]


if __name__ == "__main__":
    ordner = sys.argv[1]
    nur = os.environ.get("NUR", "").split(",") if os.environ.get("NUR") else None
    glbs = [Glb(p) for p in sorted(glob.glob(os.path.join(ordner, "raum_*.glb"))) if not nur or os.path.basename(p)[5:-4] in nur]
    vorher = sum(len(t["T"]) for g in glbs for t in g.teile)
    teile_dazu(glbs)
    dichten(glbs)
    for g in glbs:
        g.speichern()
    print("Dreiecke", vorher, "->", sum(len(t["T"]) for g in glbs for t in g.teile))
