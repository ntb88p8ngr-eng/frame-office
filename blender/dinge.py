"""Alles, was man anfassen kann: Geschirr, Raucherzeug, Spielzeug, Hanteln, Flipper, Putzroboter. Dazu die Scherben.

Aufruf: python3 blender/dinge.py ZIEL.glb   (Standard: app/assets/dinge.glb)
Jedes Ding steht mit der Unterseite auf 0, Vorderseite nach -y (in der App +z). Scherben heißen <name>_s0, _s1 …
Eckfarbe = Farbe mit Gammakurve, UV0 = (Rauheit, Metall), UV1 = (Leuchtkraft, Art 0 eigene Farbe / 1 Akzent).
"""
import math
import os
import random
import sys

import bpy
import bmesh  # erst nach bpy vorhanden
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import flipper_plan as FP  # noqa: E402
from formen import *  # noqa: E402,F403

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HIER, "..", "app", "assets", "dinge.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(11)
T, R = Matrix.Translation, Matrix.Rotation
NUSS, EICHE, LACK, WEISS = (.17, .082, .040), (.40, .24, .125), (.012, .012, .014), (.66, .65, .62)
COGNAC, CHROM, MESSING, DUNKEL = (.27, .098, .032), (.75, .75, .77), (.62, .40, .16), (.035, .037, .042)
ORANGE, PETROL, CREME = (.52, .15, .035), (.03, .14, .16), (.60, .54, .42)

# Rauheit, Metall, Leuchtkraft, Art
STOFFE = {
    "matt": (.9, 0, 0, 0), "satin": (.42, 0, 0, 0), "gloss": (.06, 0, 0, 0), "leder": (.45, 0, 0, 0), "stoff": (.95, 0, 0, 0), "holz": (.36, 0, 0, 0),
    "stahl": (.40, .6, 0, 0), "metall": (.30, 1, 0, 0), "chrom": (.07, 1, 0, 0), "blatt": (.6, 0, 0, 0), "stamm": (.8, 0, 0, 0), "gummi": (.72, 0, 0, 0),
    "papier": (.95, 0, 0, 0), "erde": (1, 0, 0, 0), "leucht": (.5, 0, 1, 0), "akzent": (.5, 0, 1, 1), "eis": (.12, 0, .05, 0),
}
objekte = []


class Ding(Gruppe):
    def __init__(self, name):
        super().__init__(name)
        objekte.append(self)
        self.scherben = None


def schrift(g, text, M, gr, mat, farbe, dick=0.0, mitte=True):
    """Flacher (oder dicker) Schriftzug in der xy-Ebene von M."""
    c = bpy.data.curves.new("t", "FONT")
    c.body, c.size, c.resolution_u, c.extrude = text, gr, 2, dick
    if mitte:
        c.align_x, c.align_y = "CENTER", "CENTER"
    o = bpy.data.objects.new("t", c)
    bpy.context.scene.collection.objects.link(o)
    me = o.to_mesh()
    vs = [M @ v.co for v in me.vertices]
    n = (M.to_3x3() @ V((0, 0, 1))).normalized()
    g.netz(vs, [n] * len(vs), [tuple(p.vertices) for p in me.polygons], mat, farbe)
    o.to_mesh_clear()
    bpy.data.objects.remove(o)


def netz_aus(g, name=None):
    """Blender-Netz mit den Attributen, die ding.gdshader liest."""
    me = bpy.data.meshes.new(name or g.name)
    me.from_pydata(g.v, [], g.f)
    glas = [g.mats[m].startswith(("glas", "fluessig", "lava")) for m in g.fm]
    namen = []
    idx = []
    for i, m in enumerate(g.fm):
        n = g.mats[m] if glas[i] else "ding"
        if n not in namen:
            namen.append(n)
        idx.append(namen.index(n))
    for n in namen:
        me.materials.append(bpy.data.materials.get(n) or bpy.data.materials.new(n))
    me.polygons.foreach_set("material_index", idx)
    me.polygons.foreach_set("use_smooth", [True] * len(g.f))
    lt = np.array([len(f) for f in g.f])
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    c = np.ones((len(g.fc), 4), np.float32)
    c[:, :3] = np.clip(np.array([x[:3] for x in g.fc], np.float32), 0, 1) ** (1 / 2.2)
    col.data.foreach_set("color", np.repeat(c, lt, axis=0).ravel())
    st = np.array([STOFFE.get(g.mats[m], (.05, 0, 0, 0)) for m in g.fm], np.float32)
    for k, n in ((0, "UVMap"), (2, "UV1")):
        uv = me.uv_layers.new(name=n)
        w = st[:, k:k + 2].copy()
        w[:, 1] = 1 - w[:, 1]                       # glTF dreht v
        uv.data.foreach_set("uv", np.repeat(w, lt, axis=0).ravel())
    me.normals_split_custom_set_from_vertices(g.n)
    return me


def objekt(me, name, ort=(0, 0, 0)):
    o = bpy.data.objects.new(name, me)
    o.location = ort
    bpy.context.scene.collection.objects.link(o)
    return o


# ================================================================== Zerbrechen
def zerbrechen(g, n, innen, rau=.8, saat=1, mitte=None, min_teil=8):
    """Voronoi-Zellen, jede Zelle mit geschlossenen Schnittflächen."""
    rnd = random.Random(saat)
    me = netz_aus(g, "tmp")
    ganz = bmesh.new()
    ganz.from_mesh(me)
    bmesh.ops.remove_doubles(ganz, verts=ganz.verts, dist=2e-5)
    bmesh.ops.dissolve_degenerate(ganz, edges=ganz.edges, dist=1e-6)
    P = [v.co.copy() for v in ganz.verts]
    keime = []
    while len(keime) < n:                            # Keime auf der Oberfläche, mit Abstand
        k = max((rnd.choice(P) + V([rnd.uniform(-.1, .1) * .05 for _ in range(3)]) for _ in range(12)),
                key=lambda p: min([(p - q).length for q in keime] or [1]))
        keime.append(k)
    teile = []                                       # zusammenhängende Körper einzeln schneiden
    offen = set(ganz.verts)
    while offen:
        s, stapel = set(), [next(iter(offen))]
        while stapel:
            v = stapel.pop()
            if v in s:
                continue
            s.add(v)
            stapel += [e.other_vert(v) for e in v.link_edges if e.other_vert(v) not in s]
        offen -= s
        teile.append(sorted(v.index for v in s))
    ganz.verts.ensure_lookup_table()
    nr = 0
    for i, k in enumerate(keime):
        ziel = bmesh.new()
        ziel.loops.layers.float_color.new("Col")
        for n_ in ("UVMap", "UV1"):
            ziel.loops.layers.uv.new(n_)
        for t in teile:
            b = ganz.copy()
            b.verts.ensure_lookup_table()
            drin = set(t)
            bmesh.ops.delete(b, geom=[v for v in b.verts if v.index not in drin], context="VERTS")
            for j, q in enumerate(keime):
                if j == i or not b.verts:
                    continue
                d = (q - k).normalized()
                r = bmesh.ops.bisect_plane(b, geom=list(b.verts) + list(b.edges) + list(b.faces), plane_co=(k + q) / 2, plane_no=d, dist=1e-6, clear_outer=True)
                kanten = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge) and len(e.link_faces) < 2]
                if len(kanten) > 2:
                    f = bmesh.ops.triangle_fill(b, use_beauty=True, use_dissolve=False, edges=kanten, normal=d)
                    cl, u0, u1 = b.loops.layers.float_color.get("Col"), b.loops.layers.uv.get("UVMap"), b.loops.layers.uv.get("UV1")
                    for x in f["geom"]:
                        if isinstance(x, bmesh.types.BMFace):
                            if x.normal.dot(d) < 0:
                                x.normal_flip()
                            x.smooth = False
                            for l in x.loops:
                                l[cl] = (*[c ** (1 / 2.2) for c in innen], 1)
                                l[u0].uv, l[u1].uv = (rau, 1), (0, 1)
            if b.faces:
                m2 = bpy.data.meshes.new("t")
                b.to_mesh(m2)
                ziel.from_mesh(m2)
                bpy.data.meshes.remove(m2)
            b.free()
        if len(ziel.faces) >= min_teil:
            m = V()
            for v in ziel.verts:
                m += v.co
            m /= len(ziel.verts)
            bmesh.ops.translate(ziel, verts=ziel.verts, vec=-m)
            aus = bpy.data.meshes.new(f"{g.name}_s{nr}")
            for mat in me.materials:
                aus.materials.append(mat)
            ziel.to_mesh(aus)
            aus.set_sharp_from_angle(angle=math.radians(38))
            objekt(aus, f"{g.name}_s{nr}", m)
            nr += 1
        ziel.free()
    ganz.free()
    bpy.data.meshes.remove(me)
    print(f"  {g.name}: {nr} Scherben", flush=True)


# ================================================================== Trinken
def becher_form(g, r0, r1, h, wand, boden, mat, farbe, seg=24, M=None):
    dreh(g, [(0, 0), (r0 * .92, 0), (r0, .003), (r1, h - .002), (r1 - wand / 2, h), (r1 - wand, h - .002), (r0 - wand, boden + .003), (r0 - wand - .004, boden), (0, boden)],
         mat, farbe, seg, M)


