"""Skyline zur blauen Stunde als 360-Grad-Panorama (Skybox).

Aufruf:  python3 stadt.py AUSGABEORDNER [breite] [samples]
Ergebnis: stadt.npy (linear, Fließkomma) und stadt.jpg (kodiert für die App)
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector as V3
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
sky = himmel(B // 2)                   # weich genug, spart viel Speicher; wird am Ende vergrößert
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


def turm_material(name, basis, rauh, metall, zelle_b, zelle_h, anteil, warm, hell, muster="raster"):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    t = mat.node_tree
    t.nodes.clear()
    n = N(t)
    out = n.neu("ShaderNodeOutputMaterial")
    geo = n.neu("ShaderNodeNewGeometry")
    oi = n.neu("ShaderNodeObjectInfo")
    # UV = Abwicklung der Fassade in Metern: So sitzen Fenster auch auf runden und verdrehten Türmen richtig
    tc = n.neu("ShaderNodeTexCoord")
    sep = n.neu("ShaderNodeSeparateXYZ")
    n.link(tc.outputs["UV"], sep.inputs[0])
    nrm = n.neu("ShaderNodeSeparateXYZ")
    n.link(geo.outputs["Normal"], nrm.inputs[0])
    dach = n.m("GREATER_THAN", n.m("ABSOLUTE", nrm.outputs[2]), .8)
    u = sep.outputs[0]
    fu = n.m("DIVIDE", n.m("ADD", u, 500), zelle_b)
    fv = n.m("DIVIDE", sep.outputs[1], zelle_h)
    cu, cv = n.m("FRACT", fu), n.m("FRACT", fv)
    iu, iv = n.m("FLOOR", fu), n.m("FLOOR", fv)
    l_, r_, u_, o_ = {"raster": (.10, .90, .20, .86), "baender": (.02, .98, .30, .80), "streifen": (.24, .76, .06, .97), "loch": (.28, .72, .26, .74)}[muster]
    ein = n.m("MULTIPLY", n.m("MULTIPLY", n.m("GREATER_THAN", cu, l_), n.m("LESS_THAN", cu, r_)),
              n.m("MULTIPLY", n.m("GREATER_THAN", cv, u_), n.m("LESS_THAN", cv, o_)))
    vec = n.neu("ShaderNodeCombineXYZ")
    n.link(n.m("ADD", iu, n.m("MULTIPLY", oi.outputs["Random"], 977)), vec.inputs[0])
    n.link(iv, vec.inputs[1])
    wn = n.neu("ShaderNodeTexWhiteNoise", noise_dimensions="2D")
    n.link(vec.outputs[0], wn.inputs["Vector"])
    # ganze Stockwerke sind öfter gemeinsam an
    vec2 = n.neu("ShaderNodeCombineXYZ")
    n.link(n.m("ADD", iv, n.m("MULTIPLY", oi.outputs["Random"], 531)), vec2.inputs[0])
    n.link(n.m("FLOOR", n.m("DIVIDE", iu, {"baender": 14, "streifen": 3}.get(muster, 6))), vec2.inputs[1])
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
    # jedes Haus etwas anders gefärbt
    hs = n.neu("ShaderNodeHueSaturation")
    hs.inputs["Color"].default_value = (*basis, 1)
    n.link(n.m("ADD", .46, n.m("MULTIPLY", oi.outputs["Random"], .08)), hs.inputs["Hue"])
    n.link(n.m("ADD", .6, n.m("MULTIPLY", n.m("FRACT", n.m("MULTIPLY", oi.outputs["Random"], 37)), .9)), hs.inputs["Value"])
    n.link(hs.outputs[0], bs.inputs["Base Color"])
    bs.inputs["Metallic"].default_value = metall
    n.link(n.m("ADD", n.m("MULTIPLY", ein, rauh - .55), .55), bs.inputs["Roughness"])
    n.link(mixc.outputs[2], bs.inputs["Emission Color"])
    n.link(kraft, bs.inputs["Emission Strength"])
    dunst(n, bs.outputs[0], out)
    return mat


tuerme = [
    turm_material("Glas_blau", (.05, .075, .10), .10, .55, 1.6, 3.8, .34, .55, 2.0, "baender"),
    turm_material("Glas_dunkel", (.022, .026, .034), .07, .6, 1.5, 3.9, .26, .4, 1.8),
    turm_material("Beton", (.14, .125, .11), .30, .1, 2.6, 3.4, .33, .78, 1.6),
    turm_material("Ziegel", (.12, .055, .04), .40, .0, 2.4, 3.2, .36, .9, 1.4, "loch"),
    turm_material("Hell", (.24, .23, .22), .22, .2, 3.0, 3.6, .30, .6, 1.8, "streifen"),
    turm_material("Kupfer", (.060, .115, .095), .35, .3, 2.2, 3.7, .30, .7, 1.7, "streifen"),
    turm_material("Gold", (.17, .115, .050), .14, .7, 1.8, 4.0, .30, .85, 1.9, "baender"),
    turm_material("Sandstein", (.21, .155, .10), .45, .0, 2.8, 3.5, .34, .92, 1.5, "loch"),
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
neon = [licht_mat("neon%d" % i, f, 4.5) for i, f in enumerate([(1, .10, .45), (.08, .75, 1), (1, .42, .06), (.45, .15, 1), (.15, 1, .55)])]


def koerper(x, y, z0, grund, schnitte, mat, dreh=0.0, deckel=True):
    """Turm aus einem Grundriss (Punktliste) und Schnitten (Höhe, Maß, Verdrehung, Versatz x, Versatz y).
    UV: Abwicklung in Metern. Senkrechte Kanten bleiben hart, weil jede Fassade eigene Ecken hat."""
    k = len(grund)
    seiten = [math.dist(grund[i], grund[(i + 1) % k]) for i in range(k)]
    weg = np.concatenate([[0], np.cumsum(seiten)])
    v, f, uv = [], [], []

    def punkt(p, q):
        h, m, d, ox, oy = q
        a, b = p[0] * m, p[1] * m
        return (a * math.cos(d) - b * math.sin(d) + ox, a * math.sin(d) + b * math.cos(d) + oy, h)

    for q0, q1 in zip(schnitte, schnitte[1:]):
        for i in range(k):
            a, b = grund[i], grund[(i + 1) % k]
            o = len(v)
            v += [punkt(a, q0), punkt(b, q0), punkt(b, q1), punkt(a, q1)]
            f.append((o, o + 1, o + 2, o + 3))
            uv += [(weg[i] + 500, q0[0]), (weg[i + 1] + 500, q0[0]), (weg[i + 1] + 500, q1[0]), (weg[i] + 500, q1[0])]
    if deckel:
        o = len(v)
        v += [punkt(p, schnitte[-1]) for p in grund]
        f.append(tuple(range(o, o + k)))
        uv += [(0, 0)] * k
    me = bpy.data.meshes.new("k")
    me.from_pydata(v, [], f)
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", np.array(uv, np.float32).ravel())
    me.materials.append(mat)
    ob = bpy.data.objects.new("k", me)
    ob.location = (x, y, z0)
    ob.rotation_euler[2] = dreh
    sc.collection.objects.link(ob)
    return ob


def rechteck(b, t):
    return [(-b / 2, -t / 2), (b / 2, -t / 2), (b / 2, t / 2), (-b / 2, t / 2)]


def vieleck(n, r, start=0.0, sy=1.0):
    return [(math.cos(start + i * 2 * math.pi / n) * r, math.sin(start + i * 2 * math.pi / n) * r * sy) for i in range(n)]


def rund(b, t, n=28, e=3.2):
    """Rechteck mit runden Ecken"""
    p = []
    for i in range(n):
        a = i * 2 * math.pi / n
        k = (abs(math.cos(a)) ** e + abs(math.sin(a)) ** e) ** (-1 / e)
        p.append((math.cos(a) * k * b / 2, math.sin(a) * k * t / 2))
    return p


def winkelhaus(b, t):
    return [(-b / 2, -t / 2), (b / 2, -t / 2), (b / 2, -t * .1), (-b * .08, -t * .1), (-b * .08, t / 2), (-b / 2, t / 2)]


def kiste(x, y, b, t, h, z0, mat, dreh=0.0):
    return koerper(x, y, z0, rechteck(b, t), [(0, 1, 0, 0, 0), (h, 1, 0, 0, 0)], mat, dreh)


def spitze(x, y, h, l):
    kiste(x, y, .8, .8, l, h, tuerme[1])
    kiste(x, y, 1.5, 1.5, 1.5, h + l, rot)


def turm(x, y, b, t, h, m, dr, art):
    """Ein Hochhaus in einer von vielen Bauarten"""
    S = lambda *q: [(a, w, d, ox, oy) for a, w, d, ox, oy in q]
    krone = random.choice([krone_w, krone_b, *neon])
    if art == "dreh":                                        # verdreht
        n_ = 26
        koerper(x, y, 0, rund(b, t, 20, 5), S(*[(h * i / n_, 1 - .22 * i / n_, 1.75 * i / n_, 0, 0) for i in range(n_ + 1)]), m, dr)
        spitze(x, y, h, 10)
    elif art == "oval":                                      # rund, zur Mitte dicker
        n_ = 18
        koerper(x, y, 0, vieleck(28, b / 2, 0, t / b), S(*[(h * i / n_, .78 + .30 * math.sin(math.pi * (i / n_) ** .8) * (1 if i < n_ else .2) - .45 * max(0, i / n_ - .75) ** 1.2 * 2, 0, 0, 0) for i in range(n_ + 1)]), m, dr)
    elif art == "stufen":                                    # Art déco mit Rücksprüngen
        z, w = 0, 1.0
        for k in range(5):
            dz = h * (.40, .22, .16, .12, .10)[k]
            koerper(x, y, z, rechteck(b * w, t * w), S((0, 1, 0, 0, 0), (dz, 1, 0, 0, 0)), m, dr)
            z += dz
            if k < 4:
                koerper(x, y, z - 1.4, rechteck(b * w + .8, t * w + .8), S((0, 1, 0, 0, 0), (.9, 1, 0, 0, 0)), krone if k == 3 else krone_w, dr) if random.random() < .5 else None
            w *= .78
        koerper(x, y, z, vieleck(4, b * w * .72, .785), S((0, 1, 0, 0, 0), (h * .16, .02, 0, 0, 0)), tuerme[5], dr)
        spitze(x, y, z + h * .155, 12)
    elif art == "stapel":                                    # verschobene Blöcke
        z = 0
        bl = random.randint(4, 6)
        for k in range(bl):
            dz = h / 5.2 * random.uniform(.7, 1.3)
            ox, oy = random.uniform(-.14, .14) * b, random.uniform(-.14, .14) * t
            koerper(x + ox, y + oy, z, rechteck(b * random.uniform(.72, 1), t * random.uniform(.72, 1)), S((0, 1, 0, 0, 0), (dz - 1.2, 1, 0, 0, 0)), random.choice([m, m, tuerme[1], tuerme[4]]), dr)
            if k < bl - 1:
                koerper(x + ox, y + oy, z + dz - 1.2, rechteck(b * .66, t * .66), S((0, 1, 0, 0, 0), (1.2, 1, 0, 0, 0)), krone_w, dr)
            z += dz
    elif art == "schraeg":                                   # schräges Dach
        ob = koerper(x, y, 0, rechteck(b, t), S((0, 1, 0, 0, 0), (h, 1, 0, 0, 0)), m, dr)
        me = ob.data
        for v in me.vertices:
            if v.co.z > h - .1:
                v.co.z += (v.co.x / b) * h * .30
        for s_ in (-1, 1):
            pass
    elif art == "zwilling":                                  # zwei Türme mit Brücken
        for s_ in (-1, 1):
            ox, oy = math.cos(dr) * s_ * b * .46, math.sin(dr) * s_ * b * .46
            koerper(x + ox, y + oy, 0, rund(b * .46, t * .7, 20, 4), S((0, 1, 0, 0, 0), (h * .86, 1, 0, 0, 0), (h * (1 if s_ > 0 else .94), .72, 0, 0, 0)), m, dr)
            spitze(x + ox, y + oy, h * (1 if s_ > 0 else .94), 9)
        for q in (.42, .70):
            koerper(x, y, h * q, rechteck(b * .60, t * .22), S((0, 1, 0, 0, 0), (5, 1, 0, 0, 0)), tuerme[0], dr)
            koerper(x, y, h * q - .8, rechteck(b * .60, t * .24), S((0, 1, 0, 0, 0), (.8, 1, 0, 0, 0)), krone, dr)
    elif art == "keil":                                      # nach oben schmal
        koerper(x, y, 0, rechteck(b, t), S((0, 1, 0, 0, 0), (h * .30, .92, 0, 0, 0), (h, .34, 0, 0, 0)), m, dr)
        spitze(x, y, h, 16)
    elif art == "sechseck":
        n_ = 7
        for k in range(n_):
            koerper(x, y, h * k / n_, vieleck(6, b * .52 * (1 if k % 2 else .90), .5), S((0, 1, 0, 0, 0), (h / n_ - 1.0, 1, 0, 0, 0)), m, dr)
            koerper(x, y, h * (k + 1) / n_ - 1.0, vieleck(6, b * .56, .5), S((0, 1, 0, 0, 0), (1.0, 1, 0, 0, 0)), tuerme[5] if k % 2 else krone_w, dr)
    elif art == "dreieck":
        koerper(x, y, 0, rund(b, t, 24, 2.2)[:0] or vieleck(3, b * .60, .3), S((0, 1, 0, 0, 0), (h * .8, 1, .12, 0, 0), (h, .82, .16, 0, 0)), m, dr)
        koerper(x, y, h - .8, vieleck(3, b * .52, .46), S((0, 1, 0, 0, 0), (1.4, 1, 0, 0, 0)), krone, dr)
    elif art == "pyramide":
        koerper(x, y, 0, rechteck(b, t), S((0, 1, 0, 0, 0), (h * .82, 1, 0, 0, 0)), m, dr)
        koerper(x, y, h * .82, rechteck(b, t), S((0, 1.03, 0, 0, 0), (1.4, 1.03, 0, 0, 0)), krone, dr)
        koerper(x, y, h * .82 + 1.4, rechteck(b, t), S((0, .98, 0, 0, 0), (h * .20, .03, 0, 0, 0)), tuerme[6], dr)
    elif art == "gabel":                                     # oben offen
        koerper(x, y, 0, rechteck(b, t), S((0, 1, 0, 0, 0), (h * .74, 1, 0, 0, 0)), m, dr)
        for s_ in (-1, 1):
            koerper(x + math.cos(dr) * s_ * b * .34, y + math.sin(dr) * s_ * b * .34, h * .74, rechteck(b * .30, t), S((0, 1, 0, 0, 0), (h * .26, .9, 0, 0, 0)), m, dr)
        koerper(x, y, h * .74, rechteck(b * .4, t * .9), S((0, 1, 0, 0, 0), (1.0, 1, 0, 0, 0)), krone, dr)
    elif art == "rund":
        koerper(x, y, 0, vieleck(30, b * .5), S((0, 1, 0, 0, 0), (h, 1, 0, 0, 0)), m, dr)
        koerper(x, y, h, vieleck(30, b * .5), S((0, .7, 0, 0, 0), (4, .7, 0, 0, 0)), tuerme[1], dr)
        koerper(x, y, h - 2.4, vieleck(30, b * .5), S((0, 1.015, 0, 0, 0), (1.2, 1.015, 0, 0, 0)), krone, dr)
    else:
        koerper(x, y, 0, rund(b, t) if random.random() < .3 else rechteck(b, t), S((0, 1, 0, 0, 0), (h, 1, 0, 0, 0)), m, dr)
        kiste(x, y, b * .4, t * .4, 4, h, tuerme[2], dr)
        if h > 110:
            spitze(x, y, h + 4, 12)
            if random.random() < .5:
                koerper(x, y, h - 2.4, rechteck(b + .6, t + .6), S((0, 1, 0, 0, 0), (1.3, 1, 0, 0, 0)), krone, dr)


# Straßenraster 92 m, leicht gedreht; See im Westen
RASTER, STR = 92.0, 20.0
DREH = math.radians(9)
c, s = math.cos(DREH), math.sin(DREH)


def ufer(y):
    return -1150 + 260 * math.sin(y / 900.0) + 90 * math.sin(y / 260.0)


baum = bpy.data.materials.new("baum")
baum.use_nodes = True
baum.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.018, .040, .016, 1)
baum.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .9

# Die Straßen schwingen: p, q sind Koordinaten auf dem Raster, X, Y im (gedrehten) Gelände
KRUMM = [(74.0, 430.0, 26.0, 175.0), (82.0, 520.0, 22.0, 205.0)]


def gelaende(p, q):
    X, Y = p, q
    for _ in range(12):
        X = p - KRUMM[0][0] * math.sin(Y / KRUMM[0][1]) - KRUMM[0][2] * math.sin(Y / KRUMM[0][3])
        Y = q - KRUMM[1][0] * math.sin(X / KRUMM[1][1]) - KRUMM[1][2] * math.sin(X / KRUMM[1][3])
    return X, Y


def welt(p, q):
    X, Y = gelaende(p, q)
    return X * c - Y * s, X * s + Y * c


def fluss(x):
    """Verlauf des Flusses quer durch die Stadt (y über x)"""
    return 430 + 150 * math.sin(x / 520.0 + .6) + 40 * math.sin(x / 190.0)


PARK = (330.0, -470.0, 200.0, 130.0)                         # Mitte und Halbmesser
ARTEN = ["dreh", "oval", "stufen", "stapel", "schraeg", "zwilling", "keil", "sechseck", "dreieck", "pyramide", "gabel", "rund"]
# Wahrzeichen: von oben gesehen rund ums Büro verteilt, damit aus jedem Fenster etwas anderes steht
WAHRZEICHEN = [("dreh", -560, -40, 46, 46, 262, 0), ("zwilling", -330, 300, 62, 40, 236, 6), ("stufen", -300, -330, 58, 52, 236, 7), ("oval", -110, -560, 52, 46, 250, 0),
               ("sechseck", 170, 330, 48, 48, 205, 4), ("gabel", 470, 190, 56, 40, 262, 1), ("keil", 420, -190, 60, 54, 318, 0), ("stapel", 120, -330, 50, 48, 208, 2),
               ("pyramide", 640, 470, 54, 54, 250, 7), ("dreieck", -760, 260, 58, 58, 214, 5), ("rund", -90, 620, 50, 50, 226, 6), ("schraeg", 700, -120, 56, 46, 236, 4),
               ("stufen", 860, 300, 60, 56, 300, 3), ("dreh", 250, 760, 48, 48, 286, 6), ("oval", 780, -520, 56, 50, 280, 1), ("zwilling", -480, -640, 64, 42, 220, 1)]
frei = [(x, y, max(b, t) * .75 + 14) for _, x, y, b, t, _, _ in WAHRZEICHEN]
for art, x, y, b, t_, h, m in WAHRZEICHEN:
    turm(x, y, b, t_, h, tuerme[m], random.uniform(0, 1.5), art)
frei += [(-905, 90, 60), (560, 40, 26)]
anzahl = 0
for i in range(-26, 27):
    for j in range(-26, 27):
        gx, gy = (i + .5) * RASTER, (j + .5) * RASTER
        x, y = welt(gx, gy)
        d = math.hypot(x, y)
        if d < 95 or d > 2350 or x < ufer(y) + 60:
            continue
        if abs(y - fluss(x)) < 74 or ((x - PARK[0]) / PARK[2]) ** 2 + ((y - PARK[1]) / PARK[3]) ** 2 < 1 or any(math.hypot(x - a, y - b_) < r_ + 24 for a, b_, r_ in frei):
            continue
        x1, y1 = welt(gx, gy + 6)
        ri = math.atan2(y1 - y, x1 - x) - math.pi / 2         # Richtung der Straße hier
        kern = max(math.exp(-((d - 260) / 620) ** 2), .8 * math.exp(-(math.hypot(x - 900, y - 850) / 300) ** 2), .7 * math.exp(-(math.hypot(x - 700, y + 900) / 260) ** 2))
        if random.random() < .07:                             # kleiner Platz mit Bäumen und Laternen
            for q in range(14 if d < 900 else 5):
                a_, r_ = random.uniform(0, 6.283), random.uniform(6, 30)
                g = random.uniform(5, 9)
                koerper(x + math.cos(a_) * r_, y + math.sin(a_) * r_, 1.5, vieleck(7, g * .55), [(0, .3, 0, 0, 0), (g * .35, 1, 0, 0, 0), (g * .75, .85, .4, 0, 0), (g, .2, .8, 0, 0)], baum)
                if q % 3 == 0:
                    kiste(x + math.cos(a_ + .5) * r_, y + math.sin(a_ + .5) * r_, .7, .7, .7, 4.5, krone_w)
            koerper(x, y, .3, vieleck(24, 9), [(0, 1, 0, 0, 0), (.5, .96, 0, 0, 0)], neon[1] if random.random() < .3 else krone_w, 0, False)
            continue
        teile = random.choices([1, 2, 4], [.42 + .3 * kern, .40, .22])[0]
        for k in range(teile):
            nutz = RASTER - STR
            if teile == 1:
                b, t, ox, oy = nutz * random.uniform(.42, .88), nutz * random.uniform(.42, .88), 0, 0
            elif teile == 2:
                b, t = nutz * random.uniform(.34, .46), nutz * random.uniform(.45, .92)
                ox, oy = (k - .5) * nutz * .52, random.uniform(-.05, .05) * nutz
            else:
                b, t = nutz * random.uniform(.30, .44), nutz * random.uniform(.30, .44)
                ox, oy = (k % 2 - .5) * nutz * .52, (k // 2 - .5) * nutz * .52
            h = random.uniform(9, 46) * random.choice([.6, 1, 1, 1.4]) + kern * random.paretovariate(1.9) * 56
            h = min(h, 345)
            if d < 230:
                h = min(h, random.uniform(45, 190))        # Aussicht freihalten
            if x < -100 and abs(y) < 420 and d < 700:
                h = min(h, random.uniform(24, 140))        # Blick Richtung Sonnenuntergang
            px, py = x + ox * math.cos(ri) - oy * math.sin(ri), y + ox * math.sin(ri) + oy * math.cos(ri)
            dr = ri + random.choice([0, 0, 0, random.uniform(-.5, .5)])
            m = random.choices(tuerme, [5, 4, 3, 1, 3, 2, 2, 1] if h > 60 else [1, 1, 3, 5, 2, 1, 1, 5])[0]
            if h > 78 and random.random() < .62:
                turm(px, py, b, t, h, m, dr, random.choice(ARTEN))
            elif h < 40 and random.random() < .4:
                koerper(px, py, 0, winkelhaus(b, t), [(0, 1, 0, 0, 0), (h, 1, 0, 0, 0)], m, dr + random.choice([0, 1.57, 3.14]))
            elif h < 34 and random.random() < .45:           # Satteldach
                ob = koerper(px, py, 0, rechteck(b * .8, t * .8), [(0, 1, 0, 0, 0), (h, 1, 0, 0, 0)], m, dr)
                koerper(px, py, h, rechteck(b * .84, t * .84), [(0, 1, 0, 0, 0), (min(b, t) * .30, .30, 0, 0, 0)], tuerme[random.choice([3, 5])], dr)
            else:
                turm(px, py, b, t, h, m, dr, "schlicht")
            # Dachleben: Tank, Garten mit Lichtern, Landeplatz
            z = random.random()
            if h > 24 and h < 150 and z < .16:
                koerper(px + b * .2, py + t * .15, h + 3, vieleck(12, 2.6), [(0, 1, 0, 0, 0), (4.5, 1, 0, 0, 0), (6.2, .1, 0, 0, 0)], tuerme[3], dr)
            elif h > 24 and h < 130 and z < .26:
                koerper(px, py, h + .2, vieleck(20, min(b, t) * .38), [(0, 1, 0, 0, 0), (.5, .97, 0, 0, 0)], neon[4] if random.random() < .3 else krone_w, dr, False)
            # Leuchtreklame an der Fassade
            if 40 < h < 190 and d < 1200 and random.random() < .13:
                q = random.choice([0, 1, 2, 3]) * math.pi / 2 + dr
                tiefe = (b if abs(math.cos(q - dr)) > .5 else t) / 2 + .5
                breit = (t if abs(math.cos(q - dr)) > .5 else b)
                hoch = random.random() < .55
                bb_, hh_ = (random.uniform(2.5, 4.5), h * random.uniform(.25, .5)) if hoch else (breit * random.uniform(.45, .8), random.uniform(5, 13))
                kiste(px + math.cos(q) * tiefe, py + math.sin(q) * tiefe, .5, bb_, hh_, max(6, h * random.uniform(.35, .6) if hoch else h - hh_ - 3), random.choice(neon), q)
            anzahl += 1
# Fernsehturm
FX, FY = 560, 40
koerper(FX, FY, 0, vieleck(16, 9), [(0, 1.3, 0, 0, 0), (30, .7, 0, 0, 0), (225, .42, 0, 0, 0)], tuerme[4])
koerper(FX, FY, 222, vieleck(26, 17), [(0, .35, 0, 0, 0), (6, 1, 0, 0, 0), (11, 1, 0, 0, 0), (18, .5, 0, 0, 0)], tuerme[0])
koerper(FX, FY, 229.5, vieleck(26, 17.4), [(0, 1, 0, 0, 0), (1.3, 1, 0, 0, 0)], neon[1], 0, False)
koerper(FX, FY, 238, vieleck(10, 2.2), [(0, 1, 0, 0, 0), (62, .25, 0, 0, 0)], tuerme[4])
kiste(FX, FY, 1.6, 1.6, 1.6, 300, rot)
# Riesenrad am See
RX, RY, RR = -905, 90, 52
for i in range(48):
    a0, a1 = i * math.pi / 24, (i + 1) * math.pi / 24
    for rr, mm in ((RR, neon[0] if i % 4 < 2 else neon[1]), (RR * .55, krone_w)):
        p0, p1 = (math.cos(a0) * rr, math.sin(a0) * rr), (math.cos(a1) * rr, math.sin(a1) * rr)
        L = math.dist(p0, p1)
        ob = kiste(RX, RY + (p0[0] + p1[0]) / 2, 1.1, L, 1.1, RR + 8 + (p0[1] + p1[1]) / 2, mm)
        ob.rotation_euler[0] = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    if i % 4 == 0:
        ob = kiste(RX, RY, .5, RR, .5, RR + 8, krone_b)
        for v in ob.data.vertices:
            v.co.y += RR / 2
        ob.rotation_euler[0] = a0
        kiste(RX, RY + math.cos(a0) * RR, 3.4, 3.4, 3.6, RR + 5 + math.sin(a0) * RR, krone_w)
for s_ in (-1, 1):
    ob = kiste(RX + 4, RY + s_ * 18, 2, 2, RR + 12, 0, tuerme[4])
    ob.rotation_euler[0] = s_ * .30
# Baukräne
for x, y, h, dr in ((-190, 190, 128, .7), (300, -60, 118, 2.4), (-420, -140, 104, 4.2), (40, 480, 122, 5.2)):
    kiste(x, y, 2, 2, h, 0, krone_w if False else tuerme[6], dr)
    ob = kiste(x, y, 52, 1.6, 1.8, h, tuerme[6], dr)
    for v in ob.data.vertices:
        v.co.x += 14
    kiste(x + math.cos(dr) * 39, y + math.sin(dr) * 39, 1.2, 1.2, 1.2, h + 2, rot)
    kiste(x, y, 1.2, 1.2, 1.2, h + 9, rot)
# Park: Bäume, Lampen, Teich, Glashaus
for i in range(420):
    a, r_ = random.uniform(0, 6.283), math.sqrt(random.random())
    x, y = PARK[0] + math.cos(a) * r_ * PARK[2], PARK[1] + math.sin(a) * r_ * PARK[3]
    if math.hypot(x - PARK[0] + 40, y - PARK[1]) < 48:
        continue
    g = random.uniform(5, 10)
    koerper(x, y, 2, vieleck(7, g * .55), [(0, .3, 0, 0, 0), (g * .35, 1, 0, 0, 0), (g * .75, .85, .4, 0, 0), (g, .2, .8, 0, 0)], baum)
    if i % 7 == 0:
        kiste(x + 6, y + 3, .7, .7, .7, 4.5, krone_w)
koerper(PARK[0] + 90, PARK[1] + 20, 0, vieleck(26, 24), [(0, 1, 0, 0, 0), (6, .96, 0, 0, 0), (13, .72, 0, 0, 0), (17, .36, 0, 0, 0), (18, .04, 0, 0, 0)], tuerme[6])
# Stadion mit hellem Rund
for rr, z0, z1, mm in ((78, 0, 24, tuerme[4]), (80, 22, 24, krone_w), (60, 18, 19, krone_b)):
    ob = koerper(1010, -260, 0, vieleck(48, rr, 0, .78), [(z0, 1, 0, 0, 0), (z1, 1.04, 0, 0, 0)], mm, .4, False)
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


def welle(k, v):
    a, l, a2, l2 = k
    return n.m("ADD", n.m("MULTIPLY", n.m("SINE", n.m("DIVIDE", v, l)), a), n.m("MULTIPLY", n.m("SINE", n.m("DIVIDE", v, l2)), a2))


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


P_ = n.m("ADD", sep.outputs[0], welle(KRUMM[0], sep.outputs[1]))
Q_ = n.m("ADD", sep.outputs[1], welle(KRUMM[1], sep.outputs[0]))
l1, w1, r1, f1 = strasse(P_, Q_, 3.0)
l2, w2, r2, f2 = strasse(Q_, P_, 71.0)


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

# Fluss, Teich, Brücken
xs = [x for x in range(-1500, 2701, 40)]
v = [(x, fluss(x) - 46, .7) for x in xs] + [(x, fluss(x) + 46, .7) for x in xs]
k = len(xs)
me = bpy.data.meshes.new("fluss")
me.from_pydata(v, [], [(a, a + 1, k + a + 1, k + a) for a in range(k - 1)])
me.materials.append(mat)
sc.collection.objects.link(bpy.data.objects.new("fluss", me))
koerper(PARK[0] - 40, PARK[1], .4, vieleck(30, 44, 0, .8), [(0, 1, 0, 0, 0), (.3, 1, 0, 0, 0)], mat)
for x, schoen in ((-520, True), (-150, False), (210, True), (590, False), (1020, True)):
    y = fluss(x)
    kiste(x, y, 15, 118, 2.2, 9, tuerme[2])
    for s_ in (-1, 1):
        kiste(x + s_ * 7.6, y, .5, 118, .5, 11.6, krone_w)
        if schoen:                                           # Schrägseilbrücke
            kiste(x + s_ * 8.6, y, 1.8, 2.6, 58, 0, tuerme[4])
            for q in range(1, 8):
                for r_ in (-1, 1):
                    a, b = V3((x + s_ * 8.6, y, 57 - q * 2.2)), V3((x + s_ * 7.6, y + r_ * q * 7.6, 11.5))
                    d = b - a
                    ob = kiste(*((a + b) / 2)[:2], .35, .35, d.length, 0, neon[1] if x < 0 else krone_w)
                    for w_ in ob.data.vertices:
                        w_.co.z -= d.length / 2
                    ob.location = (a + b) / 2
                    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()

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
import cv2  # noqa: E402
sky = np.roll(cv2.resize(sky.astype(np.float32), (B, H), interpolation=cv2.INTER_LINEAR), int(B * .25), axis=1)
ganz = sky.copy()
ganz[z0:z1] = a + sky[z0:z1] * (1 - alpha)
ganz[z1:] = np.array([.012, .013, .020], np.float32)
np.save(os.path.join(AUS, "stadt.npy"), ganz.astype(np.float16))
kod = np.clip(ganz, 0, None)
kod = np.clip(kod / (kod + .6), 0, .985) ** (1 / 2.2)
Image.fromarray((kod * 255 + .5).clip(0, 255).astype(np.uint8)).save(os.path.join(AUS, "stadt.jpg"), quality=94, subsampling=0)
print("fertig", flush=True)
