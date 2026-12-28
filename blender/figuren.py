"""Kolleginnen und Kollegen in drei Ausführungen: runde Büroroboter, Menschen, Astronauten. Starre Teile, jedes mit dem Gelenk im Ursprung.
Teile ohne Vorsatz gehören dem Roboter; "mensch_" und "astro_" ersetzen sie, was fehlt, kommt vom Roboter.

Aufruf: python3 figuren.py ZIEL.glb      Blick nach -y (in der App +z). Alpha der Eckfarbe: 1 = nimmt die Farbe der Person an.
"""
import math
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from formen import *  # noqa: E402,F403
import netze  # noqa: E402

T, R = Matrix.Translation, Matrix.Rotation
HELL, DUNKEL, GRAU, HOSE, SOHLE, TON = (.62, .61, .58), (.022, .023, .027), (.22, .225, .235), (.045, .052, .070), (.70, .69, .66), (1, 1, 1)
teile = {}


def ei(g, c, s, e, mat, farbe, nu=30, nv=18):
    """Glatter runder Körper (Superellipsoid), e klein = eckiger."""
    h = lambda w, k: math.copysign(abs(w) ** k, w)
    vs, ns, fs = [], [], []
    for j in range(nv + 1):
        v = -math.pi / 2 + math.pi * j / nv
        for i in range(nu):
            u = 2 * math.pi * i / nu
            cv, sv, cu, su = math.cos(v), math.sin(v), math.cos(u), math.sin(u)
            vs.append((c[0] + s[0] / 2 * h(cv, e) * h(cu, e), c[1] + s[1] / 2 * h(cv, e) * h(su, e), c[2] + s[2] / 2 * h(sv, e)))
            ns.append(V((h(cv, 2 - e) * h(cu, 2 - e) / s[0], h(cv, 2 - e) * h(su, 2 - e) / s[1], h(sv, 2 - e) / s[2])).normalized())
    for j in range(nv):
        for i in range(nu):
            a, b = j * nu + i, j * nu + (i + 1) % nu
            fs.append((a, b, b + nu, a + nu))
    g.netz(vs, ns, fs, mat, farbe)


def teil(n):
    teile[n] = Gruppe(n)
    return teile[n]


g = teil("huefte")
ei(g, (0, 0, .03), (.32, .22, .21), .62, "k", HOSE, 24, 12)
kiste(g, (0, 0, .115), (.30, .205, .03), "k", DUNKEL, .012)
kiste(g, (0, -.106, .115), (.045, .010, .028), "k", GRAU, .004)

g = teil("brust")                                        # Pullover mit Kapuze, Ursprung an der Hüfte
ei(g, (0, 0, .265), (.365, .245, .385), .62, "t", TON, 28, 16)
kissen(g, (0, .005, .12), (.345, .238, .125), "t", (.86, .86, .86), None, .05)
kissen(g, (0, .10, .405), (.27, .13, .13), "t", (.80, .80, .80), None, .055)
rohr(g, [(math.cos(a) * .105, math.sin(a) * .085 + .005, .445 + math.sin(a) * .015) for a in [i * math.pi / 9 for i in range(19)]], .026, "t", (.72, .72, .72), 8, False)
zyl(g, (0, 0, .42), .062, .09, "k", DUNKEL, 20)
kissen(g, (0, -.112, .20), (.21, .03, .10), "t", (.78, .78, .78), None, .02)
for s in (-1, 1):
    rohr(g, [(s * .045, -.105, .43), (s * .05, -.122, .37), (s * .048, -.121, .31)], .0055, "k", SOHLE, 6)
    kugel(g, (s * .185, 0, .385), .068, "t", (.92, .92, .92), 18, 12)
kissen(g, (0, .125, .26), (.22, .06, .22), "k", GRAU, None, .03)      # Akku auf dem Rücken
for i in range(3):
    kiste(g, (-.05 + i * .05, .157, .30), (.026, .006, .012), "l", (1, 1, 1), .002)

g = teil("kopf")                                         # Ursprung am Hals
ei(g, (0, 0, .165), (.33, .285, .275), .68, "k", HELL)
for s in (-1, 1):
    M = T((s * .160, .005, .165)) @ R(s * math.pi / 2, 4, "Y")
    zyl(g, (0, 0, -.012), .058, .034, "k", GRAU, 24, M, .008)
    zyl(g, (0, 0, .018), .036, .010, "t", TON, 22, M, .003)
