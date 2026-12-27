"""Baukasten: sammelt Geometrie je Gruppe und macht daraus Blender-Objekte."""
import math
import random

import bpy
import numpy as np
from mathutils import Matrix, Vector

V = Vector


class Gruppe:
    """Ein späteres Objekt mit mehreren Materialien und Eckfarben."""

    def __init__(self, name):
        self.name, self.v, self.n, self.f, self.fm, self.fc, self.mats = name, [], [], [], [], [], []

    def mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def netz(self, verts, normals, faces, mat, farbe):
        o, m = len(self.v), self.mat(mat)
        self.v += [tuple(p) for p in verts]
        self.n += [tuple(p) for p in normals]
        for f in faces:
            self.f.append(tuple(i + o for i in f))
            self.fm.append(m)
            self.fc.append(farbe)

    def bauen(self, materialien):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        me.polygons.foreach_set("material_index", self.fm)
        me.polygons.foreach_set("use_smooth", [True] * len(self.f))
        for m in self.mats:
            me.materials.append(materialien[m])
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        lt = np.empty(len(me.polygons), np.int32)
        me.polygons.foreach_get("loop_total", lt)
        c = np.ones((len(self.fc), 4), np.float32)
        c[:, :3] = np.array(self.fc, np.float32)[:, :3]
        col.data.foreach_set("color", np.repeat(c, lt, axis=0).ravel())
        me.normals_split_custom_set_from_vertices(self.n)
        # UV0: Meter, je Fläche entlang der dominanten Achse
        uv = me.uv_layers.new(name="UVMap")
        vi = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", vi)
        co = np.array(self.v, np.float32)[vi]
        fn = np.empty(len(me.polygons) * 3, np.float32)
        me.polygons.foreach_get("normal", fn)
        ax = np.repeat(np.abs(fn.reshape(-1, 3)).argmax(1), lt)
        u = np.where(ax == 0, co[:, 1], co[:, 0])
        w = np.where(ax == 2, co[:, 1], co[:, 2])
        uv.data.foreach_set("uv", np.stack([u, w], 1).ravel())
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def lage(pos=(0, 0, 0), rz=0.0, rx=0.0, ry=0.0):
    return Matrix.Translation(pos) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")


def kiste(g, c, s, mat, farbe, fase=0.0, M=None, ohne=()):
    """Quader um Mittelpunkt c mit Größe s; Fase ergibt weiche Glanzkanten."""
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    M = (M or Matrix()) @ Matrix.Translation(c)
    R = M.to_3x3()
    b = min(fase, hx * .98, hy * .98, hz * .98)
    vs, ns, fs, idx = [], [], [], {}
    H = (hx, hy, hz)
    for a in range(3):
        for sg in (-1, 1):
            p, q = (a + 1) % 3, (a + 2) % 3
            ecken = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
            if sg < 0:
                ecken.reverse()
            face = []
            for u, v in ecken:
                k = [0, 0, 0]
                k[a], k[p], k[q] = sg * H[a], u * (H[p] - b), v * (H[q] - b)
                nn = [0, 0, 0]
                nn[a] = sg
                idx[(a, sg, u, v)] = len(vs)
                face.append(len(vs))
                vs.append(M @ V(k))
                ns.append((R @ V(nn)).normalized())
            if (a, sg) not in ohne:
                fs.append(tuple(face))
    if b > 0:
        def e(a, sg, andere):          # Eckpunkt der Fläche (a,sg) an Vorzeichen {achse: sg}
            p, q = (a + 1) % 3, (a + 2) % 3
            return idx[(a, sg, andere[p], andere[q])]
        for a in range(3):              # Kanten parallel zu Achse a
            p, q = (a + 1) % 3, (a + 2) % 3
            for sp in (-1, 1):
                for sq in (-1, 1):
                    l0, l1 = {a: -1, p: sp, q: sq}, {a: 1, p: sp, q: sq}
                    f = [e(p, sp, l0), e(p, sp, l1), e(q, sq, l1), e(q, sq, l0)]
                    fs.append(tuple(f if sp * sq < 0 else f[::-1]))
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    l = {0: sx, 1: sy, 2: sz}
                    f = [e(0, sx, l), e(1, sy, l), e(2, sz, l)]
                    fs.append(tuple(f if sx * sy * sz > 0 else f[::-1]))
        # Reihenfolge der Fasen prüfen (Normalen nach außen)
        out = []
        mitte = M @ V((0, 0, 0))
        for f in fs:
            p0, p1, p2 = vs[f[0]], vs[f[1]], vs[f[2]]
            nn = (p1 - p0).cross(p2 - p0)
            m = sum((vs[i] for i in f), V()) / len(f)
            out.append(f if nn.dot(m - mitte) >= 0 else f[::-1])
        fs = out
    g.netz(vs, ns, fs, mat, farbe)


