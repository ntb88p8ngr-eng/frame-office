"""Gemeinsames für die Räume im Flügel: Zimmer, Lampen, Wände, Fenster, Bilder, Materialien."""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bilder import G as ATLAS, ORTE  # noqa: E402
from formen import *  # noqa: E402,F403

H = 3.4
BETON, DUNKEL = (.33, .325, .315), (.035, .037, .042)
NUSS, EICHE = (.17, .082, .040), (.40, .24, .125)
LACK, WEISS, PUTZ = (.010, .010, .012), (.62, .61, .59), (.060, .066, .078)
COGNAC, FILZ, CHROM = (.27, .098, .032), (.075, .085, .10), (.75, .75, .77)
MESSING, ROST = (.62, .40, .16), (.30, .085, .03)
WW, NW = (1.0, .74, .46), (1.0, .86, .68)
BUNT = [(.32, .045, .025), (.04, .10, .16), (.42, .27, .08), (.09, .14, .08), (.45, .42, .36), (.05, .05, .06), (.30, .13, .04), (.14, .16, .20)]

lichter = {"warm": [], "akzent": []}
anker = {}
zimmer = []


class Bilder(Gruppe):
    """Flächen mit Ausschnitt aus der Bildtextur."""

    def __init__(self, name):
        super().__init__(name)
        self.uvs = []

    def bauen(self, materialien):
        o = super().bauen(materialien)
        o.data.uv_layers["UVMap"].data.foreach_set("uv", np.array(self.uvs, np.float32).ravel())
        return o


class Zimmer:
    def __init__(self, name, von, bis, groesse=1536):
        self.name, self.von, self.bis, self.groesse = name, von, bis, groesse
        self.g, self.w, self.a = Gruppe("r_" + name), Gruppe("warm_" + name), Gruppe("akz_" + name)
        self.glas, self.p, self.b = Gruppe("glas_" + name), Gruppe("pfl_" + name), Bilder("bild_" + name)
        zimmer.append(self)

    def gruppen(self):
        return [x for x in (self.g, self.w, self.a, self.glas, self.p, self.b) if x.f]

    def __repr__(self):
        return self.name