rohr(g, [(.075, .02, .29), (.085, .025, .37)], .007, "k", GRAU, 8)
kugel(g, (.086, .025, .382), .017, "l", (1, 1, 1), 12, 8)
rohr(g, [(-.05, -.120, .044), (0, -.128, .040), (.05, -.120, .044)], .004, "k", GRAU, 6)

g = teil("visier")                                       # gewölbte Scheibe mit eigenem Shader
V_, N_, F_, UV_ = [], [], [], []
nx, ny = 20, 12
for j in range(ny + 1):
    for i in range(nx + 1):
        u, v = i / nx * 2 - 1, j / ny * 2 - 1
        x, z = u * .134, v * .083
        eck = max(0, abs(u) ** 6 + abs(v) ** 6 - 1)
        k = 1 / (abs(u) ** 5 + abs(v) ** 5) ** .2 if abs(u) ** 5 + abs(v) ** 5 > 1 else 1
        x, z = x * k, z * k
        y = -.1515 - .010 * (1 - u * u) - .006 * (1 - v * v) + .024 * abs(u) ** 3
        V_.append(V((x, y, .170 + z)))
        N_.append(V((x * 2.2, -1, z * 1.8)).normalized())
for j in range(ny):
    for i in range(nx):
        a = j * (nx + 1) + i
        F_.append((a, a + 1, a + nx + 2, a + nx + 1))
g.netz(V_, N_, F_, "v", DUNKEL)

for s, n in ((-1, "l"), (1, "r")):                       # l: aus Sicht der Figur rechts/links ist für die App egal, x-Vorzeichen zählt
    g = teil("oberarm_" + n)
    rohr(g, [(0, 0, .01), (0, 0, -.10), (0, 0, -.225)], [.062, .058, .054], "t", (.90, .90, .90), 16)
    kugel(g, (0, 0, .005), .062, "t", (.90, .90, .90), 18, 12)
    kugel(g, (0, 0, -.25), .044, "k", DUNKEL, 16, 10)
    g = teil("unterarm_" + n)
    rohr(g, [(0, 0, -.02), (0, 0, -.12), (0, 0, -.225)], [.050, .046, .040], "k", HELL, 16)
    rohr(g, [(0, 0, -.195), (0, 0, -.225)], .047, "t", TON, 16)
    kugel(g, (0, 0, -.245), .034, "k", DUNKEL, 14, 8)
    kissen(g, (0, 0, -.290), (.040, .076, .078), "k", GRAU, None, .018)
    for k in range(3):
        y = -.026 + k * .026
        rohr(g, [(0, y, -.322), (-s * .004, y, -.352), (-s * .016, y, -.376)], .0118, "k", GRAU, 8)
    rohr(g, [(0, -.036, -.280), (-s * .010, -.060, -.300), (-s * .016, -.066, -.326)], .0125, "k", GRAU, 8)
    g = teil("oberschenkel_" + n)
    rohr(g, [(0, 0, .02), (0, 0, -.18), (0, 0, -.37)], [.080, .071, .060], "k", HOSE, 16)
    kugel(g, (0, 0, .01), .080, "k", HOSE, 18, 12)
    kugel(g, (0, 0, -.40), .058, "k", HOSE, 16, 10)
    g = teil("schienbein_" + n)
    rohr(g, [(0, 0, -.02), (0, 0, -.18), (0, 0, -.345)], [.058, .053, .050], "k", HOSE, 16)
    rohr(g, [(0, 0, -.335), (0, 0, -.365)], .054, "k", (.030, .035, .048), 16)
    zyl(g, (0, 0, -.395), .030, .04, "k", DUNKEL, 14)
    g = teil("fuss_" + n)
    kissen(g, (0, -.045, -.018), (.095, .23, .070), "t", (.94, .94, .94), None, .033)
    kissen(g, (0, .015, .020), (.088, .10, .07), "t", (.94, .94, .94), None, .032)
    kissen(g, (0, -.045, -.046), (.104, .245, .028), "k", SOHLE, None, .013)

