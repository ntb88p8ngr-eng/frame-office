"""Hand für VR: organische Form aus weich vereinigten Körpern, Nägel, Ärmel, Haut-/Handschuhtextur, Skelett mit Hilfsgelenken.

Aufruf: python3 blender/haende.py [bilder]     schreibt app/assets/hand.glb und hand_haut.png (braucht bpy, numpy, scipy, scikit-image)
Gebaut wird die rechte Hand, Handfläche nach unten: x zur Kleinfingerseite, y zu den Fingern, z zum Handrücken.
In der Datei steht sie im Griff-Bezug von OpenXR (x = Handrücken, -z = Daumenseite, -y = Finger); links ist dasselbe Netz, gespiegelt.
Ruhelage ist halb gekrümmt: so verformt sich nichts mehr als nötig, weder zur Faust noch zur offenen Hand.
"""
import json
import math
import os
import struct
import sys

import bpy
import bmesh  # erst nach bpy vorhanden
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from skimage.measure import marching_cubes

HIER = os.path.dirname(os.path.abspath(__file__))
AUS = os.path.join(HIER, "..", "app", "assets")
GRIFF = np.array([.000, .070, -.030])               # Mitte der geschlossenen Faust = Ursprung des Griffs
A = np.array
rad = math.radians


def dreh(achse, w):
    x, y, z = A(achse, float) / np.linalg.norm(achse)
    c, s = math.cos(w), math.sin(w)
    return A([[c + x * x * (1 - c), x * y * (1 - c) - z * s, x * z * (1 - c) + y * s],
              [y * x * (1 - c) + z * s, c + y * y * (1 - c), y * z * (1 - c) - x * s],
              [z * x * (1 - c) - y * s, z * y * (1 - c) + x * s, c + z * z * (1 - c)]])


# ------------------------------------------------------------------ Skelett in Ruhelage
# Finger stehen gespreizt, damit benachbarte Flächen nicht verschmelzen (HandModell.RUHE zieht das wieder ab)
# Name, Grundgelenk, Spreizung, Beugung je Gelenk, Längen, Radien (Grund, Mittel, End, Kuppe)
FINGER = [
    ("zeige", (-.0275, .0930, .0030), -11.0, (16, 25, 14), (.0450, .0265, .0200), (.0101, .0089, .0077, .0067)),
    ("mittel", (-.0065, .0965, .0055), -1.5, (18, 28, 15), (.0495, .0305, .0210), (.0103, .0091, .0078, .0068)),
    ("ring", (.0135, .0915, .0030), 9.5, (20, 30, 16), (.0460, .0285, .0210), (.0098, .0086, .0074, .0065)),
    ("klein", (.0315, .0815, -.0025), 20.0, (20, 28, 16), (.0365, .0210, .0185), (.0087, .0075, .0064, .0056)),
]
gelenke = {}                                         # Name -> (Ort, Achsen als Spalten: x Beugeachse, y entlang, z Rücken)
ketten = []


def kette(name, ort, B, beuge, laengen, radien):
    p, orte, achsen = A(ort, float), [], []
    for i in range(3):
        B = B @ dreh((1, 0, 0), -rad(beuge[i]))
        orte.append(p.copy())
        achsen.append(B.copy())
        gelenke[f"{name}{i + 1}"] = (p.copy(), B.copy())
        p = p + B[:, 1] * laengen[i]
    orte.append(p)
    ketten.append(dict(name=name, orte=orte, achsen=achsen, r=radien, l=laengen))


for n, o, s, b, l, r in FINGER:
    kette(n, o, dreh((0, 0, 1), -rad(s)), b, l, r)
D_ = A([-.60, .72, -.34])
D_ /= np.linalg.norm(D_)
R_ = A([-.62, -.12, .78])
R_ -= D_ * R_.dot(D_)
R_ /= np.linalg.norm(R_)
kette("daumen", (-.0190, .0215, -.0105), np.stack([np.cross(D_, R_), D_, R_], 1), (0, 14, 12), (.0450, .0340, .0245), (.0146, .0117, .0101, .0081))
FINGERNAMEN = [k["name"] for k in ketten]

# ------------------------------------------------------------------ Abstandsfunktion
def smin(a, b, k):
    h = np.clip(k - np.abs(a - b), 0, None) / k
    return np.minimum(a, b) - h * h * k * .25