g = tasse = Ding("tasse")
dreh(g, [(0, 0), (.034, 0), (.038, .004), (.040, .012), (.040, .090), (.038, .092), (.036, .090), (.035, .012), (.031, .008), (0, .008)], "gloss", (.9, .9, .9), 24)
rohr(g, [(0, -.040 - .025 * math.sin(a) + .003, .047 + .026 * math.cos(a)) for a in [k * math.pi / 8 for k in range(9)]], .0052, "gloss", (.9, .9, .9), 8)
g = tumbler = Ding("tumbler")
dreh(g, [(0, 0), (.036, 0), (.039, .003), (.0405, .016), (.0425, .092), (.0415, .094), (.0402, .092), (.0385, .017), (.035, .014), (0, .013)], "glas", (.96, .98, 1.0), 28)
for w in range(12):                                   # Schliff unten
    a = w * math.pi / 6
    kiste(g, (0, 0, 0), (.0016, .010, .026), "glas", (.96, .98, 1), 0, T((math.cos(a) * .0402, math.sin(a) * .0402, .017)) @ R(a, 4, "Z") @ R(.5, 4, "X"))


def inhalt(name, profil, seg=20):
    q = Ding(name)
    dreh(q, profil, "fluessig", (1, 1, 1), seg)


inhalt("fluessig_tumbler", [(0, .0145), (.0345, .0145), (.0375, .018), (.0392, .092), (0, .092)])
inhalt("fluessig_tasse", [(0, .009), (.0305, .009), (.0345, .013), (.0352, .090), (0, .090)])


def flasche(name, form, farbe, etikett, text, h=.245, r=.037, saat=1):
    q = Ding(name)
    if form == "rund":
        dreh(q, [(0, .004), (r * .8, 0), (r, .006), (r, h * .60), (r * .93, h * .67), (r * .55, h * .78), (.0135, h * .86), (.0125, h * .97), (.0145, h * .975), (.0145, h), (.010, h),
                 (.0095, h * .86), (r * .5, h * .765), (r * .86, h * .66), (r - .004, h * .60), (r - .004, .012), (0, .010)], "glas", farbe, 24)
        for z0, z1, rr, f in ((h * .16, h * .50, r + .0004, etikett), (h * .475, h * .49, r + .0008, MESSING), (h * .17, h * .182, r + .0008, MESSING)):
            dreh(q, [(rr, z0), (rr, z1)], "papier" if rr < r + .0006 else "metall", f, 24)
        vorn = r + .0012
    else:
        kiste(q, (0, 0, h * .33), (r * 2, r * 2, h * .66), "glas", farbe, .009)
        dreh(q, [(r * .72, h * .655), (.016, h * .74), (.0135, h * .80), (.0135, h * .97), (.0155, h * .975), (.0155, h), (.0105, h), (.0105, h * .72)], "glas", farbe, 20)
        kiste(q, (0, -r - .0006, h * .32), (r * 1.6, .0012, h * .36), "papier", etikett)
        kiste(q, (0, -r - .0010, h * .47), (r * 1.6, .0012, .003), "metall", MESSING)
        kiste(q, (0, -r - .0010, h * .17), (r * 1.6, .0012, .003), "metall", MESSING)
        vorn = r + .0018
    hell = sum(etikett) > .6
    schrift(q, text[0], T((0, -vorn, h * .37)) @ R(math.pi / 2, 4, "X"), .030, "metall" if not hell else "satin", MESSING if not hell else (.03, .03, .035))
    schrift(q, text[1], T((0, -vorn, h * .25)) @ R(math.pi / 2, 4, "X"), .0085, "satin", (.7, .6, .42) if not hell else (.05, .05, .055))
    dreh(q, [(.0105, h - .012), (.0105, h + .002), (.017, h + .004), (.017, h + .010), (.006, h + .014), (.0052, h + .040), (.0040, h + .041), (.0040, h + .010), (0, h + .008)], "chrom", CHROM, 14)  # Ausgießer
    q.scherben = (12, tuple(min(1, x * 1.05) for x in farbe), .1, saat)
    return q


flasche("flasche_a", "eckig", (.95, .62, .26), (.05, .035, .022), ("42", "ZWÖLF JAHRE"), .215, .037, 3)
flasche("flasche_b", "rund", (.42, .78, .55), (.62, .58, .48), ("No. 7", "KRÄUTER"), .250, .036, 4)
flasche("flasche_c", "rund", (.82, .92, 1.0), (.03, .09, .14), ("H2O", "QUELLE KELLER"), .255, .034, 5)
inhalt("fluessig_flasche_a", [(0, .012), (.044, .012), (.0445, .135), (.020, .155), (.009, .165), (.009, .205), (0, .205)])
inhalt("fluessig_flasche_b", [(0, .012), (.0315, .012), (.0315, .148), (.028, .165), (.014, .190), (.009, .21), (.009, .24), (0, .24)])
inhalt("fluessig_flasche_c", [(0, .012), (.0295, .012), (.0295, .151), (.026, .168), (.014, .194), (.009, .216), (.009, .245), (0, .245)])

g = Ding("eiskuebel")
dreh(g, [(0, 0), (.060, 0), (.064, .004), (.078, .125), (.080, .127), (.076, .127), (.061, .008), (0, .008)], "chrom", (.70, .70, .72), 32)
rohr(g, [(math.cos(a) * .079, math.sin(a) * .079, .126) for a in [i * math.pi / 14 for i in range(29)]], .0028, "chrom", MESSING, 6, False)
for s in (-1, 1):
    rohr(g, [(s * .073, -.022, .095), (s * .094, -.020, .097), (s * .094, .020, .097), (s * .073, .022, .095)], .004, "chrom", MESSING, 8)
rnd = random.Random(3)
for i in range(19):
    a, rr = i * 2.4, .056 * math.sqrt((i % 13) / 13)
    kiste(g, (0, 0, 0), (.025,) * 3, "eis", (.62, .74, .82), .005, T((math.cos(a) * rr, math.sin(a) * rr, .098 + (i % 3) * .012)) @ R(rnd.uniform(0, 3), 4, "Z") @ R(rnd.uniform(-.7, .7), 4, "X"))
g = Ding("eiswuerfel")
kiste(g, (0, 0, .012), (.024, .024, .024), "eis", (.66, .78, .86), .005)
g = Ding("untersetzer")
zyl(g, (0, 0, 0), .050, .005, "leder", COGNAC, 32, None, .0015)
rohr(g, [(math.cos(a) * .044, math.sin(a) * .044, .0050) for a in [i * math.pi / 16 for i in range(33)]], .0009, "satin", (.10, .035, .012), 4, False)
schrift(g, "42", T((0, 0, .0053)), .030, "satin", (.12, .042, .014))

# ================================================================== Rauchen
g = Ding("aschenbecher")
o = len(g.v)
dreh(g, [(0, 0), (.058, 0), (.064, .004), (.067, .030), (.064, .034), (.055, .034), (.050, .029), (.046, .011), (.040, .008), (0, .008)], "gloss", (.018, .05, .055), 48)
for i in range(o, len(g.v)):
    x, y, z = g.v[i]
    if z > .02 and any(abs(math.remainder(math.atan2(y, x) - a, 2 * math.pi)) < .10 for a in (.5, 2.594, 4.689)):
        g.v[i] = (x, y, z - .0075)
g.scherben = (8, (.04, .09, .10), .4, 9)
for i in range(16):                                   # etwas Asche
    a, rr = i * 2.4 + (i % 3) * .4, .022 * math.sqrt(i / 16)
    kiste(g, (0, 0, 0), (.0035 + (i % 4) * .001, .0022, .0009), "erde", (.085 + (i % 3) * .02,) * 3, 0, T((math.cos(a) * rr + .006, math.sin(a) * rr, .0084)) @ R(i * 1.3, 4, "Z"))

g = Ding("schachtel")                                 # Schachtel, Deckel nach hinten geklappt
B_, T_, H_ = .055, .022, .062
kiste(g, (0, 0, H_ / 2), (B_, T_, H_), "satin", PETROL, .0012)
kiste(g, (0, 0, H_ + .001), (B_ - .003, T_ - .003, .003), "papier", (.55, .42, .18))
kiste(g, (0, -T_ / 2 - .0003, H_ * .52), (B_ * .98, .0006, .012), "metall", MESSING)
schrift(g, "FEIERABEND", T((0, -T_ / 2 - .0008, H_ * .52)) @ R(math.pi / 2, 4, "X"), .0070, "satin", (.02, .06, .07))
schrift(g, "20 Stück", T((0, -T_ / 2 - .0005, H_ * .18)) @ R(math.pi / 2, 4, "X"), .0052, "satin", (.62, .55, .40))
D = T((0, T_ / 2, H_)) @ R(-2.2, 4, "X")
kiste(g, (0, -T_ / 2, .011), (B_, T_, .022), "satin", PETROL, .0012, D)
for i in range(7):
    for j in range(2):
        if (i, j) in ((6, 0), (5, 0)):
            continue
        zyl(g, (-.0213 + i * .0071, -.0036 + j * .0072, H_ - .010), .0036, .019 + (.004 if (i + j) % 3 == 0 else 0), "papier", (.60, .33, .13), 8)
