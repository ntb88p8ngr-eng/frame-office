"""Pflanzen und Bonsais als einzelne Modelle mit gemeinsamem Blattatlas. Reines numpy, kein Blender nötig.

Aufruf: python3 pflanzen.py ORDNER      schreibt pflanzen.glb und pflanzen.png
Maß: Meter, y nach oben, Fuß im Ursprung. Farbe: rgb = Tönung (Gamma 2.2), a = wie offen die Stelle für Licht ist.
UV2: x = wie sehr sich die Stelle im Luftzug bewegt, y = 1 bei Blättern (Licht scheint durch).
"""
import math
import os
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import netze  # noqa: E402

AUS = sys.argv[1]
Z, SP, RE = 640, 4, 3                                       # Zellengröße, Spalten, Reihen
ZELLEN = ["monstera", "geige", "lanze", "hanf", "efeu", "glanz", "ahorn", "borke", "calathea", "weiss", "moos", "klein"]
r = np.random.default_rng(5)


# ------------------------------------------------------------------ Atlas
def rauschen(k, n=Z, stufen=4):
    b = np.zeros((n, n), np.float32)
    for i in range(stufen):
        g = r.random((k * 2 ** i + 2, k * 2 ** i + 2)).astype(np.float32)
        b += cv2.resize(g, (n, n), interpolation=cv2.INTER_CUBIC) * .5 ** i
    return (b - b.min()) / (b.max() - b.min())


V_, U_ = np.mgrid[0:Z, 0:Z].astype(np.float32) / (Z - 1)
U_ = U_ * 2 - 1                                             # u -1..1 quer, t 0 Stiel .. 1 Spitze
T_ = V_


def adern(steigung, abstand, breite, krumm=.25, versatz=0.0):
    """Seitenadern: Helligkeit der Ader und Wölbung dazwischen."""
    s = T_ - np.abs(U_) * steigung + krumm * np.abs(U_) ** 2 * steigung + versatz * np.sign(U_)
    p = (s / abstand) % 1
    d = np.minimum(p, 1 - p) * abstand
    return np.exp(-(d / breite) ** 2), np.sin(p * math.pi)


def blattbild(dunkel, hell, ader, steig=.5, abst=.085, relief=.5, rippe=.022, rand=.0, unten=None):
    a, w = adern(steig, abst, .0055)
    mitte = np.exp(-(U_ / rippe) ** 2)
    n = rauschen(4)
    m = np.clip(.25 + .5 * w * relief + .35 * n + .15 * (1 - np.abs(U_)), 0, 1)[..., None]
    b = np.array(dunkel, np.float32) * (1 - m) + np.array(hell, np.float32) * m
    b *= (1 - .22 * relief * (1 - w) * (1 - mitte))[..., None]
    k = np.clip(a * .55 * (1 - .6 * np.abs(U_)) + mitte * .95, 0, 1)[..., None]
    b = b * (1 - k) + np.array(ader, np.float32) * k
    if rand:
        e = np.clip((np.abs(U_) - (1 - rand)) / rand, 0, 1)[..., None]
        b = b * (1 - .35 * e)
    fein = rauschen(60, stufen=2)[..., None]
    return np.clip(b * (.93 + .14 * fein), 0, 1)


atlas = np.ones((Z * RE, Z * SP, 3), np.float32)


def zelle(name):
    i = ZELLEN.index(name)
    return i % SP, i // SP


def setze(name, b):
    x, y = zelle(name)
    atlas[y * Z:(y + 1) * Z, x * Z:(x + 1) * Z] = b