def kegel(p, a, b, r1, r2):
    """Kapsel mit zwei Radien"""
    ba = b - a
    l2 = ba.dot(ba)
    pa = p - a
    y = pa @ ba / l2
    q = pa - np.clip(y, 0, 1)[..., None] * ba
    rr = r1 + (r2 - r1) * np.clip(y, 0, 1)
    return np.linalg.norm(q, axis=-1) - rr


def ellipsoid(p, c, B, r):
    q = (p - c) @ B
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


E3 = np.eye(3)


def finger_d(p, k):
    o, B, r, l = k["orte"], k["achsen"], k["r"], k["l"]
    d = None
    daumen = k["name"] == "daumen"
    for i in range(3):
        ra, rb = r[i] * (.985 if i else 1.0), r[i + 1] * (.985 if i < 2 else 1.0)
        ende = o[i + 1] - B[i][:, 1] * (r[3] * .92 if i == 2 else 0)
        s = kegel(p, o[i], ende, ra, rb)
        # Polster auf der Unterseite
        m = o[i] + B[i][:, 1] * l[i] * (.50 if i < 2 else .52) - B[i][:, 2] * r[i + 1] * (.26 if i < 2 else .30)
        s = smin(s, ellipsoid(p, m, B[i], A([r[i + 1] * (.96 if i < 2 else 1.02), l[i] * (.52 if i < 2 else .50), r[i + 1] * .86])), .006)
        d = s if d is None else smin(d, s, .0065)
    for i in (1, 2):                                 # Gelenke stehen etwas vor, am Rücken deutlicher
        d = smin(d, ellipsoid(p, o[i] + B[i][:, 2] * r[i] * .10, B[i], A([r[i] * .92, r[i] * 1.10, r[i] * .95])), .005)
    if daumen:                                       # Daumenballen
        d = smin(d, ellipsoid(p, A([-.0275, .0400, -.0190]), ketten[4]["achsen"][0], A([.0165, .0300, .0145])), .012)
    return d


def handteller(p):
    d = None
    mk = [((-.0125, .012, -.001), 0), ((-.0040, .013, .001), 1), ((.0055, .012, .000), 2), ((.0135, .010, -.003), 3)]
    for a, i in mk:                                  # Mittelhandknochen
        o = ketten[i]["orte"][0]
        s = kegel(p, A(a), o + A([0, -.002, -.0035]), .0145, .0118 if i < 3 else .0105)
        d = s if d is None else smin(d, s, .016)
    d = smin(d, ellipsoid(p, A([.0015, .054, -.0065]), E3, A([.0350, .0440, .0120])), .014)
    d = smin(d, ellipsoid(p, A([.0215, .0370, -.0125]), dreh((0, 0, 1), -.18), A([.0145, .0310, .0135])), .014)      # Kleinfingerballen
    for i in range(4):
        o, B = ketten[i]["orte"][0], ketten[i]["achsen"][0]
        d = smin(d, ellipsoid(p, o + A([0, .0060, -.0105]), E3, A([.0108, .0130, .0072])), .010)                        # Ballen unter den Fingern
        d = smin(d, ellipsoid(p, o + A([0, -.001, .0015]), E3, A([.0090, .0100, .0100])), .008)                        # Knöchel
    for i in range(3):                               # Schwimmhaut
        a, b = ketten[i], ketten[i + 1]
        m = (a["orte"][0] + a["achsen"][0][:, 1] * a["l"][0] * .30 + b["orte"][0] + b["achsen"][0][:, 1] * b["l"][0] * .30) / 2
        d = smin(d, kegel(p, m + A([-.006, -.004, -.0035]), m + A([.006, -.004, -.0035]), .0052, .0052), .008)
    # Handgelenk und Unterarm (der größte Teil steckt im Ärmel)
    d = smin(d, ellipsoid(p, A([.001, .006, -.0035]), E3, A([.0250, .0230, .0160])), .018)
    q = (p - A([.0005, 0, -.0035])) * A([1 / 1.34, 1, 1])
    arm = kegel(q, A([0, -.085, 0]), A([0, .012, 0]), .0205, .0172)
    d = smin(d, arm, .022)
    for i in range(4):                               # Sehnen am Handrücken
        o = ketten[i]["orte"][0]
        a = A([-.004 + i * .0035, .028, .0125 - abs(i - 1.2) * .0012])
        d = smin(d, kegel(p, a, o + A([0, -.010, .0076]), .0012, .0016), .0065)
    return d