g = Ding("zig_filter")
zyl(g, (0, 0, 0), .0040, .024, "papier", (.62, .34, .13), 10)
rohr(g, [(math.cos(a) * .0040, math.sin(a) * .0040, .0225) for a in [i * math.pi / 5 for i in range(11)]], .0003, "metall", MESSING, 4, False)
g = Ding("zig_papier")                                # Länge 1, wird skaliert
dreh(g, [(.0040, 0), (.0040, 1)], "papier", (.78, .77, .74), 10)
g = Ding("zig_glut")
dreh(g, [(.00405, -.0032), (.00435, -.0012), (.00435, .0016), (.0030, .0038), (0, .0044)], "leucht", (1.0, .22, .03), 10)
g = Ding("zig_asche")
dreh(g, [(.0036, -.003), (.0038, .0004), (.0028, .0024), (0, .0030)], "erde", (.20, .195, .19), 10)
g = Ding("feuerzeug")
kiste(g, (0, 0, .018), (.036, .012, .036), "metall", (.70, .52, .26), .003)
schrift(g, "42", T((0, -.0063, .018)) @ R(math.pi / 2, 4, "X"), .017, "satin", (.12, .07, .02))
kiste(g, (-.004, 0, .0405), (.018, .0085, .011), "chrom", (.6, .6, .62), .0015)
rohr(g, [(.0095, -.0035, .043), (.0095, .0035, .043)], .0046, "stahl", (.25, .25, .26), 12)
zyl(g, (-.004, 0, .045), .0016, .005, "papier", (.10, .09, .08), 6)
g = Ding("feuerzeug_deckel")                          # Scharnier im Ursprung, klappt um y
kiste(g, (.018, 0, .0095), (.036, .012, .019), "metall", (.70, .52, .26), .003)
kugel(g, (0, 0, 0), .0022, "metall", (.5, .36, .18), 8, 6)

# ================================================================== Schreibtisch und Regal
g = Ding("ente")
kugel(g, (0, 0, .036), .040, "gloss", (.80, .50, .03), 22, 14, T((0, .004, 0)) @ Matrix.Diagonal((.92, 1.18, .90, 1)))
kugel(g, (0, -.022, .084), .0255, "gloss", (.80, .50, .03), 20, 12)
kugel(g, (0, 0, 0), .014, "gloss", (.78, .16, .02), 14, 8, T((0, -.049, .080)) @ Matrix.Diagonal((1.0, 1.0, .42, 1)))
rohr(g, [(0, .040, .045), (0, .056, .062)], [.016, .004], "gloss", (.80, .50, .03), 10)
for s in (-1, 1):
    kugel(g, (s * .0125, -.0400, .092), .0042, "gloss", (.9, .9, .9), 10, 6)
    kugel(g, (s * .0130, -.0432, .0925), .0024, "gloss", (.01, .01, .01), 8, 5)
    kugel(g, (0, 0, 0), .024, "gloss", (.72, .42, .02), 12, 8, T((s * .033, .010, .044)) @ Matrix.Diagonal((.35, 1.1, .7, 1)))
rohr(g, [(math.cos(a) * .0245, -.022 + math.sin(a) * .0245, .067) for a in [i * math.pi / 10 for i in range(21)]], .0032, "satin", (.45, .04, .03), 6, False)   # Halstuch

g = Ding("blechrobo")                                  # eigener Spielzeugroboter
f = PETROL
kiste(g, (0, 0, .090), (.076, .054, .070), "gloss", f, .010)
kiste(g, (0, 0, .160), (.062, .052, .048), "gloss", CREME, .012)
kiste(g, (0, -.0265, .160), (.050, .004, .026), "gloss", LACK, .002)
for s in (-1, 1):
    zyl(g, (0, 0, 0), .0075, .002, "akzent", (1, 1, 1), 12, T((s * .0125, -.0285, .160)) @ R(math.pi / 2, 4, "X"))
    kiste(g, (s * .021, -.004, .030), (.026, .044, .058), "satin", DUNKEL, .008)
    rohr(g, [(s * .040, 0, .112), (s * .056, -.004, .095), (s * .054, -.022, .078)], .0075, "satin", DUNKEL, 8)
    kugel(g, (s * .040, 0, .113), .0125, "chrom", MESSING, 12, 8)
    zyl(g, (0, 0, 0), .010, .008, "chrom", MESSING, 12, T((s * .031, 0, .160)) @ R(s * math.pi / 2, 4, "Y"))
for i in range(3):
    kiste(g, (-.018 + i * .018, -.0280, .100), (.010, .003, .010), "akzent", (1, 1, 1))
kiste(g, (0, -.0280, .078), (.046, .003, .010), "chrom", MESSING)
rohr(g, [(0, 0, .183), (0, 0, .204)], .002, "chrom", CHROM, 6)
kugel(g, (0, 0, .207), .0055, "akzent", (1, 1, 1), 10, 6)
g.scherben = (10, (.05, .08, .085), .5, 21)

g = Ding("pokal")
kiste(g, (0, 0, .018), (.085, .085, .036), "gloss", LACK, .004)
kiste(g, (0, -.0430, .018), (.050, .001, .016), "metall", MESSING)
dreh(g, [(0, .036), (.028, .036), (.011, .062), (.011, .105), (.045, .145), (.060, .230), (.057, .232), (.053, .228), (.040, .150), (0, .125)], "chrom", MESSING, 28)
for s in (-1, 1):
    rohr(g, [(s * .050, 0, .165), (s * .078, 0, .172), (s * .084, 0, .200), (s * .058, 0, .215)], .0045, "chrom", MESSING, 8)
g = Ding("kristall")                                   # Glaspreis, zerbrechlich
kiste(g, (0, 0, .012), (.080, .050, .024), "gloss", LACK, .003)
M = T((0, 0, .024))
P = [(-.030, -.012, 0), (.030, -.012, 0), (.030, .012, 0), (-.030, .012, 0), (-.018, -.010, .150), (.026, -.010, .175), (.026, .010, .175), (-.018, .010, .150)]
for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)):
    flaeche(g, [M @ V(P[i]) for i in q], "glas", (.55, .90, 1.0))
schrift(g, "42", T((.004, -.0125, .095)) @ R(math.pi / 2 + .012, 4, "X"), .034, "metall", MESSING)
g.scherben = (9, (.75, .95, 1.0), .1, 22)

g = Ding("wuerfel")
kiste(g, (0, 0, .011), (.022, .022, .022), "gloss", (.60, .06, .03), .0032)
AUGEN = {1: [(0, 0)], 2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, 1), (-1, 1), (1, -1)], 5: [(-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)],
         6: [(-1, -1), (1, 1), (-1, 1), (1, -1), (-1, 0), (1, 0)]}
for z, M in ((1, R(0, 4, "X")), (6, R(math.pi, 4, "X")), (2, R(math.pi / 2, 4, "X")), (5, R(-math.pi / 2, 4, "X")), (3, R(math.pi / 2, 4, "Y")), (4, R(-math.pi / 2, 4, "Y"))):
    for x, y in AUGEN[z]:
        zyl(g, (x * .0055, y * .0055, .0109), .0019, .0003, "satin", (.85, .84, .80), 8, T((0, 0, .011)) @ M)

g = Ding("w20")                                        # riesiger Zwanzigflächer
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=1, radius=.17)
bm.faces.ensure_lookup_table()
fl = [([v.co.copy() for v in f.verts], f.calc_center_median(), f.normal.copy()) for f in bm.faces]
bm.free()
paare, frei = [], list(range(20))                      # gegenüberliegende Flächen ergeben 21
while frei:
    a = frei.pop(0)
    b = min(frei, key=lambda j: fl[j][2].dot(fl[a][2]))
    frei.remove(b)
    paare.append((a, b))
zahl = {}
for i, (a, b) in enumerate(paare):
    z = [1, 19, 7, 13, 9, 3, 17, 5, 11, 15][i]
    zahl[a], zahl[b] = z, 21 - z
for i, (P, c, n) in enumerate(fl):
    P = [c + (p - c) * .955 for p in P]
    flaeche(g, P, "gloss", (.02, .11, .13))
    oben = (P[0] - c).normalized()
    M = Matrix((*[(n.cross(oben) * -1 if k == 0 else oben if k == 1 else n) for k in range(3)],)).transposed().to_4x4()
    if (M.to_3x3() @ V((1, 0, 0))).cross(M.to_3x3() @ V((0, 1, 0))).dot(n) < 0:
        M = M @ Matrix.Diagonal((-1, 1, 1, 1))
    schrift(g, str(zahl[i]) + ("." if zahl[i] in (6, 9) else ""), T(c + n * .0008) @ M, .075, "chrom", MESSING)
