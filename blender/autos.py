"""Autos für die Tiefgarage, alles eigene Entwürfe ohne Marken. Vorn ist +x, die Räder stehen auf z = 0.

Die Karosserie ist eine Haut aus Querschnitten. Scheiben, Fugen und Leuchten liegen knapp darüber und folgen ihr.
"""
import math
import os

import bpy  # noqa: F401
import numpy as np
from mathutils import Matrix, Vector as V

from formen import dreh, flaeche, kiste, rohr, zyl

GUMMI, SCHEIBE, FUGE, SCHWARZ, ALU = (.012, .012, .013), (.010, .012, .016), (.006, .006, .007), (.016, .016, .018), (.50, .51, .53)


def kurve(ps):
    """Glatte Kurve durch die Punkte, ohne Überschwingen"""
    ps = sorted(ps)
    x, y = np.array([p[0] for p in ps], float), np.array([p[1] for p in ps], float)
    h, d = np.diff(x), np.diff(y) / np.diff(x)
    m = np.zeros(len(x))
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])

    def f(q):
        q = min(max(q, x[0]), x[-1])
        i = min(int(np.searchsorted(x, q, "right")) - 1, len(x) - 2)
        t = (q - x[i]) / h[i]
        return float(y[i] * (1 + 2 * t) * (1 - t) ** 2 + h[i] * m[i] * t * (1 - t) ** 2 + y[i + 1] * t * t * (3 - 2 * t) + h[i] * m[i + 1] * t * t * (t - 1))
    return f


def linear(ps):
    x, y = [p[0] for p in sorted(ps)], [p[1] for p in sorted(ps)]
    return lambda q: float(np.interp(q, x, y))


def glatt(g, ps, fs, mat, farbe, M, winkel=34):
    """Netz mit weichen Normalen, an Kanten über dem Winkel bleibt es scharf"""
    P = [M @ V(p) for p in ps]
    N, FS = [], []
    for f in fs:
        n = V((0, 0, 0))
        for i in range(1, len(f) - 1):
            n += (P[f[i]] - P[f[0]]).cross(P[f[i + 1]] - P[f[0]])
        if n.length > 1e-10:
            FS.append(f)
            N.append(n)
    an = {}
    for k, f in enumerate(FS):
        for i in f:
            an.setdefault(tuple(round(c, 5) for c in P[i]), []).append(k)
    c = math.cos(math.radians(winkel))
    vs, ns, neu, da = [], [], [], {}
    for k, f in enumerate(FS):
        e = []
        nk = N[k].normalized()
        for i in f:
            s = V((0, 0, 0))
            for j in an[tuple(round(q, 5) for q in P[i])]:
                if N[j].normalized().dot(nk) > c:
                    s += N[j]
            q = s.normalized() if s.length > 1e-10 else nk
            schl = tuple(round(c, 5) for c in P[i]) + tuple(round(c, 3) for c in q)
            if schl not in da:                              # gleiche Ecke, gleiche Richtung: eine Haut, auch in der Lichtkarte
                da[schl] = len(vs)
                vs.append(P[i])
                ns.append(q)
            e.append(da[schl])
        if len(set(e)) == len(e):
            neu.append(tuple(e))
    g.netz(vs, ns, neu, mat, farbe)