# Zubehör, je nach Rolle; Ursprung wie der Kopf bzw. die Brust
g = teil("z_kopfhoerer")
rohr(g, [(math.cos(a) * .186, .01, .175 + math.sin(a) * .150) for a in [i * math.pi / 16 for i in range(17)]], .013, "k", DUNKEL, 10)
for s in (-1, 1):
    M = T((s * .182, .01, .165)) @ R(s * math.pi / 2, 4, "Y")
    zyl(g, (0, 0, -.012), .066, .036, "k", DUNKEL, 26, M, .012)
    zyl(g, (0, 0, .024), .040, .006, "l", (1, 1, 1), 22, M)
g = teil("z_muetze")
dreh(g, [(.170, 0), (.176, .02), (.176, .055), (.168, .062)], "t", (.75, .75, .75), 32, T((0, .005, .225)) @ Matrix.Diagonal((1, .90, 1, 1)))
dreh(g, [(.170, .045), (.162, .10), (.125, .155), (.06, .185), (0, .19)], "t", TON, 32, T((0, .005, .225)) @ Matrix.Diagonal((1, .90, 1, 1)))
kugel(g, (0, .01, .43), .034, "k", HELL, 16, 10)
g = teil("z_barett")
M = T((.02, .01, .295)) @ R(-.16, 4, "Y") @ R(.10, 4, "X")
dreh(g, [(.12, -.012), (.185, .012), (.190, .035), (.15, .062), (.07, .076), (0, .080)], "t", TON, 32, M)
dreh(g, [(0, -.02), (.135, -.02), (.140, 0)], "k", DUNKEL, 32, M)
rohr(g, [M @ V((0, 0, .075)), M @ V((.004, 0, .105))], .007, "t", TON, 8)
g = teil("z_brille")
for s in (-1, 1):
    rohr(g, [(s * .062 + math.cos(a) * .050, -.170, .172 + math.sin(a) * .046) for a in [i * math.pi / 14 for i in range(29)]], .0065, "k", (.35, .12, .04), 8, False)
    rohr(g, [(s * .112, -.166, .18), (s * .168, -.06, .185), (s * .172, .03, .18)], .006, "k", (.35, .12, .04), 6)
rohr(g, [(-.013, -.172, .182), (.013, -.172, .182)], .006, "k", (.35, .12, .04), 6)
g = teil("z_krawatte")
kissen(g, (0, -.128, .395), (.040, .022, .034), "t", (.55, .55, .55), None, .010)
flaeche(g, [(-.013, -.134, .385), (.013, -.134, .385), (.030, -.137, .19), (0, -.137, .155), (-.030, -.137, .19)][::-1], "t", (.55, .55, .55))
flaeche(g, [(-.013, -.131, .385), (.013, -.131, .385), (.030, -.134, .19), (0, -.134, .155), (-.030, -.134, .19)], "t", (.55, .55, .55))


# =============================================================== Menschen
HAUT, HAAR = (1, 1, 1), (1, 1, 1)                            # Töne kommen aus der App: Stoff "h" Haut, "r" Haar


def gesicht(name, mitte, mass, e, halb, hoch_, z0, vor, stoff_="v"):
    """Fläche vorn auf einem Superellipsoid, UV 0..1"""
    g = teil(name)
    h = lambda w, k: math.copysign(abs(w) ** k, w)
    vs, ns, uv, fs = [], [], [], []
    a, b, c = mass[0] / 2, mass[1] / 2, mass[2] / 2
    for j in range(17):
        for i in range(25):
            u, v = i / 24 * 2 - 1, j / 16 * 2 - 1
            k = 1 / (abs(u) ** 4 + abs(v) ** 4) ** .25 if abs(u) ** 4 + abs(v) ** 4 > 1 else 1
            x, z = u * k * halb, z0 - mitte[2] + v * k * hoch_
            q = max(1 - (abs(x) / a) ** (2 / e) - (abs(z) / c) ** (2 / e), .0004)
            y = -b * q ** (e / 2)
            n = V((h(x / a, 2 / e - 1) / a, h(y / b, 2 / e - 1) / b, h(z / c, 2 / e - 1) / c)).normalized()
            vs.append(V((mitte[0] + x, mitte[1] + y, mitte[2] + z)) + n * vor)
            ns.append(n)
    for j in range(16):
        for i in range(24):
            q = j * 25 + i
            fs.append((q, q + 1, q + 26, q + 25))
    g.netz(vs, ns, fs, stoff_, DUNKEL)
    MASS[name] = (halb, hoch_, z0)
    return [vs[j * 25 + i] for j, i in [(0, i) for i in range(25)] + [(j, 24) for j in range(1, 17)] + [(16, i) for i in range(23, -1, -1)] + [(j, 0) for j in range(15, -1, -1)]]