def dreh(g, profil, mat, farbe, seg=24, M=None, glatt=True):
    """Rotationskörper um Z. profil = [(radius, z), ...] von unten nach oben (außen)."""
    M = M or Matrix()
    R = M.to_3x3()
    vs, ns, fs = [], [], []
    for (r0, z0), (r1, z1) in zip(profil, profil[1:]):
        t = V((r1 - r0, 0, z1 - z0))
        if t.length < 1e-6:
            continue
        nr, nz = t.z / t.length, -t.x / t.length
        o = len(vs)
        for i in range(seg):
            a = 2 * math.pi * i / seg
            c, s = math.cos(a), math.sin(a)
            for r, z in ((r0, z0), (r1, z1)):
                vs.append(M @ V((r * c, r * s, z)))
                ns.append((R @ V((nr * c, nr * s, nz))).normalized())
        for i in range(seg):
            j = (i + 1) % seg
            a, b, c_, d = o + 2 * i, o + 2 * j, o + 2 * j + 1, o + 2 * i + 1
            if r0 < 1e-6:
                fs.append((a, c_, d))
            elif r1 < 1e-6:
                fs.append((a, b, d))
            else:
                fs.append((a, b, c_, d))
    if glatt:                           # Normalen benachbarter Ringe mitteln, wenn der Knick klein ist
        ringe = len(vs) // (2 * seg)
        for k in range(ringe - 1):
            for i in range(seg):
                a, b = 2 * seg * k + 2 * i + 1, 2 * seg * (k + 1) + 2 * i
                if ns[a].dot(ns[b]) > .55:
                    m = (ns[a] + ns[b]).normalized()
                    ns[a] = ns[b] = m
    g.netz(vs, ns, fs, mat, farbe)


def zyl(g, p, r, h, mat, farbe, seg=20, M=None, fase=0.0):
    f = min(fase, r * .5, h * .5)
    prof = [(0, 0), (r - f, 0), (r, f), (r, h - f), (r - f, h), (0, h)] if f else [(0, 0), (r, 0), (r, h), (0, h)]
    dreh(g, prof, mat, farbe, seg, (M or Matrix()) @ Matrix.Translation(p))


def kugel(g, p, r, mat, farbe, seg=20, ringe=12, M=None, sz=1.0):
    prof = [(r * math.sin(math.pi * i / ringe), -r * sz * math.cos(math.pi * i / ringe)) for i in range(ringe + 1)]
    prof[0], prof[-1] = (0, -r * sz), (0, r * sz)
    dreh(g, prof, mat, farbe, seg, (M or Matrix()) @ Matrix.Translation(p))


def rohr(g, punkte, r, mat, farbe, seg=10, zu=True):
    """Rohr entlang eines Linienzugs; r darf eine Liste sein."""
    P = [V(p) for p in punkte]
    rs = r if isinstance(r, (list, tuple)) else [r] * len(P)
    vs, ns, fs = [], [], []
    ref = V((0, 0, 1)) if abs((P[1] - P[0]).normalized().z) < .9 else V((1, 0, 0))
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        a = t.cross(ref).normalized()
        b = t.cross(a).normalized()
        ref = -b if b.dot(ref) < 0 else b
        for k in range(seg):
            w = 2 * math.pi * k / seg
            n = a * math.cos(w) + b * math.sin(w)
            vs.append(p + n * rs[i])
            ns.append(n)
    for i in range(len(P) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            q = (i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k)
            fs.append(q)
    # Ausrichtung
    f = fs[0]
    nn = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]])
    if nn.dot(ns[f[0]]) < 0:
        fs = [x[::-1] for x in fs]
    if zu:
        o = len(vs)
        for ende, idx in ((0, 0), (len(P) - 1, (len(P) - 1) * seg)):
            t = (P[1] - P[0]).normalized() * -1 if ende == 0 else (P[-1] - P[-2]).normalized()
            o = len(vs)
            vs += [vs[idx + k] for k in range(seg)]
            ns += [t] * seg
            ring = tuple(range(o, o + seg))
            nn = (vs[ring[1]] - vs[ring[0]]).cross(vs[ring[2]] - vs[ring[0]])
            fs.append(ring if nn.dot(t) > 0 else ring[::-1])
    g.netz(vs, ns, fs, mat, farbe)