kanten = {}
for i, (P, c, n) in enumerate(fl):                     # Fasen zwischen den Flächen
    for a in range(3):
        p, q = P[a], P[(a + 1) % 3]
        k = frozenset((tuple(round(x, 4) for x in p), tuple(round(x, 4) for x in q)))
        kanten.setdefault(k, []).append((c + (p - c) * .955, c + (q - c) * .955, n))
for (a, b) in kanten.values():
    n = (a[2] + b[2]).normalized()
    e = [a[1], a[0], b[1], b[0]] if (a[0] - b[1]).length < (a[0] - b[0]).length else [a[1], a[0], b[0], b[1]]
    if (e[1] - e[0]).cross(e[2] - e[0]).dot(n) < 0:
        e = e[::-1]
    g.netz(e, [n] * 4, [(0, 1, 2, 3)], "chrom", MESSING)
ecken = {}
for P, c, n in fl:
    for p in P:
        ecken.setdefault(tuple(round(x, 4) for x in p), []).append(c + (p - c) * .955)
for e, l in ecken.items():
    n = V(e).normalized()
    a = l[0] - n * l[0].dot(n)
    l.sort(key=lambda p: math.atan2(n.dot(a.cross(p)), a.dot(p)))
    g.netz(l, [n] * len(l), [tuple(range(len(l)))], "chrom", MESSING)
W20 = {zahl[i]: [round(n.x, 4), round(n.z, 4), round(-n.y, 4)] for i, (P, c, n) in enumerate(fl)}

g = Ding("kugelpendel")
kiste(g, (0, 0, .008), (.150, .095, .016), "gloss", LACK, .004)
for y in (-.036, .036):
    rohr(g, [(-.062, y, .014), (-.062, y, .130), (-.056, y, .138), (.056, y, .138), (.062, y, .130), (.062, y, .014)], .0032, "chrom", CHROM, 8)
g = Ding("pendelkugel")                                # Aufhängung im Ursprung, Kugel 0.095 darunter
kugel(g, (0, 0, -.095), .0105, "chrom", CHROM, 18, 12)
for y in (-.036, .036):
    rohr(g, [(0, y, 0), (0, y * .06, -.0855)], .0004, "satin", (.5, .5, .5), 3, False)

g = Ding("lavalampe")
dreh(g, [(0, 0), (.055, 0), (.058, .004), (.030, .060), (.040, .105), (.043, .108), (0, .108)], "chrom", MESSING, 28)
dreh(g, [(.026, .318), (.027, .322), (.018, .362), (.015, .366), (0, .366)], "chrom", MESSING, 24)
g = Ding("lava_glas")
dreh(g, [(.041, .106), (.047, .150), (.046, .190), (.036, .260), (.0262, .320)], "lava", (1, 1, 1), 24)

g = Ding("stifthalter")
dreh(g, [(0, 0), (.036, 0), (.038, .002), (.038, .095), (.035, .095), (.035, .006), (0, .006)], "leder", (.05, .032, .026), 24)
rohr(g, [(math.cos(a) * .038, math.sin(a) * .038, .094) for a in [i * math.pi / 12 for i in range(25)]], .0016, "metall", MESSING, 5, False)
for i, f in enumerate(((.52, .15, .035), (.02, .02, .024), (.03, .14, .16), (.62, .40, .16), (.55, .54, .5))):
    a = i * 1.26
    p, q = V((math.cos(a) * .020, math.sin(a) * .020, .008)), V((math.cos(a) * .034, math.sin(a) * .034, .140 + (i % 3) * .012))
    rohr(g, [p, q], .0036, "satin", f, 8)
    rohr(g, [q, q + (q - p).normalized() * .006], .0024, "metall", CHROM, 6)
g.scherben = (8, (.12, .08, .06), .8, 25)

g = Ding("papierball")
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.034)
rnd = random.Random(2)
for v in bm.verts:
    v.co *= rnd.uniform(.80, 1.08)
bm.normal_update()
for f in bm.faces:
    flaeche(g, [v.co.copy() for v in f.verts], "papier", ton((.70, .69, .66), .10))
bm.free()

g = Ding("papierkorb")
dreh(g, [(0, 0), (.108, 0), (.112, .003), (.138, .330), (.140, .334), (.136, .334), (.132, .330), (.107, .006), (0, .006)], "satin", (.028, .03, .034), 32)
rohr(g, [(math.cos(a) * .139, math.sin(a) * .139, .333) for a in [i * math.pi / 16 for i in range(33)]], .0045, "metall", MESSING, 6, False)
schrift(g, "ABLAGE P", T((0, -.1278, .185)) @ R(math.pi / 2 - .08, 4, "X"), .026, "metall", MESSING)

g = Ding("buch")
for z in (.0015, .0285):
    kiste(g, (0, 0, z), (.165, .235, .003), "satin", (.9, .9, .9), .001)
kiste(g, (-.081, 0, .015), (.004, .235, .030), "satin", (.9, .9, .9), .0012)
kiste(g, (.002, 0, .015), (.156, .226, .024), "papier", (.70, .66, .56))
kiste(g, (.004, 0, .0302), (.10, .016, .0006), "metall", MESSING)
kiste(g, (.004, .055, .0302), (.06, .008, .0006), "metall", MESSING)
g = Ding("buch_s0")
kiste(g, (0, 0, 0), (.165, .235, .003), "satin", (.9, .9, .9), .001)
g = Ding("buch_s1")
kiste(g, (0, 0, 0), (.165, .235, .003), "satin", (.9, .9, .9), .001)
kiste(g, (-.081, 0, .012), (.004, .235, .024), "satin", (.9, .9, .9), .0012)
g = Ding("seite")
for s in (-1, 1):
    vs = [(x * .075, y * .105, .006 * math.cos(x * 1.4) + s * .0002) for y in (-1, 1) for x in (-1, -.33, .33, 1)]
    fs = [(i, i + 1, i + 5, i + 4) for i in range(3)]
    g.netz(vs, [(0, 0, s)] * 8, fs if s > 0 else [f[::-1] for f in fs], "papier", (.72, .69, .62))
    for k in range(6):
        z = -.075 + k * .028
        fl_ = [(-.055, z, .0085 * 0 + .0055 + s * .0006), (.050 - (k % 3) * .015, z, .0055 + s * .0006), (.050 - (k % 3) * .015, z + .005, .0055 + s * .0006), (-.055, z + .005, .0055 + s * .0006)]
        flaeche(g, fl_ if s > 0 else fl_[::-1], "papier", (.30, .29, .27))

g = Ding("vase")
dreh(g, [(0, 0), (.034, 0), (.040, .004), (.062, .070), (.058, .130), (.026, .195), (.024, .225), (.031, .240), (.028, .241), (.020, .225), (.021, .195), (.053, .130), (.057, .070), (.035, .010), (0, .009)],
     "gloss", (.62, .17, .05), 28)
dreh(g, [(.0625, .066), (.0628, .074), (.0615, .086)], "gloss", (.62, .56, .44), 28)
g.scherben = (13, (.50, .42, .33), .9, 31)
g = Ding("topfpflanze")
q = topf(g, (0, 0, 0), .062, .092, (.9, .9, .9), "gloss")
busch(g, q, .13, 20, .050)
for f, m in list(zip(g.f, g.fm)):                      # Blätter von beiden Seiten
    if g.mats[m] == "blatt":
        g.netz([g.v[i] for i in f[::-1]], [tuple(-x for x in g.n[i]) for i in f[::-1]], [tuple(range(len(f)))], "blatt", g.fc[g.f.index(f)])
g.scherben = (11, (.34, .13, .07), .95, 32)

g = Ding("tischlampe")
zyl(g, (0, 0, 0), .070, .014, "chrom", MESSING, 28, None, .003)
rohr(g, [(0, 0, .012), (0, 0, .235)], .0055, "chrom", MESSING, 10)
zyl(g, (.046, -.030, .013), .0085, .006, "satin", LACK, 12, None, .002)
g = Ding("tischlampe_schirm")
dreh(g, [(.105, .190), (.085, .305), (.080, .305), (.100, .190), (.105, .190)], "leucht", (1.0, .60, .30), 32)
kugel(g, (0, 0, .235), .026, "leucht", (1.0, .85, .62), 14, 8)

g = Ding("radio")
kiste(g, (0, 0, .085), (.270, .115, .160), "holz", NUSS, .022)
kiste(g, (-.050, -.0575, .092), (.140, .004, .110), "stoff", (.32, .22, .12), .004)
for i in range(9):
    kiste(g, (-.050, -.0605, .046 + i * .0115), (.132, .002, .0035), "metall", MESSING)
kiste(g, (.078, -.0578, .118), (.080, .004, .052), "leucht", (1.0, .62, .28), .002)
for i in range(6):
    kiste(g, (.046 + i * .0128, -.0602, .122), (.0012, .001, .018 if i % 2 else .012), "satin", (.05, .02, .01))
kiste(g, (.064, -.0604, .118), (.0016, .001, .044), "satin", (.6, .02, .01))
for x in (.056, .100):
    zyl(g, (0, 0, 0), .0145, .016, "chrom", MESSING, 18, T((x, -.057, .058)) @ R(math.pi / 2, 4, "X"), .003)
