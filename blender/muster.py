"""Stoffmuster für den Meditationsraum: Mandala, Sonne und Mond, Kelim, Batik. Eigene Entwürfe.

Aufruf: python3 muster.py ZIEL.png        2 x 2 Felder zu 1024
"""
import math
import sys

import cv2
import numpy as np

N, F = 1024, 2                                              # Feld, Überabtastung
M = N * F
r = np.random.default_rng(4)
y, x = np.mgrid[0:M, 0:M].astype(np.float32)
u, v = (x - M / 2) / (M / 2), (y - M / 2) / (M / 2)
rad, win = np.hypot(u, v), np.arctan2(v, u)
f = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255
weich = lambda a, b=.004: np.clip(a / b + .5, 0, 1)[..., None]


def misch(b, m, c):
    return b * (1 - m) + f(c) * m


def mandala():
    b = np.ones((M, M, 3), np.float32) * f("#5b1f3f")
    ringe = [(.98, "#e8b04a"), (.955, "#7b2447"), (.86, "#d8693a"), (.845, "#f3d9a4"), (.70, "#2e6f73"), (.685, "#f3d9a4"), (.50, "#8c2f57"), (.488, "#e8b04a"), (.32, "#1f4f63"), (.31, "#f3d9a4"), (.17, "#d8693a")]
    for g, c in ringe:
        b = misch(b, weich(g - rad), c)
    for n, r0, l, br, c, c2, dr in [(32, .905, .042, .055, "#f3d9a4", "#d8693a", 0), (24, .775, .075, .085, "#f0a640", "#7b2447", .5), (16, .595, .092, .125, "#e9dcc0", "#d8693a", 0), (12, .405, .082, .135, "#e8b04a", "#2e6f73", .5), (8, .24, .068, .14, "#f3d9a4", "#8c2f57", 0)]:
        w = (win / (2 * math.pi) * n + dr) % 1 - .5
        a, d = w * 2 * math.pi / n * r0, rad - r0                   # Blütenblatt: spitz nach außen
        spitz = np.clip((d + l) / (2 * l), 0, 1)
        breite = br / 2 * np.clip(np.sin(np.clip(spitz, 0, 1) * math.pi), 0, 1) ** .8 * (1.15 - .5 * spitz)
        b = misch(b, weich(breite - np.abs(a)) * weich(l - np.abs(d)), c)
        b = misch(b, weich(breite * .55 - np.abs(a)) * weich(l * .72 - np.abs(d + l * .12)), c2)
        b = misch(b, weich(.007 - np.hypot(a, d - l * .25)), "#fff4d8")
    for n, r0, g, c in [(48, .855, .006, "#5b1f3f"), (40, .693, .006, "#7b2447"), (24, .494, .007, "#5b1f3f")]:
        w = ((win / (2 * math.pi) * n) % 1 - .5) * 2 * math.pi / n * r0
        b = misch(b, weich(g - np.hypot(w, rad - r0)), c)
    s = np.abs(((win / (2 * math.pi) * 16) % 1) - .5) * 2
    b = misch(b, weich(.05 + .085 * s ** 1.5 - rad), "#f3d9a4")
    b = misch(b, weich(.045 - rad), "#8c2f57")
    return b


