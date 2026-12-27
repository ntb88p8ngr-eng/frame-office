"""Kleine Hilfen für GLB-Dateien: lesen, zerschneiden, schreiben."""
import json
import struct

import numpy as np

ART = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
KOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
FELDER = ("POSITION", "NORMAL", "TEXCOORD_0", "TEXCOORD_1", "COLOR_0")


def lesen(pfad):
    """Name -> Liste von {"mat", "idx", Felder...}, Farben als float."""
    roh = open(pfad, "rb").read()
    n = struct.unpack("<I", roh[12:16])[0]
    j = json.loads(roh[20:20 + n])
    b = memoryview(roh)[28 + n:]

    def feld(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        k, art = KOMP[a["type"]], ART[a["componentType"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        s = v.get("byteStride", 0)
        if s and s != k * art().itemsize:
            x = np.stack([np.frombuffer(b, art, k, o + s * q) for q in range(a["count"])])
        else:
            x = np.frombuffer(b, art, a["count"] * k, o).reshape(-1, k)
        return x.astype(np.float32) / np.iinfo(art).max if a.get("normalized") else x

    return {m["name"]: [{"mat": j["materials"][p["material"]]["name"] if "material" in p else "", "idx": feld(p["indices"])[:, 0].astype(np.int64).reshape(-1, 3),
                         **{f: feld(p["attributes"][f]).astype(np.float32) for f in FELDER if f in p["attributes"]}} for p in m["primitives"]] for m in j["meshes"]}


def raus(prim, kaesten):
    """Entfernt Dreiecke, die ganz in einem der Kästen liegen (Blender-Koordinaten)."""
    p = prim["POSITION"]
    b = np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)
    weg = np.zeros(len(prim["idx"]), bool)
    for lo, hi in kaesten:
        weg |= ((b >= np.array(lo) - 1e-4) & (b <= np.array(hi) + 1e-4)).all(1)[prim["idx"]].all(1)
    return {**prim, "idx": prim["idx"][~weg]}


def schnitt(prim, achse, wert, seite):
    """Behält den Teil mit seite * (Position[achse] - wert) >= 0, neue Ecken werden überall interpoliert."""
    felder = [f for f in FELDER if f in prim]
    d = seite * (prim["POSITION"][:, achse] - wert)
    d[np.abs(d) < 1e-6] = 0
    t = prim["idx"]
    s = d[t]
    ganz = (s >= 0).all(1) & (s > 0).any(1)
    teil = (s > 0).any(1) & (s < 0).any(1)
    neu, zusatz, n = [], {f: [] for f in felder}, len(d)
    for tri in t[teil]:
        ecken = []
        for i in range(3):
            a, b = tri[i], tri[(i + 1) % 3]
            if d[a] >= 0:
                ecken.append(a)
            if d[a] * d[b] < 0:
                k = d[a] / (d[a] - d[b])
                for f in felder:
                    zusatz[f].append(prim[f][a] * (1 - k) + prim[f][b] * k)
                ecken.append(n)
                n += 1
        for i in range(1, len(ecken) - 1):
            neu.append((ecken[0], ecken[i], ecken[i + 1]))
    r = dict(prim)
    for f in felder:
        if zusatz[f]:
            r[f] = np.concatenate([prim[f], np.array(zusatz[f], np.float32)])
    r["idx"] = np.concatenate([t[ganz], np.array(neu, np.int64).reshape(-1, 3)])
    return r


def straffen(prim):
    """Wirft unbenutzte Ecken weg."""
    u, inv = np.unique(prim["idx"], return_inverse=True)
    return {**{k: (v[u] if k in FELDER else v) for k, v in prim.items()}, "idx": inv.reshape(-1, 3)}


def zusammen(a, b):
    """Zwei Teile desselben Netzes mit gleichem Material verbinden."""
    n = len(a["POSITION"])
    return {**a, **{f: np.concatenate([a[f], b[f]]) for f in FELDER if f in a}, "idx": np.concatenate([a["idx"], b["idx"] + n])}


def schreiben(pfad, netze):
    puffer, views, acc, mats, meshes = bytearray(), [], [], [], []

    def dazu(x, ziel, typ, grenzen=False):
        while len(puffer) % 4:
            puffer.append(0)
        views.append({"buffer": 0, "byteOffset": len(puffer), "byteLength": x.nbytes, "target": ziel})
        puffer.extend(x.tobytes())
        e = {"bufferView": len(views) - 1, "componentType": {"f": 5126, "u": 5125 if x.dtype.itemsize == 4 else 5123}[x.dtype.kind], "count": len(x), "type": typ}
        if x.dtype == np.uint16 and typ == "VEC4":
            e["normalized"] = True
        if grenzen:
            e["min"], e["max"] = x.min(0).tolist(), x.max(0).tolist()
        acc.append(e)
        return len(acc) - 1

    for name, prims in netze.items():
        ps = []
        for p in prims:
            if not len(p["idx"]):
                continue
            p = straffen(p)
            if p["mat"] not in mats:
                mats.append(p["mat"])
            at = {"POSITION": dazu(p["POSITION"].astype(np.float32), 34962, "VEC3", True)}
            for f in FELDER[1:]:
                if f in p:
                    x = p[f].astype(np.float32)
                    if f == "COLOR_0":
                        x = (np.clip(x, 0, 1) * 65535 + .5).astype(np.uint16)
                        if x.shape[1] == 3:
                            x = np.concatenate([x, np.full((len(x), 1), 65535, np.uint16)], 1)
                    at[f] = dazu(np.ascontiguousarray(x), 34962, f"VEC{x.shape[1]}")
            ps.append({"attributes": at, "indices": dazu(p["idx"].astype(np.uint32).ravel(), 34963, "SCALAR"), "material": mats.index(p["mat"])})
        if ps:
            meshes.append({"name": name, "primitives": ps})
    while len(puffer) % 4:
        puffer.append(0)
    j = {"asset": {"version": "2.0", "generator": "frame-office"}, "scene": 0, "scenes": [{"nodes": list(range(len(meshes)))}],
         "nodes": [{"name": m["name"], "mesh": i} for i, m in enumerate(meshes)], "meshes": meshes, "materials": [{"name": m} for m in mats],
         "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(puffer)}]}
    t = json.dumps(j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    with open(pfad, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(t) + len(puffer)) + struct.pack("<II", len(t), 0x4E4F534A) + t + struct.pack("<II", len(puffer), 0x004E4942) + puffer)