for x in (-.11, .11):
    for y in (-.04, .04):
        zyl(g, (x, y, 0), .009, .008, "satin", LACK, 10)
rohr(g, [(-.10, .03, .160), (-.10, .03, .172), (.10, .03, .172), (.10, .03, .160)], .005, "leder", COGNAC, 8)
rohr(g, [(.115, .045, .15), (.150, .045, .34)], .0018, "chrom", CHROM, 6)
g.scherben = (13, (.10, .11, .08), .7, 41)

# ================================================================== Fitness
SCHEIBE, GRIFF = (.030, .031, .034), (.55, .55, .57)


def hantel(name, kg, s, l):
    q = Ding(name)                                    # Griff entlang x, Mitte im Ursprung
    M = R(math.pi / 2, 4, "Y")
    rohr(q, [(-l / 2, 0, 0), (-l / 4, 0, 0), (0, 0, 0), (l / 4, 0, 0), (l / 2, 0, 0)], [.0135, .0140, .0160, .0140, .0135], "chrom", GRIFF, 12)
    k = s * .95
    for sx in (-1, 1):
        S = T((sx * (l / 2 + k / 2), 0, 0)) @ M @ R(math.pi / 6, 4, "Z")
        ru = s / math.cos(math.pi / 6)
        dreh(q, [(0, -k / 2), (ru * .80, -k / 2), (ru, -k / 2 + .010), (ru, k / 2 - .010), (ru * .80, k / 2), (0, k / 2)], "gummi", SCHEIBE, 6, S, False)
        F = T((sx * (l / 2 + k + .0006), 0, 0)) @ R(sx * math.pi / 2, 4, "Z") @ R(math.pi / 2, 4, "X")
        schrift(q, str(kg), F, s * .95, "satin", (.50, .15, .04))


for kg, s, l in ((2, .031, .135), (3, .035, .135), (4, .039, .135), (5, .042, .135), (6, .045, .135), (8, .050, .135), (10, .055, .135), (12, .059, .136), (14, .063, .137)):
    hantel(f"hantel_{kg}", kg, s, l)
for kg, r_, f in ((8, .080, (.03, .14, .16)), (12, .092, (.52, .15, .035)), (16, .103, (.45, .30, .06)), (20, .112, (.035, .036, .04))):
    g = Ding(f"kugelhantel_{kg}")
    dreh(g, [(0, 0), (r_ * .62, 0), (r_ * .70, .004)] + [(r_ * math.sin(a), r_ * .93 - r_ * math.cos(a)) for a in [.80 + k * (math.pi - .80) / 10 for k in range(11)]][:-1] + [(0, r_ * 1.93)], "gummi", (.032, .033, .036), 28)
    h = r_ * 1.75
    rohr(g, [(-r_ * .52, 0, h - .02), (-r_ * .72, 0, h + .045), (-r_ * .55, 0, h + .092), (0, 0, h + .104), (r_ * .55, 0, h + .092), (r_ * .72, 0, h + .045), (r_ * .52, 0, h - .02)],
         [.017, .0165, .016, .0165, .016, .0165, .017], "stahl", (.30, .30, .31), 12)
    dreh(g, [(r_ * 1.002, r_ * .80), (r_ * 1.006, r_ * .93), (r_ * 1.002, r_ * 1.06)], "gummi", f, 28)
    schrift(g, str(kg), T((0, -r_ * 1.012, r_ * .93)) @ R(math.pi / 2, 4, "X"), r_ * .55, "satin", (.62, .6, .55))
g = Ding("langhantel")                                 # Stange entlang x
rohr(g, [(-.90, 0, 0), (.90, 0, 0)], .0145, "chrom", GRIFF, 14)
for s in (-1, 1):
    rohr(g, [(s * .60, 0, 0), (s * .90, 0, 0)], .0250, "chrom", GRIFF, 16)
    rohr(g, [(s * .585, 0, 0), (s * .605, 0, 0)], .036, "chrom", GRIFF, 18)
    for k, (r_, d, f) in enumerate(((.200, .030, (.52, .15, .035)), (.160, .026, (.03, .14, .16)), (.110, .020, (.55, .53, .47)))):
        x = s * (.625 + k * .034)
        dreh(g, [(0, -d / 2), (r_ * .22, -d / 2), (r_ * .26, -d / 2 + .004), (r_ * .72, -d / 2 + .004), (r_ * .78, -d / 2), (r_ * .97, -d / 2), (r_, -d / 2 + .004), (r_, d / 2 - .004),
                 (r_ * .97, d / 2), (r_ * .78, d / 2), (r_ * .72, d / 2 - .004), (r_ * .26, d / 2 - .004), (r_ * .22, d / 2), (0, d / 2)], "gummi", f, 36, T((x, 0, 0)) @ R(math.pi / 2, 4, "Y"))
    rohr(g, [(s * .725, 0, 0), (s * .750, 0, 0)], .034, "satin", LACK, 14)
g = Ding("medizinball")
kugel(g, (0, 0, .125), .125, "leder", COGNAC, 28, 18)
for M in (Matrix(), R(math.pi / 2, 4, "X"), R(math.pi / 2, 4, "Y")):
    rohr(g, [T((0, 0, .125)) @ M @ V((math.cos(a) * .125, math.sin(a) * .125, 0)) for a in [i * math.pi / 18 for i in range(37)]], .0016, "satin", (.05, .02, .008), 4, False)
schrift(g, "5 KG", T((0, -.1262, .125)) @ R(math.pi / 2, 4, "X") @ T((.0, .035, 0)), .034, "satin", (.62, .55, .42))
g = Ding("gymball")
kugel(g, (0, 0, .30), .30, "satin", PETROL, 36, 24)
for k in range(5):
    a = .35 + k * .60
    rohr(g, [(math.cos(w) * .3005 * math.sin(a), math.sin(w) * .3005 * math.sin(a), .30 + .3005 * math.cos(a)) for w in [i * math.pi / 18 for i in range(37)]], .0022, "satin", (.02, .10, .115), 4, False)
g = Ding("boxsack")                                    # hängt im Ursprung
for i in range(16):
    z = -.03 - i * .055
    M = T((0, 0, z)) @ R((i % 2) * math.pi / 2, 4, "Z")
    rohr(g, [M @ V((math.cos(a) * .013, 0, math.sin(a) * .030)) for a in [k * math.pi / 5 for k in range(11)]], .0045, "chrom", CHROM, 5, False)
for k in range(4):
    a = k * math.pi / 2 + .785
    rohr(g, [(0, 0, -.90), (math.cos(a) * .150, math.sin(a) * .150, -1.09)], .006, "satin", (.03, .03, .032), 6)
kugel(g, (0, 0, -.90), .022, "chrom", CHROM, 12, 8)
dreh(g, [(0, -2.21), (.13, -2.21), (.165, -2.19), (.172, -2.15), (.176, -1.70), (.172, -1.13), (.160, -1.10), (0, -1.10)], "leder", (.24, .045, .022), 36)
for z in (-1.16, -1.50, -1.86, -2.14):
    dreh(g, [(.1735, z - .022), (.1775, z - .018), (.1775, z + .018), (.1735, z + .022)], "satin", (.025, .025, .027), 36)
schrift(g, "42", T((0, -.1772, -1.68)) @ R(math.pi / 2, 4, "X"), .16, "satin", (.62, .56, .44))

# ================================================================== Cafeteria
g = Ding("teller")
dreh(g, [(0, .002), (.060, 0), (.066, .002), (.110, .017), (.111, .019), (.108, .020), (.066, .007), (0, .006)], "gloss", (.9, .9, .9), 32)
g.scherben = (10, (.72, .70, .66), .8, 51)
g = Ding("dose")
dreh(g, [(0, .004), (.024, 0), (.032, .010), (.033, .014), (.033, .108), (.028, .119), (.0265, .121), (.0255, .118), (0, .118)], "metall", (.55, .56, .58), 24)
dreh(g, [(.0333, .018), (.0333, .104)], "satin", (.46, .10, .03), 24)
dreh(g, [(.0336, .055), (.0336, .070)], "satin", (.64, .60, .50), 24)
schrift(g, "ETAGE", T((0, -.0342, .084)) @ R(math.pi / 2, 4, "X"), .0125, "satin", (.70, .66, .55))
kiste(g, (0, .004, .1195), (.010, .018, .0012), "chrom", CHROM, .0004)
g = Ding("riegel")
kissen(g, (0, 0, .010), (.110, .034, .020), "satin", (.05, .13, .14), None, .009)
for s in (-1, 1):
    kiste(g, (s * .061, 0, .009), (.016, .036, .002), "satin", (.05, .13, .14))
kiste(g, (0, 0, .0208), (.060, .012, .0008), "metall", MESSING)
g = Ding("tuete")
kissen(g, (0, 0, .085), (.120, .050, .140), "satin", (.55, .28, .05), None, .024)
for z in (.010, .162):
    kiste(g, (0, 0, z), (.118, .003, .020), "satin", (.45, .22, .04))
kiste(g, (0, -.0318, .090), (.074, .001, .036), "satin", (.62, .57, .45))
schrift(g, "KNUSPER", T((0, -.0326, .090)) @ R(math.pi / 2, 4, "X"), .0145, "satin", (.35, .06, .02))