def sonne_mond():
    b = np.ones((M, M, 3), np.float32) * f("#1c2350")
    b *= (1 + .25 * (v[..., None] * -.5))
    for _ in range(90):
        a, c = r.uniform(-.93, .93, 2)
        g = r.uniform(.003, .010)
        d = np.abs(u - a) ** .55 + np.abs(v - c) ** .55
        b = misch(b, weich(g ** .55 * 1.9 - d, .02), "#f0d28a")
    k = 24
    s = np.abs(((win / (2 * math.pi) * k) % 1) - .5) * 2
    z = np.where((np.floor(win / (2 * math.pi) * k + .5) % 2) == 0, .27, .17)
    b = misch(b, weich(.36 + z * s ** 1.3 - rad), "#e39a3b")
    b = misch(b, weich(.352 - rad), "#1c2350")
    b = misch(b, weich(.335 - rad), "#f1c465")
    mond = weich(.335 - rad) * weich(np.hypot(u - .15, v) - .30)
    b = misch(b, mond, "#e9dfc6")
    for wx in (.10, .24):                                    # geschlossene Augen, Wimpern, Mund
        b = misch(b, weich(.006 - np.abs(np.hypot((u - wx) * 1.0, (v + .02)) - .045)) * weich(v + .02), "#5a2f1a")
    b = misch(b, weich(.007 - np.abs(np.hypot(u - .17, v - .10) - .055)) * weich(v - .125), "#5a2f1a")
    for q in range(4):                                       # Ranken in den Ecken
        cu, cv = (-1) ** (q % 2) * .80, (-1) ** (q // 2) * .80
        d = np.hypot(u - cu, v - cv)
        w2 = np.arctan2(v - cv, u - cu)
        b = misch(b, weich(.006 - np.abs(d - .035 - .014 * w2)) * weich(.13 - d), "#e39a3b")
    rahmen = np.maximum(np.abs(u), np.abs(v))
    b = misch(b, weich(rahmen - .955), "#8c2f57")
    b = misch(b, weich(.006 - np.abs(rahmen - .95)), "#f1c465")
    return b


def kelim():
    b = np.ones((M, M, 3), np.float32) * f("#7e2a22")
    farben = ["#d99a3d", "#23545c", "#e9dcc0", "#b2472b", "#31392f"]
    zeilen = 13
    for i in range(zeilen):
        z = (v * .5 + .5) * zeilen - i
        an = (z >= 0) & (z < 1)
        n = [8, 5, 12][i % 3]
        w = ((u * .5 + .5) * n + .5 * (i % 2)) % 1 - .5
        t = np.floor(np.abs(z - .5) * 10) / 10                      # Treppenkante wie gewebt
        raute = weich(.42 - t - np.floor(np.abs(w) * 12) / 12, .02) * an[..., None]
        b = b * (1 - an[..., None]) + f(["#7e2a22", "#e9dcc0", "#23545c"][i % 3]) * an[..., None]
        b = misch(b, raute, farben[i % 5])
        b = misch(b, weich(.22 - t - np.floor(np.abs(w) * 12) / 12, .02) * an[..., None], farben[(i + 2) % 5])
        b = misch(b, (weich(.05 - z) + weich(z - .95)).clip(0, 1) * an[..., None], "#31392f")
    b = misch(b, weich(np.abs(u) - .955), "#e9dcc0")
    return b


def batik():
    w = win * 3 + rad * 9 + .25 * np.sin(win * 11 + rad * 20)
    t = (w / (2 * math.pi)) % 1 * 5
    farben = np.stack([f(c) for c in ("#e8752e", "#e9b93c", "#3a9a7c", "#2b5aa0", "#8a3f98")])
    i = np.floor(t).astype(int) % 5
    k = np.clip((t % 1 - .55) / .45, 0, 1)[..., None]
    k = k * k * (3 - 2 * k)
    b = farben[i] * (1 - k) + farben[(i + 1) % 5] * k
    n = cv2.resize(r.random((90, 90)).astype(np.float32), (M, M), interpolation=cv2.INTER_CUBIC)
    m = cv2.resize(r.random((26, 26)).astype(np.float32), (M, M), interpolation=cv2.INTER_CUBIC)
    adern = np.clip(1 - np.abs(np.sin(win * 24 + rad * 30 + 6 * m)) * 3.2, 0, 1)[..., None] * .55
    return (b * (.80 + .3 * n[..., None])) * (1 - adern) + f("#f3ead6") * adern


bild = np.zeros((2 * N, 2 * N, 3), np.float32)
web = 1 + .05 * np.sin(np.arange(N) * math.pi / 2)[:, None] * 0 + .035 * (r.random((N, N)).astype(np.float32) - .5) * 2
for i, m in enumerate((mandala, sonne_mond, kelim, batik)):
    b = cv2.resize(m().clip(0, 1), (N, N), interpolation=cv2.INTER_AREA) * web[..., None]
    bild[(i // 2) * N:(i // 2 + 1) * N, (i % 2) * N:(i % 2 + 1) * N] = b
cv2.imwrite(sys.argv[1], (bild.clip(0, 1) * 255 + .5).astype(np.uint8)[:, :, ::-1])
