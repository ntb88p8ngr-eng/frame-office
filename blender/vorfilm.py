"""Der Vorfilm im Kino: zwölf Sekunden Knete, auf Zweiern animiert (12 neue Bilder je Sekunde), Ton aus Zahlen.

Aufruf: python3 vorfilm.py AUS_ORDNER [VON BIS]          Einzelbilder (KLEIN=1: 480x270 zur Kontrolle, JEDES=6: nur jedes sechste)
        python3 vorfilm.py AUS_ORDNER fertig ZIEL.webm   Ton erzeugen und alles zusammensetzen (braucht ffmpeg)
"""
import math
import os
import subprocess
import sys
import wave

import numpy as np

AUS = sys.argv[1]
os.makedirs(AUS, exist_ok=True)
FPS, DAUER = 12, 12.0
N = int(FPS * DAUER)
glatt = lambda t: max(0, min(1, t)) ** 2 * (3 - 2 * max(0, min(1, t)))
zw = lambda t, a, b: max(0.0, min(1.0, (t - a) / (b - a)))
SCHRITTE = [.95 + i * .23 for i in range(10)]
HUEPFER = [(5.0, 5.42), (5.48, 5.90), (5.96, 6.38)]
KLAPPE, LICHT_AN = 8.55, .55
TEXT = "FILM AB!"
BUCHSTABEN = [8.85 + i * .13 for i in range(len(TEXT))]