# ================================================================== Technik
g = Ding("schalter_platte")
kiste(g, (0, -.004, 0), (.128, .008, .168), "gloss", (.030, .031, .035), .003)
kiste(g, (0, -.0070, 0), (.110, .004, .150), "satin", (.018, .018, .020), .002)
for s, t in ((-1, "LAMPEN"), (1, "LINIEN")):
    schrift(g, t, T((s * .027, -.0092, -.0685)) @ R(math.pi / 2, 4, "X"), .0072, "satin", (.62, .56, .46))
g = Ding("schalter_wippe")                             # kippt um x, Mitte im Ursprung
kiste(g, (0, -.004, 0), (.046, .009, .118), "gloss", (.050, .052, .058), .003)
kiste(g, (0, -.0088, .040), (.018, .0012, .0030), "leucht", (1.0, .55, .22))
g = Ding("schalter_licht")
kiste(g, (0, 0, 0), (.100, .001, .0022), "akzent", (1, 1, 1))
g = Ding("knopf")
zyl(g, (0, 0, 0), .020, .010, "leucht", (1.0, .30, .05), 24, R(math.pi / 2, 4, "X"), .003)
g = Ding("uhr")
M = R(math.pi / 2, 4, "X")
dreh(g, [(0, 0), (.185, 0), (.190, .004), (.190, .030), (.184, .034), (.176, .030), (.174, .016), (0, .016)], "satin", (.030, .031, .035), 48, M)
dreh(g, [(.1905, .026), (.186, .0345), (.180, .0325)], "chrom", MESSING, 48, M)
for i in range(60):
    a = i * math.pi / 30
    l, b = (.024, .005) if i % 15 == 0 else (.018, .0034) if i % 5 == 0 else (.006, .0012)
    kiste(g, (0, 0, 0), (b, l, .001), "leucht" if i % 5 == 0 else "satin", (.85, .62, .36) if i % 5 == 0 else (.35, .34, .32), 0, M @ R(-a, 4, "Z") @ T((0, .164 - l / 2, .0168)))
for n, l, b, f, m in (("uhr_stunde", .092, .0085, CREME, "satin"), ("uhr_minute", .142, .0060, CREME, "satin"), ("uhr_sekunde", .150, .0022, (.70, .10, .02), "satin")):
    g = Ding(n)
    kiste(g, (0, 0, 0), (b, .002, l + .025), m, f, 0, T((0, 0, l / 2 - .012)))
    zyl(g, (0, 0, 0), b * .9 + .002, .003, m, f, 14, M)

g = Ding("putzrobo")
dreh(g, [(0, .012), (.150, .012), (.165, .020), (.168, .050), (.160, .066), (.120, .082), (0, .088)], "gloss", ORANGE, 40)
dreh(g, [(.1665, .018), (.1720, .024), (.1720, .044), (.1690, .050)], "satin", LACK, 40)
kiste(g, (0, 0, 0), (.150, .010, .046), "gloss", LACK, .006, T((0, -.146, .062)) @ R(-.55, 4, "X"))
for s in (-1, 1):
    zyl(g, (0, 0, 0), .0125, .003, "akzent", (1, 1, 1), 16, T((s * .032, -.1505, .0650)) @ R(math.pi / 2 - .55, 4, "X"))
    rohr(g, [(s * .118, .03, .028), (s * .138, .03, .028)], .028, "satin", (.02, .02, .022), 14)
zyl(g, (0, .02, .085), .030, .008, "leucht", (1.0, .45, .12), 24, None, .002)
rohr(g, [(.09, .08, .078), (.10, .09, .150)], .0022, "chrom", CHROM, 6)
kugel(g, (.1005, .0905, .153), .006, "akzent", (1, 1, 1), 10, 6)
g = Ding("putzbuerste")
zyl(g, (0, 0, 0), .012, .012, "satin", LACK, 10)
for k in range(6):
    a = k * math.pi / 3
    kiste(g, (.034, 0, .003), (.048, .004, .002), "satin", (.62, .56, .40), 0, R(a, 4, "Z") @ R(.08, 4, "Y"))
g = Ding("putzstation")
kiste(g, (0, .06, .075), (.26, .07, .15), "gloss", LACK, .012)
kiste(g, (0, -.09, .006), (.30, .30, .012), "satin", (.05, .05, .056), .004)
kiste(g, (0, .0235, .120), (.18, .003, .010), "akzent", (1, 1, 1))
kiste(g, (0, .0235, .040), (.05, .004, .016), "metall", MESSING)

g = Ding("fisch")                                      # schwimmt nach +y, Länge etwa 1
def fisch_ring(t):
    return .19 * math.sin(math.pi * min(1, t * .92 + .06)) ** .75 + .008
vs, ns, fs = [], [], []
for i in range(11):
    t = i / 10
    r_ = fisch_ring(t)
    for k in range(10):
        a = k * math.pi / 5
        vs.append((math.cos(a) * r_ * .42, .5 - t * .78, math.sin(a) * r_))
        ns.append(V((math.cos(a), .2 - .5 * t, math.sin(a) * .5)).normalized())
for i in range(10):
    for k in range(10):
        j = (k + 1) % 10
        fs.append((i * 10 + k, i * 10 + j, (i + 1) * 10 + j, (i + 1) * 10 + k))
for i, f_ in enumerate(fs):
    ring = i // 10
    g.netz([vs[q] for q in f_], [ns[q] for q in f_], [(3, 2, 1, 0)], "satin", (.95, .95, .95) if ring in (2, 5, 8) else (.9, .30, .05))
for P in ([(0, -.24, 0), (0, -.50, .20), (0, -.42, 0), (0, -.50, -.20)], [(0, .12, .17), (0, -.02, .32), (0, -.18, .26), (0, -.14, .10)], [(0, .05, -.17), (0, -.05, -.28), (0, -.14, -.14)]):
    flaeche(g, P, "satin", (.9, .38, .08))
    flaeche(g, P[::-1], "satin", (.9, .38, .08))
for s in (-1, 1):
    kugel(g, (s * .062, .34, .04), .026, "gloss", (.01, .01, .01), 8, 6)

# ================================================================== Flipper „Aufzug 42“
C_, S_ = math.cos(FP.NEIGUNG), math.sin(FP.NEIGUNG)
FELD = T((-FP.B / 2, -.56, .80)) @ R(FP.NEIGUNG, 4, "X")   # Feldkoordinaten (x, y, h) -> Gerät
g = Ding("flipper_kasten")
SEITE, KOPF = (.020, .045, .060), (.016, .036, .050)
def seitenwand(x, d, f):
    P = [(x, .62 - 1.24, .46), (x, .62, .52), (x, .62, 1.045), (x, .62 - 1.24, .905)]
    P = [(p[0], p[1], p[2]) for p in P]
    for s in (-1, 1):
        e = [V(p) + V((s * d / 2, 0, 0)) for p in P]
        flaeche(g, e if s < 0 else e[::-1], "gloss", f)
    for a in range(4):
        p, q = V(P[a]), V(P[(a + 1) % 4])
        o_ = [p + V((-d / 2, 0, 0)), p + V((d / 2, 0, 0)), q + V((d / 2, 0, 0)), q + V((-d / 2, 0, 0))]
        n = (o_[1] - o_[0]).cross(o_[2] - o_[0])
        m_ = V((x, 0, .75))
        flaeche(g, o_ if n.dot((p + q) / 2 - m_) > 0 else o_[::-1], "gloss", f)
for s in (-1, 1):
    seitenwand(s * .283, .024, SEITE)
    rohr(g, [(s * .285, -.61, .920), (s * .285, .60, 1.058)], .0125, "chrom", CHROM, 10)       # Seitenleisten
    rohr(g, [(s * .285, -.60, .915), (s * .285, -.625, .905), (s * .285, -.632, .86)], .0125, "chrom", CHROM, 10)
    for y, z in ((-.60, .46), (.58, .52)):               # Beine
        rohr(g, [(s * .285, y, z + .10), (s * .300, y + (-.03 if y < 0 else .03), .03)], .020, "chrom", (.55, .55, .57), 8)
        zyl(g, (s * .300, y + (-.03 if y < 0 else .03), 0), .026, .025, "satin", LACK, 14)
    zyl(g, (0, 0, 0), .017, .012, "leucht", (1.0, .30, .05), 18, T((s * .295, -.545, .845)) @ R(s * math.pi / 2, 4, "Y"), .003)     # Knöpfe an der Seite
    zyl(g, (0, 0, 0), .023, .005, "chrom", CHROM, 18, T((s * .295, -.545, .845)) @ R(s * math.pi / 2, 4, "Y"), .001)
