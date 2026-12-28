"""Nimmt gebackene Teile aus einem Raum, ohne neu zu backen: Dreiecke, die ganz in einem der Quader liegen, fallen weg.

Aufruf: python3 blender/ausraeumen.py     (darf mehrmals laufen; nötig nur, solange raum_chef.glb noch mit alter Tastatur und Maus gebacken ist)
Quader in Koordinaten der App (y oben).
"""
import json
import os
import struct

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
WEG = {"raum_chef.glb": {
    "tisch": [((-1.092, .7545, -.316), (-.946, .785, .136)), ((-1.054, .7545, -.514), (-.986, .785, -.446))],
    "studio": [((1.966, .7560, 1.119), (2.414, .785, 1.262)), ((2.546, .7460, 1.156), (2.614, .785, 1.224))],
}}
TYP = {5126: "<f4", 5123: "<u2", 5125: "<u4"}
for datei, netze in WEG.items():
    p = os.path.join(HIER, "..", "app", "assets", datei)
    b = bytearray(open(p, "rb").read())
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    rest = b[20 + n:]
    a0 = 8

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        o = a0 + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return o, TYP[a["componentType"]], np.frombuffer(rest, TYP[a["componentType"]], a["count"] * k, o).reshape(-1, k)
    raus = 0
    for m in j["meshes"]:
        for q in m["primitives"] if m["name"] in netze else []:
            _, _, P = acc(q["attributes"]["POSITION"])
            o, t, F = acc(q["indices"])
            F = F.reshape(-1, 3)
            weg = np.zeros(len(F), bool)
            for lo, hi in netze[m["name"]]:
                drin = ((P >= np.array(lo)) & (P <= np.array(hi))).all(1)
                weg |= drin[F].all(1)
            if weg.any():
                neu = F[~weg].astype(t)
                if not len(neu):                     # die Fläche muss bleiben, sonst verrutschen die Materialien: ein Dreieck ohne Fläche
                    neu = np.repeat(F[:1, :1], 3, 1).astype(t)
                rest[o:o + neu.nbytes] = neu.tobytes()
                j["accessors"][q["indices"]]["count"] = neu.size
                raus += int(weg.sum())
    k = json.dumps(j, separators=(",", ":")).encode()
    k += b" " * (-len(k) % 4)
    aus = b"glTF" + struct.pack("<II", 2, 12 + 8 + len(k) + len(rest)) + struct.pack("<I", len(k)) + b"JSON" + k + bytes(rest)
    if raus:
        open(p, "wb").write(aus)
    print(datei, raus, "Dreiecke weg")
