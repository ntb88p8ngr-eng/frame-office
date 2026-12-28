"""Der geheime Platz im Wald: sehr detaillierte Szene, aus dem Blick des Sitzenden in vier Schichten als Rundbild gerechnet.

Aufruf: python3 wald.py vorschau AUS [bild …]        ein paar Ansichten zum Prüfen
        python3 wald.py backen AUS [breite] [spp]    Schichten als EXR (fern, mitte, boden, kraut), fortsetzbar
Danach: python3 wald_schichten.py AUS app/assets     Nebel, Tonwerte, Bilder und Tiefengitter für die App

Auge im Ursprung der App-Szene bei (0, 0, 1.18). Blender +y ist in der App -z (geradeaus). Bach quer davor, von links hinten nach rechts.
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector as V, noise

MODUS, AUS = sys.argv[1:3]
os.makedirs(AUS, exist_ok=True)
rnd = random.Random(7)
rng = np.random.default_rng(7)
AUGE = V((0, 0, 1.18))
SCHNELL = MODUS == "vorschau"
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"


# ------------------------------------------------------------------ Werkzeug
def netz(name, v, f, mats=None, mi=None, glatt=False, farbe=None):
    me = bpy.data.meshes.new(name)
    v = np.asarray(v, np.float32).reshape(-1, 3)
    if isinstance(f, np.ndarray):                                # alle Flächen gleich groß: schnell
        n, k = f.shape
        me.vertices.add(len(v))
        me.vertices.foreach_set("co", v.ravel())
        me.loops.add(n * k)
        me.loops.foreach_set("vertex_index", f.ravel().astype(np.int32))
        me.polygons.add(n)
        me.polygons.foreach_set("loop_start", np.arange(0, n * k, k, dtype=np.int32))
    else:
        me.from_pydata(v.tolist(), [], f)
    for m in mats or []:
        me.materials.append(m)
    if mi is not None:
        me.polygons.foreach_set("material_index", np.asarray(mi, np.int32))
    if farbe is not None:
        a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        c = np.ones((len(v), 4), np.float32)
        c[:, :3] = farbe
        a.data.foreach_set("color", c.ravel())
    me.update(calc_edges=True)
    if glatt:
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    return me


def objekt(name, me, samml=None):
    o = bpy.data.objects.new(name, me)
    (samml or sc.collection).objects.link(o)
    return o


def streuen(name, kind, orte, samml=None, gross=1.0):
    """Viele Kopien von kind über Flächen: orte = [(Punkt, x-Richtung, Normale, Maß)]"""
    v = np.empty((len(orte) * 3, 3), np.float32)
    for i, (p, x, n, s) in enumerate(orte):
        n = V(n).normalized()
        x = (V(x) - n * V(x).dot(n)).normalized()
        y = n.cross(x)
        k = s * gross / 1.3160740
        p = V(p)
        v[i * 3] = p - x * k - y * k * .57735
        v[i * 3 + 1] = p + x * k - y * k * .57735
        v[i * 3 + 2] = p + y * k * 1.1547
    me = netz(name, v, np.arange(len(orte) * 3).reshape(-1, 3))
    o = objekt(name, me, samml)
    o.instance_type = "FACES"
    o.use_instance_faces_scale = True
    o.instance_faces_scale = 1.0
    o.show_instancer_for_render = False
    k = kind.copy()
    (samml or sc.collection).objects.link(k)
    k.parent = o
    return o


def lager_():
    c = bpy.data.collections.new("lager")
    return c


VORRAT = lager_()                                                # nicht in der Szene: nur Vorlagen


def stoff(name, bauen_):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    aus = nt.nodes.new("ShaderNodeOutputMaterial")
    N = lambda t, **k: _knoten(nt, t, k)
    L = lambda a, b: nt.links.new(a, b)
    nt.links.new(bauen_(N, L), aus.inputs["Surface"])
    return m


def _knoten(nt, t, k):
    n = nt.nodes.new("ShaderNode" + t)
    for a, w in k.items():
        if a.startswith("i_"):
            n.inputs[int(a[2:]) if a[2:].isdigit() else a[2:].replace("_", " ")].default_value = w
        else:
            setattr(n, a, w)
    return n


def blattstoff(name, f1, f2, durch=.45, rau=.5, attribut=False):
    """Blätter und Nadeln: streut, lässt Licht durch, glänzt etwas; jedes Exemplar etwas anders"""
    def b(N, L):
        oi = N("ObjectInfo")
        mix = N("Mix", data_type="RGBA", i_6=(*f1, 1), i_7=(*f2, 1))
        L(oi.outputs["Random"], mix.inputs[0])
        q = mix.outputs[2]
        if attribut:
            c = N("VertexColor", layer_name="Col")
            m2 = N("Mix", data_type="RGBA", blend_type="MULTIPLY", i_0=1.0)
            L(q, m2.inputs[6])
            L(c.outputs[0], m2.inputs[7])
            q = m2.outputs[2]
        d = N("BsdfDiffuse")
        L(q, d.inputs[0])
        t = N("BsdfTranslucent")
        hell = N("Mix", data_type="RGBA", blend_type="MULTIPLY", i_0=1.0, i_7=(1.5, 1.7, .7, 1))
        L(q, hell.inputs[6])
        L(hell.outputs[2], t.inputs[0])
        m = N("MixShader", i_0=durch)
        L(d.outputs[0], m.inputs[1])
        L(t.outputs[0], m.inputs[2])
        g = N("BsdfGlossy", i_1=rau, i_0=(.9, .95, 1, 1))
        fr = N("LayerWeight", i_0=.25)
        k = N("Math", operation="MULTIPLY", i_1=.22)
        L(fr.outputs[0], k.inputs[0])
        m2_ = N("MixShader")
        L(k.outputs[0], m2_.inputs[0])
        L(m.outputs[0], m2_.inputs[1])
        L(g.outputs[0], m2_.inputs[2])
        return m2_.outputs[0]
    return stoff(name, b)


def rinde_bauen(hell, dunkel, moos_ab=None, mass=9.0, liegt=False):
    def b(N, L):
        tc = N("NewGeometry")
        mp = N("Mapping", i_3=(.10, 1.25, 1.25) if liegt else (1, 1, .28))
        L(tc.outputs["Position"], mp.inputs[0])
        v = N("TexVoronoi", feature="DISTANCE_TO_EDGE", i_2=mass)
        n1 = N("TexNoise", i_2=mass * 2.2, i_3=6.0, i_4=.62)
        L(mp.outputs[0], n1.inputs[0])
        vm = N("VectorMath", operation="ADD")
        sk = N("VectorMath", operation="SCALE")
        L(n1.outputs[1], sk.inputs[0])
        sk.inputs[3].default_value = .12
        L(mp.outputs[0], vm.inputs[0])
        L(sk.outputs[0], vm.inputs[1])
        L(vm.outputs[0], v.inputs[0])
        r = N("ValToRGB")
        r.color_ramp.elements[0].color = (*dunkel, 1)
        r.color_ramp.elements[1].color = (*hell, 1)
        r.color_ramp.elements[1].position = .22
        L(v.outputs[0], r.inputs[0])
        mx = N("Mix", data_type="RGBA", blend_type="MULTIPLY", i_0=.75)
        gr = N("ValToRGB")
        gr.color_ramp.elements[0].color = (.45, .42, .40, 1)
        gr.color_ramp.elements[0].position = .3
        gr.color_ramp.elements[1].color = (1.25, 1.2, 1.15, 1)
        gr.color_ramp.elements[1].position = .7
        L(n1.outputs[0], gr.inputs[0])
        L(r.outputs[0], mx.inputs[6])
        L(gr.outputs[0], mx.inputs[7])
        farbe = mx.outputs[2]
        if moos_ab is not None:                                 # unten und auf der Wetterseite bemoost
            sx = N("SeparateXYZ")
            L(tc.outputs["Position"], sx.inputs[0])
            sn = N("SeparateXYZ")
            L(tc.outputs["Normal"], sn.inputs[0])
            a = N("MapRange", i_1=moos_ab, i_2=-.1, i_3=0.0, i_4=1.0)
            L(sx.outputs[2], a.inputs[0])
            bb = N("MapRange", i_1=-.4, i_2=.7, i_3=.0, i_4=.9)
            L(sn.outputs[0], bb.inputs[0])
            n2 = N("TexNoise", i_2=3.1, i_3=5.0)
            L(tc.outputs["Position"], n2.inputs[0])
            s1 = N("Math", operation="ADD")
            L(a.outputs[0], s1.inputs[0])
            L(bb.outputs[0], s1.inputs[1])
            s2 = N("Math", operation="ADD")
            L(s1.outputs[0], s2.inputs[0])
            L(n2.outputs[0], s2.inputs[1])
            s3 = N("MapRange", i_1=1.05, i_2=1.45)
            L(s2.outputs[0], s3.inputs[0])
            mo = N("Mix", data_type="RGBA", i_7=(.060, .105, .018, 1))
            L(s3.outputs[0], mo.inputs[0])
            L(farbe, mo.inputs[6])
            farbe = mo.outputs[2]
        bu = N("Bump", i_0=.9, i_1=.03)
        L(r.outputs[0], bu.inputs[3] if "Height" not in bu.inputs else bu.inputs["Height"])
        p = N("BsdfPrincipled", i_Roughness=.85)
        L(farbe, p.inputs["Base Color"])
        L(bu.outputs[0], p.inputs["Normal"])
        return p.outputs[0]
    return b


NADEL = blattstoff("nadel", (.030, .075, .022), (.050, .105, .026), .30, .42, True)
FARN = blattstoff("farn", (.075, .20, .022), (.13, .27, .035), .50, .45, True)
GRAS = blattstoff("gras", (.075, .15, .025), (.15, .21, .045), .45, .40, True)
MOOS = blattstoff("moos", (.085, .16, .012), (.16, .24, .022), .35, .60, True)
STREU = blattstoff("streu", (.115, .055, .022), (.20, .11, .045), .15, .55)
BLUETE = blattstoff("bluete", (.42, .10, .50), (.60, .22, .62), .45, .5)
BEERE = blattstoff("beerblatt", (.045, .13, .030), (.10, .20, .045), .40, .30, True)
RINDE = stoff("rinde", rinde_bauen((.150, .110, .084), (.034, .024, .018), 1.6))
STAMMHOLZ = stoff("sitzrinde", rinde_bauen((.155, .108, .074), (.030, .020, .014), None, 16.0, True))


def _schnitt(N, L):                                            # Stirnseite des Sitzstamms: Jahresringe
    tc = N("TexCoord")
    n = N("TexNoise", i_2=5.0, i_3=4.0)
    L(tc.outputs["Object"], n.inputs[0])
    w = N("TexWave", wave_type="RINGS", rings_direction="X", i_1=13.0, i_2=1.6, i_3=3.0)
    L(tc.outputs["Object"], w.inputs[0])
    r = N("ValToRGB")
    r.color_ramp.elements[0].color = (.21, .115, .052, 1)
    r.color_ramp.elements[1].color = (.44, .28, .145, 1)
    L(w.outputs[1], r.inputs[0])
    p = N("BsdfPrincipled", i_Roughness=.8)
    L(r.outputs[0], p.inputs["Base Color"])
    return p.outputs[0]


SCHNITT = stoff("schnitt", _schnitt)


def _stein(N, L):
    g = N("NewGeometry")
    n = N("TexNoise", i_2=4.0, i_3=9.0, i_4=.62)
    L(g.outputs["Position"], n.inputs[0])
    n2 = N("TexNoise", i_2=26.0, i_3=5.0, i_4=.7)
    L(g.outputs["Position"], n2.inputs[0])
    r = N("ValToRGB")
    e = r.color_ramp.elements
    e[0].color, e[0].position = (.060, .060, .062, 1), .30
    e[1].color, e[1].position = (.27, .265, .25, 1), .72
    L(n.outputs[0], r.inputs[0])
    f = N("Mix", data_type="RGBA", blend_type="MULTIPLY", i_0=.6)
    L(r.outputs[0], f.inputs[6])
    rr = N("ValToRGB")
    rr.color_ramp.elements[0].color = (.4, .4, .4, 1)
    rr.color_ramp.elements[1].color = (1.3, 1.3, 1.28, 1)
    L(n2.outputs[0], rr.inputs[0])
    L(rr.outputs[0], f.inputs[7])
    sn = N("SeparateXYZ")
    L(g.outputs["Normal"], sn.inputs[0])
    sp = N("SeparateXYZ")
    L(g.outputs["Position"], sp.inputs[0])
    m = N("Math", operation="ADD")
    L(sn.outputs[2], m.inputs[0])
    L(n.outputs[0], m.inputs[1])
    mr = N("MapRange", i_1=1.12, i_2=1.42)
    L(m.outputs[0], mr.inputs[0])
    tr = N("MapRange", i_1=-.16, i_2=-.02)                     # knapp über dem Wasser wächst kein Moos
    L(sp.outputs[2], tr.inputs[0])
    mm = N("Math", operation="MULTIPLY")
    L(mr.outputs[0], mm.inputs[0])
    L(tr.outputs[0], mm.inputs[1])
    mo = N("Mix", data_type="RGBA", i_7=(.075, .14, .016, 1))
    L(mm.outputs[0], mo.inputs[0])
    L(f.outputs[2], mo.inputs[6])
    nass = N("MapRange", i_1=-.10, i_2=-.20, i_3=1.0, i_4=.42)
    L(sp.outputs[2], nass.inputs[0])
    nf = N("VectorMath", operation="SCALE")
    L(mo.outputs[2], nf.inputs[0])
    L(nass.outputs[0], nf.inputs[3])
    ra = N("MapRange", i_1=-.08, i_2=-.20, i_3=.88, i_4=.22)
    L(sp.outputs[2], ra.inputs[0])
    b = N("Bump", i_0=.5, i_1=.02)
    L(n2.outputs[0], b.inputs["Height"])
    p = N("BsdfPrincipled")
    L(nf.outputs[0], p.inputs["Base Color"])
    L(ra.outputs[0], p.inputs["Roughness"])
    L(b.outputs[0], p.inputs["Normal"])
    return p.outputs[0]


STEIN = stoff("stein", _stein)


# ------------------------------------------------------------------ Gelände
def bach_y(x):
    return 4.35 + 1.0 * np.sin(x * .33 + .5) + .55 * np.sin(x * .12 - .8) + .012 * x * x * (x < 0)


def bach_b(x):
    return 1.35 + .30 * np.sin(x * .7 + 1.0) + .15 * np.sin(x * 1.9)


def rausch2(x, y, f, n=4, saat=0.0):
    w = np.zeros_like(x)
    a = 1.0
    for i in range(n):
        w += a * np.array([noise.noise((p * f + saat, q * f - saat, i * 7.3 + saat)) for p, q in zip(x.ravel(), y.ravel())]).reshape(x.shape)
        f *= 2.03
        a *= .5
    return w


def hoehe(x, y, fein=True):
    x, y = np.asarray(x, np.float64), np.asarray(y, np.float64)
    r = np.hypot(x, y)
    h = .30 * rausch2(x, y, .11, 2, 3.0) * np.clip(r / 5, 0, 1) + .11 * rausch2(x, y, .45, 3, 9.0) * np.clip(r / 2.5, .15, 1)
    if fein:
        h += .022 * rausch2(x, y, 3.1, 3, 21.0)
    h += np.clip((r - 9) / 26, 0, 1) ** 1.6 * 4.2 * (.75 + .5 * np.sin(np.arctan2(y, x) * 2 + 1.0))       # Mulde: ringsum steigt es an
    d = np.abs(y - bach_y(x)) / bach_b(x)
    bett = -.52 + .10 * rausch2(x, y, 1.4, 2, 5.0) * (1 if fein else 0)
    k = 1 / (1 + np.exp((d - 1.02) * 8.5))
    ufer = h * np.clip((d - .8) / 1.6, 0, 1) ** .8 + .02
    return ufer * (1 - k) + bett * k


def h1(x, y, fein=False):
    return float(hoehe(np.array([x]), np.array([y]), fein)[0])


NAH = 13.5
RINGE, SEKT = (150, 420) if SCHNELL else (300, 900)
rr = .12 * (62 / .12) ** (np.arange(RINGE) / (RINGE - 1))
ww = np.arange(SEKT) * 2 * np.pi / SEKT
X, Y = rr[:, None] * np.cos(ww)[None], rr[:, None] * np.sin(ww)[None]
Z = hoehe(X, Y)
gv = np.stack([X, Y, Z], -1).reshape(-1, 3)
i0 = (np.arange(RINGE - 1)[:, None] * SEKT + np.arange(SEKT)[None]).ravel()
i1 = (np.arange(RINGE - 1)[:, None] * SEKT + (np.arange(SEKT) + 1)[None] % SEKT).ravel()
gf = np.stack([i0, i0 + SEKT, i1 + SEKT, i1], 1)


def _boden(N, L):
    g = N("NewGeometry")
    n = N("TexNoise", i_2=.75, i_3=7.0, i_4=.6)
    L(g.outputs["Position"], n.inputs[0])
    n2 = N("TexNoise", i_2=38.0, i_3=6.0, i_4=.7)
    L(g.outputs["Position"], n2.inputs[0])
    v = N("TexVoronoi", i_2=60.0)
    L(g.outputs["Position"], v.inputs[0])
    erde = N("ValToRGB")
    e = erde.color_ramp.elements
    e[0].color, e[0].position = (.030, .018, .010, 1), .25
    e[1].color, e[1].position = (.135, .078, .038, 1), .75
    L(n2.outputs[0], erde.inputs[0])
    moos = N("ValToRGB")
    e = moos.color_ramp.elements
    e[0].color, e[0].position = (.030, .060, .006, 1), .1
    e[1].color, e[1].position = (.150, .235, .024, 1), .8
    L(v.outputs[0], moos.inputs[0])
    mr = N("MapRange", i_1=.41, i_2=.53)
    L(n.outputs[0], mr.inputs[0])
    m = N("Mix", data_type="RGBA")
    L(mr.outputs[0], m.inputs[0])
    L(erde.outputs[0], m.inputs[6])
    L(moos.outputs[0], m.inputs[7])
    sp = N("SeparateXYZ")
    L(g.outputs["Position"], sp.inputs[0])
    kies = N("ValToRGB")
    e = kies.color_ramp.elements
    e[0].color, e[0].position = (.05, .042, .032, 1), .2
    e[1].color, e[1].position = (.23, .20, .155, 1), .9
    vk = N("TexVoronoi", i_2=17.0)
    L(g.outputs["Position"], vk.inputs[0])
    L(vk.outputs[1], kies.inputs[0])
    u = N("MapRange", i_1=-.10, i_2=-.24)
    L(sp.outputs[2], u.inputs[0])
    m2 = N("Mix", data_type="RGBA")
    L(u.outputs[0], m2.inputs[0])
    L(m.outputs[2], m2.inputs[6])
    L(kies.outputs[0], m2.inputs[7])
    ra = N("MapRange", i_1=-.06, i_2=-.16, i_3=.95, i_4=.30)
    L(sp.outputs[2], ra.inputs[0])
    b = N("Bump", i_0=.8, i_1=.02)
    L(n2.outputs[0], b.inputs["Height"])
    p = N("BsdfPrincipled")
    L(m2.outputs[2], p.inputs["Base Color"])
    L(ra.outputs[0], p.inputs["Roughness"])
    L(b.outputs[0], p.inputs["Normal"])
    return p.outputs[0]


BODEN = stoff("boden", _boden)
S = {n: bpy.data.collections.new(n) for n in ("fern", "mitte", "boden", "vorn", "kraut", "immer")}   # vorn: was auf dem Boden steht oder liegt, als eigene Schicht. Sonst zieht sich sein Rand beim Vorbeischauen wie Gummi über den Boden
for c in S.values():
    sc.collection.children.link(c)
grenze = int(np.searchsorted(rr, NAH)) * SEKT                   # nah und fern getrennt, die fernen Bäume stehen auf dem fernen Teil
gelaende = objekt("gelaende", netz("gelaende", gv, gf[:grenze], [BODEN], glatt=True), S["boden"])
objekt("gelaende_fern", netz("gelaende_fern", gv, gf[grenze:], [BODEN], glatt=True), S["fern"])


def normale(x, y):
    e = .06
    a = hoehe(np.array([x - e, x + e, x, x]), np.array([y, y, y - e, y + e]), False)
    return V((a[0] - a[1], a[2] - a[3], 2 * e)).normalized()


# ------------------------------------------------------------------ Pflanzen (Vorlagen)
def vorlage(name, me):
    o = bpy.data.objects.new(name, me)
    return o


def nadelast(saat, laenge=1.0, nadel=.016, dicht=.0052, zweige=15, breit=.10):
    """Ein Tannenast in der xy-Ebene, wächst nach +x, hängt leicht. Nadeln einzeln."""
    r = random.Random(saat)
    q = np.random.default_rng(saat)
    vs, fs, mi, fa = [], [], [], []

    def holz(p0, p1, d0, d1):
        o = len(vs)
        t = (p1 - p0).normalized()
        a = t.cross(V((0, 0, 1))).normalized()
        b = t.cross(a)
        for p, d in ((p0, d0), (p1, d1)):
            for k in range(4):
                w = k * math.pi / 2
                vs.append(p + (a * math.cos(w) + b * math.sin(w)) * d)
                fa.append((.12, .08, .055))
        for k in range(4):
            fs.append((o + k, o + (k + 1) % 4, o + 4 + (k + 1) % 4, o + 4 + k))
            mi.append(0)

    def benadeln(p0, p1, stark, jung):
        t = p1 - p0
        l = t.length
        t.normalize()
        a = t.cross(V((0, 0, 1))).normalized()
        b = a.cross(t)
        n = int(l / dicht)
        for i in range(n):
            f = (i + r.random()) / n
            p = p0.lerp(p1, f)
            s = 1 if i % 2 else -1
            w = r.gauss(.55, .28)                              # Nadeln stehen seitlich und etwas nach oben
            ri = (t * .62 + (a * s * math.cos(w) + b * math.sin(w)) * .85).normalized()
            ln = nadel * stark * r.uniform(.75, 1.15) * (1 - .35 * max(f - .8, 0) / .2)
            br = ri.cross(b).normalized() * nadel * breit
            o = len(vs)
            vs.extend([p - br, p + ri * ln * .55 - br, p + ri * ln, p + ri * ln * .5 + br])
            h_ = .75 + .5 * r.random() + jung * f * .8
            fa.extend([(h_ * .8, h_ * .8, h_ * .7)] * 2 + [(h_ * 1.1, h_ * 1.15, h_)] * 2)
            fs.append((o, o + 1, o + 2, o + 3))
            mi.append(0)

    def z(x):
        return -.16 * x * x * laenge + .05 * x
    ach = [V((laenge * k / 10, .02 * math.sin(k * 1.3 + saat), z(k / 10) * laenge)) for k in range(11)]
    for k in range(10):
        holz(ach[k], ach[k + 1], .011 * laenge * (1 - k / 11), .011 * laenge * (1 - (k + 1) / 11))
        if k > 1:
            benadeln(ach[k], ach[k + 1], .9, .3 if k > 7 else 0)
    for i in range(zweige):
        f = .14 + .82 * (i + .5 * r.random()) / zweige
        k = min(int(f * 10), 9)
        p = ach[k].lerp(ach[k + 1], f * 10 - k)
        for s in (-1, 1):
            l = laenge * .46 * math.sin(math.pi * min(f * .86 + .16, 1)) ** .8 * r.uniform(.8, 1.12)
            w = math.radians(r.uniform(44, 62))
            d = V((math.cos(w), s * math.sin(w), r.uniform(-.16, .02)))
            e = p + d * l + V((0, 0, -.10 * l))
            m = p.lerp(e, .5) + V((0, 0, .03 * l))
            holz(p, m, .0035 * laenge, .0022 * laenge)
            benadeln(p, m, 1, 0)
            benadeln(m, e, 1, 1)
            for j in range(int(l / .055)):                    # kleine Seitentriebe
                ff = .22 + .7 * j / max(l / .055, 1)
                pp = p.lerp(m, ff * 2) if ff < .5 else m.lerp(e, ff * 2 - 1)
                ss = 1 if j % 2 else -1
                dd = (d + V((0, 0, 1)).cross(d) * ss * .9 + V((0, 0, r.uniform(-.2, .05)))).normalized()
                benadeln(pp, pp + dd * l * .30 * (1.15 - ff), .9, 1)
    return netz("ast%d" % saat, vs, np.array(fs), [NADEL], None, False, np.array(fa, np.float32))


def stamm(hoch, rad, seg=20, stuecke=46, wurzel=True, krumm=.12, saat=0, unten=-.35):
    r = random.Random(saat)
    vs, fs = [], []
    a1, a2 = r.uniform(0, 6), r.uniform(0, 6)
    for i in range(stuecke + 1):
        f = i / stuecke
        z = unten + (hoch - unten) * f ** 1.25
        g = max(z, 0) / hoch
        rr_ = rad * (1 - g) ** .85 + .006
        for k in range(seg):
            w = k * 2 * math.pi / seg
            u = 1.0
            if wurzel:
                u += .95 * math.exp(-max(z + .05, 0) / (rad * 1.3)) * (.35 + .65 * max(math.sin(w * 2.5 + a1), 0) ** 1.5)
            u += .05 * noise.noise((math.cos(w) * 2 + saat, math.sin(w) * 2, z * 1.7))
            vs.append((math.cos(w) * rr_ * u + krumm * math.sin(g * 3 + a1) * g, math.sin(w) * rr_ * u + krumm * math.sin(g * 2.4 + a2) * g, z))
    for i in range(stuecke):
        for k in range(seg):
            fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    achse = lambda z: V((krumm * math.sin(max(z, 0) / hoch * 3 + a1) * max(z, 0) / hoch, krumm * math.sin(max(z, 0) / hoch * 2.4 + a2) * max(z, 0) / hoch, z))
    return netz("stamm%d" % saat, vs, np.array(fs), [RINDE], None, True), achse


AESTE = [vorlage("ast%d" % i, nadelast(i + 1, 1.0, .026 if SCHNELL else .021, .0085 if SCHNELL else .0050, 14 if SCHNELL else 18, .20 if SCHNELL else .13)) for i in range(4)]
GROB = [vorlage("grob%d" % i, nadelast(i + 11, 1.0, .062, .021, 12, .30)) for i in range(2)]


def tanne(name, hoch, rad, kahl, breit, saat, fein=True):
    """Sammlung mit Stamm und Ästen als Kopien"""
    r = random.Random(saat)
    c = bpy.data.collections.new(name)
    me, achse = stamm(hoch, rad, 20 if fein else 10, 46 if fein else 14, True, .16, saat)
    objekt(name + "_stamm", me, c)
    orte = [[] for _ in AESTE]
    z = kahl
    while z < hoch - .25:
        g = (z - kahl) / (hoch - kahl)
        l = breit * (1 - g) ** 1.12 * (.62 + .38 * min(g * 6, 1)) * (1 + .13 * math.sin(z * 2.1 + saat)) + .10
        n = int(6 + 2 * r.random()) if fein else 7
        dreh = r.uniform(0, 6.28)
        for k in range(n):
            w = dreh + k * 2 * math.pi / n + r.uniform(-.25, .25)
            hang = -.42 + .80 * g + r.uniform(-.12, .12)
            d = V((math.cos(w), math.sin(w), hang)).normalized()
            seit = V((0, 0, 1)).cross(d).normalized()
            seit = (seit + V((0, 0, r.uniform(-.18, .18)))).normalized()
            n_ = d.cross(seit).normalized()
            if n_.z < 0:
                n_ = -n_
            p = achse(z + r.uniform(-.05, .05))
            orte[r.randrange(len(AESTE))].append((p, d, n_, l * r.uniform(.82, 1.12)))
        z += (.235 if fein else .38) * (1.1 - .45 * g)
    # abgestorbene kurze Äste am kahlen Stamm
    vs, fs = [], []
    for i in range(int(kahl * (5 if fein else 1))):
        zz = r.uniform(.7, kahl + .4)
        w = r.uniform(0, 6.28)
        p = achse(zz)
        d = V((math.cos(w), math.sin(w), r.uniform(-.35, .05))).normalized()
        l = r.uniform(.25, 1.0)
        for j in range(3):
            q0, q1 = p + d * l * j / 3 + V((0, 0, -.05 * j * j * .3)), p + d * l * (j + 1) / 3 + V((0, 0, -.05 * (j + 1) ** 2 * .3))
            a, b = d.cross(V((0, 0, 1))).normalized(), V((0, 0, 1))
            o = len(vs)
            for q, dd in ((q0, .012 * (1 - j / 3)), (q1, .012 * (1 - (j + 1) / 3) + .001)):
                vs.extend([q + a * dd, q + b * dd, q - a * dd, q - b * dd])
            fs.extend([(o + t, o + (t + 1) % 4, o + 4 + (t + 1) % 4, o + 4 + t) for t in range(4)])
    if fs:
        objekt(name + "_dürr", netz(name + "_duerr", vs, np.array(fs), [RINDE]), c)
    for i, l in enumerate(orte):
        if l:
            streuen(f"{name}_a{i}", (AESTE if fein else GROB)[i % (4 if fein else 2)], l, c)
    return c


TANNEN = [tanne("t0", 15.5, .24, 2.3, 2.7, 1), tanne("t1", 12.0, .17, .9, 2.3, 2), tanne("t2", 18.0, .30, 3.6, 3.0, 3), tanne("t3", 4.2, .06, .18, 1.25, 4)]
FERNE = [tanne("f0", 17.0, .24, 1.6, 3.1, 5, False), tanne("f1", 13.0, .18, .7, 2.7, 6, False), tanne("f2", 20.0, .30, 2.6, 3.4, 7, False)]


def wedel(vs, fs, fa, p, richtung, l, r):
    """Farnwedel mit Fiedern und Fiederchen"""
    n = 26
    seit = V((0, 0, 1)).cross(richtung).normalized()
    pts = []
    q, w = V(p), math.radians(r.uniform(62, 78))
    for i in range(n + 1):
        pts.append(q.copy())
        w -= math.radians(r.uniform(3.4, 5.2) * (.6 + 1.1 * i / n))
        q = q + (richtung * math.cos(w) + V((0, 0, math.sin(w)))) * l / n
    ton_ = r.uniform(.8, 1.2)
    for i in range(1, n):
        t = (pts[i + 1] - pts[i - 1]).normalized()
        oben = seit.cross(t).normalized()
        if oben.z < 0:
            oben = -oben
        f = i / n
        b = l * .30 * math.sin(math.pi * min(f * .92 + .07, 1)) ** .72 * (1 - f * .35)
        # Mittelrippe
        o = len(vs)
        d = .004 * (1 - f) + .001
        vs.extend([pts[i] - seit * d, pts[i] + seit * d, pts[i + 1] + seit * d, pts[i + 1] - seit * d])
        fa.extend([(.7, .55, .3)] * 4)
        fs.append((o, o + 1, o + 2, o + 3))
        if f < .10:
            continue
        for s in (-1, 1):
            d = (seit * s + t * .38 - oben * .10).normalized()
            quer = oben.cross(d).normalized()
            m = 11
            for j in range(m):
                g = (j + .5) / m
                br = l / n * .60 * (1 - g) ** .55 + .001
                p0 = pts[i] + d * b * j / m - oben * .10 * b * (j / m) ** 2
                p1 = pts[i] + d * b * (j + .92) / m - oben * .10 * b * ((j + 1) / m) ** 2
                o = len(vs)
                vs.extend([p0 - quer * br * .35, p0.lerp(p1, .55) - quer * br, p1, p0.lerp(p1, .55) + quer * br, p0 + quer * br * .35])
                h = ton_ * (.80 + .35 * g + .15 * r.random())
                fa.extend([(h, h, h * .8)] * 5)
                fs.append((o, o + 1, o + 2, o + 3))
                fs.append((o, o + 3, o + 4, o))
    return


def farn(saat, l):
    r = random.Random(saat)
    vs, fs, fa = [], [], []
    n = r.randint(9, 13)
    for i in range(n):
        w = i * 2 * math.pi / n + r.uniform(-.25, .25)
        d = V((math.cos(w), math.sin(w), 0))
        wedel(vs, fs, fa, d * .02, d, l * r.uniform(.75, 1.1), r)
    fs = [f[:4] if f[3] != f[0] else f[:3] for f in fs]
    me = netz("farn%d" % saat, vs, fs, [FARN], None, False, np.array(fa, np.float32))
    return vorlage("farn%d" % saat, me)


def halme(saat, n, l, breit, stoff_, streu=.05, neig=.5):
    r = random.Random(saat)
    vs, fs, fa = [], [], []
    for i in range(n):
        w = r.uniform(0, 6.28)
        d = V((math.cos(w), math.sin(w), 0))
        p = d * r.uniform(0, streu)
        s = V((-d.y, d.x, 0))
        ln, k = l * r.uniform(.5, 1.1), r.uniform(.1, neig)
        o = len(vs)
        h = r.uniform(.7, 1.3)
        for j in range(5):
            f = j / 4
            q = p + V((0, 0, 1)) * ln * f * (1 - k * f * .5) + d * ln * k * f * f
            b = breit * (1 - f) ** .7
            vs.extend([q - s * b, q + s * b])
            fa.extend([(h * (.55 + .6 * f), h * (.6 + .55 * f), h * .7)] * 2)
        for j in range(4):
            fs.append((o + 2 * j, o + 2 * j + 1, o + 2 * j + 3, o + 2 * j + 2))
    return vorlage("halme%d" % saat, netz("halme%d" % saat, vs, np.array(fs), [stoff_], None, False, np.array(fa, np.float32)))


def beerkraut(saat, blueten=False):
    """Kleiner Strauch mit eiförmigen Blättern, auf Wunsch mit Glockenblüten"""
    r = random.Random(saat)
    vs, fs, mi, fa = [], [], [], []
    for i in range(16):
        w = r.uniform(0, 6.28)
        d = V((math.cos(w) * .5, math.sin(w) * .5, 1)).normalized()
        p = V((math.cos(w), math.sin(w), 0)) * r.uniform(0, .06)
        l = r.uniform(.14, .30)
        for j in range(12):
            f = .15 + .85 * j / 12
            q = p + d * l * f + V((math.cos(w), math.sin(w), 0)) * .08 * f * f
            a = r.uniform(0, 6.28)
            e = V((math.cos(a), math.sin(a), r.uniform(-.1, .5))).normalized()
            s = e.cross(V((0, 0, 1))).normalized()
            g = r.uniform(.016, .026)
            o = len(vs)
            vs.extend([q, q + e * g * .5 + s * g * .36 + V((0, 0, .003)), q + e * g * 1.15, q + e * g * .5 - s * g * .36 + V((0, 0, .003))])
            h = r.uniform(.7, 1.35)
            fa.extend([(h, h, h * .9)] * 4)
            fs.append((o, o + 1, o + 2, o + 3))
            mi.append(0)
        if blueten and i % 2 == 0:
            for j in range(5):
                q = p + d * l * (1.0 + .16 * j) + V((math.cos(w), math.sin(w), 0)) * .08
                for k in range(5):
                    a = k * 1.2566
                    e = V((math.cos(a), math.sin(a), -.55)).normalized()
                    s = e.cross(V((0, 0, 1))).normalized()
                    o = len(vs)
                    vs.extend([q, q + e * .009 + s * .005, q + e * .017, q + e * .009 - s * .005])
                    fa.extend([(1, 1, 1)] * 4)
                    fs.append((o, o + 1, o + 2, o + 3))
                    mi.append(1)
    return vorlage("beere%d" % saat, netz("beere%d" % saat, vs, np.array(fs), [BEERE, BLUETE], mi, False, np.array(fa, np.float32)))


def moospolster(saat):
    """Rundes Polster aus vielen Trieben, etwa 1 breit"""
    r = random.Random(saat)
    vs, fs, fa = [], [], []
    for i in range(170 if not SCHNELL else 90):
        w, q = r.uniform(0, 6.28), math.sqrt(r.random()) * .5
        p = V((math.cos(w) * q, math.sin(w) * q, .30 * math.sqrt(max(1 - (q / .52) ** 2, 0)) - .10))
        n = V((p.x * 1.1, p.y * 1.1, .55)).normalized()
        l = r.uniform(.07, .13)
        a = n.cross(V((1, .2, 0))).normalized()
        b = n.cross(a)
        h = r.uniform(.65, 1.3)
        for k in range(6):                                    # Triebe wie kleine Sterne
            ww_ = k * 1.0472 + i
            e = (a * math.cos(ww_) + b * math.sin(ww_)) * .55 + n
            o = len(vs)
            s = n.cross(e).normalized() * l * .16
            vs.extend([p - s, p + s, p + e.normalized() * l])
            fa.extend([(h * .45, h * .5, h * .4)] * 2 + [(h * 1.15, h * 1.15, h)])
            fs.append((o, o + 1, o + 2))
    return vorlage("moos%d" % saat, netz("moos%d" % saat, vs, np.array(fs), [MOOS], None, False, np.array(fa, np.float32)))


def streu_haufen(saat, art):
    """Nadeln, Zweiglein und Blättchen am Boden, 1 x 1 groß"""
    r = random.Random(saat)
    vs, fs = [], []
    for i in range(300 if art == 0 else 26):
        p = V((r.uniform(-.5, .5), r.uniform(-.5, .5), r.uniform(0, .02)))
        w = r.uniform(0, 6.28)
        d = V((math.cos(w), math.sin(w), r.uniform(-.1, .2))).normalized()
        s = V((-d.y, d.x, 0))
        l, b = (r.uniform(.05, .09), .0035) if art == 0 else (r.uniform(.25, .7), r.uniform(.006, .013))
        o = len(vs)
        up = V((0, 0, b))
        vs.extend([p - s * b, p + up, p + s * b, p + d * l - s * b * .6, p + d * l + up * .6, p + d * l + s * b * .6])
        fs.extend([(o, o + 1, o + 4, o + 3), (o + 1, o + 2, o + 5, o + 4)])
    return vorlage("streu%d" % saat, netz("streu%d" % saat, vs, np.array(fs), [STREU if art == 0 else RINDE]))


def steinnetz(saat, fein=4):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=fein, radius=1)
    o = V((saat * 3.7, saat * 1.3, saat))
    m = V((1, .82 + .3 * noise.noise(o), .62))
    for v in bm.verts:
        p = v.co.copy()
        d = 1 + .34 * noise.noise(p * .9 + o) + .16 * noise.noise(p * 2.1 + o) + .05 * noise.noise(p * 5.0 + o) + .02 * noise.noise(p * 11 + o)
        # ein paar Bruchflächen
        for k in range(4):
            n = V((noise.noise((k, saat, 1)), noise.noise((k, saat, 5)), noise.noise((k, saat, 9)))).normalized()
            t = p.dot(n) * d
            if t > .78:
                d *= .78 / t * .92 + .08
        v.co = V((p.x * m.x, p.y * m.y, p.z * m.z)) * d
    me = bpy.data.meshes.new("stein%d" % saat)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(STEIN)
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    return me


FARNE = [farn(i, l) for i, l in enumerate((.62, .74, .50))]
GRASER = [halme(20 + i, 46, l, .0030, GRAS) for i, l in enumerate((.26, .40))]
BEEREN = [beerkraut(30), beerkraut(31), beerkraut(32, True)]
POLSTER = [moospolster(40 + i) for i in range(3)]
STREUE = [streu_haufen(50, 0), streu_haufen(51, 1)]
STEINE = [steinnetz(60 + i, 4 if SCHNELL else 5) for i in range(5)]

# ------------------------------------------------------------------ Sitzstamm (liegt entlang x, Mitte bei y -0.02)
SITZ_R = .235
vs, fs, mi = [], [], []
seg, st = 72, 150
for i in range(st + 1):
    f = i / st
    x = -1.55 + 3.35 * f
    for k in range(seg):
        w = k * 2 * math.pi / seg
        q = V((x * 1.1, math.cos(w), math.sin(w)))
        rr_ = SITZ_R * (1 + .05 * math.sin(f * 5)) + .012 * noise.noise(q * 2.0) + .010 * abs(noise.noise(V((x * 2.2, math.cos(w) * 7, math.sin(w) * 7))))
        if math.sin(w) > .80:                                  # oben blank gesessen
            rr_ -= .010 * (math.sin(w) - .80) / .2 * math.exp(-(x / .5) ** 2)
        vs.append((x + (.03 * noise.noise(V((9, math.cos(w) * 2, math.sin(w) * 2))) if i in (0, st) else 0), -.03 + math.cos(w) * rr_, .215 + math.sin(w) * rr_))
for i in range(st):
    for k in range(seg):
        fs.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
        mi.append(0)
for i, um in ((0, 1), (st, 0)):
    c = len(vs)
    p = [V(v) for v in vs[i * seg:(i + 1) * seg]]
    vs.append(sum(p, V()) / seg)
    for k in range(seg):
        a, b = i * seg + k, i * seg + (k + 1) % seg
        fs.append((c, b, a) if um else (c, a, b))
        mi.append(1)
sitz = objekt("sitz", netz("sitz", vs, fs, [STAMMHOLZ, SCHNITT], mi, True), S["vorn"])

# ------------------------------------------------------------------ Steine
def stein(x, y, g, tief=.30, samml="boden", dreh=None):
    o = objekt("stein", STEINE[rnd.randrange(len(STEINE))], S["vorn" if g >= .11 else samml])
    o.location = (x, y, h1(x, y) + g * (.62 - 2 * tief) * .5)
    o.rotation_euler = (rnd.uniform(-.25, .25), rnd.uniform(-.25, .25), rnd.uniform(0, 6.28) if dreh is None else dreh)
    o.scale = (g, g * rnd.uniform(.75, 1.1), g * rnd.uniform(.7, 1.05))
    return o


belegt = [(0, 0, 1.35)]
feste = [(-1.55, 2.55, .42), (1.75, 2.75, .34), (2.35, 3.35, .52), (-.55, 4.05, .36), (.65, 4.75, .30), (3.2, 5.2, .40), (-2.7, 3.4, .60), (-1.1, 5.7, .55), (1.4, 6.1, .70), (4.6, 4.2, .46), (-4.4, 4.0, .5), (-3.4, 1.0, .75), (2.9, -1.6, .55), (-1.9, -2.6, .62)]
for x, y, g in feste:
    stein(x, y, g)
    belegt.append((x, y, g * .9))
for i in range(260):                                           # Bachbett und Ufer
    x = rnd.uniform(-13, 13)
    d = rnd.gauss(0, .75)
    y = float(bach_y(x) + d * bach_b(x))
    g = .035 + .16 * rnd.random() ** 3
    if math.hypot(x, y) > 13 or math.hypot(x, y) < 1.6:
        continue
    stein(x, y, g, .25)

# ------------------------------------------------------------------ Bäume
plaetze = []


def baum(x, y, art, g=1.0, liste=None, ebene=None):
    r = math.hypot(x, y)
    ebene = ebene or ("mitte" if r < 14 else "fern")
    e = bpy.data.objects.new("baum", None)
    e.instance_type = "COLLECTION"
    e.instance_collection = art
    e.location = (x, y, h1(x, y) - .05)
    e.rotation_euler = (rnd.uniform(-.03, .03), rnd.uniform(-.03, .03), rnd.uniform(0, 6.28))
    e.scale = (g, g, g * rnd.uniform(.92, 1.08))
    S[ebene].objects.link(e)
    plaetze.append((x, y))
    belegt.append((x, y, .45))


# bewusst gesetzte nahe Bäume rahmen den Blick
for x, y, a, g in ((-6.3, 8.4, 2, 1.0), (4.4, 7.4, 0, 1.05), (-5.2, 2.6, 0, .95), (5.7, 2.2, 2, .95), (-4.4, -3.3, 1, 1.0), (3.9, -4.6, 0, 1.0), (.4, -6.0, 2, .9), (1.2, 11.7, 1, .9), (1.9, 9.8, 3, 1.0), (-6.4, 5.4, 3, 1.1), (6.6, 5.6, 3, .9), (2.9, 7.0, 3, .55), (-2.6, -4.7, 3, .8), (7.8, -.7, 1, .9), (-7.9, .1, 2, 1.0)):
    baum(x, y, TANNEN[a], g)
versuche = 0
while len(plaetze) < (300 if SCHNELL else 500) and versuche < 20000:
    versuche += 1
    r = 7.5 + 40 * rnd.random() ** .75
    w = rnd.uniform(0, 6.283)
    x, y = r * math.cos(w), r * math.sin(w)
    if abs(y - float(bach_y(x))) < float(bach_b(x)) + 1.0:
        continue
    a_ = math.atan2(x, y)
    sicht = abs(a_ + .43) < .20 and r < 21 and rnd.random() < .8 or abs(a_ + .05) < .09 and r < 27 or r < 12 and y > 0 and rnd.random() < .5             # Schneise geradeaus, dort scheint die Sonne herein
    if sicht or any((x - a) ** 2 + (y - b) ** 2 < (1.75 + r * .012) ** 2 for a, b in plaetze):
        continue
    if r < 20:
        baum(x, y, TANNEN[rnd.choice((0, 0, 1, 1, 2, 3, 3))], rnd.uniform(.75, 1.12))
    else:
        baum(x, y, FERNE[rnd.randrange(3)], rnd.uniform(.75, 1.15))
print("Bäume", len(plaetze), flush=True)

# umgestürzter, bemooster Stamm am anderen Ufer
me, _ = stamm(6.5, .23, 28, 60, False, .1, 77, 0)
umgest = objekt("umgestuerzt", me, S["vorn"])
umgest.location = (-3.9, 7.1, h1(-3.9, 7.1) + .18)
umgest.rotation_euler = (0, math.radians(92), math.radians(14))


# ------------------------------------------------------------------ Bodenbewuchs
def frei(x, y, platz=.2):
    return all((x - a) ** 2 + (y - b) ** 2 > (r + platz) ** 2 for a, b, r in belegt)


def am_wasser(x, y):
    return abs(y - float(bach_y(x))) / float(bach_b(x))


def moosig(x, y):
    """Wie im Bodenstoff: wo Moos wächst"""
    return noise.fractal((x * .75, y * .75, 0), .6, 2.0, 4)


def saeen(n, rmin, rmax, bed, mass_, potenz=.5):
    l = []
    for _ in range(n):
        r = rmin + (rmax - rmin) * rnd.random() ** potenz
        w = rnd.uniform(0, 6.283)
        x, y = r * math.cos(w), r * math.sin(w)
        if bed(x, y, r):
            nn = normale(x, y)
            l.append((V((x, y, h1(x, y))), V((rnd.uniform(-1, 1), rnd.uniform(-1, 1), .001)), nn.lerp(V((0, 0, 1)), .5), mass_(r)))
    return l


teil = lambda l, n: [l[i::n] for i in range(n)]
D = .35 if SCHNELL else 1.0
moos = saeen(int(26000 * D), .25, 9.0, lambda x, y, r: am_wasser(x, y) > 1.06 and moosig(x, y) > -.18 and not (abs(x) < 1.7 and abs(y + .03) < .2), lambda r: rnd.uniform(.05, .15) * (1 + r * .10), .60)
for i, l in enumerate(teil(moos, 3)):
    streuen("moos_%d" % i, POLSTER[i], l, S["boden"])
streu1 = saeen(int(2600 * D), .3, 9, lambda x, y, r: am_wasser(x, y) > 1.1, lambda r: rnd.uniform(.22, .40), .6)
streuen("nadelstreu", STREUE[0], streu1, S["boden"])
streuen("zweige", STREUE[1], saeen(int(260 * D), .4, 9, lambda x, y, r: am_wasser(x, y) > 1.1, lambda r: rnd.uniform(.25, .5), .6), S["boden"])
# Moos auf Sitzstamm, umgestürztem Stamm und Steinen
sitzmoos = []
for _ in range(int(2600 * D)):
    x, w = rnd.uniform(-1.5, 1.75), rnd.uniform(-.7, 3.6)
    if noise.noise((x * 1.6, w * .9, 4)) + .28 * abs(x) < .06 or abs(x) < .48 and .9 < w < 2.3:
        continue
    n = V((0, math.cos(w), math.sin(w)))
    sitzmoos.append((V((x, -.03, .215)) + n * SITZ_R * 1.01, V((1, rnd.random(), .1)), n, rnd.uniform(.03, .075)))
streuen("sitzmoos", POLSTER[0], sitzmoos, S["vorn"])
um = []
M = umgest.matrix_basis
for _ in range(int(1500 * D)):
    z, w = rnd.uniform(.1, 6.0), rnd.uniform(0, 6.28)
    n = (M.to_3x3() @ V((math.cos(w), math.sin(w), 0))).normalized()
    if n.z < .05 or noise.noise((z * 1.2, w, 8)) < -.12:
        continue
    um.append((M @ V((math.cos(w) * .225 * (1 - z / 7.5) ** .85, math.sin(w) * .225 * (1 - z / 7.5) ** .85, z)), V((rnd.random(), 1, .2)), n, rnd.uniform(.05, .11)))
streuen("stammmoos", POLSTER[1], um, S["vorn"])

land = lambda x, y, r: am_wasser(x, y) > 1.25 and frei(x, y, .12)
farnorte = saeen(int(330 * max(D, .7)), 1.7, 14, lambda x, y, r: land(x, y, r) and not (abs(math.atan2(x, y)) < .5 and r < 3.2) and noise.noise((x * .35, y * .35, 2)) > -.15, lambda r: rnd.uniform(.75, 1.35), .75)
farnorte += [(V((x, y, h1(x, y))), V((1, .3, 0)), V((0, 0, 1)), g) for x, y, g in ((-2.2, .5, 1.1), (2.3, .4, 1.2), (-1.5, 1.75, .8), (2.7, 1.9, 1.0), (-2.4, -1.2, 1.2), (1.9, -1.3, 1.1), (0.2, -1.9, 1.15), (-.9, -1.4, .85), (3.4, .9, 1.25), (-3.6, 2.4, 1.2))]
nah = lambda l: [o for o in l if math.hypot(o[0].x, o[0].y) < 6.2]
weit = lambda l: [o for o in l if math.hypot(o[0].x, o[0].y) >= 6.2]
for name, vorl, l in (("farn", FARNE, farnorte),
                      ("gras", GRASER, saeen(int(1300 * D), .8, 13, lambda x, y, r: am_wasser(x, y) > 1.08 and frei(x, y, .02) and noise.noise((x * .5, y * .5, 11)) > .02, lambda r: rnd.uniform(.6, 1.15), .7)),
                      ("beere", BEEREN, saeen(int(900 * D), 1.2, 14, lambda x, y, r: land(x, y, r) and noise.noise((x * .4, y * .4, 17)) > .08, lambda r: rnd.uniform(.7, 1.3), .7))):
    for i, k in enumerate(teil(nah(l), len(vorl))):
        if k:
            streuen(f"{name}n{i}", vorl[i], k, S["kraut"])
    for i, k in enumerate(teil(weit(l), len(vorl))):
        if k:
            streuen(f"{name}w{i}", vorl[i], k, S["mitte"])


# Pilze am Stamm: roter Hut mit Tupfen, und kleine braune
def pilz(x, y, g, rot, z=None):
    from mathutils import Euler
    vs, fs, mi = [], [], []
    prof = [(.16, 0), (.13, .3), (.11, .75), (.12, .82)]
    hut = [(.12, .80), (.42, .74), (.50, .80), (.47, .93), (.34, 1.05), (.17, 1.12), (0.001, 1.14)]
    for p, m in ((prof, 0), (hut, 1)):
        o = len(vs)
        for r_, h in p:
            for k in range(24):
                w = k * math.pi / 12
                vs.append((r_ * math.cos(w), r_ * math.sin(w), h))
        for i in range(len(p) - 1):
            for k in range(24):
                fs.append((o + i * 24 + k, o + i * 24 + (k + 1) % 24, o + (i + 1) * 24 + (k + 1) % 24, o + (i + 1) * 24 + k))
                mi.append(m if not (m == 1 and i < 1) else 0)
    if rot:
        for _ in range(26):
            w, q = rnd.uniform(0, 6.28), rnd.uniform(0, .46)
            hz = np.interp(q, [0, .17, .34, .47, .5], [1.14, 1.12, 1.05, .93, .8])
            o = len(vs)
            c = V((q * math.cos(w), q * math.sin(w), hz))
            s = rnd.uniform(.018, .042)
            vs.append(c + V((0, 0, s * .8)))
            for k in range(6):
                vs.append(c + V((math.cos(k * 1.047) * s, math.sin(k * 1.047) * s, -.5 * s * (q / .3))))
            fs.extend([(o, o + 1 + k, o + 1 + (k + 1) % 6) for k in range(6)])
            mi.extend([0] * 6)
    ob = objekt("pilz", netz("pilz", vs, fs, [PILZW, PILZR if rot else PILZB], mi, True), S["kraut"])
    ob.location = (x, y, (h1(x, y) if z is None else z) - .01)
    ob.scale = (g, g, g * rnd.uniform(.8, 1.2))
    ob.rotation_euler = Euler((rnd.uniform(-.15, .15), rnd.uniform(-.15, .15), rnd.uniform(0, 6)))


einfach = lambda f, ra: (lambda N, L: (lambda p: p.outputs[0])(N("BsdfPrincipled", i_Base_Color=(*f, 1), i_Roughness=ra, i_Subsurface_Weight=.15)))
PILZW, PILZR, PILZB = stoff("pilzw", einfach((.62, .56, .44), .7)), stoff("pilzr", einfach((.52, .030, .012), .28)), stoff("pilzb", einfach((.30, .16, .065), .5))
for x, y, g, rot in ((-1.12, .48, .115, True), (-1.27, .60, .075, True), (-.98, .62, .055, True), (1.32, .55, .05, False), (1.40, .62, .035, False), (1.26, .66, .042, False), (1.47, .50, .03, False), (-2.6, 1.6, .10, True), (2.0, 1.55, .06, False), (2.08, 1.62, .045, False)):
    pilz(x, y, g, rot)

# ------------------------------------------------------------------ Licht: früher Morgen, Sonne steht tief geradeaus leicht links über dem Bach
SONNE = V((-.33, .70, .62)).normalized()
sl = bpy.data.lights.new("sonne", "SUN")
sl.energy, sl.angle, sl.color = 16.0, math.radians(1.6), (1.0, .80, .55)
so = objekt("sonne", None, S["immer"]) if False else bpy.data.objects.new("sonne", sl)
S["immer"].objects.link(so)
so.rotation_euler = (-SONNE).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
nt = w.node_tree
nt.nodes.clear()
tc, sx = nt.nodes.new("ShaderNodeTexCoord"), nt.nodes.new("ShaderNodeSeparateXYZ")
ra = nt.nodes.new("ShaderNodeValToRGB")
e = ra.color_ramp.elements
e[0].color, e[0].position = (1.15, .95, .72, 1), .0
e[1].color, e[1].position = (.30, .50, .92, 1), .75
m_ = e.new(.25)
m_.color = (.80, .88, 1.02, 1)
bg = nt.nodes.new("ShaderNodeBackground")
bg.inputs[1].default_value = 2.6
wo = nt.nodes.new("ShaderNodeOutputWorld")
nt.links.new(tc.outputs["Generated"], sx.inputs[0])
nt.links.new(sx.outputs[2], ra.inputs[0])
nt.links.new(ra.outputs[0], bg.inputs[0])
nt.links.new(bg.outputs[0], wo.inputs[0])

sc.cycles.max_bounces, sc.cycles.diffuse_bounces, sc.cycles.glossy_bounces, sc.cycles.transmission_bounces = 5, 3, 1, 3
sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False
sc.cycles.sample_clamp_indirect = 4
sc.cycles.use_denoising = True
sc.cycles.adaptive_threshold = .04
sc.cycles.adaptive_min_samples = 12
sc.view_settings.view_transform = "Standard"
cam = bpy.data.cameras.new("k")
ko = bpy.data.objects.new("k", cam)
sc.collection.objects.link(ko)
sc.camera = ko
ko.location = AUGE
cam.clip_start, cam.clip_end = .02, 400
sc.render.resolution_percentage = 100

if MODUS == "vorschau":
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = 1.7
    # Wasser nur zum Prüfen
    wv = objekt("wasser", netz("wasser", [(-14, 1, -.17), (14, 1, -.17), (14, 9, -.17), (-14, 9, -.17)], [(0, 1, 2, 3)], [stoff("wasser", lambda N, L: N("BsdfGlass", i_1=.05, i_2=1.33, i_0=(.75, .85, .75, 1)).outputs[0])]))
    sc.render.resolution_x, sc.render.resolution_y = 880, 560
    sc.cycles.samples = int(os.environ.get("SPP", 28))
    sc.render.image_settings.file_format = "JPEG"
    ko.rotation_mode = "XYZ"
    nur = sys.argv[3:]
    for i, (gier, nick, brenn) in enumerate(((0, -4, 17), (0, -38, 17), (75, -8, 17), (-80, -8, 17), (180, 0, 17), (0, 45, 14))):
        if nur and str(i) not in nur:
            continue
        cam.lens = brenn
        ko.rotation_euler = (math.radians(90 + nick), 0, math.radians(gier))
        sc.render.filepath = os.path.join(AUS, f"w{i}.jpg")
        bpy.ops.render.render(write_still=True)
    sys.exit(0)

# ------------------------------------------------------------------ Schichten rechnen
B_ = [int(x) for x in sys.argv[3].split(",")] if len(sys.argv) > 3 else [4096, 5120, 6144, 6144, 6144]   # Breite, auf Wunsch je Schicht
SPP = int(sys.argv[4]) if len(sys.argv) > 4 else 40
ko.rotation_euler = (math.pi / 2, 0, 0)
cam.type = "PANO"
cam.panorama_type = "EQUIRECTANGULAR"
sc.cycles.samples = SPP
sc.render.image_settings.file_format = "OPEN_EXR"
sc.render.image_settings.color_mode = "RGBA"
sc.render.image_settings.color_depth = "16"
vl = sc.view_layers[0]


def _abstand(N, L):                                            # leuchtet mit der Entfernung zum Auge
    c, e_ = N("CameraData"), N("Emission")
    L(c.outputs["View Distance"], e_.inputs[1])
    return e_.outputs[0]


ABSTAND = stoff("abstand", _abstand)
BT = 6144
# sichtbar, ausgestanzt (steht davor und schneidet aus), Höhen in Grad
SCHICHT = {"fern": (("fern", "boden", "vorn"), (), -24, 90), "mitte": (("mitte",), ("boden", "vorn"), -40, 90), "boden": (("boden",), (), -90, 14), "kraut": (("kraut",), ("boden", "vorn", "mitte"), -84, 20),
           "vorn": (("vorn",), ("boden",), -90, 14)}
STREIFEN = 4
for nr, (name, (sichtbar, stanzen, lo, hi)) in enumerate(SCHICHT.items()):
    B = B_[min(nr, len(B_) - 1)]
    for n, c in S.items():
        lc = vl.layer_collection.children[n]
        lc.holdout = n in stanzen
        lc.indirect_only = n not in sichtbar and n not in stanzen and n != "immer"
    sc.render.film_transparent = name != "fern"
    cam.latitude_min, cam.latitude_max = math.radians(lo), math.radians(hi)
    hoch_ = int(round((hi - lo) / 360 * B))
    datei = os.path.join(AUS, f"{name}_tiefe.exr")
    if not os.path.exists(datei):
        vl.material_override = ABSTAND
        sc.cycles.use_denoising, sc.cycles.samples, sc.render.film_transparent = False, 1, True
        cam.longitude_min, cam.longitude_max = -math.pi, math.pi
        sc.render.resolution_x, sc.render.resolution_y = BT, int(round((hi - lo) / 360 * BT))
        sc.render.filepath = datei
        bpy.ops.render.render(write_still=True)
        vl.material_override = None
        sc.cycles.use_denoising, sc.cycles.samples, sc.render.film_transparent = True, SPP, name != "fern"
    for k in range(STREIFEN):
        datei = os.path.join(AUS, f"{name}_{B}_{k}.exr")
        if os.path.exists(datei):
            continue
        cam.longitude_min = ((k / STREIFEN) - .5) * 2 * math.pi
        cam.longitude_max = (((k + 1) / STREIFEN) - .5) * 2 * math.pi
        sc.render.resolution_x, sc.render.resolution_y = B // STREIFEN, hoch_
        sc.render.filepath = datei + ".teil.exr"
        bpy.ops.render.render(write_still=True)
        os.replace(datei + ".teil.exr", datei)
        print("Schicht", name, k + 1, "von", STREIFEN, flush=True)
print("fertig", flush=True)