MASS = {"visier": (.134, .083, .170)}
KM, KS, KE = (0, -.004, .160), (.222, .246, .280), .94

g = teil("mensch_kopf")
ei(g, KM, KS, KE, "h", HAUT, 40, 26)
rohr(g, [(0, .010, -.045), (0, .006, .02), (0, .002, .075)], [.056, .050, .054], "h", (.93, .90, .90), 18)
kissen(g, (0, -.128, .146), (.027, .034, .046), "h", (1.02, .95, .93), None, .012)
ei(g, (0, -.043, .060), (.128, .128, .100), 1.0, "h", HAUT, 24, 16)                             # Kinn
for s in (-1, 1):
    kissen(g, (s * .113, .006, .152), (.020, .046, .066), "h", (1, .93, .92), None, .009)
    kissen(g, (s * .121, .002, .155), (.010, .026, .040), "h", (.86, .76, .74), None, .004)
gesicht("mensch_visier", KM, KS, KE, .092, .078, .158, .0012)


def haar(name, linie, voll, stufen=18):
    """Haarkappe: linie(Winkel) = Höhe des Ansatzes, Winkel 0 vorn; voll(Winkel, Höhe) = Abstand vom Kopf"""
    g = teil(name)
    vs, fs = [], []
    n = 64
    for j in range(stufen + 1):
        for i in range(n):
            w = i * 2 * math.pi / n
            zu = linie(min(w, 2 * math.pi - w))
            f = j / stufen
            z = (KM[2] + KS[2] / 2) * (1 - f ** 1.5) + zu * f ** 1.5
            zz = min(max((z - KM[2]) / (KS[2] / 2), -.999), .999)
            r_ = max(1 - abs(zz) ** (2 / KE), 0) ** (KE / 2) if z > KM[2] - .02 else max(1 - abs(min(zz, -.02)) ** 2.4, .35) ** .5
            v = voll(min(w, 2 * math.pi - w), z)
            sträh = 1 + .018 * math.sin(w * 23 + z * 30)
            vs.append(V((math.sin(w) * (KS[0] / 2 * r_ + v) * sträh, KM[1] - math.cos(w) * (KS[1] / 2 * r_ + v) * sträh, z + v * .9 * (1 - f))))
    for i in range(n):                                        # Unterkante nach innen
        vs.append(V((vs[stufen * n + i].x * .88, KM[1] + (vs[stufen * n + i].y - KM[1]) * .88, vs[stufen * n + i].z + .004)))
    for j in range(stufen + 1):
        for i in range(n):
            a, b = j * n + i, j * n + (i + 1) % n
            fs.append((a, a + n, b + n, b))
    m = [V((0, 0, 0)) for _ in vs]
    for f in fs:
        k = (vs[f[1]] - vs[f[0]]).cross(vs[f[3]] - vs[f[0]]) + (vs[f[2]] - vs[f[1]]).cross(vs[f[3]] - vs[f[1]])
        for q in f:
            m[q] += k
    g.netz(vs, [q.normalized() if q.length > 0 else V((0, 0, 1)) for q in m], fs, "r", HAAR)
    return g


weich = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(min(max((x - a) / (b - a), 0), 1))
kurz = lambda w: .238 - .062 * weich(.55, 1.05, w) + .012 * weich(1.1, 1.4, w) - .115 * weich(1.75, 2.5, w)
haar("mensch_haar0", kurz, lambda w, z: .010 + .008 * weich(.20, .30, z))
g = haar("mensch_haar1", lambda w: .236 - .235 * weich(.62, 1.0, w), lambda w, z: .016 + .012 * weich(.9, 1.6, w) + .010 * weich(.2, .05, z))
g = haar("mensch_haar2", kurz, lambda w, z: .008 + .004 * weich(.2, .3, z))
kugel(g, (0, .085, .335), .054, "r", (.95, .95, .95), 22, 14)
dreh(g, [(.030, -.008), (.036, 0), (.030, .008)], "t", TON, 20, T((0, .062, .300)) @ R(-.6, 4, "X"))
g = haar("mensch_haar3", kurz, lambda w, z: .016 + .010 * weich(.2, .3, z))
import random as _z
_r = _z.Random(4)
for i in range(46):                                          # Locken
    w, h = _r.uniform(0, 6.283), _r.uniform(.17, .33)
    if min(w, 6.283 - w) < .75 and h < .262:
        continue
    zz = min((h - KM[2]) / (KS[2] / 2), .98)
    q = max(1 - zz * zz, 0) ** .5
    kugel(g, (math.sin(w) * (KS[0] / 2 * q + .014), KM[1] - math.cos(w) * (KS[1] / 2 * q + .014), h + .012), _r.uniform(.022, .034), "r", (_r.uniform(.85, 1.1),) * 3, 12, 8)
