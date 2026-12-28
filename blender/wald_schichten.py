"""Macht aus den gerechneten Waldschichten Bilder und Tiefengitter für die App.

Aufruf: python3 wald_schichten.py ORDNER_MIT_EXR app/assets
Ergebnis: wald_fern.webp, wald_mitte.webp, wald_boden.webp, wald_kraut.webp, wald_vorn.webp, wald_spiegel.webp und wald.bin
wald.bin: je Schicht lo, hi (Grad), Spalten, Zeilen als float32, dann Abstand je Gitterpunkt (float32, 0 = leer)
"""
import glob
import math
import os
import sys

import cv2
import numpy as np
import OpenEXR

AUS, ZIEL = sys.argv[1:3]
BREITE = {}
for p in glob.glob(os.path.join(AUS, "*_*_0.exr")):          # die größte gerechnete Fassung zählt
    n_, b_ = os.path.basename(p).split("_")[:2]
    BREITE[n_] = max(BREITE.get(n_, 0), int(b_))
SCHICHT = {"fern": (-24, 90, 192, 64), "mitte": (-40, 90, 384, 140), "boden": (-90, 14, 448, 200), "kraut": (-84, 20, 640, 220), "vorn": (-90, 14, 512, 224)}
SONNE = np.array([-.33, .70, .62])
SONNE /= np.linalg.norm(SONNE)
WASSER, AUGE = -.17, 1.18
BELICHTUNG = float(os.environ.get("EV", 1.0))


def exr(p):
    with OpenEXR.File(p, separate_channels=True) as f:
        c = f.channels()
        return np.stack([c[next(x for x in c if x.split(".")[-1] == q)].pixels for q in "RGBA"], -1).astype(np.float32)


def lesen(name):
    """Farbe mit Deckung, dazu der Abstand in derselben Größe"""
    c = np.concatenate([exr(os.path.join(AUS, f"{name}_{BREITE[name]}_{k}.exr")) for k in range(4)], 1)
    t = exr(os.path.join(AUS, f"{name}_tiefe.exr"))
    d = np.where(t[..., 3] > .5, t[..., 0], 0)
    return c, cv2.resize(d, (c.shape[1], c.shape[0]), interpolation=cv2.INTER_NEAREST), d


def richtungen(h, b, lo, hi):
    """Blickrichtung je Bildpunkt in Blender-Achsen; Bildmitte schaut nach +y"""
    la = np.radians(hi - (np.arange(h) + .5) / h * (hi - lo))[:, None]
    lg = ((np.arange(b) + .5) / b - .5)[None] * 2 * np.pi
    return np.stack([np.cos(la) * np.sin(lg), np.cos(la) * np.cos(lg), np.broadcast_to(np.sin(la), (h, b))], -1).astype(np.float32)


def ton(c):
    """Weiche Kurve: helle Stellen laufen warm aus, Schatten behalten Zeichnung"""
    c = np.clip(c * 2 ** BELICHTUNG * .60, 0, None)
    l = (c * np.array([.25, .65, .10], np.float32)).sum(-1, keepdims=True)
    c = c * .88 + l * .12
    k = c * (c * 2.51 + .03) / (c * (c * 2.43 + .59) + .14)
    return np.clip(k, 0, 1) ** (1 / 2.2)


def nebel(c, a, d, ri):
    """Morgendunst: nimmt mit der Entfernung zu, liegt tiefer dichter und leuchtet zur Sonne hin"""
    s = np.clip(ri @ SONNE.astype(np.float32), 0, 1)
    z = ri[..., 2]
    d = np.where((d > 0) & (d < 200), d, 200).astype(np.float32)
    dicht = .020 * np.exp(-np.clip(z * d - 1.0, 0, None) * .055)
    f = 1 - np.exp(-np.clip(d - 3.0, 0, None) * dicht)
    f = np.clip(f, 0, .93)
    himmel = d > 150                                            # oben wird der Himmel klar
    f = np.where(himmel, .93 * np.exp(-np.clip(z - .10, 0, None) * 2.6), f)[..., None]
    farbe = np.array([.62, .74, .80], np.float32) * .85 + (s ** 3)[..., None] * np.array([1.5, 1.05, .52], np.float32) + (s ** 24)[..., None] * np.array([3.4, 2.6, 1.4], np.float32)
    return c * (1 - f) + farbe * f * a


