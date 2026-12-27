"""Skyline zur blauen Stunde als 360-Grad-Panorama (Skybox).

Aufruf:  python3 stadt.py AUSGABEORDNER [breite] [samples]
Ergebnis: stadt.npy (linear, Fließkomma) und stadt.jpg (kodiert für die App)
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from PIL import Image

AUS = sys.argv[1]
B = int(sys.argv[2]) if len(sys.argv) > 2 else 8192
SPP = int(sys.argv[3]) if len(sys.argv) > 3 else 48
H = B // 2
LAT_MIN, LAT_MAX = -62.0, 24.0        # nur dieser Streifen enthält Stadt
HOEHE = 165.0                          # Augenhöhe über der Straße
os.makedirs(AUS, exist_ok=True)
random.seed(42)
rng = np.random.default_rng(42)


# --------------------------------------------------------------- Himmel (numpy)
def rauschen(n, beta, seed):
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((n, n)))
    ky, kx = np.fft.fftfreq(n)[:, None], np.fft.rfftfreq(n)[None, :]
    k = np.sqrt(kx * kx + ky * ky)
    k[0, 0] = 1
    a = np.fft.irfft2(f / k ** beta, s=(n, n))
    a -= a.min()
    return (a / a.max()).astype(np.float32)


def holen(tex, u, v):
    n = tex.shape[0]
    x, y = (u % 1.0) * n, (v % 1.0) * n
    x0, y0 = np.floor(x).astype(int) % n, np.floor(y).astype(int) % n
    fx, fy = x - np.floor(x), y - np.floor(y)
    x1, y1 = (x0 + 1) % n, (y0 + 1) % n
    return ((tex[y0, x0] * (1 - fx) + tex[y0, x1] * fx) * (1 - fy)
            + (tex[y1, x0] * (1 - fx) + tex[y1, x1] * fx) * fy)


def stufe(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def himmel(b):
    """Himmel als Equirect in Blenders Weltausrichtung, Zeile 0 = Zenit."""
    h = b // 2
    u = (np.arange(b) + 0.5) / b
    v = (np.arange(h) + 0.5) / h
    phi = -(2 * np.pi * u) + np.pi          # Blender: direction = (sin t cos p, sin t sin p, cos t)
    theta = np.pi * v
    st, ct = np.sin(theta)[:, None], np.cos(theta)[:, None]
    x = (st * np.cos(phi)[None, :]).astype(np.float32)
    y = (st * np.sin(phi)[None, :]).astype(np.float32)
    z = np.broadcast_to(ct, (h, b)).astype(np.float32)
    # Sonne gerade untergegangen, Richtung Westen (-X, leicht +Y)
    s = np.array([-0.93, 0.36], dtype=np.float32)
    horiz = np.sqrt(x * x + y * y) + 1e-6
    nah = (x * s[0] + y * s[1]) / horiz * 0.5 + 0.5      # 1 = Richtung Sonne
    e = np.clip(z, 0, 1)

    def mix(a, b_, t):
        return a[None, None, :] * (1 - t[..., None]) + b_[None, None, :] * t[..., None]

    F = lambda *c: np.array(c, dtype=np.float32)
    n = nah ** 2.2
    grund = mix(F(.060, .075, .150), F(1.00, .36, .105), n)          # Horizont
    mitte = mix(F(.050, .085, .205), F(.52, .235, .230), nah ** 2.0)  # knapp darüber
    oben = mix(F(.017, .040, .120), F(.040, .075, .190), nah)
    zen = F(.007, .016, .055)
    t1, t2, t3 = stufe(0, .13, e), stufe(.07, .42, e), stufe(.3, 1.0, e)
    c = grund * (1 - t1[..., None]) + mitte * t1[..., None]
    c = c * (1 - t2[..., None]) + oben * t2[..., None]
    c = c * (1 - t3[..., None]) + zen[None, None, :] * t3[..., None]
    # Wolkenbänder auf einer Ebene über uns
    n1, n2 = rauschen(1024, 1.75, 1), rauschen(1024, 1.45, 2)
    ez = np.maximum(z, .02) + .05
    px, py = x / ez, y / ez
    w = holen(n1, px * .035 + .1, py * .085 + .3) * .72 + holen(n2, px * .11, py * .24) * .28
    wolke = stufe(.50, .70, w) * stufe(.015, .10, z) * (1 - .55 * stufe(.45, .95, z))
    farbe = mix(F(.050, .060, .110), F(1.05, .40, .23), np.clip(nah ** 2.6 * (1.15 - e * 1.4), 0, 1))
    c = c * (1 - .78 * wolke[..., None]) + farbe * (.78 * wolke[..., None])
    # Sterne
    m = 2600
    sz = rng.uniform(.28, 1, m)
    sp = rng.uniform(0, 2 * np.pi, m)
    rows = (np.arccos(sz) / np.pi * h).astype(int)
    cols = (sp / (2 * np.pi) * b).astype(int)
    hell = rng.pareto(2.4, m) * .10 + .03
    for r_, c_, l in zip(rows, cols, np.minimum(hell, .9)):
        c[r_, c_] += l * (1 - wolke[r_, c_]) * (1 - nah[r_, c_] * .75)
    unter = z < 0
    c[unter] = grund[unter] * .35
    return c


print("Himmel ...", flush=True)
sky = himmel(B)
kl = himmel(1024)

# --------------------------------------------------------------- Szene
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.view_settings.view_transform = "Raw"


def als_bild(name, a):
    h, b = a.shape[:2]
    img = bpy.data.images.new(name, b, h, float_buffer=True, alpha=False)
    img.colorspace_settings.name = "Linear Rec.709"
    p = np.ones((h, b, 4), np.float32)
    p[..., :3] = a[::-1]
    img.pixels.foreach_set(p.ravel())
    img.pack()
    return img


w = bpy.data.worlds.new("W")
sc.world = w
w.use_nodes = True
nt = w.node_tree
nt.nodes.clear()
aus = nt.nodes.new("ShaderNodeOutputWorld")
bg = nt.nodes.new("ShaderNodeBackground")
env = nt.nodes.new("ShaderNodeTexEnvironment")
env.image = als_bild("himmel", kl)
nt.links.new(env.outputs[0], bg.inputs[0])
nt.links.new(bg.outputs[0], aus.inputs[0])


class N:
    """Kleiner Helfer, um Shader-Knoten wie Formeln zu schreiben."""

    def __init__(self, tree):
        self.t = tree

    def neu(self, typ, **kw):
        n = self.t.nodes.new(typ)
        for k, v in kw.items():
            setattr(n, k, v)
        return n

    def m(self, op, *a):
        n = self.neu("ShaderNodeMath", operation=op)
        for i, v in enumerate(a):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                self.t.links.new(v, n.inputs[i])
        return n.outputs[0]

    def link(self, a, b):
        self.t.links.new(a, b)


def dunst(n, shader_out, ausgang, staerke=2600.0):
    """Mischt mit der Entfernung die Horizontfarbe ein."""
    cam = n.neu("ShaderNodeCameraData")
    f = n.m("SUBTRACT", 1.0, n.m("POWER", 2.718, n.m("MULTIPLY", cam.outputs["View Distance"], -1 / staerke)))
    geo = n.neu("ShaderNodeNewGeometry")
    sep = n.neu("ShaderNodeSeparateXYZ")
    n.link(geo.outputs["Position"], sep.inputs[0])
    laenge = n.m("SQRT", n.m("ADD", n.m("MULTIPLY", sep.outputs[0], sep.outputs[0]),
                             n.m("MULTIPLY", sep.outputs[1], sep.outputs[1])))
    nah = n.m("ADD", n.m("MULTIPLY", n.m("DIVIDE", n.m("ADD", n.m("MULTIPLY", sep.outputs[0], -.93),
                                                       n.m("MULTIPLY", sep.outputs[1], .36)), laenge), .5), .5)
    mixc = n.neu("ShaderNodeMix", data_type="RGBA")
    n.link(n.m("POWER", nah, 2.4), mixc.inputs[0])
    mixc.inputs[6].default_value = (.050, .066, .135, 1)
    mixc.inputs[7].default_value = (.62, .235, .105, 1)
    em = n.neu("ShaderNodeEmission")
    n.link(mixc.outputs[2], em.inputs[0])
    ms = n.neu("ShaderNodeMixShader")
    n.link(f, ms.inputs[0])
    n.link(shader_out, ms.inputs[1])
    n.link(em.outputs[0], ms.inputs[2])
    n.link(ms.outputs[0], ausgang.inputs[0])


def turm_material(name, basis, rauh, metall, zelle_b, zelle_h, anteil, warm, hell):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    t = mat.node_tree
    t.nodes.clear()
    n = N(t)
    out = n.neu("ShaderNodeOutputMaterial")
    geo = n.neu("ShaderNodeNewGeometry")
    oi = n.neu("ShaderNodeObjectInfo")
    # lokale Koordinaten in Metern, damit gedrehte Türme gerade Fenster haben
    tc = n.neu("ShaderNodeTexCoord")
    sep = n.neu("ShaderNodeSeparateXYZ")
    n.link(tc.outputs["Object"], sep.inputs[0])
    nrm = n.neu("ShaderNodeSeparateXYZ")
    n.link(tc.outputs["Normal"], nrm.inputs[0])
    seite = n.m("GREATER_THAN", n.m("ABSOLUTE", nrm.outputs[0]), .5)
    dach = n.m("GREATER_THAN", n.m("ABSOLUTE", nrm.outputs[2]), .5)
    u = n.m("ADD", n.m("MULTIPLY", sep.outputs[1], seite),
            n.m("MULTIPLY", sep.outputs[0], n.m("SUBTRACT", 1.0, seite)))
    fu = n.m("DIVIDE", n.m("ADD", u, 500), zelle_b)
    fv = n.m("DIVIDE", sep.outputs[2], zelle_h)
    cu, cv = n.m("FRACT", fu), n.m("FRACT", fv)
    iu, iv = n.m("FLOOR", fu), n.m("FLOOR", fv)
    ein = n.m("MULTIPLY", n.m("MULTIPLY", n.m("GREATER_THAN", cu, .10), n.m("LESS_THAN", cu, .90)),
              n.m("MULTIPLY", n.m("GREATER_THAN", cv, .20), n.m("LESS_THAN", cv, .86)))
    vec = n.neu("ShaderNodeCombineXYZ")
    n.link(n.m("ADD", iu, n.m("MULTIPLY", oi.outputs["Random"], 977)), vec.inputs[0])
    n.link(n.m("ADD", iv, n.m("MULTIPLY", seite, 313)), vec.inputs[1])
    wn = n.neu("ShaderNodeTexWhiteNoise", noise_dimensions="2D")
    n.link(vec.outputs[0], wn.inputs["Vector"])
    # ganze Stockwerke sind öfter gemeinsam an
    vec2 = n.neu("ShaderNodeCombineXYZ")
    n.link(n.m("ADD", iv, n.m("MULTIPLY", oi.outputs["Random"], 531)), vec2.inputs[0])
    n.link(n.m("FLOOR", n.m("DIVIDE", iu, 6)), vec2.inputs[1])
    wn2 = n.neu("ShaderNodeTexWhiteNoise", noise_dimensions="2D")
    n.link(vec2.outputs[0], wn2.inputs["Vector"])
    schwelle = n.m("MULTIPLY", n.m("ADD", n.m("MULTIPLY", wn2.outputs["Value"], 1.6), .02), anteil * .72)
    an = n.m("MULTIPLY", n.m("LESS_THAN", wn.outputs["Value"], schwelle), ein)
    sepc = n.neu("ShaderNodeSeparateColor")
    n.link(wn.outputs["Color"], sepc.inputs[0])
    mixc = n.neu("ShaderNodeMix", data_type="RGBA")
    n.link(n.m("GREATER_THAN", sepc.outputs[1], warm), mixc.inputs[0])
    mixc.inputs[6].default_value = (1.0, .56, .22, 1)
    mixc.inputs[7].default_value = (.72, .88, 1.0, 1)
    kraft = n.m("MULTIPLY", n.m("MULTIPLY", an, n.m("ADD", .25, n.m("MULTIPLY", sepc.outputs[2], hell))),
                n.m("SUBTRACT", 1.0, dach))
    bs = n.neu("ShaderNodeBsdfPrincipled")
    bs.inputs["Base Color"].default_value = (*basis, 1)
    bs.inputs["Metallic"].default_value = metall
    n.link(n.m("ADD", n.m("MULTIPLY", ein, rauh - .55), .55), bs.inputs["Roughness"])
    n.link(mixc.outputs[2], bs.inputs["Emission Color"])
    n.link(kraft, bs.inputs["Emission Strength"])
    dunst(n, bs.outputs[0], out)
    return mat


tuerme = [
    turm_material("Glas_blau", (.05, .075, .10), .10, .55, 1.6, 3.8, .34, .55, 2.0),
    turm_material("Glas_dunkel", (.022, .026, .034), .07, .6, 1.5, 3.9, .26, .4, 1.8),
    turm_material("Beton", (.14, .125, .11), .30, .1, 2.6, 3.4, .33, .78, 1.6),
    turm_material("Ziegel", (.12, .055, .04), .40, .0, 2.4, 3.2, .36, .9, 1.4),
    turm_material("Hell", (.24, .23, .22), .22, .2, 3.0, 3.6, .30, .6, 1.8),
]


def licht_mat(name, farbe, kraft):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    n = N(t)
    o = n.neu("ShaderNodeOutputMaterial")
    e = n.neu("ShaderNodeEmission")
    e.inputs[0].default_value = (*farbe, 1)
    e.inputs[1].default_value = kraft
    dunst(n, e.outputs[0], o, 5000)
    return m


rot = licht_mat("rot", (1, .05, .02), 14)
krone_w = licht_mat("krone_w", (1, .72, .42), 5)
krone_b = licht_mat("krone_b", (.35, .65, 1), 5)


def kiste(x, y, b, t, h, z0, mat, dreh=0.0):
    me = bpy.data.meshes.new("k")
    X, Y = b / 2, t / 2
    v = [(sx * X, sy * Y, z) for z in (0, h) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    f = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)]
    me.from_pydata(v, [], f)
    me.materials.append(mat)
    ob = bpy.data.objects.new("k", me)
    ob.location = (x, y, z0)
    ob.rotation_euler[2] = dreh
    sc.collection.objects.link(ob)
    return ob


# Straßenraster 92 m, leicht gedreht; See im Westen
RASTER, STR = 92.0, 20.0
DREH = math.radians(9)
c, s = math.cos(DREH), math.sin(DREH)


def ufer(y):
    return -1150 + 260 * math.sin(y / 900.0) + 90 * math.sin(y / 260.0)


anzahl = 0
for i in range(-26, 27):
    for j in range(-26, 27):
        gx, gy = (i + .5) * RASTER, (j + .5) * RASTER
        x, y = gx * c - gy * s, gx * s + gy * c
        d = math.hypot(x, y)
        if d < 95 or d > 2350 or x < ufer(y) + 60:
            continue
        kern = math.exp(-((d - 260) / 620) ** 2)
        if random.random() < .10:
            continue
        teile = 1 if random.random() < .45 + .3 * kern else 2
        for k in range(teile):
            nutz = RASTER - STR
            if teile == 1:
                b, t, ox, oy = nutz * random.uniform(.45, .85), nutz * random.uniform(.45, .85), 0, 0
            else:
                b, t = nutz * .44, nutz * random.uniform(.5, .9)
                ox, oy = (k - .5) * nutz * .52, 0
            h = random.uniform(14, 42) + kern * random.paretovariate(2.2) * 62
            h = min(h, 330)
            if d < 230:
                h = min(h, random.uniform(70, 205))        # Aussicht freihalten
            if x < -100 and abs(y) < 420 and d < 700:
                h = min(h, random.uniform(45, 150))        # Blick Richtung Sonnenuntergang
            px, py = x + ox * c - oy * s, y + ox * s + oy * c
            m = random.choices(tuerme, [4, 4, 3, 2, 2] if h > 60 else [1, 1, 3, 4, 3])[0]
            if h > 95 and random.random() < .6:            # abgestufter Turm
                h1 = h * random.uniform(.55, .8)
                kiste(px, py, b, t, h1, 0, m, DREH)
                kiste(px, py, b * .72, t * .72, h - h1, h1, m, DREH)
                bb, tt = b * .72, t * .72
            else:
                kiste(px, py, b, t, h, 0, m, DREH)
                bb, tt = b, t
            kiste(px, py, bb * .4, tt * .4, 4, h, tuerme[2], DREH)
            if h > 120:
                kiste(px, py, .8, .8, 14, h, tuerme[1], DREH)
                kiste(px, py, 1.5, 1.5, 1.5, h + 14, rot)
                if random.random() < .5:
                    kiste(px, py, bb + .6, tt + .6, 1.3, h - 2.2, random.choice([krone_w, krone_b]), DREH)
            anzahl += 1
print("Gebäude:", anzahl, flush=True)

# Boden mit Straßenlicht und Verkehr
me = bpy.data.meshes.new("boden")
R = 9000
me.from_pydata([(-R, -R, 0), (R, -R, 0), (R, R, 0), (-R, R, 0)], [], [(0, 1, 2, 3)])
bo = bpy.data.objects.new("boden", me)
bo.rotation_euler[2] = DREH
sc.collection.objects.link(bo)
mat = bpy.data.materials.new("boden")
mat.use_nodes = True
me.materials.append(mat)
t = mat.node_tree
t.nodes.clear()
n = N(t)
out = n.neu("ShaderNodeOutputMaterial")
tc = n.neu("ShaderNodeTexCoord")
sep = n.neu("ShaderNodeSeparateXYZ")
n.link(tc.outputs["Object"], sep.inputs[0])


def strasse(quer, laengs, salz):
    q = n.m("SUBTRACT", n.m("MULTIPLY", n.m("FRACT", n.m("ADD", n.m("DIVIDE", quer, RASTER), 1000.5)), RASTER), RASTER / 2)
    aq = n.m("ABSOLUTE", q)
    fahr = n.m("LESS_THAN", aq, 7.5)
    schein = n.m("POWER", n.m("MAXIMUM", n.m("SUBTRACT", 1.0, n.m("DIVIDE", aq, 15)), 0.0), 1.6)
    lam = n.m("SUBTRACT", n.m("FRACT", n.m("DIVIDE", laengs, 27.0)), .5)
    lampe = n.m("MULTIPLY", schein, n.m("ADD", .35, n.m("POWER", n.m("SUBTRACT", 1.0, n.m("ABSOLUTE", n.m("MULTIPLY", lam, 2.0))), 3.0)))
    # Autos
    v = n.neu("ShaderNodeCombineXYZ")
    n.link(n.m("FLOOR", n.m("DIVIDE", laengs, 11.0)), v.inputs[0])
    n.link(n.m("ADD", n.m("MULTIPLY", n.m("FLOOR", n.m("ADD", n.m("DIVIDE", quer, RASTER), .5)), 17), salz), v.inputs[1])
    n.link(n.m("FLOOR", n.m("DIVIDE", q, 3.2)), v.inputs[2])
    wn = n.neu("ShaderNodeTexWhiteNoise", noise_dimensions="3D")
    n.link(v.outputs[0], wn.inputs["Vector"])
    im = n.m("MULTIPLY", n.m("LESS_THAN", n.m("ABSOLUTE", n.m("SUBTRACT", n.m("FRACT", n.m("DIVIDE", laengs, 11.0)), .5)), .12),
             n.m("LESS_THAN", n.m("ABSOLUTE", n.m("SUBTRACT", n.m("FRACT", n.m("DIVIDE", q, 3.2)), .5)), .22))
    auto = n.m("MULTIPLY", n.m("MULTIPLY", n.m("LESS_THAN", wn.outputs["Value"], .33), im), n.m("LESS_THAN", aq, 6.4))
    return lampe, n.m("MULTIPLY", auto, n.m("GREATER_THAN", q, 0.0)), n.m("MULTIPLY", auto, n.m("LESS_THAN", q, 0.0)), fahr


l1, w1, r1, f1 = strasse(sep.outputs[0], sep.outputs[1], 3.0)
l2, w2, r2, f2 = strasse(sep.outputs[1], sep.outputs[0], 71.0)


def farbe(f, k):
    v = n.neu("ShaderNodeVectorMath", operation="SCALE")
    v.inputs[0].default_value = f
    n.link(k, v.inputs["Scale"])
    return v.outputs[0]


def plus(a, b):
    v = n.neu("ShaderNodeVectorMath", operation="ADD")
    n.link(a, v.inputs[0])
    n.link(b, v.inputs[1])
    return v.outputs[0]


summe = plus(plus(farbe((1.0, .47, .15), n.m("MULTIPLY", n.m("MAXIMUM", l1, l2), .42)),
                  farbe((1.0, .93, .80), n.m("MULTIPLY", n.m("ADD", w1, w2), 4.0))),
             farbe((1.0, .06, .025), n.m("MULTIPLY", n.m("ADD", r1, r2), 2.6)))
bs = n.neu("ShaderNodeBsdfPrincipled")
bs.inputs["Base Color"].default_value = (.018, .02, .022, 1)
bs.inputs["Roughness"].default_value = .55
em = n.neu("ShaderNodeEmission")
n.link(summe, em.inputs[0])
ad = n.neu("ShaderNodeAddShader")
n.link(bs.outputs[0], ad.inputs[0])
n.link(em.outputs[0], ad.inputs[1])
dunst(n, ad.outputs[0], out)

# See
pts = [(ufer(y), y) for y in range(-8800, 8801, 80)]
v = [(x, y, .6) for x, y in pts] + [(-8900, y, .6) for _, y in pts]
k = len(pts)
f = [(a, a + 1, k + a + 1, k + a) for a in range(k - 1)]
me = bpy.data.meshes.new("see")
me.from_pydata(v, [], f)
se = bpy.data.objects.new("see", me)
sc.collection.objects.link(se)
mat = bpy.data.materials.new("see")
mat.use_nodes = True
me.materials.append(mat)
t = mat.node_tree
t.nodes.clear()
n = N(t)
out = n.neu("ShaderNodeOutputMaterial")
gl = n.neu("ShaderNodeBsdfGlossy")
gl.inputs["Color"].default_value = (.62, .68, .76, 1)
gl.inputs["Roughness"].default_value = .10
geo = n.neu("ShaderNodeNewGeometry")
no = n.neu("ShaderNodeTexNoise")
no.inputs["Scale"].default_value = .06
no.inputs["Detail"].default_value = 5
n.link(geo.outputs["Position"], no.inputs["Vector"])
bu = n.neu("ShaderNodeBump")
bu.inputs["Strength"].default_value = .16
bu.inputs["Distance"].default_value = 2.0
n.link(no.outputs[0], bu.inputs["Height"])
n.link(bu.outputs[0], gl.inputs["Normal"])
dunst(n, gl.outputs[0], out, 6000)

# Berge hinter dem See und ringsum
def berge(radius, hoehe, seed, fb):
    r = np.random.default_rng(seed)
    N_ = 1440
    a = np.linspace(0, 2 * np.pi, N_, endpoint=False)
    p = np.zeros(N_)
    for o in range(2, 160):
        p += np.sin(a * o + r.uniform(0, 7)) * o ** -1.05 * r.uniform(.4, 1)
    p = (p - p.min()) / (p.max() - p.min())
    zz = hoehe * (.28 + .72 * p ** 1.4)
    vs = [(radius * math.cos(q), radius * math.sin(q), 0) for q in a] + \
         [(radius * math.cos(q), radius * math.sin(q), h_) for q, h_ in zip(a, zz)]
    fs = [(i, (i + 1) % N_, N_ + (i + 1) % N_, N_ + i) for i in range(N_)]
    me_ = bpy.data.meshes.new("b")
    me_.from_pydata(vs, [], fs)
    m_ = bpy.data.materials.new("b")
    m_.use_nodes = True
    t_ = m_.node_tree
    t_.nodes.clear()
    n_ = N(t_)
    o_ = n_.neu("ShaderNodeOutputMaterial")
    e_ = n_.neu("ShaderNodeEmission")
    e_.inputs[0].default_value = (*fb, 1)
    dunst(n_, e_.outputs[0], o_, 9000)
    me_.materials.append(m_)
    sc.collection.objects.link(bpy.data.objects.new("b", me_))


berge(8800, 1150, 5, (.030, .035, .070))
berge(7000, 560, 9, (.016, .020, .038))

# --------------------------------------------------------------- Kamera
cam = bpy.data.cameras.new("c")
co = bpy.data.objects.new("c", cam)
sc.collection.objects.link(co)
sc.camera = co
co.location = (0, 0, HOEHE)
co.rotation_euler = (math.pi / 2, 0, 0)
cam.type = "PANO"
cam.panorama_type = "EQUIRECTANGULAR"
cam.latitude_min, cam.latitude_max = math.radians(LAT_MIN), math.radians(LAT_MAX)
cam.clip_end = 30000
z0 = int(round((90 - LAT_MAX) / 180 * H))
z1 = int(round((90 - LAT_MIN) / 180 * H))
sc.cycles.samples = SPP
sc.cycles.adaptive_threshold = .03
sc.cycles.adaptive_min_samples = 6
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.cycles.max_bounces = 3
sc.cycles.sample_clamp_indirect = 4
sc.render.resolution_percentage = 100
sc.render.image_settings.file_format = "OPEN_EXR"
sc.render.image_settings.color_depth = "16"
sc.render.image_settings.color_mode = "RGBA"

# In senkrechten Streifen rechnen: braucht wenig Speicher und lässt sich fortsetzen
STREIFEN, RAND = 8, 16
teile = []
for k in range(STREIFEN):
    b0, b1 = k * B // STREIFEN - RAND, (k + 1) * B // STREIFEN + RAND
    datei = os.path.join(AUS, f"streifen_{B}_{k}.exr")
    if not os.path.exists(datei):
        cam.longitude_min = (b0 / B - .5) * 2 * math.pi
        cam.longitude_max = (b1 / B - .5) * 2 * math.pi
        sc.render.resolution_x, sc.render.resolution_y = b1 - b0, z1 - z0
        sc.render.filepath = datei
        bpy.ops.render.render(write_still=True)
    print("Streifen", k + 1, "von", STREIFEN, flush=True)
    img = bpy.data.images.load(datei)
    img.colorspace_settings.name = "Linear Rec.709"
    a = np.empty((b1 - b0) * (z1 - z0) * 4, np.float32)
    img.pixels.foreach_get(a)
    teile.append(a.reshape(z1 - z0, b1 - b0, 4)[::-1, RAND:-RAND])
    bpy.data.images.remove(img)
a = np.concatenate(teile, axis=1)
alpha = np.clip(a[..., 3:4], 0, 1)
a = a[..., :3]

# Kamera blickt nach +Y in der Bildmitte; unser Himmel nutzt Blenders Weltformel -> Versatz angleichen
# Weltbild: u=0.5 -> phi=0 -> +X. Kamerabild: Mitte = +Y -> phi = pi/2 -> u = 0.25
sky = np.roll(sky, int(B * .25), axis=1)
ganz = sky.copy()
ganz[z0:z1] = a + sky[z0:z1] * (1 - alpha)
ganz[z1:] = np.array([.012, .013, .020], np.float32)
np.save(os.path.join(AUS, "stadt.npy"), ganz.astype(np.float16))
kod = np.clip(ganz, 0, None)
kod = np.clip(kod / (kod + .6), 0, .985) ** (1 / 2.2)
Image.fromarray((kod * 255 + .5).clip(0, 255).astype(np.uint8)).save(os.path.join(AUS, "stadt.jpg"), quality=94, subsampling=0)
print("fertig", flush=True)