setze("monstera", blattbild((.018, .070, .022), (.055, .165, .045), (.16, .30, .11), .62, .115, .7, .016))
setze("geige", blattbild((.020, .080, .022), (.075, .205, .050), (.30, .40, .16), .45, .105, .8, .020))
setze("lanze", blattbild((.030, .105, .022), (.090, .230, .055), (.17, .32, .10), .12, .30, .2, .05))
b = blattbild((.018, .060, .026), (.050, .125, .050), (.05, .12, .05), .02, .9, .1, .001)
band = np.clip(np.sin(T_ * 70 + 5 * rauschen(5) + 2.2 * np.abs(U_)) * .5 + .5, 0, 1) ** 2 * np.clip(rauschen(9) * 1.6 - .2, 0, 1)
b = b * (1 - .55 * band[..., None]) + np.array((.13, .20, .10)) * .55 * band[..., None]
rand = np.clip((np.abs(U_) - .80 - .05 * rauschen(7)) / .05, 0, 1)[..., None]
setze("hanf", b * (1 - rand) + np.array((.42, .42, .11)) * rand)
b = blattbild((.030, .120, .025), (.095, .270, .050), (.22, .40, .12), .55, .14, .6, .02)
fleck = np.clip((rauschen(6) - .56) * 7, 0, 1)[..., None] * np.clip(1.2 - np.abs(U_), 0, 1)[..., None]
setze("efeu", b * (1 - .75 * fleck) + np.array((.42, .47, .16)) * .75 * fleck)
setze("glanz", blattbild((.012, .055, .018), (.040, .140, .035), (.09, .20, .06), .5, .12, .45, .018))
b = blattbild((.26, .030, .012), (.50, .085, .020), (.62, .20, .06), .9, .20, .5, .03)
setze("ahorn", b)
g1, g2 = rauschen(5), rauschen(40, stufen=3)
riss = np.clip(np.abs(np.sin((U_ * 9 + g1 * 5 + .4 * np.sin(T_ * 14)) * math.pi)) * 1.5, 0, 1) * (.55 + .45 * g2)
b = np.array((.050, .032, .022)) * (1 - riss[..., None]) + np.array((.215, .150, .105)) * riss[..., None]
setze("borke", b)
b = blattbild((.016, .060, .028), (.035, .105, .045), (.12, .22, .09), .55, .5, .2, .02)
a, _ = adern(.55, .105, .020)
st = np.clip(a * 1.3, 0, 1)[..., None] * np.clip(1.15 - np.abs(U_) * 1.2, 0, 1)[..., None]
setze("calathea", b * (1 - st) + np.array((.20, .34, .17)) * st)
m1, m2 = rauschen(24, stufen=4), rauschen(90, stufen=2)
setze("moos", (np.array((.045, .085, .016)) * (1 - m1[..., None]) + np.array((.150, .215, .045)) * m1[..., None]) * (.6 + .8 * m2[..., None]))
setze("klein", blattbild((.022, .085, .020), (.070, .190, .045), (.13, .26, .08), .5, .2, .4, .04))
# Zellen gegen Überbluten an den Rändern etwas nach innen nutzen
RANDP = 10 / Z
bild = (np.clip(atlas, 0, 1) ** (1 / 2.2) * 255 + .5).astype(np.uint8)
cv2.imwrite(os.path.join(AUS, "pflanzen.png"), bild[:, :, ::-1])


# ------------------------------------------------------------------ Formen
class Netz:
    def __init__(s):
        s.p, s.n, s.uv, s.uv2, s.c, s.i, s.k = [], [], [], [], [], [], 0

    def dazu(s, p, n, uv, uv2, c, i):
        s.p.append(p); s.n.append(n); s.uv.append(uv); s.uv2.append(uv2); s.c.append(c); s.i.append(i + s.k)
        s.k += len(p)

    def prim(s):
        z = lambda l: np.concatenate(l).astype(np.float32)
        return {"mat": "pflanze", "idx": np.concatenate(s.i), "POSITION": z(s.p), "NORMAL": z(s.n), "TEXCOORD_0": z(s.uv), "TEXCOORD_1": z(s.uv2), "COLOR_0": np.clip(z(s.c), 0, 1)}