def hand_d(p):
    t = handteller(p)
    d = None
    for i, k in enumerate(ketten):
        f = finger_d(p, k)
        s = smin(t, f, .0105 if i < 4 else .017)
        d = s if d is None else smin(d, s, .0022)
    # Falte zwischen Daumenballen und Zeigefinger bleibt weich
    return d


def in_teilen(f, p, n=400000):
    return np.concatenate([f(p[i:i + n]) for i in range(0, len(p), n)])


def grad(p, e=.0004):
    g = np.stack([in_teilen(hand_d, p + E3[i] * e) - in_teilen(hand_d, p - E3[i] * e) for i in range(3)], 1)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


# ------------------------------------------------------------------ Netz
def grundnetz(teller_dreiecke):
    s = .00300                                       # Gitterweite = Kantenlänge an den Fingern
    lo, hi = A([-.115, -.074, -.105]), A([.075, .205, .036])
    n = ((hi - lo) / s).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * s for i in range(3)]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    vol = in_teilen(hand_d, g.reshape(-1, 3)).reshape(g.shape[:3])
    v, f, _, _ = marching_cubes(vol, 0, spacing=(s, s, s))
    v = v + lo
    f = f[:, ::-1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new("hand")
    me.from_pydata(v.tolist(), [], f.tolist())
    bm = bmesh.new()
    bm.from_mesh(me)
    for d in (.35, .5):                              # Splitterdreiecke auflösen, dann gleichmäßig verteilen
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=s * d)
        bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    v, f = lesen(me)
    v = verteilen(v, f, 12)
    me.vertices.foreach_set("co", v.ravel())
    ob = bpy.data.objects.new("hand", me)
    bpy.context.scene.collection.objects.link(ob)
    # Handteller und Arm vertragen größere Dreiecke, die Finger bleiben fein
    grob = np.clip(1 - (in_teilen(handteller, v) - .0005) / .003, 0, 1)
    vg = ob.vertex_groups.new(name="grob")
    for w in np.unique(np.round(grob, 1)):
        vg.add(np.where(np.round(grob, 1) == w)[0].tolist(), float(w), "REPLACE")
    fg = (grob[f].mean(1) > .5).sum()
    ziel = len(f) - fg + teller_dreiecke
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = ziel / len(f)
    m.vertex_group = "grob"
    m.vertex_group_factor = 1.0
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="d")
    print("Netz", len(f), "davon Handteller", fg, "->", len(ob.data.polygons))
    v, f = lesen(ob.data)
    v = verteilen(v, f, 4)
    return v, f, ob


def lesen(me):
    v = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", v)
    return v.reshape(-1, 3), np.array([p.vertices[:] for p in me.polygons])


def verteilen(v, f, mal):
    """Punkte entlang der Fläche entspannen und genau auf sie ziehen"""
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    grad_n = np.bincount(e[:, 0], minlength=len(v)).astype(float)
    for i in range(mal):
        m = np.stack([np.bincount(e[:, 0], v[e[:, 1], k], len(v)) for k in range(3)], 1) / grad_n[:, None]
        n = grad(v)
        w = m - v
        v = v + (w - n * (w * n).sum(1)[:, None]) * .5
        for _ in range(2):
            v = v - grad(v) * np.clip(in_teilen(hand_d, v), -.002, .002)[:, None]
    return v


# ------------------------------------------------------------------ Gewichte
KNOCHEN = ["gelenk"] + [f"{n}{i}{h}" for n in FINGERNAMEN for i in (1, 2, 3) for h in ("", "h")]
KI = {n: i for i, n in enumerate(KNOCHEN)}


