"""Liest das Originalmodell „Atelier 07“ (GLB vom Hausherrn) und macht daraus Netze für die Brille: gleiche Formen, gleiche Texturen,
nur ohne Dreiecke, die man nicht sieht. Die Datei selbst liegt nicht im Repo.

  teile(GLB)      alle Einzelteile in App-Koordinaten (y hoch, Balkon nach -z, Eingangstür bei z = Z0)
  aufbereiten()   vereinfacht, nach Räumen getrennt, Flächen (Lichtkarte) und Kleinteile (Licht je Ecke)
  tafeln()        Farbtexturen als zwei Stapel, das Relief der Normalenkarten ist eingerechnet

Braucht: pip install meshoptimizer numpy scipy opencv-python-headless
"""
import ctypes as C
import json
import math
import struct

import cv2
import numpy as np

Z0 = 244.1
WARM = ("Glow_fff2cd", "Glow_ffe09a")
GLAS = ("Scheibe", "Glas", "Rauchglas")
SCHRIFT = ("Gravur", "Ziffern", "Etiketten")
LAUB = ("Laub", "Staude", "Bogenhanf")
WEG = ("Abendsee", "Pixelmeer")                             # hier laufen in der App echte Bildschirme
GROSS = ("Eiche", "Nussbaum", "Marmor", "Terrazzo")         # 2048er Stapel, alles andere 1024
SPIEGEL_Z = Z0 - .141                                       # Vorderseite der Badspiegel
SPIEGEL = [((8.571, 1.765), .398), ((9.535, 1.765), .398)]  # Mitte (x, y) und Halbmesser der Glasfläche, wird beim Lesen geprüft