def licht(art, typ, pos, watt, farbe=(1, 1, 1), groesse=(.1, .1), ziel=None, kegel=60, weich=.6, laengs=None):
    """laengs: so liegt die zweite Kante einer Leuchtfläche in der Welt. Nötig bei gekippten Streifen, sonst dreht sie sich quer"""
    d = bpy.data.lights.new("l", typ)
    d.energy, d.color = watt, farbe
    if typ == "AREA":
        d.shape, d.size, d.size_y = "RECTANGLE", *groesse
    elif typ == "POINT":
        d.shadow_soft_size = groesse[0]
    elif typ == "SPOT":
        d.shadow_soft_size, d.spot_size, d.spot_blend = groesse[0], math.radians(kegel), weich
    o = bpy.data.objects.new("l", d)
    o.location = pos
    if ziel is not None:
        o.rotation_euler = (Vector(ziel) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        if laengs is not None:
            z = (Vector(pos) - Vector(ziel)).normalized()
            y = Vector(laengs)
            y = (y - z * y.dot(z)).normalized()
            o.rotation_euler = Matrix((y.cross(z), y, z)).transposed().to_euler()
    o.visible_camera = False
    bpy.context.scene.collection.objects.link(o)
    lichter[art].append(o)
    return o


def ort(name, p, normal=None):
    """Merkt einen Punkt in den Koordinaten der App: x, Höhe, -y, Drehung."""
    n = normal or (0, -1, 0)
    anker[name] = [round(p[0], 4), round(p[2], 4), round(-p[1], 4), round(math.atan2(n[0], -n[1]), 4)]


# ------------------------------------------------------------------ Hülle
def wand(g, a, b, mat, farbe, loecher=(), z0=0.0, z1=H, sockel=None):
    """Wand von a nach b, sichtbar von links. loecher: (von, bis, unten, oben) entlang der Strecke."""
    a, b = V((*a, 0)), V((*b, 0))
    L = (b - a).length
    d = (b - a) / L
    xs = sorted({0, L, *[x for l in loecher for x in l[:2]]})
    zs = sorted({z0, z1, *[z for l in loecher for z in l[2:]]})
    for x0, x1 in zip(xs, xs[1:]):
        for u, o in zip(zs, zs[1:]):
            m, k = (x0 + x1) / 2, (u + o) / 2
            if any(l[0] < m < l[1] and l[2] < k < l[3] for l in loecher):
                continue
            q = [a + d * x0 + V((0, 0, u)), a + d * x1 + V((0, 0, u)), a + d * x1 + V((0, 0, o)), a + d * x0 + V((0, 0, o))]
            flaeche(g, q[::-1], mat, farbe)
    if sockel:
        n = V((-d.y, d.x, 0))
        for x0, x1 in zip(xs, xs[1:]):
            m = (x0 + x1) / 2
            if not any(l[0] < m < l[1] and l[2] < .05 for l in loecher):
                c = a + d * m + n * .008
                kiste(g, (c.x, c.y, .045), (abs(d.x) * (x1 - x0) + abs(n.x) * .016, abs(d.y) * (x1 - x0) + abs(n.y) * .016, .09), "satin", sockel)


def zarge(g, a, b, h=2.3, tief=.24, farbe=DUNKEL):
    """Türrahmen um eine offene Tür zwischen a und b."""
    a, b = V((*a, 0)), V((*b, 0))
    d = (b - a).normalized()
    q = V((abs(d.y), abs(d.x), 0)) * tief + V((abs(d.x), abs(d.y), 0)) * .05
    for p in (a + d * .02, b - d * .02):
        kiste(g, (p.x, p.y, h / 2), (q.x, q.y, h), "stahl", farbe, .004)
    m = (a + b) / 2
    kiste(g, (m.x, m.y, h + .02), (abs(d.x) * (b - a).length + abs(d.y) * tief, abs(d.y) * (b - a).length + abs(d.x) * tief, .05), "stahl", farbe, .004)


def boden(r, art, farbe, von=None, bis=None):
    a, b = von or r.von, bis or r.bis
    flaeche(r.g, [(a[0], a[1], 0), (b[0], a[1], 0), (b[0], b[1], 0), (a[0], b[1], 0)], art, farbe)


def decke(r, farbe=BETON, art="beton", von=None, bis=None, h=H):
    a, b = von or r.von, bis or r.bis
    flaeche(r.g, [(a[0], b[1], h), (b[0], b[1], h), (b[0], a[1], h), (a[0], a[1], h)], art, farbe)


def fensterwand(r, a, b, teilung=2.0):
    """Glasfassade von a nach b, innen liegt links."""
    A, B = V((*a, 0)), V((*b, 0))
    L = (B - A).length
    d = (B - A) / L
    n = max(1, round(L / teilung))
    q = lambda l, t: (abs(d.x) * l + abs(d.y) * t, abs(d.y) * l + abs(d.x) * t)
    for i in range(n + 1):
        p = A + d * (L * i / n)
        kiste(r.g, (p.x, p.y, H / 2), (*q(.065, .17), H), "stahl", DUNKEL, .006)
    m = (A + B) / 2
    for z, h in ((.05, .10), (H - .05, .10)):
        kiste(r.g, (m.x, m.y, z), (*q(L, .15), h), "stahl", DUNKEL, .006)
    e = [A + V((0, 0, .1)), B + V((0, 0, .1)), B + V((0, 0, H - .1)), A + V((0, 0, H - .1))]
    flaeche(r.glas, e[::-1], "glas_aussen", (1, 1, 1))
    k = m + V((-d.y, d.x, 0)) * .10
    kiste(r.a, (k.x, k.y, .012), (*q(L - .2, .012), .012), "licht_akzent", (1, 1, 1))
    licht("akzent", "AREA", (k.x, k.y, .025), L * 1.1, groesse=q(L - .3, .02), ziel=(k.x - d.y, k.y + d.x, 0))


def glaswand(r, a, b, tuer=None, h=2.35):
    """Innenwand aus Glas mit Pfosten, tuer = (von, bis) entlang der Strecke."""
    A, B = V((*a, 0)), V((*b, 0))
    L = (B - A).length
    d = (B - A) / L
    q = lambda l, t: (abs(d.x) * l + abs(d.y) * t, abs(d.y) * l + abs(d.x) * t)
    F = (.018, .018, .02)
    teile = [(0, L)] if not tuer else [(0, tuer[0]), (tuer[1], L)]
    pfosten = {0, L}
    for x0, x1 in teile:
        k = max(1, round((x1 - x0) / 1.35))
        pfosten |= {round(x0 + (x1 - x0) * i / k, 4) for i in range(k + 1)}
        m = A + d * (x0 + x1) / 2
        kiste(r.g, (m.x, m.y, .04), (*q(x1 - x0, .06), .06), "stahl", F, .004)
        flaeche(r.glas, [A + d * x0, A + d * x1, A + d * x1 + V((0, 0, h)), A + d * x0 + V((0, 0, h))], "glas_innen", (1, 1, 1))
    m = (A + B) / 2
    for z, t in ((h, .045), (H - .04, .06)):
        kiste(r.g, (m.x, m.y, z), (*q(L, .06), t), "stahl", F, .004)
    flaeche(r.glas, [A + V((0, 0, h)), B + V((0, 0, h)), B + V((0, 0, H)), A + V((0, 0, H))], "glas_innen", (1, 1, 1))
    for x in pfosten:
        p = A + d * x
        kiste(r.g, (p.x, p.y, H / 2), (*q(.045, .06), H), "stahl", F, .004)


# ------------------------------------------------------------------ Lampen
def linie(r, a, b, z=H - .06, watt=8.0, warm=False, sicht=.05):
    """Lichtlinie unter der Decke, watt je Meter."""
    A, B = V((*a, z)), V((*b, z))
    m, L = (A + B) / 2, (B - A).length
    lx = abs((B - A).x) > abs((B - A).y)
    s = (L, sicht) if lx else (sicht, L)
    kiste(r.g, (m.x, m.y, z + .02), (s[0] + .03, s[1] + .03, .045), "stahl", DUNKEL, .004)
    kiste(r.w if warm else r.a, (m.x, m.y, z - .006), (*s, .010), "licht_warm" if warm else "licht_akzent", (1, 1, 1))
    licht("warm" if warm else "akzent", "AREA", (m.x, m.y, z - .02), watt * L, NW if warm else (1, 1, 1), s, (m.x, m.y, 0))


def spot(r, x, y, watt=70, ziel=None, kegel=95, z=H):
    zyl(r.g, (x, y, z - .13), .06, .13, "stahl", DUNKEL, 14)
    zyl(r.w, (x, y, z - .135), .046, .006, "licht_warm", (1, 1, 1), 14)
    licht("warm", "SPOT", (x, y, z - .15), watt, WW, (.05,), ziel or (x, y, 0), kegel, .85)


def pendel(r, x, y, z, watt=26, d=.24, farbe=LACK, metall="gloss"):
    M = Matrix.Translation((x, y, z))
    rohr(r.g, [(x, y, z + .10), (x, y, H)], .003, "stahl", DUNKEL, 5, False)
    dreh(r.g, [(d, -.02), (d * .92, .03), (d * .45, .09), (.03, .12), (0, .12)], metall, farbe, 28, M)
    dreh(r.g, [(d * .43, .082), (d * .90, .024), (d * .98, -.018)][::-1], "satin", MESSING, 28, M)
    kugel(r.w, (0, 0, .015), .05, "licht_warm", (1, 1, 1), 16, 10, M)
    licht("warm", "SPOT", (x, y, z), watt, WW, (.05,), (x, y, 0), 145, .4)


# ------------------------------------------------------------------ Bilder
def bild(r, name, mitte, breite, normal, rahmen=None, vor=.012):
    x, y, b, h = ORTE[name]
    n = V(normal).normalized()
    o = V((0, 0, 1)) if abs(n.z) < .9 else V((0, 1, 0))
    re = (-n).cross(o).normalized()
    ob_ = re.cross(n) * -1
    ob_ = n.cross(re)
    hoch = breite * h / b
    c = V(mitte) + n * vor
    e = [c + re * sx * breite / 2 + ob_ * sy * hoch / 2 for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    r.b.netz(e, [n] * 4, [(0, 1, 2, 3)], "bild", (.5, .5, .5))
    i = 1.5
    u0, u1, v0, v1 = (x + i) / ATLAS, (x + b - i) / ATLAS, 1 - (y + h - i) / ATLAS, 1 - (y + i) / ATLAS
    r.b.uvs += [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    if rahmen:
        M = Matrix((re.to_4d() * 1, ob_.to_4d(), n.to_4d(), (0, 0, 0, 1))).transposed()
        M = Matrix([[re.x, ob_.x, n.x, c.x], [re.y, ob_.y, n.y, c.y], [re.z, ob_.z, n.z, c.z], [0, 0, 0, 1]])
        t, d = .022, vor + .008
        for s in (-1, 1):
            kiste(r.g, (s * (breite / 2 + t / 2), 0, .008 - d / 2), (t, hoch + 2 * t, d), *rahmen, .003, M)
            kiste(r.g, (0, s * (hoch / 2 + t / 2), .008 - d / 2), (breite, t, d), *rahmen, .003, M)


def schirmrahmen(r, name, mitte, normal, breite, wand_=True):
    """Gehäuse für einen Bildschirm, den die App hineinsetzt."""
    n = V(normal).normalized()
    re = (-n).cross(V((0, 0, 1))).normalized()
    hoch = breite * 9 / 16
    c = V(mitte)
    M = Matrix([[re.x, 0, n.x, c.x], [re.y, 0, n.y, c.y], [re.z, 1, n.z, c.z], [0, 0, 0, 1]])
    kiste(r.g, (0, 0, -.022), (breite + .03, hoch + .03, .036), "gloss", LACK, .006, M)
    if wand_:
        kiste(r.g, (0, 0, -.055), (breite * .4, hoch * .4, .04), "stahl", DUNKEL, .004, M)
    p = c + n * .002
    ort(name, p, n)
    anker[name].append(round(breite, 4))


def schalter(r, name, p, normal):
    n = V(normal)
    s = (.012, .12, .16) if abs(n.x) > .5 else (.12, .012, .16)
    kiste(r.g, p, s, "gloss", (.05, .05, .055), .003)
    ort("schalter_" + name, V(p) + n * .008, normal)


# ------------------------------------------------------------------ Materialien
ART = {
    "matt": (.9, 0), "satin": (.45, 0), "gloss": (.06, 0), "leder": (.38, 0), "stoff": (.95, 0), "holz": (.36, 0), "beton": (.75, 0),
    "stahl": (.42, .4), "metall": (.32, 1), "chrom": (.07, 1), "blatt": (.5, 0), "stamm": (.8, 0), "estrich": (.15, 0), "fliese": (.12, 0),
    "parkett": (.25, 0), "tischholz": (.4, 0), "gummi": (.8, 0), "bild": (.6, 0), "muster": (.95, 0), "spiegel": (.02, 1), "wasser": (.05, 0), "boden": (.10, 0),
}
mats = {}


def material(name):
    m = bpy.data.materials.new(name)
    t = m.node_tree
    t.nodes.clear()
    o = t.nodes.new("ShaderNodeOutputMaterial")
    if name.startswith("licht") or name == "kern":
        e = t.nodes.new("ShaderNodeEmission")
        e.name = "leucht"
        t.links.new(e.outputs[0], o.inputs[0])
        return m
    if name.startswith("glas"):
        a, b, x = (t.nodes.new(k) for k in ("ShaderNodeBsdfTransparent", "ShaderNodeBsdfGlossy", "ShaderNodeMixShader"))
        b.inputs["Roughness"].default_value = 0
        x.inputs[0].default_value = .07
        t.links.new(a.outputs[0], x.inputs[1])
        t.links.new(b.outputs[0], x.inputs[2])
        t.links.new(x.outputs[0], o.inputs[0])
        return m
    c = t.nodes.new("ShaderNodeAttribute")
    c.attribute_name = "Col"
    farbe = c.outputs[0]
    if name in ("bild", "muster"):
        i = t.nodes.new("ShaderNodeTexImage")
        datei = "../app/assets/bilder.png" if name == "bild" else "../app/assets/muster.png"
        i.image = bpy.data.images.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), datei), check_existing=True)
        i.name = "atlas"
        uv = t.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "UVMap"
        t.links.new(uv.outputs[0], i.inputs[0])
        farbe = i.outputs[0]
    if name == "blatt":
        d, tr, x = (t.nodes.new(k) for k in ("ShaderNodeBsdfDiffuse", "ShaderNodeBsdfTranslucent", "ShaderNodeMixShader"))
        x.inputs[0].default_value = .35
        for k in (d, tr):
            t.links.new(farbe, k.inputs[0])
        t.links.new(d.outputs[0], x.inputs[1])
        t.links.new(tr.outputs[0], x.inputs[2])
        t.links.new(x.outputs[0], o.inputs[0])
        return m
    b = t.nodes.new("ShaderNodeBsdfPrincipled")
    b.name = "bsdf"
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = ART[name]
    t.links.new(farbe, b.inputs["Base Color"])
    t.links.new(b.outputs[0], o.inputs[0])
    return m