g = haar("mensch_haar4", kurz, lambda w, z: .009 + .010 * weich(.22, .30, z))
for i in range(5):                                           # Tolle
    kissen(g, ((i - 2) * .034, -.085 - .012 * math.cos((i - 2) * .6), .292 + .010 * math.cos((i - 2) * .7)), (.050, .10, .056), "r", (.94 + .04 * (i % 2),) * 3, None, .026)

g = teil("mensch_brust")                                     # Hemd mit Kragen und Ausweis am Band
ei(g, (0, 0, .262), (.350, .222, .390), .68, "t", TON, 30, 18)
kissen(g, (0, .0, .115), (.338, .236, .115), "t", (.90, .90, .90), None, .050)
for s in (-1, 1):
    kugel(g, (s * .178, 0, .385), .064, "t", (.95, .95, .95), 18, 12)
    kissen(g, (0, 0, 0), (.066, .026, .036), "t", (.80, .80, .80), T((s * .036, -.074, .436)) @ R(s * -.45, 4, "Y") @ R(-.35, 4, "X"), .010)
    rohr(g, [(s * .060, .03, .455), (s * .062, -.075, .43), (s * .036, -.121, .33), (s * .006, -.127, .245)], .0042, "k", (.75, .30, .10), 6)
rohr(g, [(math.cos(a) * .072, math.sin(a) * .064 + .004, .450) for a in [i * math.pi / 9 for i in range(19)]], .016, "t", (.82, .82, .82), 8, False)
kiste(g, (0, -.116, .30), (.018, .006, .22), "t", (.84, .84, .84), .002)
kiste(g, (0, -.128, .205), (.062, .005, .084), "k", (.80, .79, .76), .004)
kiste(g, (-.012, -.1315, .218), (.026, .003, .034), "t", (.9, .9, .9), .002)
for i in range(3):
    kiste(g, (.0, -.1315, .188 - i * .010), (.040, .003, .004), "k", (.25, .25, .27), .001)
for s, n in ((-1, "l"), (1, "r")):
    g = teil("mensch_oberarm_" + n)
    rohr(g, [(0, 0, .01), (0, 0, -.10), (0, 0, -.165)], [.060, .057, .058], "t", (.95, .95, .95), 18)
    rohr(g, [(0, 0, -.158), (0, 0, -.172)], .061, "t", (.78, .78, .78), 18)
    kugel(g, (0, 0, .005), .060, "t", (.95, .95, .95), 18, 12)
    rohr(g, [(0, 0, -.15), (0, 0, -.20), (0, 0, -.25)], [.044, .042, .039], "h", HAUT, 16)
    kugel(g, (0, 0, -.25), .040, "h", HAUT, 16, 10)
    g = teil("mensch_unterarm_" + n)
    rohr(g, [(0, 0, 0), (0, 0, -.07), (0, 0, -.16), (0, 0, -.245)], [.040, .042, .034, .027], "h", HAUT, 16)
    if n == "l":                                             # Uhr
        rohr(g, [(0, 0, -.222), (0, 0, -.238)], .0305, "k", DUNKEL, 16)
        kissen(g, (-s * -.030, 0, -.230), (.010, .030, .032), "l", (1, 1, 1), None, .004)
    kissen(g, (0, 0, -.283), (.036, .072, .074), "h", HAUT, None, .016)
    for k in range(4):
        y = -.027 + k * .018
        l = (.052, .060, .056, .044)[k]
        rohr(g, [(0, y, -.310), (-s * .003, y, -.310 - l * .55), (-s * .012, y, -.310 - l)], [.0100, .0095, .0078], "h", (1, .97, .96), 9)
        kugel(g, (-s * .012, y, -.310 - l), .0078, "h", (1, .95, .94), 9, 6)
    rohr(g, [(0, -.032, -.268), (-s * .008, -.054, -.292), (-s * .012, -.060, -.318)], [.0125, .0110, .0088], "h", HAUT, 9)
    kugel(g, (-s * .012, -.060, -.318), .0088, "h", HAUT, 9, 6)

