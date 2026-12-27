"""Chefbüro im Hochhaus: Modell, Licht, Lightmaps und Export für die App.

Aufruf:
  python3 buero.py vorschau AUS STADT.npy           zwei schnelle Kontrollbilder
  python3 buero.py backen   AUS STADT.npy ASSETS    Lightmaps, Spiegelbild, GLB und buero.blend
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from formen import *  # noqa: E402,F403

MODUS, AUS, STADT = sys.argv[1:4]
ASSETS = sys.argv[4] if len(sys.argv) > 4 else None
TEMPO = float(os.environ.get("TEMPO", "1"))          # <1 = schneller und gröber
os.makedirs(AUS, exist_ok=True)
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"

H = 3.4
raum, boden, moebel, tisch, studio, pflanze = (Gruppe(n) for n in ("raum", "boden", "moebel", "tisch", "studio", "pflanze"))
glas, warm, akzent = Gruppe("glas"), Gruppe("licht_warm"), Gruppe("licht_akzent")
anker = {}

BETON, DUNKEL = (.33, .325, .315), (.035, .037, .042)
NUSS, EICHE = (.17, .082, .040), (.40, .24, .125)
LACK, WEISS, PUTZ = (.010, .010, .012), (.62, .61, .59), (.060, .066, .078)
COGNAC, FILZ, CHROM = (.27, .098, .032), (.075, .085, .10), (.75, .75, .77)
MESSING = (.62, .40, .16)

# ------------------------------------------------------------ Lichter
lichter = {"warm": [], "akzent": []}


def licht(art, typ, pos, watt, farbe=(1, 1, 1), groesse=(.1, .1), ziel=None, kegel=60, weich=.6):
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
    o.visible_camera = False
    sc.collection.objects.link(o)
    lichter[art].append(o)
    return o


WW = (1.0, .74, .46)
NW = (1.0, .86, .68)

# ------------------------------------------------------------ Boden und Hülle
flaeche(boden, [(-5, -6, 0), (9.4, -6, 0), (9.4, 6, 0), (-5, 6, 0)], "boden", (.055, .058, .066))
flaeche(raum, [(-5.1, 6, H), (9.5, 6, H), (9.5, -6, H), (-5.1, -6, H)], "beton", BETON)
flaeche(raum, [(-5, -4, 0), (5, -4, 0), (5, -4, H), (-5, -4, H)][::-1], "matt", PUTZ)
for x in (-3.3, 0, 3.3, 6.9):                         # Stahlträger mit Lichtlinie
    kiste(raum, (x, 0, H - .16), (.03, 12, .30), "stahl", DUNKEL)
    kiste(raum, (x, 0, H - .32), (.20, 12, .025), "stahl", DUNKEL, .004)
    kiste(akzent, (x, 0, H - .338), (.05, 7.7 if x < 5 else 11.6, .012), "licht_akzent", (1, 1, 1))
    licht("akzent", "AREA", (x, 0, H - .35), 34 if x < 5 else 26, groesse=(.05, 7.7), ziel=(x, 0, 0))


def kanal(y, x0, x1, z, r):
    rohr(raum, [(x0, y, z), (x1, y, z)], r, "metall", (.36, .37, .38), 18)
    x = x0 + .4
    while x < x1:
        rohr(raum, [(x - .018, y, z), (x + .018, y, z)], r + .012, "metall", (.42, .43, .44), 18)
        x += 1.15


kanal(2.75, -4.4, 9.3, 2.83, .19)
kanal(-5.2, 5.2, 9.3, 2.83, .16)
rohr(raum, [(-4.9, -1.35, 3.2), (9.4, -1.35, 3.2)], .022, "satin", (.30, .025, .018), 8)
for x in range(-4, 9, 2):
    zyl(raum, (x + .3, -1.35, 3.1), .018, .09, "metall", MESSING, 8)
for s in (-.14, .14):                                 # Kabeltrasse
    kiste(raum, (2.2, -2.35 + s, 2.98), (14.2, .012, .05), "stahl", DUNKEL)
for i in range(36):
    kiste(raum, (-4.7 + i * .4, -2.35, 2.96), (.02, .28, .012), "stahl", DUNKEL)
for k, f in enumerate([(.02, .02, .022), (.30, .10, .02), (.02, .05, .12), (.02, .02, .022)]):
    rohr(raum, [(-4.9 + j * .9, -2.44 + k * .055 + .01 * math.sin(j * 2 + k), 2.985) for j in range(16)], .014, "satin", f, 6)

# Fassade: Pfosten und Riegel
for y in (-4, -2, 0, 2, 4):
    kiste(raum, (-5, y, H / 2), (.17, .065, H), "stahl", DUNKEL, .006)
for x in (-3, -1, 1, 3, 5):
    kiste(raum, (x, 4, H / 2), (.065, .17, H), "stahl", DUNKEL, .006)
for z, h in ((.05, .10), (H - .05, .10)):
    kiste(raum, (-5, 0, z), (.15, 8, h), "stahl", DUNKEL, .006)
    kiste(raum, (0, 4, z), (10, .15, h), "stahl", DUNKEL, .006)
flaeche(glas, [(-5, 4, .1), (-5, -4, .1), (-5, -4, H - .1), (-5, 4, H - .1)][::-1], "glas_aussen", (1, 1, 1))
flaeche(glas, [(5, 4, .1), (-5, 4, .1), (-5, 4, H - .1), (5, 4, H - .1)][::-1], "glas_aussen", (1, 1, 1))
zyl(raum, (4.55, 3.55, 0), .24, H, "beton", BETON, 32)
kiste(akzent, (-4.90, 0, .012), (.012, 7.7, .012), "licht_akzent", (1, 1, 1))   # Lichtlinie am Fenster
kiste(akzent, (.55, 3.90, .012), (8.4, .012, .012), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (-4.86, 0, .02), 9, groesse=(.02, 7.6), ziel=(-4, 0, 0))
licht("akzent", "AREA", (2.4, 3.86, .02), 5, groesse=(4.2, .02), ziel=(2.4, 3, 0))

# Glaswand zum Flur mit Tür
for y in (-4, -3.55, -2.45, -1.15, .15, 1.45, 2.75, 4):
    kiste(raum, (5, y, H / 2), (.06, .045, H), "stahl", (.018, .018, .02), .004)
for z in (.04, 2.35, H - .04):
    kiste(raum, (5, 0, z), (.06, 8, .06 if z != 2.35 else .045), "stahl", (.018, .018, .02), .004)
flaeche(glas, [(5, -4, 0), (5, 4, 0), (5, 4, H), (5, -4, H)], "glas_innen", (1, 1, 1))
rohr(raum, [(4.93, -2.62, .85), (4.93, -2.62, 1.45)], .013, "chrom", MESSING, 10)
for z in (.9, 1.4):
    rohr(raum, [(4.93, -2.62, z), (5, -2.62, z)], .009, "chrom", MESSING, 8)

# ------------------------------------------------------------ Flur mit leuchtendem Kern
flaeche(raum, [(9.4, -6, 0), (9.4, 6, 0), (9.4, 6, H), (9.4, -6, H)][::-1], "matt", (.05, .05, .055))
flaeche(raum, [(5, 6, 0), (9.4, 6, 0), (9.4, 6, H), (5, 6, H)], "matt", PUTZ)
flaeche(raum, [(5, -6, 0), (9.4, -6, 0), (9.4, -6, H), (5, -6, H)][::-1], "matt", PUTZ)
flaeche(raum, [(5, 4, 0), (5, 6, 0), (5, 6, H), (5, 4, H)][::-1], "matt", PUTZ)
flaeche(raum, [(5, -6, 0), (5, -4, 0), (5, -4, H), (5, -6, H)][::-1], "matt", PUTZ)
for y0, y1 in ((-5.9, -1.55), (1.55, 5.9)):
    flaeche(akzent, [(9.36, y1, .12), (9.36, y0, .12), (9.36, y0, 2.95), (9.36, y1, 2.95)][::-1], "kern", (1, 1, 1))
    licht("akzent", "AREA", (9.2, (y0 + y1) / 2, 1.55), 120, groesse=(4.3, 2.8), ziel=(0, (y0 + y1) / 2, 1.55))
    n = int((y1 - y0) / .16)
    for i in range(n + 1):
        kiste(raum, (9.27, y0 + i * (y1 - y0) / n, 1.62), (.13, .035, 3.1), "holz", NUSS, 0, ohne=((0, 1),))
kiste(raum, (9.30, 0, 1.6), (.18, 3.0, 3.2), "holz", NUSS, .005)
for y in (-.72, .72):                                 # Aufzüge
    kiste(raum, (9.19, y, 1.12), (.05, 1.16, 2.24), "chrom", (.55, .55, .57), .004)
    kiste(raum, (9.16, y, 1.10), (.012, .008, 2.2), "stahl", (.01, .01, .01))
    kiste(warm, (9.185, y, 2.31), (.05, 1.16, .035), "licht_warm", (1, 1, 1))
kiste(raum, (9.18, 0, 1.15), (.02, .10, .22), "chrom", MESSING, .004)
anker["etage"] = (9.19, 0, 2.62)
for y in (-4.4, -1.6, 1.6, 4.4):                      # Deckenspots im Flur
    zyl(raum, (7.4, y, H - .13), .06, .13, "stahl", DUNKEL, 14)
    zyl(warm, (7.4, y, H - .135), .046, .006, "licht_warm", (1, 1, 1), 14)
    licht("warm", "SPOT", (7.4, y, H - .15), 90, WW, (.05,), (7.4, y, 0), 95, .9)
for y0 in (-3.7, 3.7):                                # Pflanzkübel am Kern
    kiste(moebel, (8.75, y0, .24), (.5, 3.4, .48), "holz", NUSS, .012)
    kiste(moebel, (8.75, y0, .475), (.42, 3.3, .03), "matt", (.025, .017, .012))
    kiste(akzent, (8.49, y0, .02), (.012, 3.3, .012), "licht_akzent", (1, 1, 1))
    for i in range(5):
        p = (8.75 + random.uniform(-.08, .08), y0 - 1.35 + i * .68, .47)
        [lambda: ficus(pflanze, p, 1.9, "oval", 110, .12), lambda: farn(pflanze, p, .38, 20),
         lambda: monstera(pflanze, p, 1.0, 11), lambda: farn(pflanze, p, .42, 20), lambda: bogenhanf(pflanze, p, .8, 13)][
            (i + (y0 > 0)) % 5]()
kiste(moebel, (6.0, 4.75, .22), (1.5, .5, .44), "leder", COGNAC, .03)

# ------------------------------------------------------------ Südwand: Regal und Holz
X0, X1 = -4.75, .85
kiste(raum, ((X0 + X1) / 2, -3.965, 1.55), (X1 - X0, .03, 3.1), "holz", (.11, .055, .028))
spalten = 5
bs = (X1 - X0) / spalten
kiste(moebel, ((X0 + X1) / 2, -3.72, .27), (X1 - X0, .48, .50), "gloss", LACK, .006)
for i in range(1, spalten):
    kiste(moebel, (X0 + i * bs, -3.478, .27), (.006, .006, .47), "matt", (0, 0, 0))
kiste(akzent, ((X0 + X1) / 2, -3.50, .012), (X1 - X0, .012, .012), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", ((X0 + X1) / 2, -3.46, .02), 9, groesse=(X1 - X0, .02), ziel=((X0 + X1) / 2, -2.6, 0))
for i in range(spalten + 1):
    kiste(moebel, (X0 + i * bs, -3.78, 1.82), (.035, .36, 2.6), "holz", NUSS, .003)
hoehen = [.52, 1.10, 1.68, 2.26]
for z in hoehen + [3.10]:
    kiste(moebel, ((X0 + X1) / 2, -3.78, z), (X1 - X0, .36, .035), "holz", NUSS, .003)
for z in hoehen[1:] + [3.10]:
    kiste(warm, ((X0 + X1) / 2, -3.90, z - .024), (X1 - X0 - .06, .014, .010), "licht_warm", (1, 1, 1))
    for i in range(spalten):
        licht("warm", "AREA", (X0 + (i + .5) * bs, -3.885, z - .035), 4.2, WW, (bs - .08, .015), (X0 + (i + .5) * bs, -3.78, z - .6))

BUNT = [(.32, .045, .025), (.04, .10, .16), (.42, .27, .08), (.09, .14, .08), (.45, .42, .36), (.05, .05, .06), (.30, .13, .04), (.14, .16, .20)]


def buecher(x, z, n, breit=.30, liegen=False):
    if liegen:
        h = z
        for _ in range(n):
            d = random.uniform(.022, .042)
            kiste(moebel, (x, -3.76, h + d / 2), (random.uniform(.2, .27), .18, d), "satin", random.choice(BUNT), .003,
                  Matrix.Translation((x, -3.76, 0)) @ Matrix.Rotation(random.uniform(-.15, .15), 4, "Z") @ Matrix.Translation((-x, 3.76, 0)))
            h += d
        return h
    p = x - breit / 2
    while p < x + breit / 2:
        d, h = random.uniform(.018, .045), random.uniform(.21, .33)
        kiste(moebel, (p + d / 2, -3.78, z + h / 2), (d * .94, random.uniform(.15, .21), h), "satin", random.choice(BUNT), .003)
        p += d
    return z


def robo(x, z, f, k=1.0):
    M = Matrix.Translation((x, -3.74, z)) @ Matrix.Rotation(random.uniform(-.4, .4), 4, "Z") @ Matrix.Scale(k, 4)
    kiste(moebel, (0, 0, .13), (.11, .08, .11), "gloss", f, .02, M)
    kiste(moebel, (0, 0, .245), (.13, .10, .09), "gloss", f, .025, M)
    kiste(moebel, (0, .051, .25), (.10, .008, .05), "gloss", LACK, .003, M)
    for s in (-1, 1):
        kiste(akzent, (s * .024, .057, .25), (.016, .004, .022), "licht_akzent", (1, 1, 1), 0, M)
        kiste(moebel, (s * .035, 0, .04), (.035, .05, .08), "gloss", DUNKEL, .01, M)
        kiste(moebel, (s * .075, 0, .13), (.025, .035, .10), "gloss", DUNKEL, .01, M)


def pokal(x, z, art):
    M = Matrix.Translation((x, -3.76, z))
    kiste(moebel, (0, 0, .02), (.10, .10, .04), "gloss", LACK, .004, M)
    if art == 0:
        dreh(moebel, [(0, .04), (.03, .04), (.012, .07), (.012, .12), (.055, .17), (.07, .27), (.062, .27), (.0, .16)], "chrom", MESSING, 24, M)
    elif art == 1:
        for i in range(3):
            kiste(moebel, (0, 0, .09 + i * .075), (.075 - i * .016,) * 3, "chrom", CHROM, .004, M @ Matrix.Rotation(i * .5, 4, "Z"))
    else:
        kugel(moebel, (0, 0, .125), .085, "chrom", CHROM, 28, 18, M)


def schale(x, z):
    q = topf(moebel, (x, -3.74, z), .075, .12, random.choice([WEISS, (.40, .13, .05), (.10, .14, .15)]), "gloss")
    return q


inhalt = [
    "Bbp.r", "rB.hB", "bBk.B", "h.BpB",
]
arten = iter([0, 1, 2, 0, 2])
rf = iter([(.55, .10, .03), (.50, .48, .44), (.05, .16, .24)])
for zi, reihe in enumerate(inhalt):
    z = hoehen[zi] + .018
    for si, k in enumerate(reihe):
        x = X0 + (si + .5) * bs
        if k == "B":
            buecher(x - .18, z, 0, random.uniform(.45, .62))
            q = schale(x + .36, z)
            busch(pflanze, q, .11, 18, .05)
        elif k == "b":
            h = buecher(x - .15, z, random.randint(4, 6), liegen=True)
            pokal(x + .28, z, next(arten))
            kugel(moebel, (x - .15, -3.76, h + .045), .045, "chrom", MESSING, 20, 14)
        elif k == "p":
            pokal(x + .15, z, next(arten))
            buecher(x - .28, z, 0, .3)
        elif k == "r":
            robo(x + .1, z, next(rf), 1.25)
            buecher(x - .32, z, 0, .25)
        elif k == "k":
            for q_ in range(3):
                kiste(moebel, (x - .25 + q_ * .24, -3.80, z + .13), (.19, .03, .26), "satin", BUNT[(q_ * 3 + 1) % 8], .004,
                      Matrix.Translation((0, -3.80, z)) @ Matrix.Rotation(-.12, 4, "X") @ Matrix.Translation((0, 3.80, -z)))
        elif k == "h":
            q = schale(x, z)
            ranke(pflanze, q, 7, .42, .055, math.pi / 2)
            buecher(x + .33, z, 0, .25)
        else:
            q = topf(moebel, (x + .05, -3.74, z), .085, .13, random.choice([WEISS, (.09, .09, .10)]), "gloss")
            [bogenhanf, lambda g, p, h, n: busch(g, p, .17, 24, .06)][si % 2](pflanze, q, .32, 9)
for x in (-4.2, -2.6, -.9, .4):                       # Ranken oben auf dem Regal
    q = topf(moebel, (x, -3.72, 3.12), .10, .13, WEISS, "gloss")
    ranke(pflanze, q, 9, 1.0, .07, math.pi / 2)

# Lamellenwand mit Wandbildschirm
n = 54
for i in range(n + 1):
    kiste(raum, (.98 + i * (4.9 - .98) / n, -3.955, H / 2), (.036, .05, H), "holz", EICHE, 0, ohne=((1, -1), (2, 1), (2, -1)))
kiste(moebel, (2.95, -3.90, 1.78), (3.06, .05, 1.76), "gloss", LACK, .012)
kiste(akzent, (2.95, -3.925, 1.78), (3.16, .02, 1.86), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (2.95, -3.86, 2.72), 12, groesse=(3.0, .03), ziel=(2.95, -3.97, 3.1))
licht("akzent", "AREA", (2.95, -3.86, .84), 12, groesse=(3.0, .03), ziel=(2.95, -3.97, .4))
anker["wand_schirm"] = (2.95, -3.872, 1.78)
kiste(moebel, (2.95, -3.68, .30), (3.0, .42, .36), "gloss", LACK, .008)
kiste(moebel, (2.95, -3.68, .30), (2.9, .36, .40), "matt", (.01, .01, .01))
for x in (1.25, 2.1, 3.8, 4.65):                      # Wandstrahler
    zyl(raum, (x, -3.05, H - .15), .045, .15, "stahl", DUNKEL, 14)
    zyl(warm, (x, -3.05, H - .156), .034, .006, "licht_warm", (1, 1, 1), 14)
    licht("warm", "SPOT", (x, -3.05, H - .17), 55, WW, (.03,), (x, -3.95, 1.5), 52, .7)

# ------------------------------------------------------------ Chef-Schreibtisch auf Rollen
TX, TY = -1.22, .15
kiste(tisch, (TX, TY, .735), (1.02, 2.5, .030), "gloss", LACK, .008)
kiste(tisch, (TX, TY, .708), (.98, 2.46, .026), "holz", NUSS, .004)
kiste(akzent, (TX + .488, TY, .690), (.010, 2.38, .010), "licht_akzent", (1, 1, 1))
kiste(akzent, (TX - .488, TY, .690), (.010, 2.38, .010), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (TX, TY, .675), 13, groesse=(.9, 2.3), ziel=(TX, TY, 0))
for sy in (-1, 1):
    y = TY + sy * 1.12
    for sx in (-1, 1):
        x = TX + sx * .42
        kiste(tisch, (x, y, .40), (.05, .05, .58), "chrom", CHROM, .006)
        zyl(tisch, (x, y, .085), .012, .04, "chrom", CHROM, 10)
        rohr(tisch, [(x - .014, y, .042), (x + .014, y, .042)], .042, "satin", (.02, .02, .022), 18)
        rohr(tisch, [(x - .016, y, .042), (x + .016, y, .042)], .02, "chrom", CHROM, 12)
    kiste(tisch, (TX, y, .13), (.84, .04, .03), "chrom", CHROM, .004)
    kiste(tisch, (TX, y, .67), (.84, .04, .04), "chrom", CHROM, .004)
kiste(tisch, (TX - .30, TY + .92, .50), (.42, .40, .36), "holz", NUSS, .008)
for z in (.41, .53, .64):
    kiste(tisch, (TX - .087, TY + .92, z), (.012, .37, .10), "gloss", LACK, .003)
    kiste(tisch, (TX - .078, TY + .92, z + .03), (.012, .12, .008), "chrom", MESSING, .002)
# Bildschirm (Bildfläche 1.70 x 0.956 m)
SX, SZ = -1.50, 1.335
kiste(tisch, (SX - .022, TY, SZ), (.035, 1.726, .982), "gloss", LACK, .010)
kiste(tisch, (SX - .05, TY, SZ), (.03, 1.1, .5), "stahl", DUNKEL, .01)
kiste(akzent, (SX - .066, TY, SZ), (.006, .9, .012), "licht_akzent", (1, 1, 1))
rohr(tisch, [(SX - .10, TY, .76), (SX - .10, TY, 1.25)], .026, "chrom", CHROM, 16)
kiste(tisch, (SX - .075, TY, 1.25), (.05, .16, .16), "stahl", DUNKEL, .006)
kiste(tisch, (SX - .08, TY, .756), (.24, .50, .012), "chrom", CHROM, .004)
anker["pc_schirm"] = (SX, TY, SZ)
# Unterlage, Tastatur, Maus, Tasse, Pflanze, Lampe, Controller-Ständer
kiste(tisch, (TX + .22, TY, .752), (.36, 1.0, .004), "leder", (.035, .022, .018), .001)
T = Matrix.Translation((TX + .20, TY - .06, .757))
kiste(tisch, (0, 0, .008), (.135, .44, .014), "metall", (.42, .42, .44), .004, T)
for r in range(5):
    m = [14, 14, 13, 12, 7][r]
    for i in range(m):
        w = .42 / m
        kiste(tisch, (-.052 + r * .026, -.21 + (i + .5) * w, .0185), (.022, w * .88, .007), "satin", (.03, .03, .034), .002, T)
kugel(tisch, (TX + .20, TY + .33, .765), .032, "gloss", (.03, .03, .034), 18, 10, None, .55)
M = Matrix.Translation((TX + .24, TY - .62, .75))
dreh(tisch, [(0, 0), (.036, 0), (.040, .006), (.040, .092), (.036, .092), (.034, .012), (0, .012)], "gloss", (.50, .17, .05), 24, M)
dreh(tisch, [(.034, .08), (0, .08)], "gloss", (.03, .014, .006), 24, M)
rohr(tisch, [M @ V((0, -.040 - .026 * math.sin(a), .046 + .026 * math.cos(a))) for a in [k * math.pi / 8 for k in range(9)]], .005, "gloss", (.50, .17, .05), 8)
q = topf(tisch, (TX - .22, TY - 1.02, .75), .085, .13, WEISS, "gloss")
busch(pflanze, q, .20, 30, .075)
M = Matrix.Translation((TX - .28, TY + 1.02, .75))
zyl(tisch, (0, 0, 0), .085, .014, "chrom", CHROM, 28, M, .003)
rohr(tisch, [M @ V(p) for p in ((0, 0, .01), (0, 0, .22), (.02, -.02, .36), (.10, -.10, .44), (.19, -.19, .45))], .007, "chrom", CHROM, 10)
L = M @ Matrix.Translation((.215, -.215, .43))
dreh(tisch, [(.075, -.05), (.062, -.012), (.03, .022), (0, .028)], "chrom", CHROM, 26, L)
kugel(warm, (0, 0, -.028), .026, "licht_warm", (1, 1, 1), 14, 8, L)
licht("warm", "SPOT", L @ V((0, 0, -.03)), 14, WW, (.02,), L @ V((0, 0, -1)), 125, .5)

# Chef-PC mit Glasseite
P = Matrix.Translation((-1.45, -1.55, 0))
kiste(tisch, (0, 0, .085), (.56, .32, .025), "chrom", CHROM, .006, P)
for a in (-1, 1):
    for b in (-1, 1):
        rohr(tisch, [P @ V((a * .22 - .01, b * .12, .036)), P @ V((a * .22 + .01, b * .12, .036))], .034, "satin", (.02, .02, .022), 14)
kiste(tisch, (0, -.105, .36), (.48, .012, .50), "gloss", LACK, .003, P)
for z in (.105, .605):
    kiste(tisch, (0, 0, z), (.48, .22, .016), "gloss", LACK, .004, P)
kiste(tisch, (-.234, 0, .355), (.012, .22, .50), "gloss", LACK, .003, P)
for x in (.234,):
    for s in (-1, 1):
        kiste(tisch, (x, s * .104, .355), (.012, .012, .50), "gloss", LACK, .003, P)
kiste(tisch, (-.02, -.09, .37), (.34, .012, .40), "satin", (.015, .03, .025), 0, P)
kiste(tisch, (-.03, -.02, .30), (.33, .10, .045), "gloss", (.30, .30, .32), .008, P)
kiste(tisch, (-.05, -.055, .45), (.10, .05, .10), "chrom", CHROM, .006, P)
for i in range(4):
    kiste(tisch, (.03 + i * .016, -.06, .47), (.008, .035, .13), "satin", (.35, .35, .37), .001, P)
    kiste(akzent, (.03 + i * .016, -.06, .538), (.008, .035, .008), "licht_akzent", (1, 1, 1), 0, P)


def luefter(M):
    for r in (.052, .044):
        rohr(akzent, [M @ V((math.cos(a) * r, math.sin(a) * r, 0)) for a in [2 * math.pi * k / 24 for k in range(25)]], .0035, "licht_akzent", (1, 1, 1), 6, False)
    for k in range(7):
        kiste(tisch, (.024, 0, 0), (.036, .017, .003), "satin", (.05, .05, .055), 0, M @ Matrix.Rotation(k * .9, 4, "Z") @ Matrix.Rotation(.5, 4, "X"))
    zyl(tisch, (0, 0, -.006), .013, .012, "gloss", LACK, 14, M)


for z in (.20, .345, .49):
    luefter(P @ Matrix.Translation((.222, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
luefter(P @ Matrix.Translation((-.05, -.022, .45)) @ Matrix.Rotation(-math.pi / 2, 4, "X"))
flaeche(glas, [P @ V(p) for p in ((-.236, .106, .115), (.236, .106, .115), (.236, .106, .598), (-.236, .106, .598))][::-1], "glas_innen", (1, 1, 1))
flaeche(glas, [P @ V(p) for p in ((.241, -.10, .115), (.241, .10, .115), (.241, .10, .598), (.241, -.10, .598))], "glas_innen", (1, 1, 1))
licht("akzent", "AREA", P @ V((.05, .05, .35)), 5, groesse=(.35, .4), ziel=P @ V((.05, 1, .35)))

# Chefsessel, etwas zurückgeschoben
def sessel(g, S, bezug):
    for k in range(5):
        a = k * 2 * math.pi / 5
        p = (math.cos(a) * .30, math.sin(a) * .30, .085)
        rohr(g, [S @ V((0, 0, .11)), S @ V(p)], [.024, .015], "chrom", CHROM, 10)
        rohr(g, [S @ V((p[0] - .012, p[1], .032)), S @ V((p[0] + .012, p[1], .032))], .032, "satin", (.02, .02, .022), 14)
    zyl(g, (0, 0, .10), .028, .30, "chrom", CHROM, 16, S)
    kissen(g, (0, 0, .47), (.52, .54, .12), "leder", bezug, S, .05)
    R = S @ Matrix.Translation((-.25, 0, .52)) @ Matrix.Rotation(-.16, 4, "Y")
    for i in range(4):
        kissen(g, (0, 0, .11 + i * .185), (.10, .52 - i * .015, .18), "leder", bezug, R, .042)
    kiste(g, (-.055, 0, .38), (.03, .46, .70), "gloss", LACK, .012, R)
    for s in (-1, 1):
        rohr(g, [S @ V((-.18, s * .28, .44)), S @ V((-.18, s * .31, .66)), S @ V((.16, s * .31, .67)), S @ V((.20, s * .29, .46))], .013, "chrom", CHROM, 10)
        kissen(g, (-.01, s * .31, .69), (.30, .06, .035), "leder", bezug, S, .017)


sessel(tisch, Matrix.Translation((.42, TY + .28, 0)) @ Matrix.Rotation(math.pi + .35, 4, "Z"), COGNAC)

# Lichtprofil über dem Schreibtisch
for y in (-.85, 1.15):
    rohr(raum, [(TX, y, 2.52), (TX, y, H)], .0025, "stahl", DUNKEL, 5, False)
kiste(raum, (TX, TY, 2.52), (.06, 2.4, .05), "stahl", DUNKEL, .005)
kiste(warm, (TX, TY, 2.493), (.045, 2.36, .008), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (TX, TY, 2.485), 46, NW, (.045, 2.36), (TX, TY, 0))

# ------------------------------------------------------------ Lounge
kiste(moebel, (2.75, 1.85, .008), (3.3, 2.7, .016), "stoff", (.085, .092, .11), .004)
for i in range(7):
    kiste(moebel, (2.75, .75 + i * .366, .0165), (3.1, .02, .002), "stoff", (.24, .13, .06))
G = Matrix()
for x, y, b, t in ((3.95, 1.55, .92, 2.3), (2.65, 2.95, 1.75, .92)):
    kiste(moebel, (x, y, .16), (b - .06, t - .06, .12), "holz", NUSS, .01)
    for a in (-1, 1):
        for c in (-1, 1):
            zyl(moebel, (x + a * (b / 2 - .1), y + c * (t / 2 - .1), 0), .016, .11, "chrom", MESSING, 10)
for i in range(3):
    kissen(moebel, (3.88, .80 + i * .755, .32), (.80, .74, .22), "leder", COGNAC, None, .07)
    kissen(moebel, (4.29, .80 + i * .755, .56), (.20, .74, .46), "leder", COGNAC, None, .08)
for i in range(2):
    kissen(moebel, (2.18 + i * .84, 2.88, .32), (.82, .80, .22), "leder", COGNAC, None, .07)
    kissen(moebel, (2.18 + i * .84, 3.30, .56), (.82, .20, .46), "leder", COGNAC, None, .08)
kissen(moebel, (4.0, 2.93, .32), (.84, .84, .22), "leder", COGNAC, None, .07)
kissen(moebel, (4.0, 3.30, .56), (.80, .20, .46), "leder", COGNAC, None, .08)
kissen(moebel, (3.86, .39, .46), (.86, .16, .42), "leder", COGNAC, None, .07)
for p, f, w in (((4.10, 1.05, .60), (.03, .09, .10), .2), ((2.0, 3.10, .60), (.40, .25, .09), -.3), ((4.02, 2.4, .60), (.42, .40, .35), .1)):
    kissen(moebel, (0, 0, 0), (.16, .42, .42), "stoff", f, Matrix.Translation(p) @ Matrix.Rotation(w + (math.pi / 2 if p[1] > 3 else 0), 4, "Z") @ Matrix.Rotation(-.25, 4, "Y"), .07)
C = Matrix.Translation((2.55, 1.55, 0))
zyl(moebel, (0, 0, .36), .52, .022, "gloss", LACK, 56, C, .006)
zyl(moebel, (0, 0, .14), .36, .014, "gloss", LACK, 40, C, .004)
for k in range(3):
    a = k * 2.094 + .4
    rohr(moebel, [C @ V((math.cos(a) * .40, math.sin(a) * .40, 0)), C @ V((math.cos(a) * .40, math.sin(a) * .40, .365))], .012, "chrom", MESSING, 10)
kiste(moebel, (.12, .1, .395), (.24, .32, .025), "satin", BUNT[1], .003, C)
kiste(moebel, (.12, .09, .418), (.20, .27, .02), "satin", BUNT[4], .003, C)
q = topf(moebel, C @ V((-.2, -.1, .382)), .07, .09, (.40, .13, .05), "gloss")
busch(pflanze, q, .13, 22, .055)
# Bogenlampe
zyl(moebel, (1.32, 3.42, 0), .17, .05, "gloss", LACK, 32, None, .008)
B = [V((1.32, 3.42, .05)), V((1.32, 3.42, 1.3))] + [V((1.32 + 1.0 * (1 - math.cos(a)) * .62, 3.42 - 1.35 * (1 - math.cos(a)) * .62, 1.3 + .92 * math.sin(a))) for a in [k * math.pi / 2 / 10 * 1.12 for k in range(1, 11)]]
rohr(moebel, B, .013, "chrom", CHROM, 12)
L = Matrix.Translation(B[-1])
dreh(moebel, [(.19, -.17), (.175, -.08), (.12, -.01), (.03, .03), (0, .032)], "chrom", MESSING, 36, L)
kugel(warm, (0, 0, -.09), .06, "licht_warm", (1, 1, 1), 20, 12, L)
licht("warm", "SPOT", L @ V((0, 0, -.10)), 60, WW, (.05,), L @ V((0, 0, -2)), 140, .5)
# Kugelleuchten
for x, y, z in ((3.2, 1.5, 2.35), (3.62, 1.95, 2.02), (2.78, 1.98, 2.62), (3.75, 1.2, 2.62), (2.9, 1.02, 2.12),
                (-3.9, 3.05, 2.45), (-3.0, 3.25, 2.12), (-2.05, 3.05, 2.6), (.75, 3.2, 2.3), (-.25, 3.15, 2.62)):
    rohr(raum, [(x, y, z + .1), (x, y, H)], .0028, "stahl", DUNKEL, 5, False)
    zyl(raum, (x, y, z + .085), .022, .05, "chrom", MESSING, 14)
    kugel(warm, (x, y, z), .092, "licht_warm", (1, 1, 1), 24, 16)
    licht("warm", "POINT", (x, y, z), 13, WW, (.092,))

# ------------------------------------------------------------ Pflanzen im Raum
kiste(moebel, (-2.35, 3.62, .22), (3.6, .42, .44), "gloss", LACK, .012)
kiste(moebel, (-2.35, 3.62, .435), (3.5, .34, .02), "matt", (.025, .017, .012))
kiste(akzent, (-2.35, 3.405, .014), (3.5, .012, .012), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (-2.35, 3.37, .02), 6, groesse=(3.5, .02), ziel=(-2.35, 2.6, 0))
for i in range(9):
    p = (-3.95 + i * .40, 3.62 + random.uniform(-.05, .05), .44)
    [lambda: farn(pflanze, p, .34, 20), lambda: bogenhanf(pflanze, p, .62, 12), lambda: busch(pflanze, p, .26, 30, .10),
     lambda: monstera(pflanze, p, .55, 9)][[0, 1, 2, 0, 3, 1, 0, 2, 1][i]]()
q = topf(moebel, (-4.35, 2.75, 0), .27, .44, WEISS, "gloss")
palme(pflanze, q, 2.2, 14)
q = topf(moebel, (-4.25, -2.55, 0), .29, .46, (.10, .11, .12), "beton")
monstera(pflanze, q, 1.5, 18)
q = topf(moebel, (4.45, -1.95, 0), .25, .44, WEISS, "gloss", True)
ficus(pflanze, q, 2.35, "geige", 130, .22)
q = topf(moebel, (4.5, -.15, 0), .19, .38, (.40, .13, .05), "satin")
bogenhanf(pflanze, q, .95, 17)
q = topf(moebel, (1.35, -3.35, 0), .16, .32, WEISS, "gloss", True)
busch(pflanze, q, .36, 44, .14)
q = topf(moebel, (.95, 3.55, 0), .22, .36, (.10, .11, .12), "beton")
ficus(pflanze, q, 1.7, "oval", 130, .11)
q = topf(moebel, (-4.45, -1.35, 0), .17, .30, (.40, .13, .05), "satin")
farn(pflanze, q, .45, 26)
for x, y, z in ((-4.3, 1.75, 2.35), (-1.2, 3.45, 2.45), (2.0, 3.55, 2.35), (3.4, -3.2, 2.62), (4.45, .9, 2.4)):
    dreh(moebel, [(0, 0), (.06, .005), (.115, .07), (.125, .15), (.11, .15), (0, .12)], "gloss", WEISS, 26, Matrix.Translation((x, y, z)))
    for k in range(3):
        a = k * 2.094
        rohr(moebel, [(x + math.cos(a) * .115, y + math.sin(a) * .115, z + .14), (x, y, z + .62)], .0022, "stahl", DUNKEL, 4, False)
    rohr(moebel, [(x, y, z + .62), (x, y, H)], .0025, "stahl", DUNKEL, 4, False)
    ranke(pflanze, (x, y, z + .13), 12, .95, .075)
q = topf(moebel, (6.2, -4.9, 0), .30, .46, WEISS, "gloss")
palme(pflanze, q, 2.3, 13)
q = topf(moebel, (7.4, 5.2, 0), .28, .46, (.10, .11, .12), "beton")
ficus(pflanze, q, 2.4, "geige", 100, .22)

# ------------------------------------------------------------ Studio-Schreibtisch (Monitore setzt die App)
# Steht am Ende, damit alles davor unverändert bleibt und seine Lightmaps behält.
SXM, SYM, SB, ST = 2.25, -.92, 3.0, .95                # Mitte, Breite, Tiefe; Blick nach Norden
anker["studio"] = (SXM, SYM, .75)
kiste(studio, (SXM, SYM, .728), (SB, ST, .044), "holz", NUSS, .014)
kiste(studio, (SXM, SYM - ST / 2 + .19, .7515), (SB - .24, .34, .003), "leder", (.030, .032, .036), .001)
for y in (-1, 1):
    kiste(akzent, (SXM, SYM + y * (ST / 2 - .03), .700), (SB - .1, .010, .010), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (SXM, SYM, .69), 14, groesse=(SB - .2, ST - .1), ziel=(SXM, SYM, 0))
for sx in (-1, 1):
    x = SXM + sx * (SB / 2 - .16)
    for sy in (-1, 1):
        y = SYM + sy * (ST / 2 - .09)
        kiste(studio, (x, y, .39), (.055, .055, .60), "stahl", (.02, .021, .024), .006)
        rohr(studio, [(x, y - .015, .045), (x, y + .015, .045)], .045, "satin", (.02, .02, .022), 18)
        rohr(studio, [(x, y - .017, .045), (x, y + .017, .045)], .022, "chrom", MESSING, 12)
        zyl(studio, (x, y, .085), .013, .02, "chrom", CHROM, 10)
    kiste(studio, (x, SYM, .665), (.055, ST - .2, .05), "stahl", (.02, .021, .024), .005)
    kiste(studio, (x, SYM, .17), (.035, ST - .2, .03), "stahl", (.02, .021, .024), .004)
kiste(studio, (SXM, SYM + .30, .60), (SB - .5, .16, .012), "stahl", (.03, .031, .034), .003)       # Kabelwanne
kiste(studio, (SXM, SYM + .375, .625), (SB - .5, .010, .06), "stahl", (.03, .031, .034), .002)
for k, f in enumerate([(.02, .02, .022), (.30, .10, .02), (.02, .05, .12)]):
    rohr(studio, [(SXM - 1.2 + q * .2, SYM + .27 + k * .03 + .008 * math.sin(q * 1.7 + k), .614) for q in range(13)], .008, "satin", f, 6)
kiste(studio, (SXM - 1.10, SYM + .02, .46), (.44, .55, .44), "gloss", LACK, .010)                  # Rollcontainer
for z in (.33, .47, .61):
    kiste(studio, (SXM - 1.10, SYM - .262, z), (.41, .012, .125), "gloss", (.016, .016, .019), .003)
    kiste(studio, (SXM - 1.10, SYM - .272, z + .04), (.14, .010, .008), "chrom", MESSING, .002)
for a in (-1, 1):
    for b in (-1, 1):
        rohr(studio, [(SXM - 1.10 + a * .17 - .012, SYM + .02 + b * .22, .115), (SXM - 1.10 + a * .17 + .012, SYM + .02 + b * .22, .115)], .028, "satin", (.02, .02, .022), 12)
        zyl(studio, (SXM - 1.10 + a * .17, SYM + .02 + b * .22, .115), .008, .13, "chrom", CHROM, 8)
T = Matrix.Translation((SXM - .06, SYM - .27, .756)) @ Matrix.Rotation(-math.pi / 2, 4, "Z")        # Tastatur, Maus, Kopfhörer
kiste(studio, (0, 0, .008), (.135, .44, .014), "metall", (.05, .05, .056), .004, T)
for q in range(5):
    m = [14, 14, 13, 12, 7][q]
    for i in range(m):
        w = .42 / m
        kiste(studio, (-.052 + q * .026, -.21 + (i + .5) * w, .0185), (.022, w * .88, .007), "satin", (.42, .15, .05) if (q, i) in ((0, 0), (2, 12), (4, 3)) else (.30, .30, .32), .002, T)
kugel(studio, (SXM + .33, SYM - .27, .765), .032, "gloss", (.30, .30, .32), 18, 10, None, .55)
q = topf(studio, (SXM + 1.32, SYM + .25, .75), .075, .12, (.40, .13, .05), "gloss")
busch(pflanze, q, .17, 26, .065)
zyl(studio, (SXM - 1.30, SYM + .22, .75), .055, .012, "chrom", MESSING, 24, None, .003)             # Kopfhörerständer
rohr(studio, [(SXM - 1.30, SYM + .22, .76), (SXM - 1.30, SYM + .22, .99)], .007, "chrom", MESSING, 10)
rohr(studio, [(SXM - 1.30 + .085 * math.cos(a), SYM + .22, .985 + .085 * math.sin(a) - .075) for a in [math.pi * k / 12 for k in range(13)]], .011, "satin", (.03, .03, .034), 10)
for s_ in (-1, 1):
    rohr(studio, [(SXM - 1.30 + s_ * .070, SYM + .22, .905), (SXM - 1.30 + s_ * .102, SYM + .22, .905)], .038, "leder", (.035, .03, .03), 18)
sessel(studio, Matrix.Translation((SXM + .12, SYM - 1.22, 0)) @ Matrix.Rotation(math.pi / 2 - .3, 4, "Z"), (.030, .031, .035))
for x in (SXM - 1.1, SXM + 1.1):                       # Lichtprofil darüber
    rohr(studio, [(x, SYM, 2.56), (x, SYM, H)], .0025, "stahl", DUNKEL, 5, False)
kiste(studio, (SXM, SYM, 2.56), (2.8, .06, .05), "stahl", DUNKEL, .005)
kiste(warm, (SXM, SYM, 2.533), (2.76, .045, .008), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (SXM, SYM, 2.52), 50, NW, (2.76, .045), (SXM, SYM, 0))

# ------------------------------------------------------------ Materialien
ART = {  # Rauheit, Metall
    "matt": (.9, 0), "satin": (.45, 0), "gloss": (.06, 0), "leder": (.38, 0), "stoff": (.95, 0), "holz": (.36, 0), "beton": (.75, 0),
    "stahl": (.42, .4), "metall": (.32, 1), "chrom": (.07, 1), "boden": (.10, 0), "blatt": (.5, 0), "stamm": (.8, 0),
}
mats = {}


def mat(name, nur_diffus=False):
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
        a = t.nodes.new("ShaderNodeBsdfTransparent")
        b = t.nodes.new("ShaderNodeBsdfGlossy")
        b.inputs["Roughness"].default_value = 0
        x = t.nodes.new("ShaderNodeMixShader")
        x.inputs[0].default_value = .07
        t.links.new(a.outputs[0], x.inputs[1])
        t.links.new(b.outputs[0], x.inputs[2])
        t.links.new(x.outputs[0], o.inputs[0])
        return m
    c = t.nodes.new("ShaderNodeAttribute")
    c.attribute_name = "Col"
    if name == "blatt":
        d, tr, x = (t.nodes.new(k) for k in ("ShaderNodeBsdfDiffuse", "ShaderNodeBsdfTranslucent", "ShaderNodeMixShader"))
        x.inputs[0].default_value = .35
        for k in (d, tr):
            t.links.new(c.outputs[0], k.inputs[0])
        t.links.new(d.outputs[0], x.inputs[1])
        t.links.new(tr.outputs[0], x.inputs[2])
        t.links.new(x.outputs[0], o.inputs[0])
        return m
    b = t.nodes.new("ShaderNodeBsdfPrincipled")
    b.name = "bsdf"
    b.inputs["Roughness"].default_value = ART[name][0]
    b.inputs["Metallic"].default_value = ART[name][1]
    t.links.new(c.outputs[0], b.inputs["Base Color"])
    t.links.new(b.outputs[0], o.inputs[0])
    return m


gruppen = [raum, boden, moebel, tisch, studio, pflanze, glas, warm, akzent]
for g in gruppen:
    for m in g.mats:
        mats.setdefault(m, None)
for m in mats:
    mats[m] = mat(m)
ob = {g.name: g.bauen(mats) for g in gruppen}
for n in ("licht_warm", "licht_akzent"):              # Leuchtkörper sind sichtbar, Licht kommt von den Lampen
    ob[n].visible_diffuse = False
    ob[n].visible_shadow = False
ob["glas"].visible_shadow = False
ob["glas"].visible_diffuse = False
for k, o_ in ob.items():
    print(f"{k:14} {len(o_.data.polygons):7} Flächen  {len(o_.data.loop_triangles) or sum(len(p.vertices) - 2 for p in o_.data.polygons):7} Dreiecke", flush=True)

# Welt = Skyline
welt = bpy.data.worlds.new("W")
sc.world = welt
t = welt.node_tree
t.nodes.clear()
o = t.nodes.new("ShaderNodeOutputWorld")
bg = t.nodes.new("ShaderNodeBackground")
env = t.nodes.new("ShaderNodeTexEnvironment")
stadt = np.load(STADT).astype(np.float32)
stadt = np.roll(stadt, -stadt.shape[1] // 4, axis=1)
img = bpy.data.images.new("stadt", stadt.shape[1], stadt.shape[0], float_buffer=True, alpha=False)
img.colorspace_settings.name = "Linear Rec.709"
px = np.ones((*stadt.shape[:2], 4), np.float32)
px[..., :3] = stadt[::-1]
img.pixels.foreach_set(px.ravel())
del px, stadt
env.image = img
t.links.new(env.outputs[0], bg.inputs[0])
t.links.new(bg.outputs[0], o.inputs[0])

AKZENT_FARBE = (1.0, .33, .07)


def schalten(a, w, farbe=(1, 1, 1)):
    """a: warmes Licht samt Stadt an, w: Akzentlicht an."""
    for x in lichter["warm"]:
        x.hide_render = not a
    for x in lichter["akzent"]:
        x.hide_render = not w
        x.data.color = farbe
    bg.inputs[1].default_value = 1.0 if a else 0.0
    if "licht_warm" in mats:
        e = mats["licht_warm"].node_tree.nodes["leucht"]
        e.inputs[0].default_value, e.inputs[1].default_value = (*WW, 1), 9.0 if a else 0
    for n_, k in (("licht_akzent", 9.0), ("kern", 2.6)):
        e = mats[n_].node_tree.nodes["leucht"]
        e.inputs[0].default_value, e.inputs[1].default_value = (*farbe, 1), k if w else 0


sc.cycles.use_denoising = True
sc.cycles.sample_clamp_indirect = 3
sc.cycles.max_bounces = 6
sc.cycles.diffuse_bounces = 5
sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False


def kamera(pos, ziel, winkel):
    c = bpy.data.cameras.new("c")
    c.angle = math.radians(winkel)
    c.clip_start = .02
    k = bpy.data.objects.new("c", c)
    k.location = pos
    k.rotation_euler = (Vector(ziel) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(k)
    sc.camera = k
    return k


if MODUS == "vorschau":
    schalten(True, True, AKZENT_FARBE)
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = float(os.environ.get("BELICHTUNG", "0.6"))
    sc.render.resolution_x, sc.render.resolution_y = 1120, 630
    sc.cycles.samples = int(40 * TEMPO)
    sc.render.image_settings.file_format = "PNG"
    for i, (p, z, w) in enumerate([((3.9, -2.9, 1.65), (-3.2, 1.6, 1.15), 84), ((-3.9, 2.0, 1.6), (2.8, -2.4, 1.2), 88), ((-.15, .15, 1.28), (-5, .15, 1.28), 90), ((4.4, -3.2, 1.75), (1.4, .4, .75), 80)]):
        if os.environ.get("NUR") and str(i) not in os.environ["NUR"]:
            continue
        kamera(p, z, w)
        sc.render.filepath = os.path.join(AUS, f"vorschau{i}.png")
        bpy.ops.render.render(write_still=True)
    sys.exit(0)

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "backen.py")).read())