def im_bett(p):
    """1 im Bachbett, weich zu 0 am Ufer; Bach wie in wald.py. Hält Rundungsfehler der Tiefe vom Ufer fern."""
    x, y = p[..., 0], p[..., 1]
    mitte = 4.35 + np.sin(x * .33 + .5) + .55 * np.sin(x * .12 - .8) + .012 * x * x * (x < 0)
    m = .33 * np.cos(x * .33 + .5) + .066 * np.cos(x * .12 - .8) + .024 * x * (x < 0)
    breite = 1.35 + .30 * np.sin(x * .7 + 1.0) + .15 * np.sin(x * 1.9)
    return np.clip((1.22 - np.abs(y - mitte) / np.sqrt(1 + m * m) / breite) / .10, 0, 1).astype(np.float32)


gitter = []
klein = None
for name, (lo, hi, sp, ze) in SCHICHT.items():
    c, d, dg = lesen(name)
    h, b = d.shape
    ri = richtungen(h, b, lo, hi)
    a = np.clip(c[..., 3:4], 0, 1) if name != "fern" else np.ones((h, b, 1), np.float32)
    leer = (d > 1000) | (d <= 0)
    dn = np.where(leer, 0, d).astype(np.float32)               # halb gedeckte Randpunkte bekommen den Dunst ihrer Nachbarn
    if name != "fern":
        weit = cv2.dilate(dn, np.ones((3, 3), np.uint8), iterations=6)
        dn = np.where(leer, np.where(weit > 0, weit, 8), dn)
    f = nebel(c[..., :3], a, np.where(leer & (name == "fern"), 200, dn), ri)
    if name == "fern":
        klein = f
        tief = WASSER - (AUGE + ri[..., 2] * np.where(leer, 0, d))           # auch in der Ferne fließt der Bach: Tiefe in die Deckung
        nass = np.where(leer, 0, np.clip(tief / .60, 0, 1)) * im_bett(ri * d[..., None])
        nass = cv2.GaussianBlur(nass.astype(np.float32), (0, 0), .8)
        aus = np.concatenate([ton(f), .2 + .8 * nass[..., None]], -1)
    else:                                                     # Farbe unter den Rändern weiterziehen, dann gibt es keine dunklen Säume
        voll = np.where(a > .02, f / np.maximum(a, .02), 0)
        g = (a[..., 0] > .02).astype(np.float32)
        vv, gg = voll * g[..., None], g
        fuell = np.zeros_like(voll)
        rest = np.ones((h, b), bool)
        for s in (3, 9, 27, 81):
            v2, g2 = cv2.blur(vv, (s, s)), cv2.blur(gg, (s, s))
            m = rest & (g2 > 1e-3)
            fuell[m] = v2[m] / g2[m][:, None]
            rest &= ~m
        t = ton(np.where(g[..., None] > 0, voll, fuell))
        deck = a
        if name in ("boden", "vorn"):                           # Deckung sagt, wie tief der Punkt unter Wasser liegt: 0 nichts, 0.2 trocken, 0.2 bis 1 bis 60 cm tief
            hg, bg = dg.shape
            tief = WASSER - (AUGE + richtungen(hg, bg, lo, hi)[..., 2] * dg)
            nass = np.where(dg > 0, np.clip(tief / .60, 0, 1), 0).astype(np.float32) * im_bett(richtungen(hg, bg, lo, hi) * dg[..., None])
            if name == "vorn":                                  # neben den Steinen die Tiefe ihres Rands weiterführen, sonst bleibt unter Wasser ein trockener Umriss
                from scipy.ndimage import distance_transform_edt
                iy, ix = distance_transform_edt(dg <= 0, return_distances=False, return_indices=True)
                nass = nass[iy, ix]
            nass = cv2.resize(cv2.GaussianBlur(nass, (0, 0), .7 * bg / b), (b, h), interpolation=cv2.INTER_AREA if bg > b else cv2.INTER_LINEAR)
            deck = a * (.2 + .8 * nass[..., None])
        aus = np.concatenate([t, deck], -1)
    aus = (aus * 255 + .5).clip(0, 255).astype(np.uint8)
    q = cv2.cvtColor(aus, cv2.COLOR_RGBA2BGRA if aus.shape[2] == 4 else cv2.COLOR_RGB2BGR)
    if q.shape[0] % 4:                                       # ASTC und BPTC wollen Vielfache von 4
        q = cv2.resize(q, (q.shape[1], q.shape[0] // 4 * 4), interpolation=cv2.INTER_AREA)
    cv2.imwrite(os.path.join(ZIEL, f"wald_{name}.webp"), q, [cv2.IMWRITE_WEBP_QUALITY, 92])
    # Tiefengitter: je Zelle der nahe Rand, Löcher vom Nachbarn, dann geglättet
    lim = {"fern": (13, 60), "mitte": (4, 16), "boden": (.3, 16), "kraut": (.8, 7.5), "vorn": (.3, 16)}[name]
    gut = ~leer & (a[..., 0] > .35)
    dd = np.where(gut, np.clip(d, *lim), np.nan)
    ze1, sp1 = ze + 1, sp + 1
    w = np.zeros((ze1, sp), np.float32)
    da = np.zeros((ze1, sp), bool)
    for i in range(ze1):
        y0, y1 = max(int((i - .55) / ze * h), 0), min(int((i + .55) / ze * h) + 1, h)
        for j in range(sp):
            x0, x1 = int((j - .55) / sp * b), int((j + .55) / sp * b) + 1
            f_ = dd[y0:y1].take(range(x0, x1), axis=1, mode="wrap")
            ok = ~np.isnan(f_)
            if ok.any():
                w[i, j] = np.nanpercentile(f_, 35)
                da[i, j] = True
    if name == "fern":
        w[~da], da[:] = lim[1], True
    g = da.astype(np.float32)
    voll, gg = w * g, g.copy()
    for s in (3, 5, 9, 17, 33, 65):                             # leere Stellen
        rand = s // 2
        v2 = cv2.blur(np.pad(voll, ((rand, rand), (0, 0)), "edge").take(range(-rand, sp + rand), axis=1, mode="wrap"), (s, s))[rand:-rand, rand:-rand]
        g2 = cv2.blur(np.pad(gg, ((rand, rand), (0, 0)), "edge").take(range(-rand, sp + rand), axis=1, mode="wrap"), (s, s))[rand:-rand, rand:-rand]
        m = ~da & (g2 > 1e-4) & (w == 0)
        w[m] = v2[m] / g2[m]
    w[w == 0] = lim[1]
    if name != "boden":
        kk = 5 if name == "mitte" else 3
        w = cv2.GaussianBlur(np.pad(w, ((3, 3), (0, 0)), "edge").take(range(-3, sp + 3), axis=1, mode="wrap"), (kk, kk), 0)[3:-3, 3:-3]
    # Zellen ohne sichtbaren Inhalt weglassen
    al = cv2.resize(cv2.dilate((a[..., 0] > .01).astype(np.uint8), np.ones((5, 5), np.uint8)), (sp, ze), interpolation=cv2.INTER_AREA) if name != "fern" else np.ones((ze, sp), np.uint8)
    al = np.array([[cv2.countNonZero((a[int(i / ze * h):int((i + 1) / ze * h) + 1, int(j / sp * b):int((j + 1) / sp * b) + 1, 0] > .01).astype(np.uint8)) > 0 for j in range(sp)] for i in range(ze)]) if name != "fern" else np.ones((ze, sp), bool)
    w = np.concatenate([w, w[:, :1]], 1)
    gitter.append(np.concatenate([np.array([lo, hi, sp, ze], np.float32), w.ravel(), al.astype(np.float32).ravel()]))
    print(name, c.shape, "Dreiecke", int(al.sum()) * 2, "Tiefe %.2f bis %.2f" % (w.min(), w.max()), os.path.getsize(os.path.join(ZIEL, f"wald_{name}.webp")) // 1024, "KB", flush=True)
np.concatenate(gitter).astype(np.float32).tofile(os.path.join(ZIEL, "wald.bin"))
# Kleines Rundbild für die Wasserspiegelung: fern + mitte, weich
m, _, _ = lesen("mitte")
lo, hi = SCHICHT["fern"][:2]
lo2, hi2 = SCHICHT["mitte"][:2]
ab = int(round((hi2 - lo) / (hi2 - lo2) * m.shape[0]))
m = cv2.resize(m[:ab], (klein.shape[1], klein.shape[0]), interpolation=cv2.INTER_AREA)
s = klein * (1 - m[..., 3:4]) + m[..., :3]
s = cv2.resize(cv2.GaussianBlur(s, (0, 0), klein.shape[1] / 1400), (1024, int(1024 * klein.shape[0] / klein.shape[1])), interpolation=cv2.INTER_AREA)
cv2.imwrite(os.path.join(ZIEL, "wald_spiegel.webp"), cv2.cvtColor((ton(s) * 255).astype(np.uint8), cv2.COLOR_RGB2BGR), [cv2.IMWRITE_WEBP_QUALITY, 90])
