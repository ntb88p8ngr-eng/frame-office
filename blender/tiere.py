"""Tiere für den Wald: Reh, Eichhörnchen, Frosch, Rotkehlchen, Falter, Libelle, ferner Vogel. Einzelteile, damit die App sie bewegen kann.

Aufruf: python3 blender/tiere.py [ZIEL.glb]   (Standard: app/assets/tiere.glb)
Vorderseite nach -y (App +z), Füße auf 0. Eckfarben und UV wie in dinge.py, also passend für ding.gdshader.
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector as V, noise

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HIER, "..", "app", "assets", "tiere.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
STOFF = bpy.data.materials.new("ding")
zahl = {}


def haut(name, ketten, farbe, stufen=2, rau=.85, extra=None):
    """ketten: Listen von (x, y, z, Halbmesser); gleiche Punkte verbinden sich. y zeigt hier nach vorn und wird am Ende gedreht."""
    pkt, idx, ka, ra = [], {}, [], []
    for k in ketten:
        vor = None
        for x, y, z, r in k:
            s = (round(x, 4), round(y, 4), round(z, 4))
            if s not in idx:
                idx[s] = len(pkt)
                pkt.append(s)
                ra.append(r)
            if vor is not None and vor != idx[s]:
                ka.append((vor, idx[s]))
            vor = idx[s]
    me = bpy.data.meshes.new(name)
    me.from_pydata(pkt, ka, [])
    o = bpy.data.objects.new(name + "_", me)
    sc.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    sk = o.modifiers.new("s", "SKIN")
    sk.use_smooth_shade = True
    for i, r in enumerate(ra):
        q = r if isinstance(r, tuple) else (r, r)
        me.skin_vertices[0].data[i].radius = q
    me.skin_vertices[0].data[0].use_root = True
    su = o.modifiers.new("u", "SUBSURF")
    su.levels = stufen
    m = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    vs = np.array([v.co[:] for v in m.vertices], np.float64)
    ns = np.array([v.normal[:] for v in m.vertices], np.float64)
    fs = [tuple(p.vertices) for p in m.polygons]
    bpy.data.objects.remove(o)
    return fertig(name, vs, ns, fs, farbe, rau, extra)


def fertig(name, vs, ns, fs, farbe, rau=.85, extra=None, leucht=0.0):
    fa = np.array([farbe(V(p), V(n)) for p, n in zip(vs, ns)], np.float64)
    vs, ns, fs, fa = list(map(tuple, vs)), list(map(tuple, ns)), list(fs), list(map(tuple, fa))
    for e in extra or []:                                       # Augen, Schnäbel … als Kugeln: (Mitte, Maße, Farbe)
        o = len(vs)
        mi, ma, f = e
        for i in range(9):
            for j in range(14):
                a, b = math.pi * i / 8, 2 * math.pi * j / 14
                n = V((math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a)))
                vs.append((mi[0] + n.x * ma[0], mi[1] + n.y * ma[1], mi[2] + n.z * ma[2]))
                ns.append(tuple(n))
                fa.append(f)
        for i in range(8):
            for j in range(14):
                q = (o + i * 14 + j, o + (i + 1) * 14 + j, o + (i + 1) * 14 + (j + 1) % 14, o + i * 14 + (j + 1) % 14)
                fs.append(q)
    D = lambda p: (-p[0], -p[1], p[2])                          # vorn ist -y
    me = bpy.data.meshes.new(name)
    me.from_pydata([D(p) for p in vs], [], fs)
    me.materials.append(STOFF)
    me.polygons.foreach_set("use_smooth", np.ones(len(fs), bool))
    c = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    li = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    fa = np.concatenate([np.clip(np.array(fa), 0, None) ** (1 / 2.2), np.ones((len(fa), 1))], 1).astype(np.float32)
    c.data.foreach_set("color", fa[li].ravel())
    for nn, w in (("UVMap", (rau, 0.0)), ("UV2", (leucht, 0.0))):
        u = me.uv_layers.new(name=nn)
        d = np.empty((len(li), 2), np.float32)
        d[:] = (w[0], 1 - w[1])                                 # glTF dreht v um
        u.data.foreach_set("uv", d.ravel())
    me.normals_split_custom_set_from_vertices([V(D(n)).normalized() if V(n).length > 0 else V((0, 0, 1)) for n in ns])
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    zahl[name] = sum(len(f) - 2 for f in fs)
    return o


def misch(a, b, t):
    t = min(max(t, 0), 1)
    return tuple(x * (1 - t) + y * t for x, y in zip(a, b))


# ------------------------------------------------------------------ Reh
BRAUN, HELL, DUNKEL, SCHWARZ = (.30, .135, .050), (.58, .43, .28), (.13, .062, .030), (.012, .010, .009)


def fell(p, n):
    f = misch(BRAUN, DUNKEL, (n.z - .55) * .8)
    f = misch(f, HELL, (-n.z - .15) * 1.6 if p.z > .35 else 0)
    f = misch(f, DUNKEL, (.34 - p.z) * 2.2)
    if p.z < .045:
        f = SCHWARZ
    if p.y < -.13 and p.z > .55:                                # Spiegel am Hinterteil
        f = misch(f, (.75, .68, .56), 1.0 if n.y < -.35 else .3)
    k = 1 + .16 * noise.noise(p * 16) + .10 * noise.noise(p * 60)
    return tuple(x * k for x in f)


beine = []
for s in (-1, 1):
    beine.append([(0, .62, .73, .145), (s * .075, .64, .56, .062), (s * .078, .66, .37, .034), (s * .078, .655, .19, .021), (s * .078, .665, .05, .022), (s * .078, .69, .015, .022)])
    beine.append([(0, .02, .74, .150), (s * .085, .0, .58, .088), (s * .092, .02, .43, .047), (s * .092, -.085, .31, .026), (s * .090, -.045, .15, .019), (s * .090, -.040, .05, .021), (s * .090, -.012, .015, .021)])
haut("reh", [[(0, -.10, .72, .085), (0, .02, .74, .150), (0, .30, .715, (.150, .165)), (0, .62, .73, .145), (0, .76, .80, .100)]] + beine, fell, 2)


def fell_kopf(p, n):
    f = misch(BRAUN, HELL, (-n.z - .1) * 1.3)
    if p.y > .345:
        f = misch(f, HELL, .5)
    if p.y > .385:
        f = SCHWARZ
    if p.z > .43 and abs(p.x) > .05:                            # Ohren innen hell
        f = misch(DUNKEL, HELL, n.y * 1.2)
    k = 1 + .14 * noise.noise(p * 22)
    return tuple(x * k for x in f)


ohr = [[(0, .20, .365, .056), (s * .052, .185, .425, .017), (s * .098, .175, .475, (.030, .012)), (s * .135, .165, .53, .006)] for s in (-1, 1)]
haut("reh_kopf", [[(0, -.03, -.04, .110), (0, .07, .11, .078), (0, .145, .26, .056), (0, .20, .365, .056), (0, .29, .345, .042), (0, .36, .305, .027), (0, .395, .295, .020)]] + ohr, fell_kopf, 2,
     extra=[((s * .047, .245, .385), (.010, .014, .013), (.006, .005, .005)) for s in (-1, 1)])
haut("reh_schwanz", [[(0, 0, 0, .020), (0, -.035, -.03, .026), (0, -.045, -.085, .010)]], lambda p, n: (.70, .62, .50) if n.y > -.2 else BRAUN, 2)

# ------------------------------------------------------------------ Eichhörnchen, sitzt
ROT, BAUCH = (.34, .095, .022), (.66, .56, .42)
rot = lambda p, n: tuple(x * (1 + .2 * noise.noise(p * 90)) for x in misch(ROT, BAUCH, (n.y - .35) * 2.2 if p.z > .02 and p.y > 0 else 0))
b = [[(0, -.03, .035, .034), (0, -.015, .075, .034), (0, .010, .115, .026), (0, .022, .145, .021), (0, .048, .150, .019), (0, .070, .143, .009)]]
for s in (-1, 1):
    b.append([(0, .010, .115, .026), (s * .022, .035, .098, .009), (s * .012, .058, .104, .006)])
    b.append([(0, -.03, .035, .034), (s * .030, -.012, .030, .019), (s * .032, .022, .008, .008), (s * .032, .046, .006, .007)])
    b.append([(0, .022, .145, .021), (s * .012, .018, .172, .006), (s * .014, .016, .192, .003)])
haut("hoernchen", b, rot, 2, extra=[((s * .0165, .050, .156), (.004, .0045, .0045), SCHWARZ) for s in (-1, 1)] + [((0, .076, .143), (.004, .003, .003), SCHWARZ)])
haut("hoernchen_schwanz", [[(0, 0, 0, .010), (0, -.040, .010, .024), (0, -.068, .050, .034), (0, -.066, .105, .037), (0, -.056, .150, .033), (0, -.072, .185, .022), (0, -.094, .190, .008)]],
     lambda p, n: tuple(x * (.8 + .5 * abs(noise.noise(p * 130))) for x in misch(ROT, (.46, .20, .07), abs(n.x) * .8)), 2)

# ------------------------------------------------------------------ Frosch
gruen = lambda p, n: tuple(x * (1 + .5 * noise.noise(p * 260)) for x in misch((.075, .150, .022), (.42, .44, .24), (-n.z + .05) * 2))
f = [[(0, -.022, .016, .013), (0, -.004, .021, .018), (0, .018, .024, .015), (0, .032, .022, .008)]]
for s in (-1, 1):
    f.append([(0, -.022, .016, .013), (s * .024, -.010, .014, .009), (s * .030, -.030, .008, .005), (s * .034, -.002, .003, .004), (s * .046, .004, .002, .003)])
    f.append([(0, .018, .024, .015), (s * .018, .020, .012, .005), (s * .022, .024, .003, .004), (s * .028, .032, .002, .003)])
haut("frosch", f, gruen, 2, .25, [((s * .010, .020, .037), (.0060, .0060, .0060), (.09, .16, .03)) for s in (-1, 1)] + [((s * .0125, .0235, .0385), (.0038, .0042, .0036), SCHWARZ) for s in (-1, 1)])
haut("frosch_blase", [[(0, -.004, 0, .008), (0, .004, 0, .008)]], lambda p, n: (.50, .50, .30), 2, .2)


# ------------------------------------------------------------------ Rotkehlchen
def feder(p, n):
    f = (.150, .105, .060)
    if p.y > .010 and p.z > .040 and n.y > -.05:
        f = (.62, .155, .020)
    elif n.z < -.1 or (p.z < .042 and n.y > .1):
        f = (.60, .55, .46)
    return tuple(x * (1 + .15 * noise.noise(p * 200)) for x in f)


v = [[(0, -.060, .046, (.011, .003)), (0, -.030, .048, (.012, .008)), (0, -.010, .050, .022), (0, .012, .056, .025), (0, .026, .078, .017), (0, .031, .088, .016)]]
haut("vogel", v, feder, 2, .8, [((s * .0125, .041, .091), (.0026, .0026, .0028), SCHWARZ) for s in (-1, 1)] + [((0, .0505, .087), (.0018, .0065, .0020), (.05, .04, .035))] +
     [((s * .009, .004, .016), (.0011, .0011, .017), (.12, .07, .04)) for s in (-1, 1)] + [((s * .009, .010, .001), (.0030, .0090, .0010), (.12, .07, .04)) for s in (-1, 1)])


def fluegel(name, umriss, farbe, dick=.0008, stufen=10):
    """Flacher Flügel, wächst nach +x. umriss: [(x, y vorn, y hinten)]"""
    vs, ns, fs = [], [], []
    for s in (1, -1):
        o = len(vs)
        for x, a, b_ in umriss:
            for k in range(stufen + 1):
                t = k / stufen
                vs.append((-x, a + (b_ - a) * t, s * dick + .10 * x * 4 * t * (1 - t) * .3))
                ns.append((0, 0, s))
        for i in range(len(umriss) - 1):
            for k in range(stufen):
                q = (o + i * (stufen + 1) + k, o + i * (stufen + 1) + k + 1, o + (i + 1) * (stufen + 1) + k + 1, o + (i + 1) * (stufen + 1) + k)
                fs.append(q if s > 0 else q[::-1])
    return fertig(name, np.array(vs), np.array(ns), fs, farbe, .7)


fluegel("vogel_fluegel", [(.0, .018, -.012), (.02, .022, -.018), (.05, .018, -.022), (.08, .004, -.030), (.095, -.016, -.034)], lambda p, n: misch((.17, .12, .07), (.06, .045, .035), -p.y * 30))
# Tagpfauenauge-ähnlicher, frei erfundener Falter: warmes Orange, dunkler Rand, helle Tupfen
uf = [(.0, .004, -.006)] + [(.032 * k / 14, .004 + .017 * math.sin(math.pi * (.12 + .80 * k / 14)) ** .8 + .006 * k / 14, -.006 - .017 * math.sin(math.pi * (.10 + .86 * k / 14)) ** .7) for k in range(1, 15)]


def falter(p, n):
    x = abs(p.x) / .032
    rand = max(x - .72, 0) * 4 + max(p.y - .017, 0) * 260 + max(-p.y - .017, 0) * 260
    f = misch((.95, .36, .035), (.05, .025, .02), rand * 1.4)
    for a, b_ in ((.62, .010), (.60, -.012), (.88, .012)):
        if math.hypot(x - a, (p.y - b_) * 31) < .13:
            f = (.95, .85, .55)
    if x < .12:
        f = misch(f, (.12, .06, .03), .7)
    return f


fluegel("falter_fluegel", uf, falter, .0002, 14)
haut("falter", [[(0, -.014, 0, .0012), (0, -.004, 0, .0018), (0, .004, 0, .0020), (0, .009, .001, .0015)]], lambda p, n: (.05, .035, .03), 1)
haut("libelle", [[(0, -.050, 0, .0010), (0, -.030, 0, .0013), (0, -.008, 0, .0018), (0, .004, .001, .0036), (0, .012, .001, .0032), (0, .017, .001, .0030)]], lambda p, n: misch((.02, .30, .42), (.04, .10, .12), abs(math.sin(p.y * 420)) - .4), 1, .25)
fluegel("libelle_fluegel", [(.0, .0015, -.0015), (.010, .003, -.003), (.024, .0038, -.0048), (.034, .0024, -.0046), (.038, .0, -.003)], lambda p, n: (.55, .68, .72), .0001, 4)
haut("ferner_vogel", [[(0, -.16, 0, (.03, .008)), (0, -.06, 0, .035), (0, .05, 0, .045), (0, .13, .01, .025), (0, .18, .01, .006)]], lambda p, n: (.03, .03, .035), 1)
fluegel("ferner_vogel_fluegel", [(.0, .07, -.05), (.12, .09, -.06), (.26, .05, -.07), (.40, -.03, -.09)], lambda p, n: (.03, .03, .035), .003, 3)

print(zahl)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=ZIEL, export_format="GLB", use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_materials="EXPORT",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False, export_animations=False)
print("GLB", os.path.getsize(ZIEL) // 1024, "KB", flush=True)