def flaeche(g, ecken, mat, farbe):
    P = [V(p) for p in ecken]
    n = (P[1] - P[0]).cross(P[2] - P[0]).normalized()
    g.netz(P, [n] * len(P), [tuple(range(len(P)))], mat, farbe)


def kissen(g, c, s, mat, farbe, M=None, r=.07, n=5):
    """Weiches Polster: Superellipsoid-artiger Quader."""
    M = (M or Matrix()) @ Matrix.Translation(c)
    R = M.to_3x3()
    vs, ns, fs = [], [], []
    H = V((s[0] / 2, s[1] / 2, s[2] / 2))
    r = min(r, *(x * .95 for x in H))
    for a in range(3):
        for sg in (-1, 1):
            p, q = (a + 1) % 3, (a + 2) % 3
            o = len(vs)
            stufen = [-1, -.93, -.6, 0, .6, .93, 1]
            m = len(stufen)
            for i in stufen:
                for j in stufen:
                    k = V((0, 0, 0))
                    k[a], k[p], k[q] = sg * H[a], i * H[p], j * H[q]
                    kern = V([max(-(H[x] - r), min(H[x] - r, k[x])) for x in range(3)])
                    d = (k - kern)
                    d = d.normalized() if d.length > 1e-9 else V([sg if x == a else 0 for x in range(3)])
                    pkt = kern + d * r
                    bauch = (1 - i * i) * (1 - j * j)
                    pkt[a] += sg * bauch * r * .22
                    vs.append(M @ pkt)
                    ns.append((R @ d).normalized())
            for i in range(m - 1):
                for j in range(m - 1):
                    f = (o + i * m + j, o + (i + 1) * m + j, o + (i + 1) * m + j + 1, o + i * m + j + 1)
                    fs.append(f if sg > 0 else f[::-1])
    g.netz(vs, ns, fs, mat, farbe)


# ------------------------------------------------------------------ Pflanzen
GRUEN = [(.030, .105, .028), (.045, .150, .035), (.022, .080, .030), (.070, .180, .045), (.038, .125, .050)]


def ton(c, d=.25):
    k = random.uniform(1 - d, 1 + d)
    return tuple(min(1, x * k * random.uniform(.92, 1.08)) for x in c)


def blatt(g, p, richtung, laenge, breite, farbe, biegung=.5, falte=.25, n=4, form="oval", oben=V((0, 0, 1))):
    """Gebogenes Blatt aus einem Streifen mit Mittelrippe."""
    p, d = V(p), V(richtung).normalized()
    q = d.cross(oben)
    q = q.normalized() if q.length > .05 else V((1, 0, 0))
    vs, ns, fs = [], [], []
    schritt = laenge / n
    for i in range(n + 1):
        t = i / n
        w = {"oval": math.sin(math.pi * min(1, t * .96 + .04)) ** .7,
             "herz": math.sin(math.pi * (t * .9 + .1) ** .62) ** .8,
             "lanze": (1 - t) ** .55 * min(1, t * 6 + .35),
             "geige": (.55 + .45 * math.sin(math.pi * (t * 1.25 - .28))) * math.sin(math.pi * min(1, t * .95 + .05)) ** .5}[form]
        w = max(w, 0) * breite / 2
        up = q.cross(d).normalized()
        vs += [p - q * w + up * w * falte, p, p + q * w + up * w * falte]
        ns += [(up + q * falte).normalized(), up, (up - q * falte).normalized()]
        p = p + d * schritt
        d = (d + V((0, 0, -1)) * biegung * schritt / max(laenge, .01) * 1.2).normalized()
    for i in range(n):
        a = i * 3
        fs += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
    g.netz(vs, ns, fs, "blatt", ton(farbe, .18))