kiste(g, (0, -.622, .685), (.566, .024, .45), "gloss", SEITE, .004)                            # Front
kiste(g, (0, -.622, .900), (.590, .046, .030), "chrom", CHROM, .010)                             # Abschlussleiste
kiste(g, (0, .620, .78), (.566, .02, .53), "satin", LACK, .003)
kiste(g, (0, 0, .500), (.545, 1.22, .02), "satin", LACK, .003)
kiste(g, (-.02, -.6365, .640), (.210, .008, .250), "stahl", (.10, .10, .11), .004)               # Klappe ohne Marke
for x in (-.07, .03):
    kiste(g, (x, -.6415, .700), (.050, .004, .070), "satin", (.02, .02, .022), .002)
    kiste(g, (x, -.6440, .715), (.006, .002, .026), "leucht", (1.0, .42, .10))
kiste(g, (-.02, -.6415, .570), (.090, .004, .040), "satin", (.02, .02, .022), .002)
zyl(g, (0, 0, 0), .026, .006, "chrom", CHROM, 20, T((.236, -.634, .835)) @ R(math.pi / 2, 4, "X"), .002)   # Kolbenführung
zyl(g, (0, 0, 0), .026, .004, "chrom", CHROM, 20, T((-.215, -.634, .835)) @ R(math.pi / 2, 4, "X"), .001)   # Startknopf-Ring
for z, t in ((.8045, "START"), (.7285, "AN / AUS")):
    kiste(g, (-.215, -.6350, z), (.075, .003, .015), "satin", (.02, .02, .022), .001)
    schrift(g, t, T((-.215, -.6368, z)) @ R(math.pi / 2, 4, "X"), .0105, "satin", (.70, .62, .48))
# Kopfteil
kiste(g, (0, .600, 1.400), (.660, .150, .720), "gloss", KOPF, .012)
kiste(g, (0, .600, 1.020), (.560, .150, .060), "satin", LACK, .004)
for s in (-1, 1):
    kiste(g, (s * .322, .522, 1.400), (.014, .012, .700), "chrom", CHROM, .003)
for z in (1.046, 1.754):
    kiste(g, (0, .522, z), (.640, .012, .014), "chrom", CHROM, .003)
kiste(g, (0, .600, 1.775), (.24, .10, .030), "gloss", KOPF, .008)                               # kleine Dachkabine mit Licht
kiste(g, (0, .600, 1.800), (.18, .06, .030), "leucht", (1.0, .30, .05), .010)
# Innenwände über dem Feld
def fb(x, y, h, s, mat, f, fase=0.0, M=None):
    kiste(g, (x, y, h), s, mat, f, fase, FELD @ (M or Matrix()))
for x in (-.004, FP.B + .004):
    fb(x, FP.L / 2 - .01, .030, (.008, FP.L + .06, .16), "satin", (.018, .030, .040))
fb(FP.B / 2, FP.L + .012, .030, (FP.B + .02, .010, .16), "satin", (.018, .030, .040))
fb(FP.B / 2, -.036, .026, (FP.B, .010, .10), "satin", LACK)

g = Ding("flipper_aufbau")                             # alles, was auf dem Feld steht und sich nicht bewegt
STAHL_, GUMMI_ = (.62, .63, .66), (.62, .10, .04)
def wand(a, b, r_, art, h=.024):
    a, b = V((*a, 0)), V((*b, 0))
    d = b - a
    M = FELD @ T((a + b) / 2) @ R(math.atan2(d.y, d.x), 4, "Z")
    if art in ("gummi", "schleuder"):
        for z in (.010, .018):
            rohr(g, [FELD @ (a + V((0, 0, z))), FELD @ (b + V((0, 0, z)))], r_ * .85, "gummi", GUMMI_, 6)
    else:
        kiste(g, (0, 0, h / 2), (d.length + r_, r_ * 1.6, h), "chrom", STAHL_, .0006, M)
for ax, ay, bx, by, r_, art, id_ in FP.strecken:
    if art in ("fall",) or ay < -.04 and ax < .1 or ax > .5:
        continue
    if art == "ziel":
        a, b = V((ax, ay, 0)), V((bx, by, 0))
        d = b - a
        M = FELD @ T((a + b) / 2) @ R(math.atan2(d.y, d.x), 4, "Z")
        kiste(g, (0, 0, .014), (d.length, .004, .026), "gloss", (.70, .66, .55), .001, M)
        continue
    wand((ax, ay), (bx, by), r_, art)