# =============================================================== Astronauten
ANZUG, ANZUG2, GOLD = (.74, .74, .72), (.52, .53, .54), (.70, .50, .20)
g = teil("astro_huefte")
ei(g, (0, 0, .03), (.345, .25, .23), .66, "k", ANZUG, 26, 14)
rohr(g, [(math.cos(a) * .165, math.sin(a) * .118, .118) for a in [i * math.pi / 14 for i in range(29)]], .014, "k", GRAU, 8, False)
kissen(g, (.13, -.09, .04), (.07, .05, .10), "k", ANZUG2, None, .014)
g = teil("astro_brust")
ei(g, (0, 0, .262), (.390, .275, .400), .70, "k", ANZUG, 30, 18)
rohr(g, [(math.cos(a) * .200, math.sin(a) * .142, .335 + .0 * a) for a in [i * math.pi / 18 for i in range(37)]], .010, "t", TON, 8, False)
dreh(g, [(.098, .405), (.128, .415), (.134, .440), (.126, .462), (.100, .466)], "k", GRAU, 36)
dreh(g, [(.1275, .430), (.1355, .4385), (.1275, .447)], "t", TON, 36)
kissen(g, (0, .185, .265), (.300, .150, .350), "k", ANZUG2, None, .040)                       # Rucksack
for s in (-1, 1):
    zyl(g, (s * .085, .200, .30), .048, .30, "k", ANZUG, 20)
    kugel(g, (s * .195, 0, .385), .074, "k", ANZUG, 18, 12)
    rohr(g, [(s * .10, .13, .40), (s * .165, .02, .43), (s * .13, -.115, .37), (s * .060, -.150, .285)], .0105, "k", ANZUG2, 10)
kissen(g, (0, -.140, .250), (.170, .050, .115), "k", (.30, .31, .33), None, .014)             # Bedienteil
for i in range(3):
    zyl(g, (-.048 + i * .048, -.167, .275), .0125, .010, "l" if i == 1 else "k", (1, 1, 1) if i == 1 else GOLD, 16, R(0, 4, "X"))
    kiste(g, (-.048 + i * .048, -.166, .228), (.030, .006, .012), "t" if i == 0 else "k", TON if i == 0 else ANZUG, .002)
kiste(g, (.115, -.128, .385), (.052, .006, .034), "t", TON, .003, None)
g = teil("astro_kopf")                                       # Helm
HM, HS, HE = (0, 0, .185), (.375, .365, .365), .97
ei(g, HM, HS, HE, "k", ANZUG, 44, 28)
for s in (-1, 1):
    M = T((s * .178, .012, .185)) @ R(s * math.pi / 2, 4, "Y")
    zyl(g, (0, 0, .0), .062, .040, "t", TON, 30, M, .010)
    zyl(g, (0, 0, .024), .040, .010, "k", GRAU, 26, M, .003)
