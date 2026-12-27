"""Säubert Lightmaps an UV-Kanten: nur ganz überdeckte Texel zählen, alles andere übernimmt den nächsten Nachbarn.

Danach rücken die UV-Ränder um gut ein Texel nach innen, damit MSAA beim Hinausrechnen
über eine Kante nicht in der Nachbarinsel landet (sonst glitzern Nähte).

Aufruf: python3 kanten.py ORDNER_MIT_RAW buero_roh.glb buero.glb
"""
import glob
import json
import os
import struct
import sys

import cv2
import numpy as np
from scipy import ndimage

ORDNER, GLB, ZIEL = sys.argv[1:4]
roh = bytearray(open(GLB, "rb").read())
n = struct.unpack("<I", roh[12:16])[0]
j = json.loads(roh[20:20 + n])
binaer = memoryview(bytes(roh))[28 + n:]
ART = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}
KOMP = {"SCALAR": 1, "VEC2": 2}


def lesen(i):
    a = j["accessors"][i]
    b = j["bufferViews"][a["bufferView"]]
    o = b.get("byteOffset", 0) + a.get("byteOffset", 0)
    k = KOMP[a["type"]]
    return np.frombuffer(binaer, ART[a["componentType"]], a["count"] * k, o).reshape(-1, k)


netze = {m["name"]: m for m in j["meshes"]}
S = 4
for pfad in sorted(glob.glob(os.path.join(ORDNER, "licht_*_a_*.raw"))):
    name = os.path.basename(pfad).split("_")[1]
    if name == "boden":
        continue
    g = int(pfad.rsplit("_", 1)[1].split("x")[0])
    deck = np.zeros((g * S, g * S), np.uint8)
    for p in netze[name]["primitives"]:
        uv = lesen(p["attributes"]["TEXCOORD_1"])[lesen(p["indices"])[:, 0]].reshape(-1, 3, 2) * g * S - .5
        for d in np.round(uv * 16).astype(np.int32):
            cv2.fillConvexPoly(deck, d, 1, cv2.LINE_8, 4)
    anteil = deck.reshape(g, S, g, S).mean((1, 3))
    voll = anteil > .999
    insel, zahl = ndimage.label(anteil > 0, structure=np.ones((3, 3)))
    hat = np.zeros(zahl + 1, bool)
    hat[np.unique(insel[voll])] = True
    quelle = voll | ((anteil > 0) & ~hat[insel])
    iy, ix = ndimage.distance_transform_edt(~quelle, return_distances=False, return_indices=True)
    for q in (pfad, pfad.replace("_a_", "_b_")):
        a = np.fromfile(q, np.float16).reshape(g, g, 3)
        a[iy, ix].tofile(q)
    print(name, g, "Inseln", zahl, "ohne volles Texel", int(zahl - hat[1:].sum()), flush=True)


def einruecken(netz, g, texel=1.6):
    prim = netz["primitives"]
    uvs = [lesen(p["attributes"]["TEXCOORD_1"]) for p in prim]
    ab = np.cumsum([0] + [len(u) for u in uvs])
    alle = np.concatenate(uvs).astype(np.float64)
    dreieck = np.concatenate([lesen(p["indices"])[:, 0].astype(np.int64).reshape(-1, 3) + o for p, o in zip(prim, ab)])
    _, punkt = np.unique(np.round(alle * 65536).astype(np.int64), axis=0, return_inverse=True)
    punkt = punkt.ravel()
    ort = np.zeros((punkt.max() + 1, 2))
    ort[punkt] = alle
    t = punkt[dreieck]
    a, b, c = ort[t[:, 0]], ort[t[:, 1]], ort[t[:, 2]]
    fl = np.abs((b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])) / 2
    t, fl = t[fl > 1e-12], fl[fl > 1e-12]
    # Inseln
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    m = len(ort)
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    _, insel = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (m, m)), directed=False)
    gegen = np.concatenate([t[:, 2], t[:, 0], t[:, 1]])
    k = np.sort(e, 1)
    _, inv, zahl = np.unique(k, axis=0, return_inverse=True, return_counts=True)
    rand = zahl[inv.ravel()] == 1
    e, gegen = e[rand], gegen[rand]
    d = ort[e[:, 1]] - ort[e[:, 0]]
    lang = np.hypot(*d.T)
    nor = np.stack([-d[:, 1], d[:, 0]], 1) / np.maximum(lang, 1e-12)[:, None]
    nor *= np.where(((ort[gegen] - ort[e[:, 0]]) * nor).sum(1) < 0, -1, 1)[:, None]
    flaeche = np.bincount(insel[t[:, 0]], fl, insel.max() + 1)
    umfang = np.bincount(insel[e[:, 0]], lang, insel.max() + 1)
    delta = np.minimum(texel / g, .45 * flaeche / np.maximum(umfang, 1e-12))
    summe, anzahl = np.zeros((m, 2)), np.zeros(m)
    for s_ in (0, 1):
        np.add.at(summe, e[:, s_], nor)
        np.add.at(anzahl, e[:, s_], 1)
    q = (summe ** 2).sum(1)
    schub = summe * (anzahl / np.maximum(q, .5))[:, None]     # Gehrung bei zwei Randkanten
    l = np.hypot(*schub.T)
    schub *= (np.minimum(l, 1.8) / np.maximum(l, 1e-9))[:, None]
    neu = (ort + schub * delta[insel][:, None])[punkt].astype(np.float32)
    for p, o, u in zip(prim, ab, uvs):
        acc = j["accessors"][p["attributes"]["TEXCOORD_1"]]
        bv = j["bufferViews"][acc["bufferView"]]
        start = 28 + n + bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        roh[start:start + len(u) * 8] = neu[o:o + len(u)].tobytes()


groessen = {os.path.basename(q).split("_")[1]: int(q.rsplit("_", 1)[1].split("x")[0]) for q in glob.glob(os.path.join(ORDNER, "licht_*_a_*.raw"))}
groessen.pop("boden", None)
for name, g in groessen.items():
    einruecken(netze[name], g)
open(ZIEL, "wb").write(roh)
print("geschrieben:", ZIEL)