def glatt(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def gewichte(v):
    W = np.zeros((len(v), len(KNOCHEN)))
    ab = []
    for k in ketten:                                 # Abstand zur Fingerachse
        o = k["orte"]
        ab.append(np.min([kegel(v, o[i], o[i + 1], 0, 0) for i in range(3)], 0) - k["r"][1])
    ab = np.stack(ab, 1)
    a = np.exp(-(ab - ab.min(1, keepdims=True)) / .0022)
    a /= a.sum(1, keepdims=True)
    for i, k in enumerate(ketten):
        o, B, r = k["orte"], k["achsen"], k["r"]
        c = []
        for j in range(3):
            vor = B[j - 1][:, 1] if j else (B[0] @ dreh((1, 0, 0), rad(FINGER[i][3][0] if i < 4 else 0)))[:, 1]
            t = vor + B[j][:, 1]
            t /= np.linalg.norm(t)
            s = (v - o[j]) @ t
            hoch = (v - o[j]) @ B[j][:, 2] / r[j]     # unten breiter als am Rücken: die Beuge legt sich in Falten statt einzuknicken
            if i == 4 and j == 0:
                w = np.full(len(v), .017)
                s = s - .004
            else:
                w = r[j] * np.clip((1.02 if j else 1.25) - .22 * hoch, .55, 1.6)
            c.append(glatt((s + w) / (2 * w)))
        c[1] = c[1] * c[0]
        c[2] = c[2] * c[1]
        zu = a[:, i]
        if i == 4:                                   # Daumenballen wandert mit, läuft zur Handmitte aus
            zu = zu * glatt((.0165 - ab[:, 4]) / .016)
        W[:, 0] += a[:, i] * (1 - c[0]) + a[:, i] * c[0] * (1 - zu / np.maximum(a[:, i], 1e-9))
        teile = [zu * (c[0] - c[1]), zu * (c[1] - c[2]), zu * c[2]]
        eltern = [0, KI[k["name"] + "1"], KI[k["name"] + "2"]]
        for j in range(3):
            W[:, KI[f"{k['name']}{j + 1}"]] += teile[j]
        for j in range(3):                            # Hilfsgelenk dreht halb mit und hält das Volumen
            x, y = W[:, eltern[j]], W[:, KI[f"{k['name']}{j + 1}"]]
            nah = np.minimum(x, y) if j else np.minimum(zu * (1 - c[0]), y)
            h = 1.5 * nah * (1 if i < 4 or j else .8)
            h = np.minimum(h, 2 * nah)
            W[:, eltern[j]] -= h / 2
            W[:, KI[f"{k['name']}{j + 1}"]] -= h / 2
            W[:, KI[f"{k['name']}{j + 1}h"]] += h
    W = np.clip(W, 0, None)
    return W / W.sum(1, keepdims=True)


def ecken4(W):
    j = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, j, 1)
    return j, w / w.sum(1, keepdims=True)


# ------------------------------------------------------------------ Nägel und Ärmel
def nagel(k):
    """Gewölbte Platte auf dem Endglied, Rand taucht in die Haut ein"""
    o, B, r = k["orte"], k["achsen"][2], k["r"]
    daumen = k["name"] == "daumen"
    b, l = r[3] * (.80 if daumen else .76), r[3] * (1.62 if daumen else 1.50)
    m = o[3] - B[:, 1] * (l * .5 + r[3] * .10)
    nu, nv = 7, 8
    v, uv = [], []
    for j in range(nv):
        for i in range(nu):
            x, y = i / (nu - 1) * 2 - 1, j / (nv - 1) * 2 - 1
            e = max(abs(x), abs(y))                  # Superellipse: gerade Seiten, runde Ecken
            n_ = (abs(x) ** 3.4 + abs(y) ** 3.4) ** (1 / 3.4)
            q = 1 if n_ < 1e-6 else e / n_
            px, py = x * q * b * (1 - .06 * (y < 0) * y * y), y * q * l * .5
            v.append(m + B[:, 0] * px + B[:, 1] * py + B[:, 2] * .02)
            uv.append((x, y))
    v = A(v)
    for _ in range(14):                              # auf die Haut fallen lassen
        v = v - B[:, 2] * np.clip(in_teilen(hand_d, v), -.004, .02)[:, None] * .9
    uv = A(uv)
    rand = np.max(np.abs(uv), 1)
    hebe = np.where(rand > .99, -.0008, np.where(rand > .70, .00022, .00042))
    hebe = np.where((uv[:, 1] > .99), .0002, hebe)   # vorn steht der Nagel leicht über
    v = v + B[:, 2] * hebe[:, None]
    v[uv[:, 1] > .99] += B[:, 1] * .0006
    f = []
    for j in range(nv - 1):
        for i in range(nu - 1):
            a_ = j * nu + i
            f += [(a_, a_ + 1, a_ + nu + 1), (a_, a_ + nu + 1, a_ + nu)]
    return v, A(f), uv, KI[k["name"] + "3"]