def bauen(gruppen):
    for g in gruppen:
        for m in g.mats:
            if m not in mats:
                mats[m] = material(m)
    ob = {g.name: g.bauen(mats) for g in gruppen}
    for n, o in ob.items():
        if n.startswith(("warm_", "akz_", "glas_")):
            o.visible_diffuse = o.visible_shadow = False
    return ob


def welt(pfad):
    w = bpy.data.worlds.new("W")
    bpy.context.scene.world = w
    t = w.node_tree
    t.nodes.clear()
    o, bg, env = (t.nodes.new(k) for k in ("ShaderNodeOutputWorld", "ShaderNodeBackground", "ShaderNodeTexEnvironment"))
    st = np.load(pfad).astype(np.float32)
    st = np.roll(st, -st.shape[1] // 4, axis=1)
    img = bpy.data.images.new("stadt", st.shape[1], st.shape[0], float_buffer=True, alpha=False)
    img.colorspace_settings.name = "Linear Rec.709"
    px = np.ones((*st.shape[:2], 4), np.float32)
    px[..., :3] = st[::-1]
    img.pixels.foreach_set(px.ravel())
    env.image = img
    t.links.new(env.outputs[0], bg.inputs[0])
    t.links.new(bg.outputs[0], o.inputs[0])
    return bg, env


def schalten(bg, a, b, c, farbe=(1, 1, 1)):
    """a: Lampen, b: Akzentlicht, c: Licht der Stadt."""
    for x in lichter["warm"]:
        x.hide_render = not a
    for x in lichter["akzent"]:
        x.hide_render = not b
        x.data.color = farbe
    bg.inputs[1].default_value = 1.0 if c else 0.0
    for n, k, an, f in (("licht_warm", 9.0, a, WW), ("licht_akzent", 9.0, b, farbe), ("kern", 2.6, b, farbe), ("licht_salz", 2.2, a, (1.0, .36, .12))):
        if n in mats:
            e = mats[n].node_tree.nodes["leucht"]
            e.inputs[0].default_value, e.inputs[1].default_value = (*f, 1), k if an else 0


def kamera(pos, ziel, winkel):
    c = bpy.data.cameras.new("c")
    c.angle = math.radians(winkel)
    c.clip_start = .02
    k = bpy.data.objects.new("c", c)
    k.location = pos
    k.rotation_euler = (Vector(ziel) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(k)
    bpy.context.scene.camera = k
    return k


# ------------------------------------------------------------------ Was im gebauten Chefbüro und in der Lobby offen sein muss
# (Netz, kleinste Ecke, größte Ecke): Dreiecke, die ganz darin liegen, fallen weg.
OEFFNUNGEN = [
    ("raum", (4.9, -6.01, -.1), (9.5, -5.99, 3.5)), ("raum", (4.9, 5.99, -.1), (9.5, 6.01, 3.5)),       # Lobby nach Süden und Norden
    ("raum", (9.39, -6.1, -.1), (9.41, 6.1, 3.5)),                                                       # Wand am Kern
    ("raum", (9.20, -1.55, -.1), (9.395, 1.55, 3.3)), ("raum", (9.14, -1.4, -.1), (9.225, 1.4, 2.26)),   # Aufzugsfront
    ("raum", (4.90, -2.75, .8), (5.02, -2.5, 1.5)), ("raum", (4.96, -4.1, 0), (5.04, 4.1, .08)),         # Türgriff, Schwelle
    ("glas", (4.99, -4.1, -.1), (5.01, 4.1, 3.5)),                                                       # Glaswand, neu mit Tür
    ("moebel", (6.9, 4.7, -.1), (7.9, 5.7, 1.0)), ("pflanze", (5.7, 3.5, .3), (8.2, 7.2, 3.4)),          # Baum mitten im Durchgang
    ("moebel", (5.8, -5.35, -.1), (6.6, -4.5, 1.0)), ("pflanze", (4.4, -7, .3), (8.2, -3.0, 3.4)),       # Palme vor dem Flur
    ("tisch", (-1.08, -.55, .748), (-.88, -.38, .86)),                                                   # Tasse: wird beweglich
    ("moebel", (2.5, 1.45, .380), (2.85, 1.85, .435)),                                                   # Bücher auf dem Couchtisch
]


def chefbuero(ordner):
    """Baut Chefbüro und Lobby aus buero.py als Umgebung, samt ihren Lampen."""
    q = open(os.path.join(ordner, "buero.py")).read()
    teil = q[q.index("H = 3.4"):q.index("# ------------------------------------------------------------ Materialien")]
    import random as zufall
    ns = {"bpy": bpy, "np": np, "math": math, "os": os, "random": zufall, "Matrix": Matrix, "Vector": Vector, "sc": bpy.context.scene, "TEMPO": 1.0}
    exec("from formen import *", ns)
    zufall.seed(7)
    exec(teil, ns)
    gr = [ns[k] for k in ("raum", "boden", "moebel", "tisch", "studio", "pflanze", "glas", "warm", "akzent")]
    for g in gr:
        for name, a, b in OEFFNUNGEN:
            if g.name == name:
                weg = [all(all(a[k] <= g.v[i][k] <= b[k] for k in range(3)) for i in f) for f in g.f]
                g.f, g.fm, g.fc = ([x for x, w in zip(l, weg) if not w] for l in (g.f, g.fm, g.fc))
    for k in ("warm", "akzent"):
        lichter[k] += ns["lichter"][k]
    for g in gr:
        g.name = {"licht_warm": "warm_alt", "licht_akzent": "akz_alt", "glas": "glas_alt"}.get(g.name, "alt_" + g.name)
    return gr
