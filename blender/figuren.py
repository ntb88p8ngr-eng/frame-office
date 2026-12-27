"""Kolleginnen und Kollegen: runde Büroroboter aus starren Teilen, jedes Teil mit dem Gelenk im Ursprung.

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
kissen(g, (0, .005, .12), (.33, .225, .12), "t", (.86, .86, .86), None, .05)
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

netz = {}
for n, g in teile.items():
    p, no, uv, c, idx = [], [], [], [], []
    for f, m, farbe in zip(g.f, g.fm, g.fc):
        o = len(p)
        for i in f:
            a, b = g.v[i], g.n[i]
            p.append((a[0], a[2], -a[1]))
            no.append((b[0], b[2], -b[1]))
            uv.append(((a[0] / .134 + 1) / 2, (1 - (a[2] - .170) / .083) / 2) if n == "visier" else ({"k": 0, "t": 1, "l": 2}.get(g.mats[m], 0), 0))
            c.append((*[min(1, x) ** (1 / 2.2) for x in farbe[:3]], 1.0 if g.mats[m] == "t" else 0.0))
        idx += [(o, o + k, o + k + 1) for k in range(1, len(f) - 1)]
    p, no, uv, c = (np.array(x, np.float32) for x in (p, no, uv, c))
    alle = np.concatenate([p, no, uv, c], 1).round(5)       # gleiche Ecken zusammenlegen
    _, eins, inv = np.unique(alle, axis=0, return_index=True, return_inverse=True)
    netz[n] = [{"mat": n, "POSITION": p[eins], "NORMAL": no[eins], "TEXCOORD_0": uv[eins], "COLOR_0": c[eins], "idx": inv.ravel()[np.array(idx, np.int64)]}]
netze.schreiben(sys.argv[1], netz)
print({n: len(x[0]["idx"]) for n, x in netz.items()}, sum(len(x[0]["idx"]) for x in netz.values()))