def aermel():
    """Dunkler Ärmel mit hellem Hemdrand, hinten geschlossen"""
    prof = [(.0225, .0000, 1), (.0296, .0050, 1), (.0308, .0056, 1), (.0316, .0040, 1), (.0318, .0010, 1), (.0319, -.0080, 1),
            (.0322, -.0086, 0), (.0337, -.0074, 0), (.0348, -.0092, 0), (.0353, -.0150, 0), (.0362, -.0420, 0), (.0370, -.0700, 0), (.0356, -.0810, 0),
            (.0250, -.0915, 0), (.0, -.0945, 0)]
    seg = 28
    v, f, c = [], [], []
    for r, y, hemd in prof:
        for i in range(seg):
            w = 2 * math.pi * i / seg
            falte = 1 + (.010 * math.sin(w * 3 + y * 60) * min(1, max(0, (-y - .012) / .03))) * (0 if hemd else 1)
            v.append((math.cos(w) * r * 1.24 * falte, .004 + y, -.003 + math.sin(w) * r * .98 * falte))
            c.append(hemd)
    n = len(prof)
    for j in range(n - 1):
        for i in range(seg):
            a_, b_ = j * seg + i, j * seg + (i + 1) % seg
            f += [(a_, a_ + seg, b_), (b_, a_ + seg, b_ + seg)]
    v, f = A(v), A(f)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    m = v[f].mean(1) - A([0, 0, -.003])
    if (fn[:, [0, 2]] * m[:, [0, 2]]).sum() < 0:
        f = f[:, ::-1]
    return v, f, A(c)