rohr(g, [(.115, .03, .335), (.128, .035, .40), (.130, .036, .425)], [.0055, .0045, .0040], "k", GRAU, 8)
kugel(g, (.130, .036, .432), .0125, "l", (1, 1, 1), 12, 8)
rohr(g, [(0, HM[1] + math.cos(a) * -.186, HM[2] + math.sin(a) * .186) for a in np.linspace(1.05, 2.75, 16)], .010, "t", TON, 8)
rand_ = gesicht("astro_visier", HM, HS, HE, .146, .104, .180, .0045)
rohr(g, rand_, .0085, "k", GOLD, 8)
for s, n in ((-1, "l"), (1, "r")):
    g = teil("astro_oberarm_" + n)
    rohr(g, [(0, 0, .01), (0, 0, -.10), (0, 0, -.225)], [.070, .068, .060], "k", ANZUG, 18)
    kugel(g, (0, 0, .005), .070, "k", ANZUG, 18, 12)
    rohr(g, [(0, 0, -.105), (0, 0, -.130)], .0705, "t", TON, 20)
    for i in range(3):
        rohr(g, [(0, 0, -.215 - i * .018), (0, 0, -.225 - i * .018)], .061 - i * .002, "k", ANZUG2, 18)
    kugel(g, (0, 0, -.25), .054, "k", ANZUG2, 16, 10)
    g = teil("astro_unterarm_" + n)
    rohr(g, [(0, 0, -.02), (0, 0, -.12), (0, 0, -.215)], [.058, .056, .049], "k", ANZUG, 18)
    rohr(g, [(0, 0, -.205), (0, 0, -.235)], .054, "k", GRAU, 20)
    rohr(g, [(0, 0, -.216), (0, 0, -.224)], .0555, "t", TON, 20)
    kissen(g, (0, 0, -.288), (.054, .088, .086), "k", ANZUG2, None, .024)
    for k in range(3):
        y = -.029 + k * .029
        rohr(g, [(0, y, -.318), (-s * .004, y, -.348), (-s * .014, y, -.372)], .0155, "k", ANZUG2, 9)
        kugel(g, (-s * .014, y, -.372), .0155, "k", ANZUG2, 9, 6)
    rohr(g, [(0, -.040, -.276), (-s * .010, -.066, -.298), (-s * .014, -.072, -.322)], .0155, "k", ANZUG2, 9)
    kugel(g, (-s * .014, -.072, -.322), .0155, "k", ANZUG2, 9, 6)
    g = teil("astro_oberschenkel_" + n)
    rohr(g, [(0, 0, .02), (0, 0, -.18), (0, 0, -.37)], [.090, .084, .070], "k", ANZUG, 18)
    kugel(g, (0, 0, .01), .090, "k", ANZUG, 18, 12)
    rohr(g, [(0, 0, -.20), (0, 0, -.225)], .0855, "t", TON, 20)
    for i in range(3):
        rohr(g, [(0, 0, -.355 - i * .022), (0, 0, -.367 - i * .022)], .071 - i * .001, "k", ANZUG2, 18)
    kugel(g, (0, 0, -.40), .068, "k", ANZUG2, 16, 10)
    g = teil("astro_schienbein_" + n)
    rohr(g, [(0, 0, -.02), (0, 0, -.16), (0, 0, -.30)], [.068, .066, .062], "k", ANZUG, 18)
    rohr(g, [(0, 0, -.285), (0, 0, -.385)], [.070, .068], "k", GRAU, 20)
    rohr(g, [(0, 0, -.290), (0, 0, -.302)], .0725, "t", TON, 20)
    g = teil("astro_fuss_" + n)
    kissen(g, (0, -.045, -.010), (.118, .255, .085), "k", GRAU, None, .040)
    kissen(g, (0, .015, .025), (.110, .120, .08), "k", GRAU, None, .036)
    kissen(g, (0, -.045, -.046), (.126, .268, .030), "k", SOHLE, None, .013)

netz = {}
for n, g in teile.items():
    p, no, uv, c, idx = [], [], [], [], []
    for f, m, farbe in zip(g.f, g.fm, g.fc):
        o = len(p)
        for i in f:
            a, b = g.v[i], g.n[i]
            p.append((a[0], a[2], -a[1]))
            no.append((b[0], b[2], -b[1]))
            uv.append(((a[0] / MASS[n][0] + 1) / 2, (1 - (a[2] - MASS[n][2]) / MASS[n][1]) / 2) if n in MASS else ({"k": 0, "t": 1, "l": 2}.get(g.mats[m], 0), {"h": 1, "r": 2}.get(g.mats[m], 0)))
            c.append((*[min(1, x) ** (1 / 2.2) for x in farbe[:3]], 1.0 if g.mats[m] == "t" else 0.0))
        idx += [(o, o + k, o + k + 1) for k in range(1, len(f) - 1)]
    p, no, uv, c = (np.array(x, np.float32) for x in (p, no, uv, c))
    alle = np.concatenate([p, no, uv, c], 1).round(5)       # gleiche Ecken zusammenlegen
    _, eins, inv = np.unique(alle, axis=0, return_index=True, return_inverse=True)
    netz[n] = [{"mat": n, "POSITION": p[eins], "NORMAL": no[eins], "TEXCOORD_0": uv[eins], "COLOR_0": c[eins], "idx": inv.ravel()[np.array(idx, np.int64)]}]
netze.schreiben(sys.argv[1], netz)
print({n: len(x[0]["idx"]) for n, x in netz.items()}, sum(len(x[0]["idx"]) for x in netz.values()))
