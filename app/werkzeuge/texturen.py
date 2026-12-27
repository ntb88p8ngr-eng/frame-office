"""Graustufen-Strukturen (Mittelwert 0,5) und Symbole für die App. Aufruf: python3 texturen.py ZIELORDNER"""
import sys

import numpy as np
from PIL import Image

Z = sys.argv[1]
N = 1024


def rausch(beta, seed, sx=1.0, sy=1.0):
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((N, N)))
    ky, kx = np.fft.fftfreq(N)[:, None] * N * sy, np.fft.rfftfreq(N)[None, :] * N * sx
    k = np.sqrt(kx ** 2 + ky ** 2)
    k[0, 0] = 1
    a = np.fft.irfft2(f / np.maximum(k, 1.5) ** beta, s=(N, N))
    a -= a.mean()
    return a / a.std()


def speichern(name, a, hub):
    Image.fromarray((np.clip(.5 + a * hub, 0, 1) * 255).astype(np.uint8), "L").save(f"{Z}/struktur_{name}.png", optimize=False)


beton = rausch(1.35, 1) * .75 + rausch(.6, 2) * .25
poren = rausch(.9, 3)
beton -= np.clip(poren - 2.4, 0, 1) * 3
speichern("beton", beton, .10)
speichern("boden", rausch(1.5, 4) * .8 + rausch(.8, 5) * .3, .13)
# Holz: Maserung entlang der senkrechten Achse
y, x = np.mgrid[0:N, 0:N] / N
warp = rausch(2.0, 6, 1.0, 5.0) * .028
ringe = np.sin((x + warp) * 2 * np.pi * 14) * .5 + np.sin((x + warp * 1.7) * 2 * np.pi * 37) * .3
faser = rausch(.8, 7, 1.0, 26.0)
speichern("holz", ringe * .8 + faser * .55, .13)
leder = rausch(.35, 8)
speichern("leder", leder * .7 + rausch(1.4, 9) * .5, .08)
g = np.sin(x * 2 * np.pi * 128) * np.sin(y * 2 * np.pi * 128)
speichern("stoff", g * .8 + rausch(.5, 10) * .6, .12)
Image.new("L", (4, 4), 128).save(f"{Z}/struktur_glatt.png")