def monstera_blatt(g, p, richtung, gr, farbe):
    p, d = V(p), V(richtung).normalized()
    q = d.cross(V((0, 0, 1)))
    q = q.normalized() if q.length > .05 else V((1, 0, 0))
    up = q.cross(d).normalized()
    vs, ns, fs = [], [], []
    m = 7
    for i in range(m):                       # Finger links und rechts
        t0, t1 = i / m, (i + .80) / m
        for s in (-1, 1):
            def rp(t, a):
                w = math.sin(math.pi * (t * .86 + .10) ** .75) ** .8 * gr * .52
                aus = d * (t * gr + a * gr * .16) + q * s * w * a
                return p + aus - up * (gr * .30 * t * t + .10 * gr * a * a) + V((0, 0, -.16 * gr * t * t))
            o = len(vs)
            for t, a in ((t0, 0), (t1 + .2 / m, 0), (t1, .55), (t0, .55), (t1 - .02, 1.0), (t0 + .3 / m, .96)):
                vs.append(rp(min(t, 1), a))
                ns.append((up + q * s * a * .25).normalized())
            tri = [(o, o + 1, o + 2, o + 3), (o + 3, o + 2, o + 4, o + 5)]
            fs += tri if s > 0 else [x[::-1] for x in tri]
    g.netz(vs, ns, fs, "blatt", ton(farbe, .15))


def bogen(p, w, neig, l, n=6, fall=.6):
    """Punkte eines Stiels, der nach außen kippt."""
    P, p = [V(p)], V(p)
    d = V((math.cos(w) * neig, math.sin(w) * neig, 1)).normalized()
    for _ in range(n):
        p = p + d * l / n
        P.append(p.copy())
        d = (d + V((math.cos(w), math.sin(w), -.35)) * fall / n).normalized()
    return P, d


def monstera(g, p, h=1.3, n=15):
    for i in range(n):
        w = i * 2.4 + random.uniform(-.3, .3)
        l = h * random.uniform(.55, 1.05)
        P, d = bogen(p, w, random.uniform(.15, .55), l, 6, .7)
        rohr(g, P, .008, "blatt", (.05, .11, .03), 5, False)
        monstera_blatt(g, P[-1], V((d.x, d.y, d.z * .25 - .15)), random.uniform(.30, .50), random.choice(GRUEN[:3]))


def ficus(g, p, h=2.2, art="oval", blaetter=150, gr=.13):
    p = V(p)
    P = [p + V((math.sin(t * 3) * .04, math.cos(t * 2.3) * .04 - .04, t * h * .62)) for t in (0, .25, .5, .75, 1)]
    rohr(g, P, [.028, .025, .022, .02, .016], "stamm", (.13, .085, .055), 8)
    aeste = []
    for i in range(11):
        t = random.uniform(.42, 1)
        a = P[0].lerp(P[-1], t)
        w = i * 2.4
        B, d = bogen(a, w, random.uniform(.5, 1.1), h * random.uniform(.24, .42), 5, .25)
        rohr(g, B, [.011, .009, .008, .007, .005, .004], "stamm", (.13, .09, .055), 5, False)
        aeste.append(B)
    for i in range(blaetter):
        B = random.choice(aeste)
        k = random.uniform(1.2, len(B) - 1.001)
        a = B[int(k)].lerp(B[int(k) + 1], k % 1)
        w, e = random.uniform(0, 6.28), random.uniform(-.2, .8)
        blatt(g, a, (math.cos(w), math.sin(w), e), gr * random.uniform(.8, 1.35), gr * (.62 if art == "geige" else .5),
              random.choice(GRUEN), .8, .22, 3, art)


def palme(g, p, h=2.1, n=13):
    for i in range(n):
        w = i * 2.4 + random.uniform(-.2, .2)
        l = h * random.uniform(.75, 1.1)
        P, _ = bogen(p, w, random.uniform(.10, .42), l, 10, 1.15)
        rohr(g, P, [.011 - .0009 * k for k in range(len(P))], "blatt", (.10, .15, .04), 5, False)
        f = random.choice(GRUEN[1:4])
        for k in range(8, 38):
            t = k / 38 * (len(P) - 1)
            a = P[int(t)].lerp(P[int(t) + 1], t % 1)
            tg = (P[int(t) + 1] - P[int(t)]).normalized()
            q = tg.cross(V((0, 0, 1)))
            q = q.normalized() if q.length > .01 else V((1, 0, 0))
            lang = h * .155 * math.sin(math.pi * min(1, (k - 5) / 36)) ** .6
            for s in (-1, 1):
                blatt(g, a, q * s + tg * .75 + V((0, 0, .15)), lang, .024, f, .8, .2, 2, "lanze")


