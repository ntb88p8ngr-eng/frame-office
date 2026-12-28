"""Tastatur und Maus für die Schreibtische, eigener Entwurf ohne Marke.

Aufruf: python3 blender/tastatur.py     schreibt app/assets/tastatur.glb
Vorderseite nach -y (in der App +z), Unterseite auf 0. Eckfarben und UVs wie in dinge.py, damit ding.gdshader sie liest.
Tastenkappen liegen im Bezug der schrägen Tastenebene; breite Kappen zieht tasten.gdshader aus einer schmalen auseinander.
"""
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Vector as V
from mathutils.geometry import tessellate_polygon

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = os.path.join(HIER, "..", "app", "assets", "tastatur.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
U = .01905                                          # Tastenabstand
B, T, VORN, HINTEN = .3170, .1290, .0070, .0160      # Gehäuse
MITTE, NEIG = (VORN + HINTEN) / 2, math.atan((HINTEN - VORN) / T)
ANTHRAZIT, DECK, MESSING = (.030, .032, .037), (.085, .088, .096), (.62, .40, .16)
STOFFE = {"matt": (.9, 0, 0, 0), "satin": (.5, 0, 0, 0), "alu": (.45, .75, 0, 0), "gummi": (.8, 0, 0, 0), "metall": (.3, 1, 0, 0), "glimm": (.6, 0, .10, 1), "schimmer": (.5, 0, .35, 1), "filz": (.95, 0, 0, 0)}


class Netz:
    def __init__(self, name):
        self.name, self.v, self.n, self.f, self.c, self.m = name, [], [], [], [], []

    def dazu(self, v, n, f, mat, farbe, M=None):
        o = len(self.v)
        R = M.to_3x3() if M else None
        self.v += [tuple(M @ V(p)) if M else tuple(p) for p in v]
        self.n += [tuple((R @ V(p)).normalized()) if M else tuple(V(p).normalized()) for p in n]
        for t in f:
            self.f.append(tuple(i + o for i in t))
            self.c.append(farbe)
            self.m.append(STOFFE[mat])

    def bauen(self, ort=(0, 0, 0)):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        me.materials.append(bpy.data.materials.get("ding") or bpy.data.materials.new("ding"))
        me.polygons.foreach_set("use_smooth", [True] * len(self.f))
        lt = np.array([len(f) for f in self.f])
        c = np.ones((len(self.c), 4), np.float32)
        c[:, :3] = np.array(self.c, np.float32) ** (1 / 2.2)
        me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data.foreach_set("color", np.repeat(c, lt, axis=0).ravel())
        st = np.array(self.m, np.float32)
        for k, n in ((0, "UVMap"), (2, "UV1")):
            w = st[:, k:k + 2].copy()
            w[:, 1] = 1 - w[:, 1]
            me.uv_layers.new(name=n).data.foreach_set("uv", np.repeat(w, lt, axis=0).ravel())
        me.normals_split_custom_set_from_vertices(self.n)
        o = bpy.data.objects.new(self.name, me)
        o.location = ort
        bpy.context.scene.collection.objects.link(o)
        print(self.name, sum(len(f) - 2 for f in self.f), "Dreiecke")


def umriss(ecken, r, rein, n=3):
    """Achsparalleles Vieleck (gegen den Uhrzeiger), um rein nach innen versetzt, Ecken gerundet -> Punkte und Außenrichtungen"""
    p, d = [], []
    m = len(ecken)
    for i in range(m):
        a, b, c = V(ecken[i - 1]), V(ecken[i]), V(ecken[(i + 1) % m])
        e0, e1 = (b - a).normalized(), (c - b).normalized()
        n0, n1 = V((e0.y, -e0.x)), V((e1.y, -e1.x))   # nach außen
        konvex = e0.x * e1.y - e0.y * e1.x > 0
        q = b - (n0 + n1) * rein
        rr = max(r, .00001)
        z = q - (n0 + n1) * rr * (1 if konvex else -1)
        for k in range(n):
            t = k / (n - 1)
            w = (n0 * math.cos(t * math.pi / 2) + n1 * math.sin(t * math.pi / 2)) if konvex else -(n1 * math.cos(t * math.pi / 2) + n0 * math.sin(t * math.pi / 2))
            p.append(z + w * rr)
            d.append(n0 * (1 - t) + n1 * t if not konvex else w)
    return p, [x.normalized() for x in d]


def ringe(g, ecken, profil, mat, farbe, n=3, hoehe=None, deckel=None, M=None):
    """Aus Ringen (Versatz nach innen, Höhe, Eckradius) eine Hülle; hoehe(x, y) hebt sie zusätzlich. deckel: Material und Farbe oben"""
    hoehe = hoehe or (lambda x, y: 0)
    R = [umriss(ecken, r, a, n) for a, z, r in profil]
    baender = []
    for (a0, z0, _), (a1, z1, _) in zip(profil, profil[1:]):
        w = V((z1 - z0, a1 - a0))                    # außen, oben
        baender.append(w.normalized() if w.length > 1e-9 else V((0, 1)))
    k = len(R[0][0])
    for i, b in enumerate(baender):
        nn = []
        for j, nb in ((i, i - 1), (i + 1, i + 1)):
            w = b
            if 0 <= nb < len(baender) and baender[nb].dot(b) > .55:
                w = (b + baender[nb]).normalized()
            nn.append(w)
        vs, ns = [], []
        for s in (0, 1):
            for p, d in zip(*R[i + s]):
                vs.append((p.x, p.y, profil[i + s][1] + hoehe(p.x, p.y)))
                ns.append((d.x * nn[s].x, d.y * nn[s].x, nn[s].y))
        g.dazu(vs, ns, [(q, (q + 1) % k, k + (q + 1) % k, k + q) for q in range(k)], mat, farbe, M)
    if deckel:
        p = R[-1][0]
        z = profil[-1][1]
        vs = [(q.x, q.y, z + hoehe(q.x, q.y)) for q in p]
        tri = tessellate_polygon([[V((q.x, q.y, 0)) for q in p]])
        tri = [t if (V(vs[t[1]]) - V(vs[t[0]])).cross(V(vs[t[2]]) - V(vs[t[0]])).z > 0 else t[::-1] for t in tri]
        g.dazu(vs, [(0, 0, 1)] * len(vs), tri, deckel[0], deckel[1], M)


def rechteck(hx, hy, x=0, y=0):
    return [(x - hx, y - hy), (x + hx, y - hy), (x + hx, y + hy), (x - hx, y + hy)]


# ------------------------------------------------------------------ Gehäuse
g = Netz("tastatur")
schraeg = math.tan(NEIG)
hoch = lambda x, y: MITTE + y * schraeg
ringe(g, rechteck(B / 2, T / 2), [(.0030, .0008, .006), (.0004, .0008, .008), (0, .0020, .0085)], "satin", ANTHRAZIT, 6, None)
oben = Netz("x")
ringe(g, rechteck(B / 2, T / 2), [(0, -MITTE + .0020, .0085), (0, -.0011, .0085), (.0003, -.0004, .0082), (.0011, 0, .0074), (.0046, 0, .0040), (.0050, -.0005, .0036), (.0050, -.0026, .0036)],
      "alu", DECK, 6, lambda x, y: hoch(x, y) if True else 0, ("glimm", (.022, .023, .027)))
# unterer Rand der schrägen Hülle liegt auf dem geraden Sockel
for i, p in enumerate(g.v):
    if p[2] < .0020 + 1e-6 or abs(p[2] - (hoch(p[0], p[1]) - MITTE + .0020)) < 1e-6 and p[2] < .0080:
        if abs(p[2] - (hoch(p[0], p[1]) - MITTE + .0020)) < 1e-6:
            g.v[i] = (p[0], p[1], .0020)
P = Matrix.Translation((0, 0, MITTE)) @ Matrix.Rotation(NEIG, 4, "X")
ringe(g, rechteck(.1510, .0006, 0, T / 2 - .0026), [(0, .00002, .0004), (.0002, .0003, .0003)], "metall", MESSING, 2, None, ("metall", MESSING), P)      # Messinglinie hinten
for x in (-.13, .13):                               # Gummifüße
    for y in (-.052, .052):
        ringe(g, rechteck(.012, .0035, x, y), [(.0004, 0, .003), (0, .0010, .0034)], "gummi", (.012, .012, .013), 4)
g.bauen()

# ------------------------------------------------------------------ Kappen (Bezug Tastenebene, Unterkante 0)
KAPPE = [(.00050, 0, .0010), (.00095, .0032, .0014), (.00150, .0043, .0019), (.00240, .00480, .0024), (.0046, .00462, .0026)]
g = Netz("kappe")
ringe(g, rechteck(U / 2, U / 2), KAPPE, "satin", (1, 1, 1), 3, None, ("satin", (1, 1, 1)))
g.bauen()
# Großes Enter: oben 1,5 breit, unten 1,25, rechtsbündig. Mitte = Mitte des umgebenden Rechtecks
x0, x1, xs, y0, y1 = -.75 * U, .75 * U, -.5 * U, -U, U
g = Netz("enter")
ringe(g, [(xs, y0), (x1, y0), (x1, y1), (x0, y1), (x0, 0), (xs, 0)], KAPPE[:4] + [(.0040, .00470, .0016)], "satin", (1, 1, 1), 3, None, ("satin", (1, 1, 1)))
g.bauen()

# ------------------------------------------------------------------ Maus: x rechts, y vorn (weg vom Benutzer), Länge 114 mm, Breite 62 mm
LX, LY, LZ = .0305, .0570, .0385
MATT, HELL = (.040, .042, .048), (.062, .065, .073)


def maus_p(s, t):
    """s -1 hinten … 1 vorn, t 0 rechte Seite unten … 1 linke Seite unten"""
    w = math.pi * t
    e = lambda c, k: math.copysign(abs(c) ** k, c)
    y = LY * s
    rand = max(1e-6, 1 - abs(s) ** 3.0)
    breit = LX * rand ** .42 * (1 - .055 * math.cos(s * math.pi) - .05 * s)
    buckel = math.exp(-((s + .22) / .62) ** 2)
    h = (LZ * (.40 + .60 * buckel) - .004 * max(0, s)) * rand ** .36
    x = breit * e(math.cos(w), .62)
    taille = 1 - .07 * math.exp(-((math.sin(w) - .35) / .3) ** 2)
    z = .0012 + h * math.sin(w) ** .62
    return V((x * taille, y, z))


def maus_n(s, t, d=1e-3):
    s0, s1, t0, t1 = max(-1, s - d), min(1, s + d), max(0, t - d), min(1, t + d)
    n = (maus_p(s, t1) - maus_p(s, t0)).cross(maus_p(s1, t) - maus_p(s0, t))
    if n.length < 1e-12:
        n = V((0, s, .3))
    n.normalize()
    q = maus_p(s, t) - V((0, 0, .010))
    return n if n.dot(q) > 0 else -n


def flicken(g, S, T_, mat, farbe, heben=0.0, rand=True):
    vs, ns = [], []
    for s in S:
        for t in T_:
            n = maus_n(s, t)
            vs.append(maus_p(s, t) + n * heben)
            ns.append(n)
    k = len(T_)
    f = []
    for i in range(len(S) - 1):
        for j in range(k - 1):
            a = i * k + j
            q = (a, a + 1, a + k + 1, a + k)
            w = (vs[q[1]] - vs[q[0]]).cross(vs[q[3]] - vs[q[0]]) + (vs[q[3]] - vs[q[2]]).cross(vs[q[1]] - vs[q[2]])
            f.append(q if w.dot(ns[a]) > 0 else q[::-1])
    g.dazu(vs, ns, f, mat, farbe)
    if rand:                                         # Kante nach innen, damit die Fuge Tiefe hat
        r = [i * k for i in range(len(S))][::-1] + [j for j in range(k)] + [i * k + k - 1 for i in range(len(S))] + [(len(S) - 1) * k + j for j in range(k)][::-1]
        c = sum(vs, V()) / len(vs)
        for a, b in zip(r, r[1:]):
            if a == b:
                continue
            q = [vs[a], vs[b], vs[b] - ns[b] * .0022, vs[a] - ns[a] * .0022]
            n = (q[1] - q[0]).cross(q[3] - q[0])
            if n.length < 1e-12:
                continue
            u = n.dot((q[0] + q[1]) / 2 - c) > 0
            g.dazu(q, [n if u else -n] * 4, [(0, 1, 2, 3) if u else (3, 2, 1, 0)], mat, tuple(x * .5 for x in farbe))


li = lambda a, b, n: [a + (b - a) * i / (n - 1) for i in range(n)]
rund = lambda a, b, n: [math.sin(x) for x in li(math.asin(a), math.asin(b), n)]
NAHT, SEITE, SPALT = .10, .235, .030                  # Tasten ab s = NAHT, seitlich ab t = SEITE, Mittelsteg
g = Netz("maus")
flicken(g, rund(-1, NAHT - .012, 15), li(0, 1, 25), "satin", MATT, 0, False)                       # hinten, Handfläche
flicken(g, rund(NAHT - .012, 1, 12), li(0, SEITE - .008, 6), "satin", MATT, 0, False)               # Seiten vorn
flicken(g, rund(NAHT - .012, 1, 12), li(1 - SEITE + .008, 1, 6), "satin", MATT, 0, False)
flicken(g, rund(NAHT - .012, .985, 12), li(SEITE - .008, 1 - SEITE + .008, 14), "matt", (.006, .006, .007), -.0014, False)      # dunkler Grund der Fugen
flicken(g, rund(NAHT + .02, .93, 9), li(.5 - SPALT * .62, .5 + SPALT * .62, 3), "matt", (.012, .012, .014), -.0008, False)
flicken(g, li(-.36, -.02, 6), li(.862, .905, 3), "satin", HELL, .0009)                             # zwei Daumentasten links
flicken(g, li(.02, .34, 6), li(.862, .905, 3), "satin", HELL, .0009)
flicken(g, li(-.62, -.58, 2), li(.47, .53, 5), "schimmer", (1, 1, 1), .0003, False)                  # schmales Licht hinten
ringe(g, rechteck(.0215, .0420), [(.002, 0, .010), (0, .0004, .012), (0, .0014, .012)], "gummi", (.010, .010, .011), 5)
g.bauen()
for name, a, b in (("maus_rechts", SEITE, .5 - SPALT), ("maus_links", .5 + SPALT, 1 - SEITE)):
    g = Netz(name)                                   # Ursprung am Gelenk, dreht um x
    flicken(g, rund(NAHT, .995, 12), li(a, b, 9), "satin", HELL, .0004)
    dreh = maus_p(NAHT, .5) - V((0, 0, .004))
    g.v = [(p[0], p[1] - dreh.y, p[2] - dreh.z) for p in g.v]
    g.bauen((0, dreh.y, dreh.z))
g = Netz("maus_rad")                                 # dreht um x
n, r = 28, .0098
prof = [(-.0036, r - .0016), (-.0030, r - .0003), (-.0012, r), (.0012, r), (.0030, r - .0003), (.0036, r - .0016)]
vs, ns, fs = [], [], []
for i in range(n):
    w = 2 * math.pi * i / n
    kerbe = .0004 if i % 2 else 0
    for x, q in prof:
        vs.append((x, math.cos(w) * (q - kerbe), math.sin(w) * (q - kerbe)))
        ns.append((x * 60, math.cos(w), math.sin(w)))
for i in range(n):
    for j in range(len(prof) - 1):
        a, b = i * len(prof) + j, ((i + 1) % n) * len(prof) + j
        fs.append((a, a + 1, b + 1, b))
f0 = fs[0]
if (V(vs[f0[1]]) - V(vs[f0[0]])).cross(V(vs[f0[3]]) - V(vs[f0[0]])).dot(V(ns[f0[0]])) < 0:
    fs = [f[::-1] for f in fs]
g.dazu(vs, ns, fs, "gummi", (.020, .020, .022))
for i in (0, 1):
    x = (-.0009, .0009)[i]
rad = maus_p(.56, .5)
g.bauen((0, rad.y, rad.z - .0068))
g = Netz("matte")                                    # Filzmatte unter der Tastatur
ringe(g, rechteck(.236, .082), [(0, 0, .010), (0, .0018, .010), (.0010, .0028, .0092), (.0040, .0030, .0070)], "filz", (.050, .052, .058), 5, None, ("filz", (.050, .052, .058)))
ringe(g, rechteck(.236 - .0060, .082 - .0060), [(0, .0030, .0050), (.0004, .0034, .0048), (.0008, .0030, .0046)], "filz", (.42, .20, .08), 4)      # Naht
g.bauen()
print("Neigung", round(math.degrees(NEIG), 3), "Mitte", MITTE, "Rad", rad)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=ZIEL, export_format="GLB", use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_materials="EXPORT",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False, export_animations=False)
print("GLB", os.path.getsize(ZIEL) // 1024, "KB", flush=True)