for cx, cy, R_, a0, a1, r_, art, id_ in FP.boegen:
    n = max(6, int((a1 - a0) / 6))
    P = [(cx + (R_ + (.002 if art == "bogen" else 0)) * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + (R_ + (.002 if art == "bogen" else 0)) * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    for p, q in zip(P, P[1:]):
        wand(p, q, .0022, "wand", .030 if art == "bogen" else .024)
for x, y, r_, art, id_ in FP.kreise:
    if art == "gummi":
        zyl(g, (0, 0, 0), r_ * .62, .030, "chrom", CHROM, 10, FELD @ T((x, y, 0)))
        zyl(g, (0, 0, .010), r_, .010, "gummi", GUMMI_, 12, FELD @ T((x, y, 0)), .002)
for x, y in FP.BUMPER:                                  # Bumper: Sockel und Kappe
    M = FELD @ T((x, y, 0))
    dreh(g, [(.024, 0), (.018, .006), (.018, .028), (.026, .030)], "gloss", (.62, .60, .54), 20, M)
for s in (0, 1):                                        # Plastik über den Schleudern, Pfosten
    f = (lambda x: x) if s == 0 else FP.spiegel
    P = [(f(.092), .318), (f(.092), .247), (f(.133), .2235)]
    for x, y in P:
        zyl(g, (0, 0, 0), .0036, .034, "chrom", MESSING, 8, FELD @ T((x, y, 0)))
    c = V((sum(p[0] for p in P) / 3, sum(p[1] for p in P) / 3))
    e = [FELD @ V((c.x + (p[0] - c.x) * 1.22, c.y + (p[1] - c.y) * 1.16, .036)) for p in P]
    flaeche(g, e if (e[1] - e[0]).cross(e[2] - e[0]).z > 0 else e[::-1], "gloss", PETROL)
    flaeche(g, e[::-1] if (e[1] - e[0]).cross(e[2] - e[0]).z > 0 else e, "gloss", (.02, .06, .07))
    kiste(g, (0, 0, 0), (.007, .060, .0016), "akzent", (1, 1, 1), 0, FELD @ T((f(.1015), .272, .0372)) @ R((.36 if s == 0 else -.36), 4, "Z"))
def deckel(punkte, h, f):
    e = [FELD @ V((x, y, h)) for x, y in punkte]
    n = V()
    for a, b in zip(e, e[1:] + e[:1]):
        n += a.cross(b)
    flaeche(g, e if n.z > 0 else e[::-1], "gloss", f)
bogenp = lambda R_, a0, a1, n: [(.259 + R_ * math.cos(math.radians(a0 + (a1 - a0) * i / n)), .785 + R_ * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
deckel([(.181, .848), (.181, .912), (.127, .942)] + bogenp(.205, 130, 180, 8) + [(.080, .785), (.120, .850)], .027, (.03, .075, .09))
deckel([(.337, .848), (.337, .912), (.391, .942), (.424, .860), (.424, .800), (.390, .830)], .027, (.03, .075, .09))
for x in (.233, .285):
    zyl(g, (0, 0, 0), .0035, .034, "chrom", CHROM, 8, FELD @ T((x, .902, 0)))
    zyl(g, (0, 0, 0), .0035, .034, "chrom", CHROM, 8, FELD @ T((x, .852, 0)))
    kiste(g, (x, .877, .034), (.012, .066, .002), "gloss", (.62, .30, .05), 0, FELD)
# Aufzugschacht: vier Pfosten, Rahmen, Dach
for a in (-1, 1):
    for b in (-1, 1):
        rohr(g, [FELD @ V((FP.LX + a * .021, .624 + b * .021, 0)), FELD @ V((FP.LX + a * .021, .624 + b * .021, .135))], .0018, "chrom", MESSING, 6)
for h in (.045, .090, .135):
    for a in (-1, 1):
        rohr(g, [FELD @ V((FP.LX + a * .021, .603, h)), FELD @ V((FP.LX + a * .021, .645, h))], .0014, "chrom", MESSING, 5)
    rohr(g, [FELD @ V((FP.LX - .021, .645, h)), FELD @ V((FP.LX + .021, .645, h))], .0014, "chrom", MESSING, 5)
kiste(g, (FP.LX, .624, .138), (.052, .052, .006), "gloss", LACK, .001, FELD)
kiste(g, (FP.LX, .5985, .138), (.034, .002, .008), "leucht", (.25, 1.0, .55), 0, FELD)
# Rampe: Bahn aus Kunststoff, danach Drahtschiene
def schiene(punkte, von):
    K = [V(p) for p in punkte]
    fein = []
    for i in range(len(K) - 1):
        a, b, c, d = K[max(i - 1, 0)], K[i], K[i + 1], K[min(i + 2, len(K) - 1)]
        for k in range(5):
            t = k / 5
            fein.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
    fein.append(K[-1])
    fein = fein[von:]
    li, re, un = [], [], []
    for i, p in enumerate(fein):
        t = (fein[min(i + 1, len(fein) - 1)] - fein[max(i - 1, 0)])
        q = V((t.y, -t.x, 0)).normalized()
        li.append(FELD @ (p + q * .0115 + V((0, 0, .004))))
        re.append(FELD @ (p - q * .0115 + V((0, 0, .004))))
        un.append(FELD @ (p + V((0, 0, -.0012))))
    for l, rr in ((li, .0016), (re, .0016), (un, .0014)):
        rohr(g, l, rr, "chrom", CHROM, 5)
    for i in range(2, len(fein), 7):
        p = fein[i]
        t = (fein[min(i + 1, len(fein) - 1)] - fein[max(i - 1, 0)])
        q = V((t.y, -t.x, 0)).normalized()
        rohr(g, [FELD @ (p + q * .0115 * math.cos(w) + V((0, 0, .004 - .0062 * math.sin(w)))) for w in [k * math.pi / 6 for k in range(7)]], .0012, "chrom", CHROM, 4)
    for i in (len(fein) // 3, 2 * len(fein) // 3):
        p = fein[i]
        rohr(g, [FELD @ V((p.x + .013, p.y, 0)), FELD @ V((p.x + .013, p.y, p.z))], .0018, "chrom", CHROM, 5)
schiene(FP.bahnen[0]["punkte"], 21)
schiene(FP.bahnen[1]["punkte"], 0)
RP = FP.bahnen[0]["punkte"][:6]
for (a, b) in zip(RP, RP[1:]):
    for s in (0, 1):
        x0, x1 = a[0] - .0215, a[0] + .0215
        e = [FELD @ V((x0, a[1], a[2] - .0005)), FELD @ V((x1, a[1], a[2] - .0005)), FELD @ V((x1, b[1], b[2] - .0005)), FELD @ V((x0, b[1], b[2] - .0005))]
        flaeche(g, e if s == 0 else e[::-1], "gloss", (.50, .28, .05))
    for x in (a[0] - .0225, a[0] + .0225):
        e = [FELD @ V((x, a[1], 0)), FELD @ V((x, b[1], 0)), FELD @ V((x, b[1], b[2] + .022)), FELD @ V((x, a[1], a[2] + .022))]
        flaeche(g, e, "gloss", (.05, .12, .14))
        flaeche(g, e[::-1], "gloss", (.05, .12, .14))
for k in range(3):                                      # Pfeile auf der Rampe
    y = .545 + k * .035
    h = np.interp(y, [p[1] for p in RP], [p[2] for p in RP]) + .0012
    e = [FELD @ V((FP.RX - .010, y, h)), FELD @ V((FP.RX + .010, y, h)), FELD @ V((FP.RX, y + .016, h + .0052))]
    flaeche(g, e, "leucht", (1.0, .75, .10))
# Schürze unten mit den Karten, Kante der Abschussbahn
e = [FELD @ V(p) for p in ((.012, -.03, .018), (.466, -.03, .018), (.466, .045, .018), (.330, .088, .018), (.148, .088, .018), (.012, .045, .018))]
flaeche(g, e, "gloss", (.020, .045, .055))
kiste(g, (FP.M, .0885, .012), (.182, .003, .014), "chrom", CHROM, 0, FELD)
for s in (-1, 1):
    schrift(g, "AUFZUG" if s < 0 else "42", FELD @ T((FP.M + s * .125, .012, .0188)), .030, "metall", MESSING)
# Hochhaus als Figur hinten rechts neben den Gassen
for k, (x, y, b, h) in enumerate(((.4525, .905, .030, .075), (.432, .962, .024, .100), (.080, .925, .026, .070))):
    if k == 0:
        continue
    kiste(g, (x, y, h / 2 + .02), (b, b, h), "gloss", (.02, .05, .065), .001, FELD)
    for i in range(int(h / .012)):
        for j in range(3):
            if (i * 7 + j * 3 + k) % 4:
                kiste(g, (x - b / 3 + j * b / 3, y - b / 2 - .0006, .028 + i * .012), (.005, .0008, .006), "leucht", (1.0, .72, .35), 0, FELD)

g = Ding("flipper_hebel")                               # Drehpunkt im Ursprung, zeigt nach +x, h nach oben
L_, r0, r1 = FP.FL["l"], FP.FL["r0"], FP.FL["r1"]
def lang(z0, z1, a, mat, f):
    P = [(math.cos(w) * (r0 - a), math.sin(w) * (r0 - a)) for w in [math.pi / 2 + .05 + k * (math.pi - .1) / 8 for k in range(9)]] + [(L_ + math.cos(w) * (r1 - a), math.sin(w) * (r1 - a)) for w in [-math.pi / 2 + k * math.pi / 6 for k in range(7)]]
    n = len(P)
    flaeche(g, [(x, y, z1) for x, y in P], mat, f)
    for i in range(n):
        p, q = P[i], P[(i + 1) % n]
        d = V((q[1] - p[1], p[0] - q[0], 0)).normalized()
        g.netz([(p[0], p[1], z0), (q[0], q[1], z0), (q[0], q[1], z1), (p[0], p[1], z1)], [d] * 4, [(0, 1, 2, 3)], mat, f)
lang(.003, .022, .0016, "gloss", (.72, .70, .64))
lang(.007, .018, 0, "gummi", (.62, .08, .03))
zyl(g, (0, 0, .020), .0055, .004, "chrom", CHROM, 14)
g = Ding("flipper_kugel")
kugel(g, (0, 0, 0), FP.R, "chrom", (.86, .86, .88), 22, 14)
g = Ding("flipper_kappe")                               # Bumperkappe, leuchtet
dreh(g, [(.031, .030), (.033, .033), (.030, .040), (.018, .045), (0, .046)], "leucht", (1, 1, 1), 24)
dreh(g, [(.0335, .030), (.0335, .034)], "chrom", CHROM, 24)
g = Ding("flipper_ring")
dreh(g, [(.019, .012), (.027, .009), (.028, .012), (.027, .015), (.019, .016)], "chrom", CHROM, 24)
for i, b in enumerate("ZUG"):
    g = Ding(f"flipper_ziel{i}")
    kiste(g, (0, 0, .0135), (.0265, .005, .027), "gloss", (.70, .66, .55), .001, R(-.21, 4, "Z"))
    schrift(g, b, R(-.21, 4, "Z") @ T((0, -.0029, .0150)) @ R(math.pi / 2, 4, "X"), .020, "satin", (.60, .06, .02))
g = Ding("flipper_kreuz")                               # Drehkreuz, dreht um x
kiste(g, (0, 0, 0), (.036, .0016, .024), "metall", MESSING, .0004)
rohr(g, [(-.022, 0, 0), (.022, 0, 0)], .0010, "chrom", CHROM, 5)
schrift(g, "OG", T((0, -.0010, 0)) @ R(math.pi / 2, 4, "X"), .014, "satin", (.05, .03, .02))
g = Ding("flipper_kabine")
kiste(g, (0, 0, -.0015), (.036, .036, .003), "metall", MESSING, .0006)
kiste(g, (0, .0175, .016), (.036, .0012, .032), "gloss", LACK)
kiste(g, (0, 0, .0325), (.036, .036, .002), "leucht", (.35, 1.0, .60), .0006)
g = Ding("flipper_kolben")                              # Knauf vorn, Stange nach hinten; Ursprung an der Gehäusefront
rohr(g, [(0, -.055, 0), (0, .070, 0)], .0055, "chrom", CHROM, 12)
dreh(g, [(0, 0), (.010, 0), (.017, .006), (.019, .016), (.015, .027), (.007, .031)][::1], "gloss", (.60, .09, .03), 20, T((0, -.055, 0)) @ R(math.pi / 2, 4, "X"))
rohr(g, [(math.cos(k * .8) * .0095, -.004 - k * .0009, math.sin(k * .8) * .0095) for k in range(46)], .0010, "chrom", CHROM, 4, False)
g = Ding("flipper_start")
zyl(g, (0, 0, 0), .0165, .010, "leucht", (.35, 1.0, .55), 20, R(math.pi / 2, 4, "X"), .003)
g = Ding("flipper_glas")
flaeche(g, [(-.272, -.605, .902), (.272, -.605, .902), (.272, .520, 1.030), (-.272, .520, 1.030)], "glas", (1, 1, 1))

# ================================================================== Bauen
summe = 0
fertig = {}
for g in objekte:
    me = netz_aus(g)
    objekt(me, g.name)
    n = sum(len(f) - 2 for f in g.f)
    fertig[g.name] = n
    summe += n
for g in objekte:
    if g.scherben:
        n, innen, rau, saat = g.scherben
        zerbrechen(g, n, innen, rau, saat)
zerbrechen(tasse, 9, (.74, .70, .64), .9, 61)
zerbrechen(tumbler, 12, (.85, .95, 1.0), .1, 62)
print({k: v for k, v in fertig.items()})
print("Dreiecke der ganzen Dinge:", summe)
import json  # noqa: E402
json.dump({"w20": W20, "dreiecke": fertig}, open(os.path.join(os.path.dirname(ZIEL), "dinge.json"), "w"), separators=(",", ":"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=ZIEL, export_format="GLB", use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_materials="EXPORT",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False, export_animations=False)
print("GLB", os.path.getsize(ZIEL) // 1024, "KB", flush=True)