def bogenhanf(g, p, h=.8, n=15):
    for i in range(n):
        w, r = i * 2.4, random.uniform(.01, .10)
        a = V(p) + V((math.cos(w) * r, math.sin(w) * r, 0))
        blatt(g, a, (math.cos(w) * .13, math.sin(w) * .13, 1), h * random.uniform(.6, 1.05), .065,
              random.choice([(.05, .12, .045), (.09, .15, .05), (.035, .09, .04)]), .05, .35, 5, "lanze",
              V((-math.sin(w), math.cos(w), 0)))


def farn(g, p, r=.4, n=26):
    for i in range(n):
        w = i * 2.4
        P, _ = bogen(p, w, random.uniform(.3, .9), r * random.uniform(.9, 1.4), 6, 1.6)
        f = random.choice([(.055, .17, .04), (.075, .20, .05), (.04, .14, .035)])
        for k in range(3, 18):
            t = k / 18 * (len(P) - 1)
            a = P[int(t)].lerp(P[int(t) + 1], t % 1)
            tg = (P[int(t) + 1] - P[int(t)]).normalized()
            q = tg.cross(V((0, 0, 1))).normalized()
            for s in (-1, 1):
                blatt(g, a, q * s + tg * .4, r * .24 * (1 - (k / 19) ** 2) + .012, .017, f, .3, .1, 1, "oval")


def ranke(g, p, n=9, fall=1.0, gr=.075, seite=None):
    """Hängende Efeutute."""
    for i in range(n):
        w = random.uniform(0, 6.28) if seite is None else seite + random.uniform(-.9, .9)
        a = V(p) + V((math.cos(w) * .05, math.sin(w) * .05, .02))
        P, l = [a], fall * random.uniform(.35, 1.05)
        aus = random.uniform(.07, .15)
        schr = 9
        for k in range(1, schr + 1):
            t = k / schr
            P.append(V(p) + V((math.cos(w) * (.05 + aus * min(1, t * 4)) + random.uniform(-.012, .012),
                               math.sin(w) * (.05 + aus * min(1, t * 4)) + random.uniform(-.012, .012),
                               .05 * math.sin(min(1, t * 4) * math.pi) - l * max(0, t - .12))))
        rohr(g, P, .0032, "blatt", (.07, .12, .03), 4, False)
        for k in range(int(9 + l * 14)):
            t = random.uniform(0, schr - .001)
            b = P[int(t)].lerp(P[int(t) + 1], t % 1)
            q = random.uniform(-1.4, 1.4) + w
            blatt(g, b, (math.cos(q), math.sin(q), random.uniform(-.5, .4)), gr * random.uniform(.7, 1.3), gr * .8,
                  random.choice([(.06, .19, .035), (.085, .23, .05), (.05, .15, .03), (.13, .26, .07)]), .9, .15, 3, "herz")


def busch(g, p, r=.22, n=26, gr=.12, form="oval"):
    for i in range(n):
        w, e = i * 2.4, random.uniform(.1, 1.3)
        blatt(g, V(p) + V((math.cos(w) * r * .12, math.sin(w) * r * .12, 0)), (math.cos(w), math.sin(w), e), r * random.uniform(.8, 1.3),
              gr, random.choice(GRUEN), 1.0, .22, 3, form)


def topf(g, p, r, h, farbe, mat="satin", fuss=False):
    M = Matrix.Translation(p)
    z = 0
    if fuss:
        for k in range(3):
            w = k * 2.094
            zyl(g, V(p) + V((math.cos(w) * r * .7, math.sin(w) * r * .7, 0)), .014, .16, "holz", (.20, .10, .05), 8)
        z = .14
    dreh(g, [(0, z), (r * .74, z), (r * .80, z + .012), (r, z + h - .012), (r - .006, z + h), (r - .022, z + h),
             (r - .03, z + h - .05)], mat, farbe, 28, M)
    dreh(g, [(0, z + h - .045), (r - .02, z + h - .05)][::-1], "matt", (.025, .017, .012), 28, M)
    return V(p) + V((0, 0, z + h - .05))