class Auto:
    def __init__(s, g, M, farbe, oben, schulter, breit, dach, schweller, raeder, radius, lack="gloss", krone=.022, bogen=None, unten=None, form=kurve, bauch=.014):
        s.g, s.M, s.farbe, s.lack = g, M, farbe, lack
        s.zt, s.zb, s.hw, s.ht, s.zs = form(oben), form(schulter), kurve(breit), kurve(dach), kurve(schweller)
        s.x0, s.x1 = min(p[0] for p in oben), max(p[0] for p in oben)
        s.raeder, s.r, s.rb, s.krone, s.bauch = raeder, radius, bogen or radius + .055, krone, bauch
        s.unten = unten or farbe
        s.haut()

    def quer(s, x):
        """Halber Querschnitt von der Dachmitte bis zum Schweller: (y, z)"""
        zt, zb, hw, ht, zs = s.zt(x), s.zb(x), s.hw(x), s.ht(x), s.zs(x)
        ht = min(ht, hw - .03)
        d = max(zt - zb, .0)
        r = min(.05, d * .35)
        q = [(0, zt + s.krone), (ht * .55, zt + s.krone * .72), (ht * .88, zt + s.krone * .22), (ht, zt), (ht + r * .55, zt - r)]
        a = q[-1]
        b = (hw - .022, zb + .012)
        q += [(a[0] + (b[0] - a[0]) * t + .012 * math.sin(math.pi * t) * min(1, d * 4), a[1] + (b[1] - a[1]) * t) for t in (.33, .67)]
        q += [b, (hw - .004, zb - .012), (hw + s.bauch * .6, zb - .10 * (zb - zs)), (hw + s.bauch, zb - .45 * (zb - zs)), (hw, zs + .14), (hw - .02, zs + .03), (hw - .06, zs)]
        for w in s.raeder:                                  # Radlauf
            if abs(x - w) < s.rb:
                z = s.r + math.sqrt(s.rb ** 2 - (x - w) ** 2)
                q = [(y, max(h, z)) if i >= 9 else (y, h) for i, (y, h) in enumerate(q)]
        return q

    def haut(s):
        xs = set(np.linspace(s.x0, s.x1, 44))
        for w in s.raeder:
            xs = {x for x in xs if abs(abs(x - w) - s.rb) > .03}
            xs |= {w + s.rb * math.cos(a) for a in np.linspace(0, math.pi, 17)} | {w - s.rb - 1e-4, w + s.rb + 1e-4}
        for a, b in ((s.x0, 1), (s.x1, -1)):
            xs |= {a + b * d for d in (.012, .03, .06, .10)}
        xs = sorted(xs)
        Q = [s.quer(x) for x in xs]
        n = len(Q[0])
        for sg in (1, -1):
            ps = [(x, sg * y, z) for x, q in zip(xs, Q) for y, z in q]
            for teil, mat, farbe in (((0, 9), s.lack, s.farbe), ((9, n - 1), s.lack, s.unten)):
                fs = []
                for i in range(len(xs) - 1):
                    for k in range(*teil):
                        a = i * n + k
                        f = (a, a + n, a + n + 1, a + 1)
                        fs.append(f if sg > 0 else f[::-1])
                glatt(s.g, ps, fs, mat, farbe, s.M)
        for x, sg in ((s.x0, -1), (s.x1, 1)):               # Bug und Heck als Deckel
            q = s.quer(x)
            ps = [(x, y, z) for y, z in q] + [(x, -y, z) for y, z in q[:0:-1]]
            flaeche(s.g, [s.M @ V(p) for p in (ps if sg < 0 else ps[::-1])], s.lack, s.farbe)
        b = min(s.hw(w) for w in s.raeder) - .06
        kiste(s.g, ((s.x0 + s.x1) / 2, 0, .20), (s.x1 - s.x0 - .3, 2 * b - .1, .06), "matt", SCHWARZ, 0, s.M)      # Unterboden
        for w in s.raeder:                                  # Radhäuser
            for sg in (1, -1):
                y1, y0 = s.hw(w) - .01, s.hw(w) - .34
                ps, fs = [], []
                for i in range(17):
                    a = math.pi * i / 16
                    for y in (y1, y0):
                        x = w + math.cos(a) * s.rb
                        ps.append((x, sg * y, min(s.r + math.sin(a) * s.rb, s.z(x, y) - .07) if 0 < i < 16 else .16))
                for i in range(16):
                    f = (i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2)
                    fs.append(f if sg > 0 else f[::-1])
                glatt(s.g, ps, fs, "matt", FUGE, s.M)
                h = min(s.r + s.rb - .02, s.z(w, y0) - .04)
                kiste(s.g, (w, sg * y0, (h + .14) / 2), (s.rb * 2, .01, h - .14), "matt", FUGE, 0, s.M)
                for i, p in enumerate(s.g.v[-24:]):          # vorn fällt die Haube ab: Die Rückwand des Radhauses bleibt überall darunter
                    q = s.M.inverted() @ V(p)
                    if q.z > h - .01:
                        q.z = min(h, s.z(q.x, y0) - .04)
                        s.g.v[len(s.g.v) - 24 + i] = tuple(s.M @ q)

    def y(s, x, z):
        """Halbe Breite der Haut an dieser Stelle der Seitenansicht"""
        q = s.quer(x)[3:]
        zs, ys = [p[1] for p in q][::-1], [p[0] for p in q][::-1]
        return float(np.interp(z, zs, ys))

    def z(s, x, y):
        q = s.quer(x)[:9]
        return float(np.interp(abs(y), [p[0] for p in q], [p[1] for p in q]))

    def _feld(s, ecken, nu, nv, punkt, mat, farbe, wo=None):
        """Viereck in einer Ansicht, auf die Haut gelegt. ecken: links unten, rechts unten, rechts oben, links oben"""
        a, b, c, d = [np.array(e, float) for e in ecken]
        ps = [punkt(*((a * (1 - u) + b * u) * (1 - w) + (d * (1 - u) + c * u) * w)) for w in np.linspace(0, 1, nv + 1) for u in np.linspace(0, 1, nu + 1)]
        fs = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
        n = (V(ps[fs[0][1]]) - V(ps[fs[0][0]])).cross(V(ps[fs[0][2]]) - V(ps[fs[0][0]]))
        aus = V((0, ps[0][1], 0)) if wo is None else V(wo)
        glatt(wo_g(s, mat), ps, fs if n.dot(aus) > 0 else [f[::-1] for f in fs], mat, farbe, s.M, 60)

    def seite(s, ecken, mat="gloss", farbe=SCHEIBE, hoch=.004, nu=10, nv=4, nur=0):
        for sg in ((1, -1) if not nur else (nur,)):
            s._feld(ecken, nu, nv, lambda x, z: (x, sg * (s.y(x, z) + hoch), z), mat, farbe)

    def oben(s, ecken, mat="gloss", farbe=SCHEIBE, hoch=.005, nu=8, nv=10):
        """ecken in (x, y)"""
        s._feld(ecken, nu, nv, lambda x, y: (x + hoch * .4, y, s.z(x, y) + hoch), mat, farbe, (.3, 0, 1))

    def fuge(s, ps, r=.0035, farbe=FUGE, mat="matt", hoch=.0005, spiegeln=True):
        """Linie in der Seitenansicht"""
        q = []
        for a, b in zip(ps, ps[1:]):
            n = max(2, int(math.dist(a, b) / .08))
            q += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
        q.append(ps[-1])
        for sg in ((1, -1) if spiegeln else (1,)):
            rohr(s.g, [s.M @ V((x, sg * (s.y(x, z) + hoch), z)) for x, z in q], r, mat, farbe, 5, False)

    def naht(s, ps, r=.0035, farbe=FUGE, mat="matt"):
        """Linie von oben gesehen, gespiegelt"""
        q = []
        for a, b in zip(ps, ps[1:]):
            n = max(2, int(math.dist(a, b) / .08))
            q += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
        q.append(ps[-1])
        for sg in (1, -1):
            rohr(s.g, [s.M @ V((x, sg * y, s.z(x, y) + .0005)) for x, y in q], r, mat, farbe, 5, False)

    def rad(s, art, felge=ALU, breite=.21, tief=.03):
        for w in s.raeder:
            for sg in (1, -1):
                y = s.hw(w) - .012 - tief
                K = s.M @ Matrix.Translation((w, sg * y, s.r)) @ Matrix.Rotation(-sg * math.pi / 2, 4, "X")      # +z zeigt nach außen
                r, f = s.r, s.r * .70
                dreh(s.g, [(f * .9, -breite), (r - .02, -breite), (r, -breite + .025), (r, -.025), (r - .012, -.008), (f + .012, 0), (f, -.010)], "gummi", GUMMI, 40, K)
                dreh(s.g, [(f, -.010), (f - .006, -.004), (f - .018, -.006), (f - .026, -.030), (f - .030, -breite * .7), (0, -breite * .7)], "satin", tuple(c * .55 for c in felge), 40, K)
                zyl(s.g, (0, 0, -breite * .62), f * .74, .02, "chrom", (.30, .30, .31), 28, K)                        # Bremsscheibe
                if art == "turbine":
                    dreh(s.g, [(f * .34, -.020), (f * .30, -.008), (0, -.004)][::-1][::-1], "satin", felge, 30, K)
                    for k in range(15):
                        a0, a1 = k * math.tau / 15, (k + .62) * math.tau / 15
                        e = [(f * .30, a0, -.010), (f * .30, a1, -.022), (f - .016, a1 + .10, -.026), (f - .016, a0 + .10, -.008)]
                        q = [K @ V((ra * math.cos(a), ra * math.sin(a), h)) for ra, a, h in e]
                        flaeche(s.g, q, "satin", felge)
                    dreh(s.g, [(f - .004, -.006), (f - .020, -.004), (f - .034, -.016)][::-1], "satin", felge, 40, K)
                elif art == "deckel":
                    dreh(s.g, [(f - .004, -.008), (f * .80, .004), (f * .45, .006), (f * .40, -.002), (f * .16, .004), (0, .006)], "satin", felge, 36, K)
                    for k in range(12):
                        a = k * math.tau / 12
                        kiste(s.g, (math.cos(a) * f * .62, math.sin(a) * f * .62, .005), (f * .20, .016, .004), "matt", FUGE, 0, K @ Matrix.Translation((math.cos(a) * f * .62, math.sin(a) * f * .62, 0)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((-math.cos(a) * f * .62, -math.sin(a) * f * .62, 0)))
                else:
                    n = {"fuenf": 5, "zehn": 10}[art]
                    zyl(s.g, (0, 0, -.045), f * .22, .038, "satin", felge, 24, K, .008)
                    for k in range(n):
                        D = K @ Matrix.Rotation(k * math.tau / n, 4, "Z")
                        b = f * (.20 if n == 5 else .085)
                        for t in ((-1, 1) if n == 5 else (0,)):
                            kiste(s.g, (f * .57, t * b * .42, -.026), (f * .82, b * (.36 if n == 5 else 1), .026), "satin", felge, .006, D)

    def schild(s, vorn, z, text=None):
        x = s.x1 + .006 if vorn else s.x0 - .006
        kiste(s.g, (x, 0, z), (.010, .50, .11), "satin", (.62, .62, .60), .002, s.M)
        kiste(s.g, (x + (.0055 if vorn else -.0055), .225 if vorn else -.225, z), (.001, .04, .10), "satin", (.03, .07, .28), 0, s.M)


def wo_g(s, mat):
    return s.hell if mat.startswith("licht") and getattr(s, "hell", None) else s.g


def keil(g, w, M, farbe=(.74, .74, .72)):
    """Der weiße Wagen des Chefs: flacher Keil, ein Lichtband vorn, abgedeckte Hinterräder, Lamellen über dem Motor"""
    a = Auto(g, M, farbe,
             oben=[(2.16, .475), (2.10, .520), (1.96, .565), (1.20, .700), (.92, .752), (-.22, 1.085), (-.42, 1.108), (-.80, 1.100), (-1.30, 1.010), (-1.98, .885), (-2.14, .872)],
             schulter=[(2.16, .440), (2.10, .480), (1.96, .520), (1.20, .640), (.92, .680), (0, .735), (-.80, .785), (-1.30, .815), (-1.98, .815), (-2.14, .800)],
             breit=[(2.16, .70), (2.12, .78), (2.02, .86), (1.70, .925), (1.30, .945), (.40, .925), (-.40, .945), (-1.20, 1.000), (-1.80, .995), (-2.08, .955), (-2.14, .930)],
             dach=[(2.16, .66), (1.96, .80), (1.20, .86), (.92, .80), (-.22, .565), (-.80, .560), (-1.30, .640), (-1.98, .860), (-2.14, .870)],
             schweller=[(2.16, .225), (2.0, .165), (1.0, .150), (-1.0, .155), (-1.9, .200), (-2.14, .265)], raeder=(1.30, -1.26), radius=.325, krone=.016, form=linear, bauch=.010)
    a.hell = w
    a.rad("turbine", (.60, .60, .59), .26)
    # Frontscheibe, Dach und Seitenscheiben als ein dunkles Band
    a.oben([(.90, -.70), (.90, .70), (-.18, .50), (-.18, -.50)], nu=12, nv=10)
    a.seite([(.66, .725), (-.02, .765), (-.02, 1.045), (-.10, 1.055)], nu=8, nv=5)
    a.seite([(-.06, .767), (-.72, .800), (-.66, 1.060), (-.06, 1.050)], nu=8, nv=5)
    a.seite([(-.78, .803), (-1.22, .826), (-1.02, 1.015), (-.72, 1.055)], nu=6, nv=4)
    # Lamellen über dem Motor
    for i in range(7):
        x = -.86 - i * .155
        b = .50 + .035 * i
        z0, z1 = a.z(x, 0), a.z(x - .13, 0)
        kiste(g, (0, 0, 0), (.135, 2 * b, .012), "satin", SCHWARZ, .004, M @ Matrix.Translation((x - .06, 0, (z0 + z1) / 2 + .016)) @ Matrix.Rotation(-.02 - math.atan2(z0 - z1, .13) * .35, 4, "Y"))
    a.oben([(-.82, -.50), (-.82, .50), (-1.98, .76), (-1.98, -.76)], "matt", FUGE, .002)
    # Tür und Haube, die breite Kerbe führt Luft zum Motor
    a.fuge([(.74, .690), (.70, .30), (.60, .175)])
    a.fuge([(-.72, .795), (-.70, .40), (-.58, .175)])
    a.fuge([(.60, .175), (-.58, .175)])
    a.seite([(-.78, .52), (.70, .50), (.70, .535), (-.78, .60)], "matt", FUGE, .0015, 16, 1)
    a.seite([(-1.00, .50), (-.76, .515), (-.76, .60), (-1.00, .625)], "matt", FUGE, .003, 4, 2)
    a.seite([(-.46, .615), (-.62, .622), (-.62, .636), (-.46, .630)], "satin", SCHWARZ, .004, 2, 1)
    a.naht([(.98, .74), (1.22, .80), (1.92, .745), (2.07, .62), (2.085, 0)])
    # Verdeckte Hinterräder: Blende unter dem Radlauf, das Rad schaut nur unten heraus
    for sg in (1, -1):
        ps, fs = [], []
        y = a.hw(-1.26) + .004
        n = 18
        for i in range(n + 1):
            t = -1 + 2 * i / n
            x = -1.26 + t * (a.rb - .012)
            o = a.r + math.sqrt(max(0, (a.rb - .012) ** 2 - (x + 1.26) ** 2))
            u = min(o, .40 + .03 * t)
            ps += [(x, sg * (y - .006), u), (x, sg * y, max(u, o - .02)), (x, sg * (y - .004), o)]
        for i in range(n):
            for k in range(2):
                q = i * 3 + k
                f = (q, q + 3, q + 4, q + 1)
                fs.append(f if sg < 0 else f[::-1])
        glatt(g, ps, [f[::-1] for f in fs], "gloss", farbe, M)
        kiste(g, (-1.26, sg * (y + .001), .47), (.44, .006, .010), "matt", FUGE, 0, M)
        kiste(g, (-1.26, sg * (y + .001), .50), (.38, .006, .010), "matt", FUGE, 0, M)
        # Spiegel auf schmalem Steg
        rohr(g, [M @ V((.60, sg * .80, .735)), M @ V((.57, sg * .93, .795))], [.010, .013], "satin", SCHWARZ, 8)
        kiste(g, (.55, sg * .985, .815), (.07, .15, .085), "gloss", farbe, .016, M)
        kiste(g, (.514, sg * .985, .815), (.004, .125, .065), "chrom", (.5, .52, .55), 0, M)
    # Front: Lichtband über die ganze Breite, darunter Lufteinlass
    kiste(g, (2.155, 0, .405), (.035, 1.40, .052), "matt", FUGE, .004, M)
    kiste(w, (2.171, 0, .408), (.008, 1.34, .016), "licht_warm", (1, 1, 1), 0, M)
    for sg in (1, -1):
        for k in range(3):
            kiste(w, (2.170, sg * (.60 - k * .065), .408), (.010, .046, .034), "licht_warm", (1, 1, 1), .002, M)
    kiste(g, (2.150, 0, .290), (.040, 1.16, .075), "matt", FUGE, .006, M)
    for k in range(4):
        kiste(g, (2.168, 0, .268 + k * .015), (.010, 1.12, .004), "satin", SCHWARZ, 0, M)
    kiste(g, (2.10, 0, .190), (.22, 1.52, .022), "satin", SCHWARZ, .006, M)
    # Heck: durchgehendes Raster aus Leuchten, Diffusor, vier Endrohre
    kiste(g, (-2.146, 0, .700), (.030, 1.72, .150), "matt", FUGE, .004, M)
    for i in range(28):
        y = -.80 + i * 1.60 / 27
        if abs(y) > .30:
            for k in range(3):
                kiste(g, (-2.163, y, .660 + k * .040), (.008, .046, .028), "gloss", (.42, .012, .010), .002, M)
    kiste(g, (-2.150, 0, .300), (.05, 1.50, .13), "satin", SCHWARZ, .008, M)
    for k in range(7):
        kiste(g, (-2.10, -.54 + k * .18, .245), (.20, .012, .11), "satin", SCHWARZ, .002, M)
    for y in (-.20, -.08, .08, .20):
        zyl(g, (0, 0, 0), .040, .08, "chrom", (.35, .35, .36), 20, M @ Matrix.Translation((-2.13, y, .345)) @ Matrix.Rotation(-math.pi / 2, 4, "Y"))
        zyl(g, (0, 0, .079), .031, .003, "matt", FUGE, 20, M @ Matrix.Translation((-2.13, y, .345)) @ Matrix.Rotation(-math.pi / 2, 4, "Y"))
    kiste(g, (-2.05, 0, .925), (.22, 1.66, .020), "gloss", farbe, .006, M @ Matrix.Translation((-2.05, 0, .925)) @ Matrix.Rotation(-.10, 4, "Y") @ Matrix.Translation((2.05, 0, -.925)))
    a.schild(False, .52)
    return a


def kompakt(g, w, M, farbe=(.035, .16, .17)):
    a = Auto(g, M, farbe,
             oben=[(1.96, .66), (1.90, .74), (1.70, .83), (1.05, .955), (.38, 1.345), (.10, 1.435), (-.60, 1.455), (-1.25, 1.415), (-1.60, 1.30), (-1.90, .98), (-1.96, .80)],
             schulter=[(1.96, .62), (1.90, .69), (1.70, .78), (1.05, .890), (0, .925), (-1.0, .965), (-1.60, .975), (-1.90, .93), (-1.96, .77)],
             breit=[(1.96, .62), (1.90, .74), (1.75, .82), (1.2, .875), (0, .885), (-1.2, .885), (-1.75, .84), (-1.92, .77), (-1.96, .70)],
             dach=[(1.96, .56), (1.70, .72), (1.05, .74), (.38, .60), (-.60, .61), (-1.25, .60), (-1.60, .62), (-1.90, .68), (-1.96, .66)],
             schweller=[(1.96, .27), (1.7, .20), (-1.6, .20), (-1.96, .30)], raeder=(1.22, -1.24), radius=.305, krone=.030)
    a.hell = w
    a.rad("fuenf", (.42, .43, .45), .20)
    a.oben([(.98, -.70), (.98, .70), (.24, .56), (.24, -.56)], nu=12, nv=10)
    a.seite([(.76, .925), (-.20, .960), (-.20, 1.345), (.22, 1.330)], nu=10)
    a.seite([(-.27, .962), (-1.06, .995), (-1.02, 1.345), (-.27, 1.350)], nu=8)
    a.seite([(-1.13, 1.00), (-1.50, 1.015), (-1.38, 1.27), (-1.09, 1.335)], nu=5)
    a.oben([(-1.40, -.52), (-1.40, .52), (-1.82, .60), (-1.82, -.60)], nu=10, nv=8)
    a.fuge([(.80, .90), (.76, .40), (.66, .24), (-.18, .24), (-.23, .95)])
    a.fuge([(-.23, .95), (-.22, .24), (-.80, .24), (-.92, .62), (-1.09, .98)])
    a.naht([(1.06, .68), (1.60, .70), (1.88, .55), (1.90, 0)])
    for x, z in ((-.10, .80), (-.96, .83)):
        a.seite([(x, z), (x - .16, z), (x - .16, z + .022), (x, z + .022)], "satin", farbe, .012, 2, 1)
    a.seite([(-1.2, .30), (.9, .30), (.9, .335), (-1.2, .335)], "satin", SCHWARZ, .006, 12, 1)
    for sg in (1, -1):
        zyl(g, (0, 0, 0), .10, .03, "gloss", (.50, .52, .55), 26, M @ Matrix.Translation((1.935, sg * .50, .60)) @ Matrix.Rotation(sg * .10, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y"), .01)
        zyl(g, (0, 0, .031), .045, .003, "gloss", (.02, .02, .025), 20, M @ Matrix.Translation((1.935, sg * .50, .60)) @ Matrix.Rotation(sg * .10, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        kiste(g, (-1.93, sg * .62, .86), (.08, .13, .20), "gloss", (.36, .012, .010), .02, M)
        kiste(g, (.62, sg * .97, .985), (.10, .17, .11), "gloss", farbe, .025, M)
    kiste(g, (1.965, 0, .40), (.02, 1.0, .12), "matt", FUGE, .004, M)
    kiste(g, (1.965, 0, .60), (.015, .70, .020), "chrom", ALU, .004, M)
    kiste(g, (1.95, 0, .29), (.08, 1.36, .06), "satin", SCHWARZ, .01, M)
    kiste(g, (-1.955, 0, .40), (.05, 1.40, .15), "satin", SCHWARZ, .015, M)
    a.schild(True, .47)
    a.schild(False, .56)
    return a


def camper(g, w, M, farbe=(.60, .56, .47), unten=(.52, .20, .055)):
    """Kastenwagen zum Schlafen, zweifarbig, mit Dachträger und Brett"""
    a = Auto(g, M, farbe,
             oben=[(2.30, .92), (2.26, 1.05), (2.10, 1.16), (1.45, 1.86), (1.20, 1.93), (0, 1.97), (-1.9, 1.95), (-2.16, 1.88), (-2.28, 1.10), (-2.30, .90)],
             schulter=[(2.30, .86), (2.26, .98), (2.10, 1.06), (1.45, 1.10), (0, 1.12), (-1.9, 1.12), (-2.16, 1.10), (-2.28, 1.02), (-2.30, .86)],
             breit=[(2.30, .72), (2.24, .84), (2.05, .92), (1.4, .955), (0, .96), (-1.9, .95), (-2.18, .90), (-2.30, .84)],
             dach=[(2.30, .66), (2.10, .80), (1.45, .74), (1.20, .76), (0, .78), (-1.9, .77), (-2.16, .74), (-2.28, .80), (-2.30, .78)],
             schweller=[(2.30, .34), (2.1, .25), (-2.0, .25), (-2.30, .34)], raeder=(1.45, -1.38), radius=.33, krone=.045, unten=unten)
    a.hell = w
    a.rad("deckel", (.62, .60, .56), .20)
    a.oben([(2.06, -.76), (2.06, .76), (1.50, .69), (1.50, -.69)], nu=12, nv=10)
    a.seite([(1.74, 1.17), (.72, 1.17), (.72, 1.72), (1.30, 1.72)], nu=8, nv=5)
    a.seite([(.60, 1.17), (-.60, 1.17), (-.60, 1.72), (.60, 1.72)], nu=8, nv=5)
    a.seite([(-.72, 1.17), (-1.92, 1.17), (-1.88, 1.70), (-.72, 1.72)], nu=8, nv=5)
    for sg in (1, -1):                                      # Vorhang hinter der mittleren Scheibe
        for k in range(9):
            x = .52 - k * .13
            rohr(g, [M @ V((x, sg * (a.y(x, 1.2) + .004), 1.20)), M @ V((x, sg * (a.y(x, 1.68) + .004), 1.68))], .002, "stoff", (.30, .27, .22), 4, False)
    a.fuge([(.66, 1.13), (.66, .30), (1.02, .30), (1.12, .72), (1.72, 1.10)])
    a.fuge([(-.66, 1.75), (-.66, .30), (.66, .30)])
    a.fuge([(.66, .98), (-2.05, .98)], .006, ALU, "chrom", .003)
    a.fuge([(2.02, .98), (.66, .98)], .006, ALU, "chrom", .003)
    for sg in (1, -1):
        zyl(g, (0, 0, 0), .115, .05, "gloss", (.52, .54, .57), 28, M @ Matrix.Translation((2.285, sg * .57, .80)) @ Matrix.Rotation(sg * .06, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y"), .014)
        dreh(g, [(.115, .02), (.132, .03), (.132, .045), (.113, .052)], "chrom", ALU, 28, M @ Matrix.Translation((2.285, sg * .57, .80)) @ Matrix.Rotation(sg * .06, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        kiste(g, (-2.27, sg * .78, .82), (.05, .09, .26), "gloss", (.36, .014, .010), .015, M)
        rohr(g, [M @ V((1.55, sg * .92, 1.18)), M @ V((1.62, sg * 1.06, 1.24))], .010, "satin", SCHWARZ, 8)
        kiste(g, (1.62, sg * 1.08, 1.33), (.05, .13, .22), "satin", SCHWARZ, .02, M)
        for x in (-1.6, -.6, .4):
            kiste(g, (x, sg * .70, 2.03), (.05, .03, .08), "satin", SCHWARZ, .004, M)
        rohr(g, [M @ V((.75, sg * .70, 2.08)), M @ V((-1.95, sg * .70, 2.08))], .016, "satin", SCHWARZ, 8)
    for x in (-1.6, -.6, .4):
        rohr(g, [M @ V((x, -.72, 2.08)), M @ V((x, .72, 2.08))], .014, "satin", SCHWARZ, 8)
    ps = []                                                 # Brett auf dem Dach
    n = 22
    for i in range(n + 1):
        t = i / n
        b = .27 * math.sin(math.pi * min(1, t * 1.02)) ** .55 if 0 < t < 1 else .01
        ps.append((1.0 - 2.7 * t, b, 2.115 + .10 * max(0, .16 - t) * 6 * (.16 - t) * 6))
    for lage, sg2 in ((.045, 1), (0, -1)):
        q = [M @ V((x, y * b - .10, z + lage)) for x, b, z in ps for y in (-1, 0, 1)]
        fs = [(i * 3 + k, i * 3 + k + 1, i * 3 + k + 4, i * 3 + k + 3) for i in range(n) for k in range(2)]
        g.netz(q, [M.to_3x3() @ V((0, 0, sg2))] * len(q), [f if sg2 > 0 else f[::-1] for f in fs], "gloss", (.07, .24, .25))
    for s_ in (-1, 1):
        q = [M @ V((x, s_ * b - .10, z + l)) for x, b, z in ps for l in (0, .045)]
        fs = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(n)]
        g.netz(q, [M.to_3x3() @ V((0, s_, 0))] * len(q), fs if s_ < 0 else [f[::-1] for f in fs], "gloss", (.60, .56, .47))
    kiste(g, (2.305, 0, .52), (.07, 1.62, .15), "satin", (.58, .56, .52), .03, M)
    kiste(g, (-2.305, 0, .52), (.07, 1.62, .15), "satin", (.58, .56, .52), .03, M)
    for k in range(5):
        kiste(g, (2.30, 0, .70 + k * .026), (.02, .70, .010), "matt", FUGE, 0, M)
    a.oben([(-2.12, -.60), (-2.12, .60), (-2.20, .62), (-2.20, -.62)], nu=6, nv=2)
    kiste(g, (-2.235, 0, 1.46), (.03, 1.30, .56), "gloss", SCHEIBE, .01, M @ Matrix.Translation((-2.235, 0, 1.46)) @ Matrix.Rotation(-.155, 4, "Y") @ Matrix.Translation((2.235, 0, -1.46)))
    a.schild(True, .53)
    a.schild(False, .72)
    return a


def kombi(g, w, M, farbe=(.055, .060, .072)):
    a = Auto(g, M, farbe,
             oben=[(2.34, .66), (2.28, .74), (2.08, .82), (1.10, .955), (.42, 1.33), (.12, 1.415), (-.60, 1.445), (-1.70, 1.405), (-1.98, 1.33), (-2.28, .98), (-2.34, .82)],
             schulter=[(2.34, .61), (2.28, .69), (2.08, .76), (1.10, .875), (0, .915), (-1.4, .955), (-2.0, .955), (-2.28, .92), (-2.34, .78)],
             breit=[(2.34, .68), (2.28, .79), (2.08, .87), (1.4, .915), (0, .92), (-1.4, .92), (-2.0, .89), (-2.28, .82), (-2.34, .76)],
             dach=[(2.34, .60), (2.08, .78), (1.10, .78), (.42, .62), (-.60, .63), (-1.70, .61), (-1.98, .62), (-2.28, .72), (-2.34, .70)],
             schweller=[(2.34, .25), (2.1, .19), (-1.9, .19), (-2.34, .29)], raeder=(1.42, -1.42), radius=.33, krone=.026)
    a.hell = w
    a.rad("zehn", (.36, .37, .39), .22)
    a.oben([(1.04, -.74), (1.04, .74), (.26, .58), (.26, -.58)], nu=12, nv=10)
    a.seite([(.80, .915), (-.10, .945), (-.10, 1.320), (.26, 1.305)], nu=10)
    a.seite([(-.17, .947), (-1.04, .980), (-1.02, 1.330), (-.17, 1.325)], nu=8)
    a.seite([(-1.11, .982), (-1.92, .995), (-1.78, 1.285), (-1.09, 1.325)], nu=8)
    a.oben([(-1.84, -.54), (-1.84, .54), (-2.20, .64), (-2.20, -.64)], nu=10, nv=8)
    a.fuge([(.86, .885), (.80, .40), (.68, .23), (-.08, .23), (-.13, .93)])
    a.fuge([(-.13, .93), (-.12, .23), (-.88, .23), (-1.02, .62), (-1.07, .965)])
    a.naht([(1.12, .72), (1.9, .74), (2.26, .58), (2.28, 0)])
    for sg in (1, -1):
        a.seite([(1.96, .700), (2.27, .635), (2.29, .690), (1.98, .765)], "gloss", (.50, .53, .57), .006, 6, 2, sg)
        kiste(g, (-2.30, sg * .60, .855), (.10, .34, .085), "gloss", (.36, .012, .010), .02, M)
        rohr(g, [M @ V((-.0, sg * .60, 1.455)), M @ V((-.9, sg * .61, 1.475)), M @ V((-1.75, sg * .59, 1.43))], .012, "chrom", ALU, 8)
        kiste(g, (.68, sg * 1.0, .975), (.10, .18, .11), "gloss", farbe, .025, M)
        kiste(g, (2.335, sg * .42, .585), (.02, .34, .085), "matt", FUGE, .01, M)
    for x, z in ((-.02, .80), (-.98, .83)):
        a.seite([(x, z), (x - .17, z), (x - .17, z + .022), (x, z + .022)], "chrom", ALU, .012, 2, 1)
    kiste(g, (2.345, 0, .36), (.02, 1.20, .10), "matt", FUGE, .004, M)
    kiste(g, (-2.345, 0, .36), (.03, 1.40, .12), "satin", SCHWARZ, .01, M)
    a.schild(True, .47)
    a.schild(False, .62)
    return a


def plane(g, M, farbe=(.23, .235, .22)):
    """Ein Wagen unter einer Stoffplane: Man ahnt nur die Form"""
    oben = kurve([(2.28, .40), (2.16, .66), (1.9, .80), (.95, .93), (.30, 1.22), (-.2, 1.34), (-.9, 1.30), (-1.7, 1.05), (-2.1, .88), (-2.26, .45)])
    halb = kurve([(2.28, .42), (2.16, .70), (1.8, .88), (0, .95), (-1.8, .93), (-2.12, .76), (-2.26, .46)])
    dach = kurve([(2.28, .30), (1.9, .70), (.95, .76), (.3, .60), (-.9, .58), (-1.7, .70), (-2.26, .32)])
    xs, ps, fs = np.linspace(-2.26, 2.28, 60), [], []
    n = 15
    for i, x in enumerate(xs):
        zt, hw, ht = oben(x), halb(x), min(dach(x), halb(x) - .05)
        for k in range(-n, n + 1):
            t = abs(k) / n
            if t < .5:
                y, z = ht * t * 2, zt + .02 * (1 - t * 2)
            elif t < .72:
                u = (t - .5) / .22
                y, z = ht + (hw - ht) * math.sin(u * math.pi / 2), zt - (zt - min(.72, zt - .02)) * (1 - math.cos(u * math.pi / 2))
            else:
                u = (t - .72) / .28
                f = .030 * u * math.sin(x * 11 + (3 if k > 0 else 0) + 1.7 * math.sin(x * 4))
                y, z = hw + .05 * u + f, min(.72, zt - .02) * (1 - u) + .035 * u
            ps.append((x + .012 * math.sin(k * 1.3 + x * 5) * t, math.copysign(y, k) if k else 0, z))
    m = 2 * n + 1
    for i in range(len(xs) - 1):
        for k in range(m - 1):
            fs.append((i * m + k, (i + 1) * m + k, (i + 1) * m + k + 1, i * m + k + 1))
    glatt(g, ps, fs, "stoff", farbe, M, 80)
    for e, r in ((0, -1), (len(xs) - 1, 1)):
        q = [ps[e * m + k] for k in range(m)] + []
        u = [(p[0] + r * .03, p[1], .035) for p in q]
        glatt(g, q + u, [((k, k + 1, m + k + 1, m + k) if r > 0 else (k, m + k, m + k + 1, k + 1)) for k in range(m - 1)], "stoff", farbe, M, 80)
    for k in (-1, 1):                                       # Gurt
        pass
    rohr(g, [M @ V((.05, y, z + .008)) for y, z in [(-1.02, .10), (-.97, .70), (-.63, 1.24), (0, 1.33), (.63, 1.24), (.97, .70), (1.02, .10)]], .012, "stoff", (.42, .15, .04), 6, False)


if __name__ == "__main__":
    import sys

    import bpy
    sys.argv = ["x", "vorschau", "/tmp", "x"]
    from szene import bauen, kamera, licht, schalten, Zimmer
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import szene
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    r = Zimmer("probe", (0, 0), (1, 1))
    T = Matrix.Translation
    keil(r.g, r.w, T((0, 0, 0)))
    kompakt(r.g, r.w, T((0, -3.2, 0)))
    camper(r.g, r.w, T((0, 3.4, 0)))
    kombi(r.g, r.w, T((0, -6.2, 0)))
    plane(r.g, T((0, 6.6, 0)))
    flaeche(r.g, [(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], "beton", (.30, .30, .31))
    ob = bauen(r.gruppen())
    print({k: len(o.data.polygons) for k, o in ob.items()})
    w_ = bpy.data.worlds.new("W")
    sc.world = w_
    w_.node_tree.nodes["Background"].inputs[0].default_value = (.55, .60, .68, 1)
    for x in (-4, 4):
        licht("warm", "AREA", (x, 0, 6), 900, (1, .95, .9), (1.2, 14), (0, 0, 0))
    schalten(w_.node_tree.nodes["Background"], True, True, True)
    w_.node_tree.nodes["Background"].inputs[1].default_value = .5
    sc.cycles.samples = 20
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "AgX"
    sc.render.resolution_x, sc.render.resolution_y = 1000, 600
    sc.render.image_settings.file_format = "JPEG"
    for i, (p, z, b) in enumerate((((4.3, 2.2, 1.35), (0, -.1, .5), 50), ((-4.2, 2.4, 1.5), (0, 0, .5), 50), ((-3.9, -1.9, .7), (-1.0, -.6, .45), 50), ((8.5, -9.5, 3.6), (0, -3.6, .5), 45), ((-8, 11, 3.6), (0, 4.2, .7), 45), ((8, 11, 3.0), (0, 4.4, .7), 45))):
        if os.environ.get("NUR") and str(i) not in os.environ["NUR"]:
            continue
        kamera(p, z, b)
        sc.render.filepath = f"/tmp/auto{i}.jpg"
        bpy.ops.render.render(write_still=True)