def netznormalen(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(n, f[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


# ------------------------------------------------------------------ Textur
G = 1024


def linie(p, punkte, breite):
    """Dunkle Linie entlang eines Zuges im Raum, 0..1"""
    d = np.full(len(p), 1.0)
    for a_, b_ in zip(punkte, punkte[1:]):
        d = np.minimum(d, kegel(p, A(a_), A(b_), 0, 0))
    return np.exp(-(d / breite) ** 2)


def haut(p, n):
    """rot: Helligkeit, grün: Durchblutung, blau: Handschuh-Einsätze, alpha: Glätte"""
    hell = np.ones(len(p))
    blut = np.full(len(p), .25)
    unten = np.clip(-n[:, 2], 0, 1)
    blut += .22 * unten
    hell *= 1 + .10 * unten
    glanz = np.full(len(p), .35)
    # Umgebungsverdeckung: wie viel Platz ist vor der Haut?
    v_ = np.zeros(len(p))
    for s in (.003, .007, .014):
        v_ += np.clip(s - in_teilen(hand_d, p + n * s), 0, None) / s
    hell *= 1 - .34 * np.clip(v_ / 1.6, 0, 1)
    for k in ketten:
        o, B, r = k["orte"], k["achsen"], k["r"]
        for j in (1, 2):
            q = (p - o[j]) @ B[j]
            nah = np.linalg.norm(q, axis=1) < r[j] * 1.9
            ruecken = glatt((q[:, 2] / r[j] - .15) / .5)
            t = B[j - 1][:, 1] + B[j][:, 1]
            t /= np.linalg.norm(t)
            s = (p - o[j]) @ t
            seite = q[:, 0] / r[j]
            for z, st, br in ((-.0032, .20, .0007), (-.0011, .30, .0008), (.0013, .28, .0008), (.0036, .16, .0007)):   # Falten über dem Gelenk
                hell -= nah * ruecken * st * np.exp(-((s - z - .0012 * seite * seite * np.sign(z)) / br) ** 2) * (1 - .55 * np.clip(np.abs(seite), 0, 1))
            blut += nah * ruecken * .38 * np.exp(-(s / (r[j] * .85)) ** 2)
            beuge = glatt((-q[:, 2] / r[j] - .1) / .5)
            for z, st in ((-.0009, .34), (.0011, .24)):
                hell -= nah * beuge * st * np.exp(-((s - z) / .0007) ** 2)
        q = (p - o[3]) @ B[2]
        blut += .42 * np.exp(-((np.linalg.norm(p - (o[3] - B[2][:, 1] * r[3] * .7), axis=1)) / (r[3] * 1.35)) ** 2)
        # Fingerkuppe: Nagelbett leicht dunkler
        m = o[3] - B[2][:, 1] * r[3] * .85
        qn = (p - m) @ B[2]
        bett = np.maximum(np.abs(qn[:, 0]) / (r[3] * .92), np.abs(qn[:, 1]) / (r[3] * .98))
        hell -= .16 * (qn[:, 2] > 0) * np.exp(-((bett - 1) / .10) ** 2)
    for i in range(4):                               # Knöchel und Grundfalten
        o, B, r = ketten[i]["orte"], ketten[i]["achsen"][0], ketten[i]["r"]
        d = np.linalg.norm(p - o[0] - A([0, 0, r[0] * .8]), axis=1)
        blut += .36 * np.exp(-(d / .0085) ** 2)
        q = (p - o[0]) @ B
        for z, st in ((.0185, .30), (.0205, .14)):
            hell -= st * (q[:, 2] < -.002) * np.exp(-((q[:, 1] - z - q[:, 0] ** 2 * 12) / .0008) ** 2) * (np.abs(q[:, 0]) < r[0] * 1.15)
        for z in (-.0045, -.0015, .0015, .0045):
            hell -= .10 * (q[:, 2] > r[0] * .5) * np.exp(-((q[:, 1] - z) / .0008) ** 2) * np.exp(-(q[:, 0] / .006) ** 2)
    hand = n[:, 2] < .05
    z0 = -.022
    for zug, st, b in ((((-.0345, .070, z0), (-.020, .066, z0), (-.006, .052, z0), (-.001, .036, z0), (-.003, .018, z0)), .15, .0016),
                       (((-.0340, .073, z0), (-.018, .070, z0), (.004, .060, z0), (.026, .046, z0)), .13, .0015),
                       (((-.010, .084, z0), (.004, .079, z0), (.020, .074, z0), (.038, .070, z0)), .13, .0015), (((-.022, .009, -.02), (0, .0065, -.021), (.024, .009, -.02)), .12, .0014)):
        q = p.copy()                                 # Handlinien: in der Aufsicht gemessen
        q[:, 2] = z0
        w_ = A(zug)
        w_[:, 2] = z0
        hell -= hand * st * linie(q, w_, b)
    # Adern am Handrücken: nur ein Hauch
    ruecken = glatt((n[:, 2] - .3) / .4)
    q = p.copy()
    q[:, 2] = 0
    for zug in (((-.016, .020, 0), (-.010, .045, 0), (-.016, .070, 0), (-.017, .086, 0)), ((-.010, .045, 0), (.004, .062, 0), (.0035, .088, 0)), ((.010, .018, 0), (.012, .050, 0), (.022, .080, 0))):
        hell += ruecken * .035 * linie(q, zug, .0022)
        blut -= ruecken * .16 * linie(q, zug, .0022)
    blut = np.clip(blut, 0, 1)
    glanz += .25 * blut
    # Handschuh: Leder in der Handfläche, Stoff am Rücken, Naht dazwischen, Polster auf den Knöcheln
    seite = n[:, 2]
    schuh = .42 + .16 * glatt((-seite - .05) / .25)
    naht = np.exp(-((seite + .02) / .05) ** 2)
    schuh -= .20 * naht
    for i in range(4):
        o = ketten[i]["orte"][0]
        d = np.hypot((p[:, 0] - o[0]) / .0082, (p[:, 1] - o[1] + .002) / .0105)
        schuh += (seite > .2) * (.22 * glatt((1.05 - d) / .16) - .16 * np.exp(-((d - 1.06) / .10) ** 2))
    return np.stack([np.clip(hell * .72, 0, 1), blut, np.clip(schuh, 0, 1), np.clip(glanz, 0, 1)], 1)


def auswickeln(v, f, ob):
    """UV mit Blender; danach je Ecke eigene Punkte, wo Nähte liegen"""
    me = bpy.data.meshes.new("uv")
    me.from_pydata(v.tolist(), [], f.tolist())
    o = bpy.data.objects.new("uv", me)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    me.uv_layers.new(name="UV")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=rad(74), island_margin=.006, area_weight=.4)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get("uv", uv)
    return uv.reshape(-1, 3, 2)


def textur(v, f, uv):
    ort = np.zeros((G, G, 3))
    voll = np.zeros((G, G), bool)
    for t, u in zip(f, uv):
        q = u * A([G, G])
        lo = np.floor(q.min(0) - 1).astype(int).clip(0, G - 1)
        hi = np.ceil(q.max(0) + 1).astype(int).clip(0, G - 1)
        X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        P = np.stack([X + .5, Y + .5], -1)
        a, b, c = q
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9:
            continue
        w1 = ((P[..., 0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (P[..., 1] - a[1])) / det
        w2 = ((b[0] - a[0]) * (P[..., 1] - a[1]) - (P[..., 0] - a[0]) * (b[1] - a[1])) / det
        d = (w1 > -.04) & (w2 > -.04) & (w1 + w2 < 1.04)
        neu = d & ~voll[Y, X]
        w1, w2 = w1[neu, None], w2[neu, None]
        ort[Y[neu], X[neu]] = v[t[0]] * (1 - w1 - w2) + v[t[1]] * w1 + v[t[2]] * w2
        voll[Y[neu], X[neu]] = True
    p = ort[voll]
    n = grad(p)
    p = p - n * in_teilen(hand_d, p)[:, None]
    bild = np.zeros((G, G, 4))
    bild[voll] = haut(p, n)
    iy, ix = distance_transform_edt(~voll, return_distances=False, return_indices=True)
    bild = bild[iy, ix]
    return bild, voll.mean()


# ------------------------------------------------------------------ Datei
def griffraum(p):
    q = np.asarray(p) - GRIFF
    return np.stack([q[..., 2], -q[..., 1], q[..., 0]], -1)


DREH = A([[0, 0, 1], [0, -1, 0], [1, 0, 0]], float)   # Ruhelage-Achsen in den Griff-Bezug


def quat(R):
    w = math.sqrt(max(0, 1 + R[0, 0] + R[1, 1] + R[2, 2])) / 2
    x = math.copysign(math.sqrt(max(0, 1 + R[0, 0] - R[1, 1] - R[2, 2])) / 2, R[2, 1] - R[1, 2])
    y = math.copysign(math.sqrt(max(0, 1 - R[0, 0] + R[1, 1] - R[2, 2])) / 2, R[0, 2] - R[2, 0])
    z = math.copysign(math.sqrt(max(0, 1 - R[0, 0] - R[1, 1] + R[2, 2])) / 2, R[1, 0] - R[0, 1])
    return [x, y, z, w]


def schreiben(pfad, v, n, uv, farbe, joints, weights, idx):
    welt = {"gelenk": (griffraum(A([0, .004, -.003])), DREH.copy())}
    eltern = {}
    for k in ketten:
        for j in range(3):
            o, B = gelenke[f"{k['name']}{j + 1}"]
            for h in ("", "h"):
                welt[f"{k['name']}{j + 1}{h}"] = (griffraum(o), DREH @ B)
                eltern[f"{k['name']}{j + 1}{h}"] = f"{k['name']}{j}" if j else "gelenk"
    nodes, inv = [], []
    for b in KNOCHEN:
        p, R = welt[b]
        if b in eltern:
            pp, RR = welt[eltern[b]]
            t, r = RR.T @ (p - pp), RR.T @ R
        else:
            t, r = p, R
        nodes.append({"name": b, "translation": [float(x) for x in t], "rotation": quat(r)})
        M = np.eye(4)
        M[:3, :3], M[:3, 3] = R.T, -R.T @ p
        inv.append(M.T)
    for b, e in eltern.items():
        nodes[KI[e]].setdefault("children", []).append(KI[b])
    blob, views, acc = b"", [], []

    def zu(a, typ, komp, ziel=34962, norm=False, grenzen=False):
        nonlocal blob
        a = np.ascontiguousarray(a)
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, **({"target": ziel} if ziel else {})})
        blob += a.tobytes()
        e = {"bufferView": len(views) - 1, "componentType": komp, "count": len(a), "type": typ}
        if norm:
            e["normalized"] = True
        if grenzen:
            e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(e)
        return len(acc) - 1

    prim = {"attributes": {"POSITION": zu(v.astype(np.float32), "VEC3", 5126, grenzen=True), "NORMAL": zu(n.astype(np.float32), "VEC3", 5126),
                           "TEXCOORD_0": zu(uv.astype(np.float32), "VEC2", 5126), "COLOR_0": zu((np.clip(farbe, 0, 1) * 255).round().astype(np.uint8), "VEC4", 5121, norm=True),
                           "JOINTS_0": zu(joints.astype(np.uint8), "VEC4", 5121), "WEIGHTS_0": zu(weights.astype(np.float32), "VEC4", 5126)},
            "indices": zu(idx.astype(np.uint32).reshape(-1), "SCALAR", 5125, 34963), "material": 0}
    ib = zu(A(inv, np.float32).reshape(-1, 16), "MAT4", 5126, None)
    m = len(nodes)
    nodes.append({"name": "hand", "mesh": 0, "skin": 0})
    doc = {"asset": {"version": "2.0", "generator": "haende.py"}, "scene": 0, "scenes": [{"nodes": [0, m]}], "nodes": nodes, "meshes": [{"name": "hand", "primitives": [prim]}],
           "skins": [{"joints": list(range(len(KNOCHEN))), "inverseBindMatrices": ib, "skeleton": 0}], "materials": [{"name": "haut"}],
           "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob) + (-len(blob) % 4)}]}
    j = json.dumps(doc, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(pfad, "wb") as d:
        d.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob), 0x004E4942) + blob)


if __name__ == "__main__":
    v, f, ob = grundnetz(1100)
    n = grad(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (fn * n[f].mean(1)).sum() < 0:
        f = f[:, ::-1]
    f = f[~(v[f][:, :, 1] < -.040).any(1)]            # was tief im Ärmel steckt, sieht niemand
    W = gewichte(v)
    uv = auswickeln(v, f, ob)
    bild, voll = textur(v, f, uv)
    print("Textur gefüllt", round(voll, 2))
    # Punkte an Nähten trennen
    schl = np.concatenate([f.reshape(-1, 1), np.round(uv.reshape(-1, 2) * 8192).astype(int)], 1)
    ein, erst, rueck = np.unique(schl, axis=0, return_index=True, return_inverse=True)
    vi = ein[:, 0]
    F_ = rueck.reshape(-1, 3)
    V_, N_, U_, W_ = [v[vi]], [n[vi]], [uv.reshape(-1, 2)[erst]], [W[vi]]
    C_ = [np.tile([1.0, 0, 0, 0], (len(vi), 1))]       # Farbe: r Haut, g Nagel, b Ärmel, a Hemd
    I_ = [F_]
    o = len(vi)
    for k in ketten:
        nv, nf, nuv, b = nagel(k)
        nn = netznormalen(nv, nf)
        if (nn @ k["achsen"][2][:, 2]).sum() < 0:
            nf, nn = nf[:, ::-1], -nn
        nn = nn + nuv[:, :1] * k["achsen"][2][:, 0] * .28
        nn /= np.linalg.norm(nn, axis=1, keepdims=True)
        w = np.zeros((len(nv), len(KNOCHEN)))
        w[:, b] = 1
        V_.append(nv), N_.append(nn), U_.append(nuv * .5 + .5), W_.append(w), I_.append(nf + o)
        C_.append(np.tile([0, 1.0, 0, 0], (len(nv), 1)))
        o += len(nv)
    av, af, ac = aermel()
    w = np.zeros((len(av), len(KNOCHEN)))
    w[:, 0] = 1
    V_.append(av), N_.append(netznormalen(av, af)), U_.append(np.zeros((len(av), 2))), W_.append(w), I_.append(af + o)
    C_.append(np.stack([np.zeros(len(av)), np.zeros(len(av)), 1 - ac, ac], 1))
    V, N, U, WW, C, I = (np.concatenate(x) for x in (V_, N_, U_, W_, C_, I_))
    jo, we = ecken4(WW)
    U = np.stack([U[:, 0], 1 - U[:, 1]], 1)
    schreiben(os.path.join(AUS, "hand.glb"), griffraum(V), N @ DREH.T, U, C, jo, we, I)
    Image.fromarray((bild[::-1] * 255).round().astype(np.uint8)).save(os.path.join(AUS, "hand_haut.png"), optimize=True)
    print("Punkte", len(V), "Dreiecke", len(I), "Haut", len(F_), "Knochen", len(KNOCHEN), "Datei", os.path.getsize(os.path.join(AUS, "hand.glb")) // 1024, "KB")