if len(sys.argv) > 2 and sys.argv[2] == "fertig":
    R = 48000
    t = np.arange(int(R * DAUER)) / R
    s = np.zeros((len(t), 2))
    rng = np.random.default_rng(4)

    def dazu(ab, x, links=.7, rechts=.7):
        i = int(ab * R)
        x = x[:max(0, len(s) - i)]
        s[i:i + len(x), 0] += x * links
        s[i:i + len(x), 1] += x * rechts

    def ton(f, l, h=.25, ab=3.0, ober=((1, 1), (3.93, .28), (9.2, .08))):
        q = np.arange(int(R * l)) / R
        return sum(k * np.sin(2 * np.pi * f * m * q) * np.exp(-q * ab * m ** .8) for m, k in ober) * h * np.minimum(1, q * 400)

    def tapp(f, h):
        q = np.arange(int(R * .12)) / R
        return (np.sin(2 * np.pi * (f * q + 60 * np.exp(-q * 60) / 60)) * np.exp(-q * 45) + .25 * np.convolve(rng.normal(size=len(q)), np.ones(24) / 24, "same") * np.exp(-q * 70)) * h

    def huepf(f0, f1, l, h):
        q = np.arange(int(R * l)) / R
        f = f0 + (f1 - f0) * (q / l) ** .7
        return np.sin(2 * np.pi * np.cumsum(f) / R + 1.2 * np.sin(2 * np.pi * 17 * q) * (1 - q / l)) * np.sin(np.pi * np.minimum(1, q / l)) ** .6 * h

    dazu(LICHT_AN, tapp(900, .5))                            # Schalter
    dazu(LICHT_AN + .02, tapp(2100, .22))
    for i, a in enumerate(SCHRITTE):
        dazu(a, tapp(170 if i % 2 else 200, .55), 1.0 - i * .05, .45 + i * .05)
    for a, b in HUEPFER:
        dazu(a, huepf(260, 620, b - a, .16), .4, .9)
        dazu(b, tapp(150, .6), .4, .9)
    dazu(6.45, huepf(330, 900, .38, .17), .9, .5)
    dazu(6.83, tapp(140, .6), .8, .6)
    dazu(7.40, huepf(1500, 260, .42, .13))
    dazu(7.84, tapp(95, 1.0))
    dazu(7.98, tapp(120, .4))
    q = np.arange(int(R * .25)) / R                          # Klappe
    dazu(KLAPPE, rng.normal(size=len(q)) * np.exp(-q * 75) * .7 + np.sin(2 * np.pi * 1150 * q) * np.exp(-q * 60) * .5)
    TON = [523.25, 587.33, 659.25, 783.99, 0, 880.0, 1046.5, 1318.5]
    for a, f in zip(BUCHSTABEN, TON):
        if f:
            dazu(a, ton(f, 1.2, .30))
    for k, f in enumerate((523.25, 659.25, 783.99, 1046.5)):    # Schlussakkord
        dazu(10.05 + k * .03, ton(f, 1.9, .22, 1.8))
    for k, (a, f) in enumerate(((1.0, 261.6), (1.46, 329.6), (1.92, 392.0), (2.38, 329.6), (2.84, 440.0), (3.7, 392.0), (3.93, 523.3), (4.16, 392.0), (4.62, 440.0), (5.0, 349.2), (5.48, 392.0), (5.96, 440.0), (6.9, 392.0), (7.13, 329.6))):
        dazu(a, ton(f, .8, .14, 5.0), .5, .5)                # leises Glockenspiel darunter
        dazu(a, ton(f / 2, .6, .10, 6.0, ((1, 1), (2, .3))), .6, .6)
    halle = np.zeros_like(s)                                # kleiner Raum
    for ms, k in ((23, .20), (37, .15), (53, .11), (79, .08), (113, .05)):
        v = int(R * ms / 1000)
        halle[v:] += s[:-v][:, ::-1] * k
    s = np.tanh((s + halle) * 1.05) * .82
    ein = np.minimum(1, np.minimum(t * 50, (DAUER - t) * 5))[:, None]
    with wave.open(os.path.join(AUS, "ton.wav"), "wb") as w:
        w.setnchannels(2), w.setsampwidth(2), w.setframerate(R)
        w.writeframes((s * ein * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(AUS, "b%04d.png"), "-i", os.path.join(AUS, "ton.wav"), "-vf", "fps=24,format=yuv420p,scale=out_color_matrix=bt709",
                    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-c:v", "libvpx-vp9", "-b:v", "0", "-crf", "28", "-g", "48", "-row-mt", "1", "-c:a", "libopus", "-b:a", "128k", "-shortest", sys.argv[3]], check=True)
    sys.exit(0)

import bpy
from mathutils import Matrix, Vector as V

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
KLEIN, JEDES = os.environ.get("KLEIN") == "1", int(os.environ.get("JEDES", "1"))


def stoff(name, f, rau=.55, knete=.35, leuchten=0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    k, v = m.node_tree.nodes, m.node_tree.links
    b = k["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*f, 1)
    b.inputs["Roughness"].default_value = rau
    if leuchten:
        b.inputs["Emission Color"].default_value = (*f, 1)
        b.inputs["Emission Strength"].default_value = leuchten
    if knete:                                               # Fingerabdrücke: feine, weiche Dellen
        a, h, o, vm = k.new("ShaderNodeTexNoise"), k.new("ShaderNodeBump"), k.new("ShaderNodeTexCoord"), k.new("ShaderNodeVectorMath")
        a.inputs["Scale"].default_value, a.inputs["Detail"].default_value = 42, 1
        h.inputs["Strength"].default_value, h.inputs["Distance"].default_value = knete, .005
        v.new(o.outputs["Object"], vm.inputs[0]), v.new(vm.outputs["Vector"], a.inputs["Vector"])
        v.new(a.outputs["Fac"], h.inputs["Height"]), v.new(h.outputs["Normal"], b.inputs["Normal"])
        NOISE.append(vm)
    return m


NOISE = []


def objekt(name, me, m, eltern=None):
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    if m:
        me.materials.append(m)
    o.parent = eltern
    return o


def leer(name, eltern=None):
    o = bpy.data.objects.new(name, None)
    sc.collection.objects.link(o)
    o.parent = eltern
    return o


def drehteil(name, prof, m, eltern=None, n=40):
    vs, fs = [], []
    for r, z in prof:
        for i in range(n):
            a = i * 2 * math.pi / n
            vs.append((r * math.cos(a), r * math.sin(a), z))
    for j in range(len(prof) - 1):
        for i in range(n):
            fs.append((j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i))
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    o = objekt(name, me, m, eltern)
    s = o.modifiers.new("s", "SUBSURF")
    s.levels = s.render_levels = 1
    return o


def kugel(name, r, m, eltern=None, s=(1, 1, 1)):
    n = 14
    return_ = drehteil(name, [(max(1e-4, math.sin(math.pi * i / n)) * r, -math.cos(math.pi * i / n) * r) for i in range(n + 1)], m, eltern, 28)
    return_.scale = s
    return return_


def rohr(name, dick, m, eltern=None, n=6):
    c = bpy.data.curves.new(name, "CURVE")
    c.dimensions, c.bevel_depth, c.bevel_resolution, c.use_fill_caps = "3D", dick, 5, True
    s = c.splines.new("NURBS")
    s.points.add(n - 1)
    s.use_endpoint_u, s.order_u = True, 3
    return objekt(name, c, m, eltern)


def legen(o, punkte, dick=None):
    for p, q in zip(o.data.splines[0].points, punkte):
        p.co = (*q, 1)
    if dick:
        for p, d in zip(o.data.splines[0].points, dick):
            p.radius = d


class Figur:
    def __init__(self, f, k=1.0):
        self.wurzel = leer("w")
        self.wurzel.scale = (k, k, k)
        self.koerper = leer("k", self.wurzel)
        m, dunkel, weiss, schwarz, gold = stoff("haut", f), stoff("fuss", tuple(c * .55 for c in f)), stoff("weiss", (.86, .85, .81), .25, .05), stoff("pupille", (.012, .012, .014), .12, 0), stoff("gold", (.80, .48, .08), .3, .2)
        drehteil("bauch", [(.001, .032), (.030, .035), (.054, .056), (.061, .088), (.050, .124), (.041, .150), (.044, .176), (.039, .202), (.022, .217), (.001, .221)], m, self.koerper)
        self.augen, self.pupillen = [], []
        for s in (-1, 1):
            a = kugel("auge", .0160, weiss, self.koerper)
            a.location = (.0355, s * .0165, .180)
            p = kugel("pupille", .0078, schwarz, a)
            self.augen.append(a), self.pupillen.append(p)
        self.mund = rohr("mund", .0024, schwarz, self.koerper, 5)
        self.fuehler = rohr("fuehler", .0036, m, self.koerper, 4)
        self.kugel = kugel("kugel", .0140, gold, self.koerper)
        self.arme = [rohr("arm", .0128, m, self.koerper, 4) for _ in (0, 1)]
        self.beine = [rohr("bein", .0135, m, self.wurzel, 3) for _ in (0, 1)]
        self.fuesse = [kugel("fuss", .025, dunkel, self.wurzel, (1.15, .78, .52)) for _ in (0, 1)]

    def pose(self, ort, blick, hoch=0, druck=1.0, neig=0, kipp=0, schritt=None, arme=(0, 0), wink=0, schau=(0, 0), lid=1.0, lach=1.0, wippe=0):
        self.wurzel.location = (*ort, 0)
        self.wurzel.rotation_euler = (0, 0, blick)
        b = 1 / math.sqrt(druck)
        self.koerper.location = (0, 0, hoch)
        self.koerper.scale = (b, b, druck)
        self.koerper.rotation_euler = (kipp, neig, 0)
        for i, s in enumerate((-1, 1)):
            vor, auf = 0, 0
            if schritt is not None:
                q = schritt + (0 if s < 0 else math.pi)
                vor, auf = math.cos(q) * .026, max(0, math.sin(q)) * .022
            f = V((vor + .006, s * .027, .012 + auf + hoch * .86))
            self.fuesse[i].location = f
            self.fuesse[i].rotation_euler = (0, -auf * 9 + min(.9, hoch * 5), 0)
            legen(self.beine[i], [(0, s * .022, .055 * druck + hoch), ((vor + 0) * .5, s * .026, .036 + hoch * .95), (f.x - .006, f.y, f.z + .006)])
            a = arme[i]                                     # 0 hängt, 1 waagerecht, 2 nach oben
            w = -1.15 + a * 1.2
            schwing = wink * math.sin(a * 3) if a > 1.2 else 0
            r1, r2 = .030, .058
            p0 = V((0, s * .046, .118))
            p1 = p0 + V((.008, s * math.cos(w) * r1, math.sin(w) * r1))
            p2 = p1 + V((.012, s * math.cos(w + wink * .6 * s * s) * (r2 - r1), math.sin(w + wink * .6) * (r2 - r1)))
            p3 = p2 + V((.004, s * math.cos(w + wink) * .016, math.sin(w + wink) * .016))
            legen(self.arme[i], [p0, p1, p2, p3], [.95, .95, 1.0, 1.15])
            self.augen[i].scale = (1, 1, max(.12, lid))
            d = V((1, schau[0], schau[1])).normalized()
            self.pupillen[i].location = d * .0098
        z = .1475
        legen(self.mund, [(.0455 - .0035 * abs(t) ** 2, t * .0175, z - .0085 * lach * (1 - t * t) + .001 * lach) for t in (-1, -.5, 0, .5, 1)])
        legen(self.fuehler, [(0, 0, .214), (-.004, .001, .234), (-.004 + wippe * .012, .004, .250), (wippe * .030, .006, .266)])
        self.kugel.location = (wippe * .036, .006, .277)


# ---- Bühne: Hohlkehle, Hügel, Bäume, Häuschen
def flaeche(name, prof, b, m):
    me = bpy.data.meshes.new(name)
    vs = [(x, s * b, z) for x, z in prof for s in (-1, 1)]
    me.from_pydata(vs, [], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(prof) - 1)])
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return objekt(name, me, m)


# Kamera schaut nach -x; die Figuren schauen mit blick=0 nach +x zur Kamera
flaeche("grund", [(1.6, 0), (-.55, 0)] + [(-.55 - .5 * math.sin(a), .5 - .5 * math.cos(a)) for a in [i * math.pi / 24 for i in range(1, 13)]] + [(-1.05, 2.2)], 3.0, stoff("papier", (.80, .33, .10), .85, .12))
gruen = [stoff("g1", (.12, .27, .11), .8), stoff("g2", (.17, .33, .13), .8), stoff("g3", (.09, .22, .12), .8)]
for x, y, r, s, k in ((-.42, -.62, .40, .52, 0), (-.50, .10, .46, .40, 2), (-.40, .72, .38, .55, 1)):
    kugel("huegel", r, gruen[k], None, (1, 1, s)).location = (x, y, -.02)
holz, nadel = stoff("holz", (.20, .10, .05), .8), stoff("nadel", (.04, .19, .12), .7)
for x, y, z, h in ((-.36, -.50, .175, .24), (-.28, -.74, .12, .30), (-.30, .60, .165, .26), (-.42, .86, .16, .20), (-.40, .22, .16, .17)):
    o = drehteil("stamm", [(.012, -.05), (.010, h * .4)], holz)
    o.location = (x, y, z)
    for i in range(3):
        o = drehteil("baum", [(.001, 0), (h * (.31 - i * .075), .004), (h * (.29 - i * .075), .02), (h * .05, h * .40), (.001, h * .43)], nadel)
        o.location = (x, y, z + h * (.26 + .25 * i))
haus = leer("haus")
haus.location, haus.rotation_euler = (-.17, .40, .0), (0, 0, -.35)
me = bpy.data.meshes.new("wand")
me.from_pydata([(-.09, -.11, 0), (.09, -.11, 0), (.09, .11, 0), (-.09, .11, 0), (-.09, -.11, .15), (.09, -.11, .15), (.09, .11, .15), (-.09, .11, .15), (0, -.11, .235), (0, .11, .235)], [], [(0, 1, 5, 8, 4), (2, 3, 7, 9, 6), (1, 2, 6, 5), (3, 0, 4, 7), (4, 8, 9, 7), (5, 6, 9, 8)])
objekt("wand", me, stoff("putz", (.80, .72, .56), .8), haus)
for s in (-1, 1):
    me = bpy.data.meshes.new("dach")
    me.from_pydata([(s * .125, -.145, .118), (s * .125, .145, .118), (0, .145, .245), (0, -.145, .245)], [], [(0, 1, 2, 3)])
    o = objekt("dach", me, stoff("ziegel", (.50, .10, .05), .6), haus)
    o.modifiers.new("d", "SOLIDIFY").thickness = .014
    b_ = o.modifiers.new("b", "BEVEL")
    b_.width, b_.segments = .004, 3


def quader(name, m, gr, ort, eltern=None, rund=.004):
    me = bpy.data.meshes.new(name)
    x, y, z = (g / 2 for g in gr)
    me.from_pydata([(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)], [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    o = objekt(name, me, m, eltern)
    o.location = ort
    if rund:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments = rund, 3
    return o


quader("tuer", stoff("tuer", (.16, .07, .03), .6), (.012, .055, .10), (.091, .045, .05), haus)
fenster = quader("fenster", stoff("fenster", (1.0, .62, .22), .5, 0, 5), (.010, .055, .050), (.091, -.05, .092), haus)
# Klappe
klappe = leer("klappe")
dunkel, hell = stoff("schiefer", (.030, .034, .040), .45, .1), stoff("creme", (.78, .74, .64), .5, .1)
quader("brett", dunkel, (.022, .30, .20), (0, 0, .10), klappe, .006)
for z in (.050, .095, .140):
    quader("linie", hell, (.004, .25, .0035), (.0118, 0, z), klappe, 0)
quader("linie", hell, (.004, .0035, .045), (.0118, .03, .117), klappe, 0)
quader("unten", dunkel, (.024, .30, .032), (0, 0, .216), klappe, .004)
arm = leer("arm", klappe)
arm.location = (0, .145, .236)
quader("oben", dunkel, (.024, .30, .032), (0, -.145, .016), arm, .004)
for k in range(5):
    for z, e in ((.216, klappe), (.016, arm)):
        o = quader("streifen", hell, (.0262, .030, .0325), (0, (.115 - k * .058) if e is klappe else (.115 - k * .058) - .145, z), e, 0)
        me = o.data
        for v in me.vertices:
            v.co.y += (.012 if v.co.z > 0 else -.012) * (1 if e is klappe else -1)
# Schrift
buchstaben = []
FARBEN = [(.05, .34, .38), (.80, .52, .10), (.62, .16, .05), (.30, .19, .46), None, (.05, .34, .38), (.80, .52, .10), (.62, .16, .05)]
SCHRIFT = next((p for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",) if os.path.exists(p)), None)
fnt = bpy.data.fonts.load(SCHRIFT) if SCHRIFT else None
y = 0
breiten = {"F": .66, "I": .40, "L": .64, "M": .96, " ": .42, "A": .76, "B": .74, "!": .44}
gesamt = sum(breiten[c] for c in TEXT)
for c, f in zip(TEXT, FARBEN):
    if f:
        k = bpy.data.curves.new("t", "FONT")
        k.body, k.size, k.extrude, k.bevel_depth, k.bevel_resolution, k.align_x = c, .20, .016, .010, 4, "CENTER"
        if fnt:
            k.font = fnt
        o = objekt("t", k, stoff("t" + c, f, .5, .3))
        o["y"] = (y + breiten[c] / 2 - gesamt / 2) * .20
        buchstaben.append(o)
    else:
        buchstaben.append(None)
    y += breiten[c]
TEAL, GELB = Figur((.05, .34, .38)), Figur((.80, .50, .09), .74)
# Licht
sc.world = bpy.data.worlds.new("w")
sc.world.use_nodes = True
WELT = sc.world.node_tree.nodes["Background"]


def lampe(art, ort, ziel, kraft, farbe, gross=.3, winkel=40, weich=.6):
    d = bpy.data.lights.new("l", art)
    d.energy, d.color = kraft, farbe
    if art == "AREA":
        d.size = gross
    else:
        d.spot_size, d.spot_blend, d.shadow_soft_size = math.radians(winkel), weich, gross
    o = bpy.data.objects.new("l", d)
    o.location = ort
    o.rotation_euler = (V(ziel) - V(ort)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(o)
    return d


SPOT = lampe("SPOT", (1.0, -.9, 1.9), (0, 0, .05), 1, (1, .86, .66), .10, 46, .35)
FUELL = lampe("AREA", (1.6, 1.3, 1.2), (0, 0, .1), 1, (1, .80, .62), 1.2)
KANTE = lampe("AREA", (-.7, .9, 1.7), (0, 0, .15), 1, (.45, .62, 1.0), .5)
kam = bpy.data.cameras.new("k")
K = bpy.data.objects.new("k", kam)
sc.collection.objects.link(K)
sc.camera = K
kam.lens, kam.sensor_width = 50, 36
kam.dof.use_dof = True
kam.dof.aperture_fstop = 1.1
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 9
sc.cycles.use_adaptive_sampling = False
sc.cycles.use_denoising = True
sc.cycles.max_bounces, sc.cycles.diffuse_bounces, sc.cycles.glossy_bounces = 2, 1, 1
sc.cycles.denoising_prefilter, sc.cycles.denoising_quality = "FAST", "BALANCED"
sc.render.use_persistent_data = True
sc.render.resolution_x, sc.render.resolution_y = (480, 270) if KLEIN else (1280, 720)
sc.view_settings.exposure = .45
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.render.image_settings.file_format = "PNG"
rng = np.random.default_rng(1)


def feder(t, d=9.0, w=22.0):
    return 0 if t < 0 else 1 - math.exp(-d * t) * math.cos(w * t)


def bild(i):
    t = i / FPS
    an = zw(t, LICHT_AN, LICHT_AN + .10) * (1 - glatt(zw(t, 11.35, 11.9)))
    SPOT.energy, FUELL.energy, KANTE.energy = 60 * an, 9 * an, 14 * an + 2.2 * (1 - glatt(zw(t, 11.5, 12)))
    WELT.inputs[0].default_value = (.30, .40, .75, 1)
    WELT.inputs[1].default_value = .045 + .05 * an
    for a in NOISE:                                         # die Knete „lebt“: Fingerabdrücke wechseln wie beim echten Anfassen
        a.inputs[1].default_value = (0, 0, (i // 2) * .37)
    # Kamera: erst weit, dann langsam heran, für die Schrift wieder etwas zurück
    n = glatt(zw(t, 1.0, 4.6))
    r_ = glatt(zw(t, 7.1, 8.4))
    K.location = (1.95 - .62 * n + .52 * r_, -.10 * (1 - n) + .02, .40 - .06 * n + .06 * r_)
    ziel = V((0, .0 + .05 * r_, .155 - .012 * n + .035 * r_))
    K.rotation_euler = (ziel - K.location).to_track_quat("-Z", "Y").to_euler()
    kam.dof.focus_distance = K.location.x - .02
    # Teal: kommt von links (y < 0) herein
    y0 = -1.0
    g = zw(t, SCHRITTE[0], SCHRITTE[-1] + .12)
    ort = (0.02, y0 + (-.13 - y0) * g)
    phase = (t - SCHRITTE[0]) / .23 * math.pi
    geht = 0 < g < 1
    dreh = math.pi / 2 * (1 - glatt(zw(t, 3.05, 3.40)))
    p = dict(ort=ort, blick=dreh, druck=1, arme=(.15, .15), schau=(0, 0), lid=1, lach=1, wippe=0)
    if geht:
        p.update(schritt=phase, druck=1 + .05 * math.sin(2 * phase), hoch=.006 * abs(math.sin(phase)), kipp=.10 * math.sin(phase), arme=(.25 + .25 * math.sin(phase), .25 - .25 * math.sin(phase)), wippe=.6 * math.sin(2 * phase + 1))
    elif t > 3:
        p["wippe"] = .9 * math.exp(-(t - 3.2) * 2.5) * math.cos((t - 3.2) * 16) if t > 3.2 else .5
    if 3.7 < t < 5.0:                                       # winken
        a = glatt(zw(t, 3.7, 3.95)) * (1 - glatt(zw(t, 4.75, 5.0)))
        p.update(arme=(.15, .15 + 1.75 * a), wink=.75 * math.sin((t - 3.7) * 15) * a, lach=1 + .5 * a, kipp=-.06 * a)
    if 4.95 < t < 6.45:                                     # schaut zum Neuen
        p.update(schau=(.75, .05), blick=.45 * glatt(zw(t, 5.0, 5.35)))
    if 6.40 <= t < 6.95:                                    # erschrickt
        q = zw(t, 6.45, 6.83)
        h = 4 * q * (1 - q) * .085
        p.update(blick=.45, schau=(.75, 0), hoch=h, druck=.80 if t < 6.46 or t > 6.80 else 1.12, arme=(1.5 * min(1, h * 30), 1.5 * min(1, h * 30)), lach=-.6, wippe=-.8 if q < .5 else .8)
    if t >= 6.95:
        p.update(blick=.45 * (1 - glatt(zw(t, 7.0, 7.3))), schau=(.35 * (1 - zw(t, 7.8, 8.0)), .95 * zw(t, 7.25, 7.42) * (1 - zw(t, 7.75, 7.9))))
    # Gelb: hüpft von rechts herein
    q2 = dict(ort=(.03, 1.2), blick=-math.pi / 2, druck=1, arme=(.3, .3), schau=(0, 0), lid=1, lach=1, wippe=0)
    wo = [1.02, .66, .38, .15]
    for k, (a, b) in enumerate(HUEPFER):
        if t >= a:
            s = zw(t, a, b)
            q2["ort"] = (.03, wo[k] + (wo[k + 1] - wo[k]) * s)
            h = 4 * s * (1 - s) * .13
            q2.update(hoch=h, druck=1.13 if .1 < s < .9 else .82, arme=(.3 + h * 9, .3 + h * 9), wippe=(.5 - s) * 2)
    if t >= 6.38:
        e = t - 6.38
        q2.update(ort=(.03, .15), hoch=0, druck=1 - .16 * math.exp(-e * 9) * math.cos(e * 20), arme=(.3, .3), wippe=.9 * math.exp(-e * 3) * math.cos(e * 15))
        q2["blick"] = -math.pi / 2 + (math.pi / 2 - .0) * glatt(zw(t, 6.95, 7.25)) + .55 * (1 - zw(t, 6.6, 6.95)) * zw(t, 6.38, 6.6)
        q2["schau"] = (-.35 * zw(t, 7.25, 7.4) * (1 - zw(t, 7.8, 8.0)), .95 * zw(t, 7.25, 7.42) * (1 - zw(t, 7.75, 7.9)))
    # Klappe fällt hinter den beiden herunter
    f = zw(t, 7.40, 7.84) ** 2
    z = 1.35 * (1 - f)
    if t > 7.84:
        s = zw(t, 7.84, 8.02)
        z = 4 * s * (1 - s) * .035
    klappe.location = (-.07, .012, z)
    klappe.rotation_euler = (0, 0, .03)
    auf = glatt(zw(t, 8.05, 8.35))
    arm.rotation_euler = (-(.62 * auf * (1 - zw(t, KLAPPE - .06, KLAPPE) ** 2)), 0, 0)
    stoss = t - 7.84
    for d in (p, q2):
        if 0 <= stoss < .4:                                 # der Boden bebt
            s = zw(stoss, 0, .26)
            d["hoch"] = 4 * s * (1 - s) * .030
            d["lid"] = .15 if s < .5 else 1
        s = zw(t, KLAPPE, KLAPPE + .36)
        if 0 < s < 1:                                       # und beide hüpfen vor Freude
            d.update(hoch=4 * s * (1 - s) * .075, druck=1.1, arme=(1.7, 1.7), lach=1.5)
        if t > 9.95:
            s = (t - 9.95) * 2.2 % 1
            d.update(hoch=4 * s * (1 - s) * .028 if t < 11.2 else 0, druck=1 + .07 * math.sin(s * 2 * math.pi) if t < 11.2 else 1, arme=(1.6, 1.6) if t < 11.2 else (.2, .2), lach=1.5)
        if min(abs(t - b) for b in (3.55, 5.3, 9.2, 11.25)) < .05:
            d["lid"] = .12
    p2 = dict(p)
    TEAL.pose(**p2)
    GELB.pose(**q2)
    for o, a, k in zip(buchstaben, BUCHSTABEN, range(9)):
        if o is None:
            continue
        s = feder(t - a, 7.5, 19)
        o.scale = (max(.001, s),) * 3
        o.hide_render = t < a
        o.location = (-.02, o["y"] + .01, .335 + .02 * math.sin(k * 1.7) + .012 * math.sin((t - a) * 3 + k) * (1 if t > a + .6 else 0))
        o.rotation_euler = (math.pi / 2, 0, math.pi / 2 + .05 * math.sin(k * 2.1))
        o.rotation_euler.y = .10 * math.sin(k * 2.6)


von, bis = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (0, N)
for i in range(von, bis, JEDES):
    ziel = os.path.join(AUS, "b%04d.png" % i)
    if os.path.exists(ziel):
        continue
    bild(i)
    sc.cycles.seed = i
    sc.render.filepath = ziel
    bpy.ops.render.render(write_still=True)