def norm(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def in_zelle(name, u, t):
    x, y = zelle(name)
    f = lambda w: RANDP + np.clip(w, 0, 1) * (1 - 2 * RANDP)
    return np.stack([(x + f(u)) / SP, (y + f(t)) / RE], -1)


def oval(t, a=.9, b=.8):
    return np.clip(t, 0, 1) ** a * np.clip(1 - t, 0, 1) ** b


UMRISS = {
    "oval": lambda t: 1.75 * oval(t, .60, .62) * .86, "lanze": lambda t: 1.55 * oval(t, .42, .72) * .86,
    "herz": lambda t: np.where(t < .14, .55 + 3.1 * t, 1.0 - (np.clip(t - .14, 0, 1) / .86) ** 1.55), "geige": lambda t: (.52 + .30 * np.sin(np.clip(t * 1.15 - .28, 0, 1) * math.pi * .92) ** 1.2 - .16 * np.exp(-((t - .36) / .12) ** 2)) * np.clip(t / .06, 0, 1) ** .5 * np.clip((1 - t) / .10, 0, 1) ** .5 * 1.2,
    "band": lambda t: np.clip(.62 + .55 * t, 0, 1) * np.clip((1 - t) / .28, 0, 1) ** .62,
}


def blatt(N, p, richtung, oben, l, b, art, bild, neig=.6, falte=.25, reihen=6, spalten=2, f=(1, 1, 1), offen=1.0, wind=1.0, kerben=0, welle=0.0, stiel_dunkel=.75):
    """Ein Blatt als gewölbtes Netz. neig: wie weit es sich zur Spitze hin senkt (Bogenmaß)."""
    d = norm(richtung)
    q = norm(np.cross(d, norm(oben)))
    if not np.isfinite(q).all() or np.linalg.norm(np.cross(d, norm(oben))) < 1e-3:
        q = norm(np.cross(d, (1, 0, .01)))
    o = np.cross(q, d)
    if kerben:                                               # Fensterblatt: tiefe schmale Einschnitte
        ts = [0]
        for k in range(kerben):
            m = .20 + .66 * (k + .5) / kerben
            h = .33 / kerben
            ts += [m - h, m - .032, m, m + .032]
        t = np.array(ts + [.93, 1.0])
        tief = np.array([0] + [0, .0, 1, .0] * kerben + [0, 0], float)
    else:
        t = np.linspace(0, 1, reihen + 1)
        tief = np.zeros(reihen + 1)
    w = UMRISS[art](t)
    s = np.linspace(-1, 1, 2 * spalten + 1)
    winkel = np.cumsum(np.concatenate([[0], np.diff(t)])) * neig
    dt = np.concatenate([[0], np.diff(t)])
    laengs, hoch = np.cumsum(dt * np.cos(winkel)) * l, -np.cumsum(dt * np.sin(winkel)) * l
    P, UV = [], []
    for i in range(len(t)):
        for u in s:
            au = abs(u)
            zug = 1 - (tief[i] * .66 * (1 if au > .4 else 0))
            x = u * w[i] * b * zug
            z = -falte * au * w[i] * b * .9 + welle * b * math.sin(t[i] * 14 + u * 2.0) * au
            vor = (.10 * l * au if kerben else 0) * math.sin(t[i] * math.pi)
            P.append(np.asarray(p) + d * (laengs[i] + vor) + o * (hoch[i] + z) + q * x)
            UV.append((u * zug * .5 + .5, t[i]))
    P = np.array(P)
    m, k = len(t), len(s)
    I = np.array([(a, a + 1, a + k, a + 1, a + k + 1, a + k) for a in [i * k + j for i in range(m - 1) for j in range(k - 1)]]).reshape(-1, 3)
    n = np.zeros_like(P)
    fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    for j in range(3):
        np.add.at(n, I[:, j], fn)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    if (n @ o).mean() < 0:
        n = -n
    UV = np.array(UV)
    tt = UV[:, 1]
    c = np.concatenate([np.tile(np.asarray(f, float), (len(P), 1)), (offen * (stiel_dunkel + (1 - stiel_dunkel) * np.clip(tt * 2.2, 0, 1)))[:, None]], 1)
    N.dazu(P, n, in_zelle(bild, UV[:, 0], UV[:, 1]), np.stack([wind * tt, np.ones(len(P))], 1), c, I)


def klein(N, p, richtung, oben, l, b, bild, f, offen, wind=.5, neig=.4, falte=.35, fein=False):
    """Kleines Blatt: 2 Dreiecke, mit fein=True 4 und gebogen"""
    d = norm(richtung)
    q = np.cross(d, norm(oben))
    q = norm(q if np.linalg.norm(q) > 1e-3 else np.cross(d, (1, 0, .01)))
    o = np.cross(q, d)
    a = np.asarray(p, float)
    m = a + d * l * .42 + o * falte * b * .3
    s = a + d * l * math.cos(neig * .7) - o * l * math.sin(neig * .7) * .75
    L, R_ = m - q * b - o * falte * b, m + q * b - o * falte * b
    nl, nr = norm(o - q * falte * 1.2), norm(o + q * falte * 1.2)
    if fein:
        P = np.array([a, L, m, R_, s])
        n = np.array([o, nl, o, nr, norm(o + d * .5)])
        uv = np.array([(.5, 0), (0, .42), (.5, .42), (1, .42), (.5, 1)])
        I = np.array([(0, 1, 2), (0, 2, 3), (1, 4, 2), (2, 4, 3)])
        tt = np.array([0, .45, .45, .45, 1])
    else:
        P = np.array([a, L, R_, s])
        n = np.array([o, nl, nr, norm(o + d * .4)])
        uv = np.array([(.5, 0), (0, .42), (1, .42), (.5, 1)])
        I = np.array([(0, 1, 3), (0, 3, 2)])
        tt = np.array([0, .45, .45, 1])
    c = np.concatenate([np.tile(np.asarray(f, float), (len(P), 1)), (offen * (.72 + .28 * tt))[:, None]], 1)
    N.dazu(P, n, in_zelle(bild, uv[:, 0], uv[:, 1]), np.stack([wind * (.6 + .4 * tt), np.ones(len(P))], 1), c, I)


def rohr(N, punkte, radien, bild="borke", f=(1, 1, 1), seg=7, offen=1.0, wind=0.0, blatt_=0.0, laenge=.25, rillen=0.0):
    P = np.array(punkte, float)
    R = np.broadcast_to(np.asarray(radien, float), (len(P),))
    tg = np.gradient(P, axis=0)
    tg /= np.maximum(np.linalg.norm(tg, axis=1, keepdims=True), 1e-9)
    a = norm(np.cross(tg[0], (0, 0, 1) if abs(tg[0][2]) < .9 else (1, 0, 0)))
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    p, n, uv, w2, c, I = [], [], [], [], [], []
    for i in range(len(P)):
        a = norm(a - tg[i] * (a @ tg[i]))
        b = np.cross(tg[i], a)
        for j in range(seg + 1):
            w = j / seg * 2 * math.pi
            v = a * math.cos(w) + b * math.sin(w)
            rr = R[i] * (1 + rillen * math.sin(w * 3 + i * .9))
            p.append(P[i] + v * rr)
            n.append(v)
            t = (s[i] / laenge) % 2
            uv.append((j / seg, t if t <= 1 else 2 - t))
            w2.append((wind * i / (len(P) - 1), blatt_))
            c.append((*f, offen))
    for i in range(len(P) - 1):
        for j in range(seg):
            k = i * (seg + 1) + j
            I += [(k, k + 1, k + seg + 1), (k + 1, k + seg + 2, k + seg + 1)]
    uv = np.array(uv)
    N.dazu(np.array(p), np.array(n), in_zelle(bild, uv[:, 0], uv[:, 1]), np.array(w2), np.array(c), np.array(I))


def bogen(p, w, neig, l, n=8, fall=.6):
    """Kurve vom Fuß nach außen: neig = Winkel zur Senkrechten am Anfang, fall = Zunahme bis zum Ende"""
    P, a = [np.array(p, float)], neig
    for i in range(n):
        d = np.array([math.cos(w) * math.sin(a), math.cos(a), math.sin(w) * math.sin(a)])
        P.append(P[-1] + d * l / n)
        a += fall / n
    return np.array(P), d


def zuf(a, b):
    return float(r.uniform(a, b))


def toene(s=.12):
    h = zuf(1 - s, 1 + s)
    return (h * zuf(.92, 1.10), h, h * zuf(.86, 1.10))


def monstera():
    N = Netz()
    for i in range(13):
        t = i / 12
        w, l = i * 2.4 + zuf(-.25, .25), .30 + .62 * (1 - t) ** .0 * zuf(.45, 1.0)
        P, d = bogen((0, 0, 0), w, .20 + .55 * t * zuf(.8, 1.2), l * (1.0 - .35 * t), 8, .55)
        rohr(N, P, np.linspace(.0085, .0045, len(P)), "lanze", (.8, .9, .7), 6, .55, .4, 1)
        g = zuf(.27, .40) * (1 - .22 * t)
        richt = np.array([math.cos(w), zuf(-.55, -.05), math.sin(w)])
        blatt(N, P[-1], richt, (0, 1, 0), g, g * .50, "herz", "monstera", .75, .16, 0, 2, toene(), .72 + .28 * (1 - t), 1.0, 6, .03)
    return N                                                 # Höhe rund 1,0


def ast(N, a, w, l, rr, neig=.8, fall=.2, n=5):
    P, _ = bogen(a, w, neig, l, n, fall)
    P[1:-1] += r.normal(0, .012 * l, P[1:-1].shape)
    rohr(N, P, np.linspace(rr, rr * .4, len(P)), "borke", (1, 1, 1), 6, .6, .25)
    return P


def geigenfeige():
    N = Netz()
    for s in range(2):
        x = (s - .5) * .05
        P = np.array([(x + .03 * math.sin(t * 5 + s * 2) + (s - .5) * .16 * t, t * (1.0 + .12 * s), .025 * math.cos(t * 4 + s)) for t in np.linspace(0, 1, 9)]) * (1, .86, 1)
        rohr(N, P, np.linspace(.017, .008, 9), "borke", (1, 1, 1), 8, .6)
        for i in range(21):
            t = .36 + .64 * (i / 20)
            a = P[min(int(t * 8), 7)] * (1 - (t * 8) % 1) + P[min(int(t * 8) + 1, 8)] * ((t * 8) % 1)
            w = i * 2.4 + s * 1.3
            auf = -.05 + .95 * (t - .36)
            g = zuf(.20, .275) * (1.05 - .30 * max(t - .75, 0) * 2)
            d = norm((math.cos(w), auf + .30, math.sin(w)))
            rohr(N, [a, a + d * .035], [.0035, .003], "lanze", (.9, .9, .7), 5, .6, .4, 1)
            blatt(N, a + d * .033, d, (0, 1, 0), g, g * .40, "geige", "geige", .55, .16, 7, 2, toene(.14), .62 + .38 * abs(math.cos(w + 1)) ** .5, 1.0, 0, .05)
    return N                                                 # rund 1,05 hoch


def palme():
    N = Netz()
    for i in range(12):
        t = i / 11
        w = i * 2.4 + zuf(-.2, .2)
        l = zuf(.82, 1.08) * (1 - .18 * t)
        P, _ = bogen((math.cos(w) * .02, 0, math.sin(w) * .02), w, .03 + .26 * t, l * 1.12, 10, .80 + .45 * t)
        rohr(N, P, np.linspace(.0085, .0018, len(P)), "lanze", (1.35, 1.25, .8), 4, .6, .6, 1)
        f = toene(.14)
        for k in range(26):
            u = .24 + .75 * k / 25
            q = u * 10
            j = min(int(q), 9)
            a = P[j] * (1 - (q - j)) + P[j + 1] * (q - j)
            tg = norm(P[j + 1] - P[j])
            s = norm(np.cross(tg, (0, 1, 0)))
            lang = .235 * math.sin(math.pi * min(1, .12 + u * .86)) ** .55
            for sgn in (-1, 1):
                d = norm(s * sgn * (1 - .35 * u) + tg * (.55 + .6 * u) + np.array([0, .22 - .1 * u, 0]))
                klein(N, a, d, (0, 1, 0) + tg * .2, lang * zuf(.92, 1.06), .0125, "lanze", f, .62 + .38 * u, .9 * u + .2, .75, .5, True)
    return N                                                 # rund 0,95 hoch


def hanf():
    N = Netz()
    for i in range(13):
        w, rr = i * 2.4, .012 + .045 * math.sqrt(i / 13)
        a = (math.cos(w) * rr, 0, math.sin(w) * rr)
        neig = zuf(.03, .20)
        blatt(N, a, (math.cos(w) * neig, 1, math.sin(w) * neig), (math.cos(w), .1, math.sin(w)), zuf(.62, 1.0), zuf(.030, .042), "band", "hanf", zuf(-.12, .15), .42, 7, 2, toene(.08), .92, .35, 0, .10, .45)
    return N                                                 # 1,0 hoch


def farn():
    N = Netz()
    for i in range(24):
        t = i / 23
        w = i * 2.4
        l = zuf(.88, 1.15) * (1 - .25 * t)
        P, _ = bogen((0, 0, 0), w, .12 + .75 * t, l, 8, 1.55 + .3 * t)
        rohr(N, P, np.linspace(.0045, .0012, len(P)), "lanze", (.9, .8, .45), 3, .55, .5, 1)
        f = toene(.16)
        for k in range(17):
            u = .10 + .88 * k / 16
            q = u * 8
            j = min(int(q), 7)
            a = P[j] * (1 - (q - j)) + P[j + 1] * (q - j)
            tg = norm(P[j + 1] - P[j])
            s = norm(np.cross(tg, (0, 1, 0)))
            lang = .165 * math.sin(math.pi * (.16 + .80 * u)) ** .8 + .012
            for sgn in (-1, 1):
                klein(N, a, s * sgn + tg * .28 + np.array([0, .10, 0]), (0, 1, 0), lang, .021, "lanze", f, .50 + .50 * u, .8 * u + .2, .45, .25)
    return N                                                 # Halbmesser rund 0,75 bei Größe 1


def ranke(seite):
    """Efeutute, fällt 1 m tief. seite: nur in den Halbraum +z, für Regale und Wände"""
    N = Netz()
    for i in range(8):
        w = (math.pi / 2 + zuf(-.95, .95)) if seite else i * .785 + zuf(-.3, .3)
        l, aus = zuf(.40, 1.0), zuf(.07, .15)
        P = []
        for t in np.linspace(0, 1, 13):
            v = min(1, t * 4.5)
            P.append((math.cos(w) * (.03 + aus * v) + .018 * math.sin(t * 9 + i), .055 * math.sin(v * math.pi) - l * max(0, t - .13), math.sin(w) * (.03 + aus * v) + .018 * math.cos(t * 8 + i)))
        P = np.array(P)
        rohr(N, P, .0024, "lanze", (.8, .8, .5), 3, .7, .5, 1)
        m = int(8 + l * 11)
        for k in range(m):
            t = (k + .5) / m * 11.99
            j = int(t)
            a = P[j] * (1 - (t - j)) + P[j + 1] * (t - j)
            q = w + (1 if k % 2 else -1) * zuf(.5, 1.25)
            d = norm((math.cos(q), zuf(-.25, .25), math.sin(q)))
            e = a + d * .022
            g = zuf(.050, .082) * (1 - .25 * t / 12)
            blatt(N, e, (d[0], -.55, d[2]), (d[0] * .3, 1, d[2] * .3), g, g * .43, "herz", "efeu", .75, .22, 3, 1, toene(.14), .62 + .38 * min(1, t / 5), .9)
    return N


def busch(art):
    """0 Glücksfeder, 1 Korbmarante, 2 rundes Peperomia-Büschel. Halbmesser rund 1"""
    N = Netz()
    if art == 0:
        for i in range(15):
            t = i / 14
            w = i * 2.4
            P, _ = bogen((0, 0, 0), w, .10 + .62 * t, zuf(.95, 1.35) * (1 - .22 * t), 9, .75)
            rohr(N, P, np.linspace(.024, .008, 10), "glanz", (1.1, 1.2, .9), 6, .6, .4, 1)
            f = toene(.12)
            for k in range(9):
                u = .18 + .80 * k / 8
                j = min(int(u * 9), 8)
                a = P[j] * (1 - (u * 9 - j)) + P[j + 1] * (u * 9 - j)
                tg = norm(P[j + 1] - P[j])
                s = norm(np.cross(tg, (0, 1, 0)))
                for sgn in (-1, 1):
                    blatt(N, a, s * sgn + tg * .55, (0, 1, 0), .30 * (1 - .35 * abs(u - .5)), .075, "oval", "glanz", .4, .25, 3, 1, f, .55 + .45 * u, .6 * u)
    elif art == 1:
        for i in range(24):
            t = i / 23
            w = i * 2.4
            P, _ = bogen((0, 0, 0), w, .15 + .75 * t, zuf(.50, .85), 5, .6)
            rohr(N, P, .012, "lanze", (.9, .8, .6), 4, .5, .4, 1)
            g = zuf(.52, .72)
            blatt(N, P[-1], (math.cos(w), .35 - .6 * t, math.sin(w)), (0, 1, 0), g, g * .27, "oval", "calathea", .8, .2, 6, 2, toene(.12), .62 + .38 * (1 - t), .8, 0, .05)
    else:
        for i in range(34):
            t = i / 33
            w = i * 2.4
            P, _ = bogen((0, 0, 0), w, .10 + 1.05 * t, zuf(.45, .80), 4, .5)
            rohr(N, P, .010, "ahorn", (.6, .8, .7), 4, .5, .4, 1)
            g = zuf(.36, .50)
            blatt(N, P[-1], (math.cos(w), .25 - .5 * t, math.sin(w)), (0, 1, 0), g, g * .44, "herz", "klein", .9, -.12, 4, 2, toene(.16), .55 + .45 * (1 - t), .7)
    return N


# ------------------------------------------------------------------ Bonsais
def drehform(N, profil, bx, bz, f, bild="weiss", seg=36, eck=4.0, offen=1.0):
    """Schale mit abgerundet eckigem Grundriss: profil = [(Faktor, Höhe)]"""
    w = np.linspace(0, 2 * math.pi, seg + 1)
    k = (np.abs(np.cos(w)) ** eck + np.abs(np.sin(w)) ** eck) ** (-1 / eck)
    p, c = [], []
    for m, h in profil:
        p.append(np.stack([np.cos(w) * k * bx * m, np.full(seg + 1, h), np.sin(w) * k * bz * m], 1))
    P = np.concatenate(p)
    I = np.array([(i * (seg + 1) + j, i * (seg + 1) + j + 1, (i + 1) * (seg + 1) + j, i * (seg + 1) + j + 1, (i + 1) * (seg + 1) + j + 1, (i + 1) * (seg + 1) + j) for i in range(len(profil) - 1) for j in range(seg)]).reshape(-1, 3)
    fn = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    n = np.zeros_like(P)
    for j in range(3):
        np.add.at(n, I[:, j], fn)
    n[::seg + 1] += n[seg::seg + 1]
    n[seg::seg + 1] = n[::seg + 1]
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    h = np.array([a[1] for a in profil]).repeat(seg + 1)
    o = offen * np.clip(.62 + .38 * (h - h.min()) / max(np.ptp(h), 1e-6), 0, 1)
    uv = np.stack([P[:, 0] / bx * .5 + .5, P[:, 2] / bz * .5 + .5], 1) if bild == "moos" else np.full((len(P), 2), .5)
    N.dazu(P, n, in_zelle(bild, uv[:, 0], uv[:, 1]), np.zeros((len(P), 2)), np.concatenate([np.tile(f, (len(P), 1)), o[:, None]], 1), I)


def klumpen(N, p, s, f, bild, seg=9, ringe=6, zackig=.12, offen=1.0, normal_oben=False):
    """Unregelmäßiger Klumpen: Stein, Mooskissen, dunkler Kern im Laub"""
    P, n = [], []
    ph = r.uniform(0, 6, 3)
    for i in range(ringe + 1):
        a = i / ringe * math.pi
        for j in range(seg + 1):
            w = j / seg * 2 * math.pi
            v = np.array([math.sin(a) * math.cos(w), math.cos(a), math.sin(a) * math.sin(w)])
            k = 1 + zackig * (math.sin(v[0] * 4 + ph[0]) + math.sin(v[1] * 5 + ph[1]) + math.sin(v[2] * 4.5 + ph[2])) / 1.5
            P.append(np.asarray(p) + v * np.asarray(s) * k)
            n.append(norm(v / np.asarray(s)))
    I = np.array([(i * (seg + 1) + j, i * (seg + 1) + j + 1, (i + 1) * (seg + 1) + j, i * (seg + 1) + j + 1, (i + 1) * (seg + 1) + j + 1, (i + 1) * (seg + 1) + j) for i in range(ringe) for j in range(seg)]).reshape(-1, 3)
    P, n = np.array(P), np.array(n)
    uv = np.stack([.5 + .4 * n[:, 0], .5 + .4 * n[:, 2]], 1)
    o = offen * (.60 + .40 * np.clip(n[:, 1] * .8 + .4, 0, 1))
    N.dazu(P, n, in_zelle(bild, uv[:, 0], uv[:, 1]), np.zeros((len(P), 2)), np.concatenate([np.tile(f, (len(P), 1)), o[:, None]], 1), I)


def schale(N, bx, bz, h, f, eck=4.0, moos=(1, 1, 1)):
    drehform(N, [(0, .006), (.80, .006), (.82, 0), (.86, 0), (.88, .010), (.97, h * .55), (1.0, h - .008), (1.07, h - .006), (1.08, h), (1.0, h), (.97, h - .007)], bx, bz, f, eck=eck)
    drehform(N, [(.985, h - .010), (.90, h - .002), (.65, h + .008), (.35, h + .013), (.02, h + .015)], bx, bz, moos, "moos", eck=eck)
    for i in range(7):
        w = zuf(0, 6.28)
        klumpen(N, (math.cos(w) * bx * zuf(.4, .78), h + .003, math.sin(w) * bz * zuf(.4, .78)), (zuf(.010, .022), zuf(.005, .010), zuf(.010, .020)), (zuf(.9, 1.35), zuf(.95, 1.3), 1), "moos", 8, 5)
    for i in range(3):
        w = zuf(0, 6.28)
        g = zuf(.007, .015)
        klumpen(N, (math.cos(w) * bx * .62, h + g * .3, math.sin(w) * bz * .62), (g * 1.4, g, g), (.55, .53, .50) if i else (.36, .35, .35), "weiss", 7, 5, .22)


def stamm(N, P, r0, r1, wurzeln=6):
    P = np.array(P, float)
    t = np.linspace(0, 1, len(P))
    R = r0 * (1 - t) ** .8 + r1 * t
    R[0] *= 1.45
    R[1] *= 1.12
    rohr(N, P, R, "borke", (1.15, 1.08, 1.0), 9, .85, 0, 0, .10, .10)
    for i in range(wurzeln):
        w = i * 6.28 / wurzeln + zuf(-.3, .3)
        l = r0 * zuf(2.0, 3.4)
        a = P[0] + np.array([0, r0 * .7, 0])
        rohr(N, [a, a + (math.cos(w) * l * .45, -r0 * .35, math.sin(w) * l * .45), a + (math.cos(w) * l, -r0 * 1.0, math.sin(w) * l)], [r0 * .62, r0 * .40, r0 * .10], "borke", (1.1, 1.05, 1), 6, .75)
    return P


def nadelkissen(N, m, s, f, anzahl, g, bild="klein", breit=.24, kern=(.55, .62, .5)):
    """Laubpolster: dunkler Kern, darauf kleine Büschel, nach außen gerichtet"""
    klumpen(N, m, np.array(s) * .80, kern, "moos", 10, 6, .16, .55)
    for i in range(anzahl):
        k = (i + .5) / anzahl
        a, w = math.acos(1 - 1.55 * k), i * 2.39996
        v = np.array([math.sin(a) * math.cos(w), math.cos(a), math.sin(a) * math.sin(w)])
        p = np.asarray(m) + v * np.asarray(s) * zuf(.72, .95)
        hell = .62 + .38 * max(v[1], 0) ** .7
        t = toene(.18)
        for q in range(4):
            ww = q * 1.571 + i
            d = norm(v + .95 * np.array([math.cos(ww), .25, math.sin(ww)]))
            klein(N, p, d, v, g * zuf(.8, 1.2), g * breit, bild, np.array(f) * t, hell, .25, .3, .2)


def bonsai_wacholder():
    N = Netz()
    schale(N, .135, .090, .052, (.10, .16, .22))
    P = stamm(N, [(-.035, .052, 0), (-.028, .085, .006), (.012, .125, .010), (.036, .165, -.004), (.018, .205, -.012), (-.018, .240, -.004), (-.026, .275, .006), (-.008, .305, .008)], .020, .005)
    for t, w, l, g in [(2.2, .2, .105, .070), (3.0, 3.4, .110, .066), (3.6, 1.6, .075, .054), (4.3, 5.6, .085, .056), (5.0, 2.6, .080, .052), (5.7, .6, .062, .046), (7, 0, 0, .050)]:
        j = min(int(t), 6)
        a = P[j] * (1 - (t - j)) + P[j + 1] * (t - j)
        e = a
        if l:
            Q = ast(N, a, w, l, .0075, 1.15, .35, 4)
            e = Q[-1]
        nadelkissen(N, e + np.array([0, .012, 0]), (g, g * .40, g * .86), (.86, 1.02, .86), 46, .020, "klein", .20)
    return N


def bonsai_ahorn():
    N = Netz()
    schale(N, .120, .085, .040, (.055, .060, .070), 2.2)
    P = stamm(N, [(0, .040, 0), (.006, .080, 0), (-.012, .120, .008), (-.004, .165, .004), (.012, .205, -.004), (.004, .240, 0)], .017, .005, 7)
    spitzen = []
    for i in range(9):
        t = 1.6 + 3.3 * i / 8
        j = min(int(t), 4)
        a = P[j] * (1 - (t - j)) + P[j + 1] * (t - j)
        Q = ast(N, a, i * 2.4, zuf(.10, .15) * (1.15 - .09 * i), .006, 1.05 - .08 * i, -.1, 5)
        spitzen += [Q[2], Q[3], Q[4], Q[5]]
        for k in (-.6, .6):
            Q2 = ast(N, Q[3], i * 2.4 + k, zuf(.045, .07), .003, .9, 0, 3)
            spitzen += [Q2[2], Q2[3]]
    for i in range(330):
        a = spitzen[i % len(spitzen)] + r.normal(0, .015, 3)
        w = zuf(0, 6.28)
        hell = np.clip(.45 + (a[1] - .10) * 2.6 + .8 * math.hypot(a[0], a[2]), .4, 1)
        t = np.array((zuf(.75, 1.25), zuf(.7, 1.9), zuf(.7, 1.3)))
        g = zuf(.018, .028)
        d = np.array([math.cos(w), zuf(-.5, .1), math.sin(w)])
        s = norm(np.cross(d, (0, 1, 0)))
        for x, l in ((0, 1.0), (.62, .85), (-.62, .85), (1.35, .55), (-1.35, .55)):      # fünf Lappen
            klein(N, a, norm(d) * math.cos(x) + s * math.sin(x), (0, 1, 0), g * l, g * .22, "ahorn", t, hell, .7, .35, .1)
    return N


def bonsai_ficus():
    N = Netz()
    schale(N, .150, .095, .046, (.40, .13, .055), 5)
    P = stamm(N, [(.02, .046, 0), (.012, .080, .004), (-.016, .115, .004), (-.024, .150, -.004), (0, .185, -.004), (.018, .215, 0)], .026, .008, 8)
    for t, w, l, g in [(2.0, 3.3, .12, .078), (2.6, .1, .13, .082), (3.4, 1.7, .08, .066), (3.8, 4.7, .085, .066), (4.4, 2.7, .070, .066), (5, 0, 0, .074)]:
        j = min(int(t), 4)
        a = P[j] * (1 - (t - j)) + P[j + 1] * (t - j)
        e = ast(N, a, w, l, .009, 1.05, -.1, 4)[-1] if l else a
        nadelkissen(N, e + np.array([0, .018, 0]), (g, g * .55, g * .92), (1.05, 1.08, .9), 50, .021, "glanz", .40, (.45, .55, .42))
    return N


def bonsai_kaskade():
    N = Netz()
    drehform(N, [(0, .004), (.70, .004), (.72, 0), (.78, 0), (.80, .010), (.92, .11), (.96, .135), (1.05, .138), (1.06, .148), (.96, .148), (.93, .140)], .058, .058, (.13, .17, .13), eck=6)
    drehform(N, [(.95, .138), (.6, .148), (.02, .154)], .058, .058, (1, 1, 1), "moos", eck=6)
    P = stamm(N, [(-.010, .146, 0), (-.004, .180, 0), (.030, .205, .004), (.075, .200, .008), (.112, .165, .006), (.135, .115, -.002), (.155, .060, -.004), (.185, .015, .002)], .015, .003, 5)
    for t, w, l, g in [(1.5, 3.5, .075, .050), (2.4, 1.4, .055, .044), (3.2, 5.0, .055, .044), (4.2, .8, .050, .044), (5.0, 4.6, .045, .040), (6.0, 1.2, .040, .038), (7, 0, 0, .036)]:
        j = min(int(t), 6)
        a = P[j] * (1 - (t - j)) + P[j + 1] * (t - j)
        e = ast(N, a, w, l, .005, 1.2, .1, 3)[-1] if l else a
        nadelkissen(N, e + np.array([0, .010, 0]), (g, g * .42, g * .9), (.80, 1.0, .92), 36, .021, "lanze", .13)
    return N


def bonsai_hain():
    """Kleiner Wald aus fünf Stämmen auf flacher Schale"""
    N = Netz()
    schale(N, .190, .105, .026, (.16, .15, .14), 2.6)
    for i, (x, z, h) in enumerate([(-.02, .0, .235), (.055, .025, .195), (-.085, -.012, .180), (.110, -.020, .150), (-.050, .045, .140)]):
        P = stamm(N, [(x + .008 * math.sin(k * 1.3 + i), .026 + h * k / 5, z + .007 * math.cos(k * 1.7 + i)) for k in range(6)], .0075 + h * .02, .002, 5)
        for k in range(5):
            t = 2.0 + .75 * k
            j = min(int(t), 4)
            a = P[j] * (1 - (t - j)) + P[j + 1] * (t - j)
            g = (.052 - .006 * k) * h / .2
            e = ast(N, a, k * 2.4 + i, g * .9, .0025, 1.2, 0, 3)[-1]
            nadelkissen(N, e, (g, g * .42, g * .9), (.95, 1.08, .75), 20, .018, "klein", .30)
    return N


teile = {}
r = np.random.default_rng(11)
for name, f in [("monstera", monstera), ("geigenfeige", geigenfeige), ("palme", palme), ("bogenhanf", hanf), ("farn", farn), ("ranke", lambda: ranke(False)), ("ranke_wand", lambda: ranke(True)),
                ("busch0", lambda: busch(0)), ("busch1", lambda: busch(1)), ("busch2", lambda: busch(2)), ("bonsai_wacholder", bonsai_wacholder), ("bonsai_ahorn", bonsai_ahorn),
                ("bonsai_ficus", bonsai_ficus), ("bonsai_kaskade", bonsai_kaskade), ("bonsai_hain", bonsai_hain)]:
    p = f().prim()
    teile[name] = [p]
    lo, hi = p["POSITION"].min(0), p["POSITION"].max(0)
    print(f"{name:18s} {len(p['idx']):6d} Dreiecke  {lo.round(2)} {hi.round(2)}")
netze.schreiben(os.path.join(AUS, "pflanzen.glb"), teile)