# ------------------------------------------------------------------ Lesen
class Original:
    def __init__(self, pfad):
        b = open(pfad, "rb").read()
        assert b[:4] == b"glTF"
        n = struct.unpack("<I", b[12:16])[0]
        self.j = json.loads(b[20:20 + n])
        self.b = memoryview(b)[28 + n:]

    def sicht(self, i):
        v = self.j["bufferViews"][i]
        o = v.get("byteOffset", 0)
        return self.b[o:o + v["byteLength"]]

    def feld(self, i):
        a = self.j["accessors"][i]
        art = {5126: np.float32, 5121: np.uint8, 5123: np.uint16, 5125: np.uint32}[a["componentType"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(self.sicht(a["bufferView"]), art, a["count"] * k, a.get("byteOffset", 0)).reshape(-1, k)

    def bild(self, name):
        i = next(m for m in self.j["images"] if m["name"] == name)
        return cv2.imdecode(np.frombuffer(self.sicht(i["bufferView"]), np.uint8), cv2.IMREAD_UNCHANGED)

    def stoff(self, name):
        m = next(m for m in self.j["materials"] if m["name"] == name)
        p = m["pbrMetallicRoughness"]
        t = lambda x: self.j["images"][self.j["textures"][x["index"]]["source"]]["name"] if x else None
        return {"farbe": t(p.get("baseColorTexture")) or t(m.get("emissiveTexture")), "relief": t(m.get("normalTexture")), "relief_kraft": m.get("normalTexture", {}).get("scale", 1),
                "rau": t(p.get("metallicRoughnessTexture")), "rauheit": p.get("roughnessFactor", 1), "metall": p.get("metallicFactor", 1), "zwei": m.get("doubleSided", False)}

    def teile(self):
        eltern = {}
        for i, x in enumerate(self.j["nodes"]):
            for k in x.get("children", []):
                eltern[k] = x["name"]
        for i, x in enumerate(self.j["nodes"]):
            if "mesh" not in x:
                continue
            assert not set(x) - {"name", "translation", "mesh", "extras"}, x
            v = np.array(x.get("translation", (0, 0, 0)), np.float64) + (0, 0, Z0)
            for q in self.j["meshes"][x["mesh"]]["primitives"]:
                a = q["attributes"]
                P = self.feld(a["POSITION"]) + v
                yield {"obj": x["name"], "gruppe": eltern[i], "mat": self.j["materials"][q["material"]]["name"], "P": P, "N": self.feld(a["NORMAL"]).astype(np.float64),
                       "C": self.feld(a["COLOR_0"])[:, :3] / 255.0, "U": self.feld(a["TEXCOORD_0"]).astype(np.float64) if "TEXCOORD_0" in a else np.zeros((len(P), 2)),
                       "T": self.feld(q["indices"]).reshape(-1, 3).astype(np.int64)}


# ------------------------------------------------------------------ Werkzeug
def vereinfachen(T, P, A, w, fehler):
    """meshoptimizer: Fehler in Metern, Naht und Rand bleiben zusammen"""
    from meshoptimizer import simplifier
    f = simplifier.lib.meshopt_simplifyWithAttributes
    z, p = C.c_size_t, C.c_void_p
    f.restype, f.argtypes = z, [p, p, z, p, z, z, p, z, p, z, p, z, C.c_float, C.c_uint, p]
    I = np.ascontiguousarray(T.ravel(), np.uint32)
    P, A, w = np.ascontiguousarray(P - P.mean(0), np.float32), np.ascontiguousarray(A, np.float32), np.asarray(w, np.float32)
    d = np.empty_like(I)
    q = lambda x: x.ctypes.data_as(p)
    n = f(q(d), q(I), len(I), q(P), len(P), 12, q(A), A.shape[1] * 4, q(w), len(w), None, 3, fehler, 4, None)
    return d[:n].reshape(-1, 3).astype(np.int64)


def stuecke(P, T):
    """Nummer des zusammenhängenden Stücks je Dreieck, Ecken nach Lage verschweißt"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, inv = np.unique(np.round(P, 4), axis=0, return_inverse=True)
    t = inv.ravel()[T]
    m = t.max() + 1
    _, l = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(m, m)), directed=False)
    return np.unique(l[t[:, 0]], return_inverse=True)[1], t


def straff(q, T=None):
    """nur benutzte Ecken, gleiche zusammengelegt"""
    T = q["T"] if T is None else T
    felder = [f for f in ("P", "N", "C", "U", "L") if f in q]
    x = np.concatenate([q[f][T.ravel()] for f in felder], 1).astype(np.float32)
    x = np.round(x, 5)
    _, erst, inv = np.unique(np.ascontiguousarray(x).view(np.dtype((np.void, x.dtype.itemsize * x.shape[1]))).ravel(), return_index=True, return_inverse=True)
    k = T.ravel()[erst]
    t = inv.reshape(-1, 3)
    return {**q, **{f: q[f][k] for f in felder}, "T": t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]}


def flaeche(P, T):
    return np.linalg.norm(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), axis=1) / 2


def raum_von(o, m, n):
    """Raum eines Dreiecks aus dem Baukörper nach seiner Mitte"""
    x, z = m[:, 0], m[:, 2] - Z0
    r = np.where(x > 7.5, np.where(z < -3.045, "schlafen", "bad"), "wohnen").astype(object)
    r[(z < -8.29) & (n[:, 2] < -.5) | (z < -8.37)] = "balkon"
    return r


def ausschneiden(q, mitte, rad, z, seg=32):
    """Schneidet ein rundes Loch in alles, was hinter der Ebene z liegt (für die Badspiegel)"""
    e = [(mitte[0] + rad * math.cos(a), mitte[1] + rad * math.sin(a)) for a in [i * 2 * math.pi / seg for i in range(seg)]]
    felder = [f for f in ("P", "N", "C", "U") if f in q]
    X = np.concatenate([q[f] for f in felder], 1)
    T = q["T"]
    t = q["P"][T]
    nah = (t[..., 2].max(1) > z - 1e-4) & (t[..., 0].min(1) < mitte[0] + rad) & (t[..., 0].max(1) > mitte[0] - rad) & (t[..., 1].min(1) < mitte[1] + rad) & (t[..., 1].max(1) > mitte[1] - rad)
    if not nah.any():
        return q
    neu, ecken = [], [X]
    n = len(X)
    for tri in T[nah]:
        rest = [X[k] for k in tri]
        for i in range(seg):
            a, b = e[i], e[(i + 1) % seg]
            s = [(b[0] - a[0]) * (v[1] - a[1]) - (b[1] - a[1]) * (v[0] - a[0]) for v in rest]      # > 0: innen
            for halb in (-1, 1):
                p = []
                for k in range(len(rest)):
                    u, v, du, dv = rest[k], rest[(k + 1) % len(rest)], halb * s[k], halb * s[(k + 1) % len(rest)]
                    if du >= 0:
                        p.append(u)
                    if du * dv < 0:
                        p.append(u + (v - u) * du / (du - dv))
                if halb < 0 and len(p) > 2 and min(s) < -1e-9:
                    ecken.append(np.array(p))
                    neu += [(n, n + k, n + k + 1) for k in range(1, len(p) - 1)]
                    n += len(p)
                if halb > 0:
                    innen = p
            rest = innen
            if len(rest) < 3:
                break
    X = np.concatenate(ecken)
    aus, o = {**q, "T": np.concatenate([T[~nah], np.array(neu, np.int64).reshape(-1, 3)])}, 0
    for f in felder:
        aus[f] = X[:, o:o + q[f].shape[1]]
        o += q[f].shape[1]
    f = flaeche(aus["P"], aus["T"])
    aus["T"] = aus["T"][f > 1e-9]
    return aus


# ------------------------------------------------------------------ Aufbereiten
def farben_glatt(q, k):
    """Das Original dunkelt Ecken und Kanten in den Eckenfarben ab. Das macht hier die Lichtkarte, sonst wäre es doppelt.
    Stücke mit nur einem Farbton bekommen ihren hellen Grundton, Muster und Blätter bleiben."""
    C_ = q["C"].copy()
    zu = np.zeros(len(C_), np.int64)
    zu[q["T"].ravel()] = np.repeat(k, 3)
    o = np.argsort(zu, kind="stable")
    grenzen = np.flatnonzero(np.diff(zu[o])) + 1
    for v in np.split(o, grenzen):
        c = C_[v]
        h = c.sum(1)
        ref = c[np.argsort(h)[int(len(h) * .85)]]
        ton = c / np.maximum(h[:, None], 1e-3)
        if h.max() < .06 or (np.abs(ton - ref / max(ref.sum(), 1e-3)).max(1) < .035).mean() > .97:
            C_[v] = ref
    return C_


def aufbereiten(orig, fehler=.0005, sag=print):
    """Liefert je Raum eine Liste von Netzen {obj, mat, klasse, P, N, C, U, T}; klasse: flach, punkt, glas, warm, neon, schrift, spiegel"""
    raeume = {"wohnen": [], "schlafen": [], "bad": [], "balkon": []}
    fest = {"Gaming": "wohnen", "Wohnen": "wohnen", "Kueche": "wohnen", "Eingang": "wohnen", "Schlafzimmer": "schlafen", "Bad": "bad", "Balkon": "balkon"}
    anker, vorher, nachher = {}, 0, 0
    for q in orig.teile():
        if q["gruppe"] == "Aussicht" or q["obj"] in ("Stadthimmel", "Dachlandschaft"):
            continue
        s = orig.stoff(q["mat"])
        if q["mat"] in WEG:
            anker[q["mat"]] = {"lo": q["P"].min(0).tolist(), "hi": q["P"].max(0).tolist()}
            continue
        vorher += len(q["T"])
        k, _ = stuecke(q["P"], q["T"])
        laub = q["mat"] in LAUB
        glueht = q["mat"].startswith("Glow_")
        if not laub and not glueht and q["mat"] not in SCHRIFT:
            q["C"] = farben_glatt(q, k)
        A = np.concatenate([q["N"], q["C"], q["U"]], 1)
        q["T"] = vereinfachen(q["T"], q["P"], A, [.0025] * 3 + ([.0015] * 3 if laub else [.003] * 3) + [.004] * 2, fehler)
        f = flaeche(q["P"], q["T"])
        q["T"] = q["T"][f > 1e-10]
        if q["obj"] == "Waschtisch" and q["mat"] == "Spiegel":
            continue                                        # dahinter steht das Bad gespiegelt
        k, t = stuecke(q["P"], q["T"])
        f = flaeche(q["P"], q["T"])
        p = q["P"][q["T"]]
        lang = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1)
        n = k.max() + 1
        ganz = np.bincount(k, f, n)
        mittel = np.bincount(k, f * lang, n) / np.maximum(ganz, 1e-12)
        if q["mat"] in GLAS:
            art = np.full(n, "glas", object)
        elif glueht:
            art = np.full(n, "warm" if q["mat"] in WARM else "neon", object)
        elif q["mat"] in SCHRIFT:
            art = np.full(n, "schrift", object)
        elif q["mat"] == "Spiegel":
            art = np.full(n, "spiegel", object)
        elif laub:
            art = np.full(n, "punkt", object)
        else:
            art = np.where((ganz > .12) | (mittel > .06) & (ganz > .0025), "flach", "punkt").astype(object)
        # Offene Flächen (Blätter, Vorhänge) sieht man von beiden Seiten, geschlossene Körper nur von außen
        kanten = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
        _, inv, zahl = np.unique(kanten, axis=0, return_inverse=True, return_counts=True)
        rand = (zahl[inv.ravel()] == 1).reshape(3, -1).any(0)
        offen = np.bincount(k, rand, n) > 0
        zwei = (offen & s["zwei"]) | laub
        m = p.mean(1)
        nn = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12)
        raum = np.full(len(k), fest[q["gruppe"]], object) if q["gruppe"] in fest else np.full(len(k), "wohnen", object) if q["obj"] == "Zimmertueren" else raum_von(q["obj"], m, nn)
        for r in raeume:
            for a in np.unique(art):
                for z in (False, True):
                    w = (raum == r) & (art[k] == a) & (zwei[k] == z)
                    if w.any():
                        x = straff({**q, "T": q["T"][w]})
                        x.update(klasse=a, zwei=z)
                        if a in ("flach", "punkt", "schrift"):
                            for mitte, rad in SPIEGEL:
                                x = ausschneiden(x, mitte, rad, SPIEGEL_Z)
                        if len(x["T"]):
                            raeume[r].append(x)
                            nachher += len(x["T"])
    sag("Dreiecke", vorher, "->", nachher, {r: (sum(len(x["T"]) for x in l), len({x["obj"] for x in l})) for r, l in raeume.items()})
    return raeume, anker


def sichtbare(raeume, anzahl=420, sag=print):
    """Wirft weg, was von keiner Stelle in den Räumen aus zu sehen ist: Unterseiten der Dielen, Wandinneres, Schrankrücken"""
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(7)
    alle = [x for l in raeume.values() for x in l]
    dicht = [x for x in alle if x["klasse"] not in ("glas", "schrift")]
    S = rtcore_scene.EmbreeScene()
    for x in dicht:
        TriangleMesh(S, x["P"][x["T"]].astype(np.float32))
    kaesten = [((.02, .06, -8.15), (7.35, 2.92, -.05), .50), ((7.62, .06, -8.15), (11.75, 2.92, -3.15), .22), ((7.62, .06, -2.95), (11.75, 2.92, -.05), .14), ((0, .06, -10.1), (7.5, 2.4, -8.45), .14)]
    A = np.concatenate([r.uniform(lo, hi, (int(anzahl * 1.6 * t), 3)) for lo, hi, t in kaesten]) + (0, 0, Z0)
    # Punkte in Möbeln oder Wänden zählen nicht: Der nächste Treffer zeigt dort überall Rückseiten
    ri = r.normal(size=(24, 3))
    ri /= np.linalg.norm(ri, axis=1, keepdims=True)
    O = np.repeat(A, len(ri), 0).astype(np.float32)
    D = np.tile(ri, (len(A), 1)).astype(np.float32)
    h = S.run(O, D, query="INTERSECT", output=True)
    getroffen = h["primID"] >= 0
    innen = (getroffen & ((h["Ng"] * D).sum(1) > 0)).reshape(len(A), -1).mean(1)
    # embree dreht Ng je nach Fassung: die Mehrheit der Punkte liegt sicher in der Luft
    if np.median(innen) > .5:
        innen = 1 - innen
    A = A[innen < .35]
    vorher = nachher = 0
    for x in alle:
        T, P = x["T"], x["P"]
        vorher += len(T)
        if x["klasse"] in ("glas", "schrift", "neon", "warm", "spiegel"):
            nachher += len(T)
            continue
        p = P[T]
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        sieht = np.zeros(len(T), bool)
        f = flaeche(P, T)
        for runde in range(560):
            offen = np.flatnonzero(~sieht if runde < 60 else ~sieht & (f > .0015))      # große Dreiecke schauen oft nur mit einer Ecke hervor
            if not len(offen):
                break
            w = r.dirichlet((1, 1, 1) if runde % 3 else (.25, .25, .25), len(offen))
            m = np.einsum("nk,nkj->nj", w, p[offen])
            a = A[r.integers(0, len(A), 12 if runde < 60 else 8)]
            d = a[None] - m[:, None]
            l = np.linalg.norm(d, axis=2)
            d /= l[..., None]
            v = np.einsum("nkj,nj->nk", d, n[offen])
            seite = np.sign(v) if x["zwei"] else np.ones_like(v)
            i, k = np.nonzero(np.abs(v) > .01 if x["zwei"] else v > .01)
            if not len(i):
                continue
            o = (m[i] + n[offen][i] * (seite[i, k] * .0012)[:, None]).astype(np.float32)
            frei = S.run(o, d[i, k].astype(np.float32), dists=(l[i, k] - .002).astype(np.float32), query="OCCLUDED")
            frei = frei if frei.dtype == bool else frei < 0
            sieht[offen[np.unique(i[frei])]] = True
        # Nachbarn sichtbarer Dreiecke bleiben, damit nirgends ein Spalt aufgeht
        _, inv = np.unique(np.round(P, 4), axis=0, return_inverse=True)
        t = inv.ravel()[T]
        ecke = np.zeros(t.max() + 1, bool)
        ecke[t[sieht]] = True
        klein = f < .02
        bleibt = sieht | ecke[t].any(1) & klein
        x.update(straff(x, T[bleibt]) if bleibt.any() else {"T": T[:0]})
        nachher += int(bleibt.sum())
    for r_ in raeume:
        raeume[r_] = [x for x in raeume[r_] if len(x["T"])]
    sag("Sichtbar", nachher, "von", vorher, "Blickpunkte", len(A), {r_: sum(len(x["T"]) for x in l) for r_, l in raeume.items()})
    return raeume


# ------------------------------------------------------------------ Texturen
def relief(orig, name, kraft, g):
    """Licht von links oben auf die Normalenkarte, im Mittel 1"""
    n = orig.bild(name)[..., ::-1].astype(np.float32) / 127.5 - 1
    n = cv2.resize(n, g, interpolation=cv2.INTER_AREA)
    l = np.array([-.42, .50, .757])
    s = (n[..., 0] * l[0] * kraft + n[..., 1] * l[1] * kraft + np.maximum(n[..., 2], .1) * l[2]) / np.sqrt((n[..., 0] ** 2 + n[..., 1] ** 2) * kraft ** 2 + n[..., 2] ** 2) / l[2]
    return np.clip(s / s.mean(), .45, 1.6)[..., None]


def tafeln(orig, stoffe, ordner):
    """Stapelt die Farbtexturen; liefert je Stoff [Ebene (gross + 100), Glanz, Metall, Rauheit]"""
    gross, klein, schrift, werte, schon = [], [], [], {}, {}
    weiss = np.full((1024, 1024, 3), 255, np.uint8)
    klein.append(weiss)
    for name in stoffe:
        s = orig.stoff(name)
        rau = s["rauheit"] * (orig.bild(s["rau"])[..., 1].mean() / 255 if s["rau"] else 1)
        if name in SCHRIFT:
            a = orig.bild(s["farbe"])
            schrift.append(cv2.resize(a, (2048, 1024), interpolation=cv2.INTER_AREA))
            werte[name] = [200 + len(schrift) - 1, 0, 0, 1]
            continue
        e = 0
        if s["farbe"]:
            kraft = .22 if s["relief_kraft"] < .4 else .85 if s["farbe"] == "Glasur_C" else s["relief_kraft"]      # ähnliche teilen sich eine Ebene
            schl = (s["farbe"], s["relief"], round(kraft, 2))
            if schl not in schon:
                a = orig.bild(s["farbe"])
                a = cv2.cvtColor(a, cv2.COLOR_GRAY2BGR) if a.ndim == 2 else a[..., :3]
                viel = any(s["farbe"].startswith(x) for x in GROSS)
                g = (2048, 2048) if viel else (1024, 1024)
                lin = (cv2.resize(a, g, interpolation=cv2.INTER_AREA if max(a.shape) > g[0] else cv2.INTER_CUBIC).astype(np.float32) / 255) ** 2.2
                if s["relief"]:
                    lin = lin * relief(orig, s["relief"], kraft, g)
                b = (np.clip(lin, 0, 1) ** (1 / 2.2) * 255 + .5).astype(np.uint8)
                (gross if viel else klein).append(b)
                schon[schl] = 99 + len(gross) if viel else len(klein) - 1
            e = schon[schl]
        if name == "System":                                 # leuchtet selbst
            s["metall"] = -1
        werte[name] = [e, round(float(.04 * (1 - rau) ** 2 * 4 + .01), 4), round(s["metall"], 2), round(float(rau), 3)]

    def legen(l, spalten, name, art):
        z = math.ceil(len(l) / spalten)
        h, b, k = l[0].shape
        t = np.full((z * h, spalten * b, k), 255, np.uint8)
        for i, x in enumerate(l):
            t[i // spalten * h:(i // spalten + 1) * h, i % spalten * b:(i % spalten + 1) * b] = x
        cv2.imwrite(f"{ordner}/{name}.{art}", t, [cv2.IMWRITE_JPEG_QUALITY, 90] if art == "jpg" else [cv2.IMWRITE_PNG_COMPRESSION, 9])
        return [spalten, z]
    lage = {"gross": legen(gross, 2, "atelier_gross", "jpg"), "klein": legen(klein, 5, "atelier_klein", "jpg"), "schrift": legen(schrift, 1, "atelier_schrift", "png")}
    return werte, lage, (len(gross), len(klein), len(schrift))
