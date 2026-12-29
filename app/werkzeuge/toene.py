"""Erzeugt alle Geräusche der beweglichen Dinge aus reiner Rechnung (numpy) und speichert sie als OGG.

Aufruf: python3 app/werkzeuge/toene.py [NAME ...]     braucht ffmpeg
"""
import os
import subprocess
import sys

import numpy as np

math_sin = lambda x: float(np.sin(np.pi * x))
from scipy.signal import butter, sosfilt

SR = 32000
AUS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "toene")
rng = np.random.default_rng(42)
TOENE = {}


def ton(f):
    TOENE[f.__name__] = f
    return f


zeit = lambda s: np.arange(int(s * SR)) / SR
rausch = lambda s: rng.standard_normal(int(s * SR))
ab = lambda t, d: np.exp(-t / d)
an = lambda t, d: np.clip(t / d, 0, 1)


def band(x, lo, hi, n=2):
    lo, hi = max(lo, 15), min(hi, SR * .49)
    return sosfilt(butter(n, [lo / (SR / 2), hi / (SR / 2)], "band", output="sos"), x)


def tief(x, f, n=2):
    return sosfilt(butter(n, f / (SR / 2), "low", output="sos"), x)


def hoch(x, f, n=2):
    return sosfilt(butter(n, f / (SR / 2), "high", output="sos"), x)


def modal(s, moden, knack=.0):
    """Angeschlagener Körper: [(Frequenz, Stärke, Abklingzeit)]"""
    t = zeit(s)
    y = sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 1)) * ab(t, d) for f, a, d in moden)
    if knack:
        y = y + rausch(s) * ab(t, .0025) * knack
    return y * an(t, .0006)


def mische(s, teile):
    y = np.zeros(int(s * SR))
    for wann, was, k in teile:
        i = int(wann * SR)
        n = min(len(was), len(y) - i)
        if n > 0:
            y[i:i + n] += was[:n] * k
    return y


def schleife(y, ueber=.25):
    """Anfang und Ende überblenden, damit der Ton nahtlos läuft"""
    n = int(ueber * SR)
    k = np.linspace(0, 1, n)
    kopf = y[:n] * np.sqrt(k) + y[-n:] * np.sqrt(1 - k)
    return np.concatenate([kopf, y[n:-n]])


def scherben(n, dauer, f0, f1, d, k=.8):
    teile = []
    for _ in range(n):
        f = np.exp(rng.uniform(np.log(f0), np.log(f1)))
        w = dauer * rng.random() ** 2
        teile.append((w, modal(min(d * 6, .5), [(f, 1, d), (f * 1.51, .6, d * .7), (f * 2.37, .4, d * .5)], .4), k * rng.uniform(.15, .8) * (1 - w / dauer * .6)))
    return teile


# ------------------------------------------------------------- Aufprall und Bruch
@ton
def glas_bruch():
    t = zeit(1.3)
    return mische(1.3, [(0, hoch(rausch(1.3), 2500) * ab(t, .05), .9)] + scherben(46, .75, 2200, 9500, .045))


@ton
def glas_bruch2():
    t = zeit(1.1)
    return mische(1.1, [(0, hoch(rausch(1.1), 1800) * ab(t, .035), .9), (.05, hoch(rausch(1.0), 3000) * ab(zeit(1.0), .09), .3)] + scherben(34, .55, 1600, 8000, .055))


@ton
def glas_klopf():
    return modal(.5, [(2350, 1, .09), (4120, .7, .06), (6650, .5, .04), (9100, .25, .025)], .3)


@ton
def keramik_bruch():
    t = zeit(.9)
    return mische(.9, [(0, band(rausch(.9), 500, 6000) * ab(t, .03), 1.0)] + scherben(30, .45, 900, 4200, .022))


@ton
def keramik_klopf():
    return modal(.3, [(1450, 1, .035), (2380, .6, .025), (3900, .4, .015), (720, .4, .02)], .35)


@ton
def holz_klopf():
    return modal(.25, [(210, 1, .035), (430, .7, .025), (820, .4, .015), (1500, .2, .008)], .25)


@ton
def holz_bruch():
    t = zeit(.7)
    k = [(rng.random() ** 2 * .25, modal(.1, [(rng.uniform(300, 1400), 1, .01), (rng.uniform(1500, 3500), .6, .006)], .8), rng.uniform(.3, .9)) for _ in range(16)]
    return mische(.7, [(0, band(rausch(.7), 150, 2500) * ab(t, .06), .8)] + k)


@ton
def plastik_klopf():
    return modal(.18, [(620, 1, .018), (1150, .7, .012), (2100, .4, .007)], .4)


@ton
def plastik_bruch():
    k = [(rng.random() ** 2 * .3, modal(.09, [(rng.uniform(600, 2600), 1, .009), (rng.uniform(2000, 5000), .5, .005)], .7), rng.uniform(.3, .9)) for _ in range(22)]
    return mische(.6, [(0, band(rausch(.6), 700, 7000) * ab(zeit(.6), .025), .9)] + k)


@ton
def metall_klopf():
    return modal(.7, [(1180, 1, .14), (2710, .7, .10), (4390, .5, .07), (6600, .3, .04), (590, .3, .05)], .3)


@ton
def metall_schwer():
    t = zeit(.8)
    return modal(.8, [(95, 1.5, .06), (310, .8, .10), (742, .6, .16), (1630, .4, .12), (2890, .2, .07)], .5) + tief(rausch(.8), 200) * ab(t, .05) * 2


@ton
def gummi_klopf():
    t = zeit(.3)
    return np.sin(2 * np.pi * (95 * t + 6 * (1 - ab(t, .02)))) * ab(t, .05) + tief(rausch(.3), 700) * ab(t, .012) * .8


@ton
def dumpf():
    t = zeit(.3)
    return np.sin(2 * np.pi * 88 * t) * ab(t, .035) + band(rausch(.3), 80, 900) * ab(t, .025) * .8


@ton
def papier():
    y = np.zeros(int(.5 * SR))
    for _ in range(26):
        i = int(rng.random() ** 1.3 * .4 * SR)
        n = int(rng.uniform(.004, .02) * SR)
        y[i:i + n] += hoch(rng.standard_normal(n), 1800) * np.hanning(n) * rng.uniform(.3, 1)
    return y


@ton
def seiten():
    y = np.zeros(int(1.2 * SR))
    for k in range(18):
        i = int((k * .055 + rng.uniform(0, .03)) * SR)
        n = int(.035 * SR)
        y[i:i + n] += band(rng.standard_normal(n), 900, 7000) * np.hanning(n) * rng.uniform(.3, 1) * (1 - k / 24)
    return y


@ton
def funken():
    y = np.zeros(int(.9 * SR))
    for _ in range(38):
        i = int(rng.random() ** 1.6 * .8 * SR)
        n = int(rng.uniform(.001, .006) * SR)
        y[i:i + n] += np.sign(rng.standard_normal(n)) * rng.uniform(.3, 1)
    t = zeit(.9)
    return hoch(y, 900) + np.sign(np.sin(2 * np.pi * 100 * t)) * ab(t, .10) * .35


@ton
def plopp():
    t = zeit(.16)
    return np.sin(2 * np.pi * (380 * t + 900 * t * t * 3)) * ab(t, .03) * an(t, .003)


@ton
def quietsch():
    def einmal(s, f0, f1):
        t = zeit(s)
        u = t / s
        f = f0 + (f1 - f0) * np.sin(np.pi * u) ** .6
        ph = 2 * np.pi * np.cumsum(f * (1 + .02 * np.sin(2 * np.pi * 38 * t))) / SR
        return (np.sin(ph) + .5 * np.sin(2 * ph) + .25 * np.sin(3 * ph)) * np.sin(np.pi * u) ** .5 + band(rng.standard_normal(len(t)), 1500, 5000) * .10
    return mische(.42, [(0, einmal(.16, 780, 1250), .8), (.19, einmal(.20, 620, 980), .6)])


@ton
def greifen():
    t = zeit(.09)
    return band(rausch(.09), 300, 2200) * np.sin(np.pi * t / .09) ** 2


@ton
def sack():
    t = zeit(.45)
    return np.sin(2 * np.pi * (62 * t + 3 * (1 - ab(t, .03)))) * ab(t, .09) * 1.4 + band(rausch(.45), 200, 2600) * ab(t, .018) + band(rausch(.45), 60, 300) * ab(t, .07) * 1.5


@ton
def kette():
    k = [(rng.random() * .5, modal(.12, [(rng.uniform(2200, 5200), 1, .015), (rng.uniform(4000, 8000), .5, .01)], .2), rng.uniform(.1, .5)) for _ in range(20)]
    return mische(.65, k)


@ton
def wuerfeln():
    k = [(w, modal(.08, [(rng.uniform(1100, 1900), 1, .010), (rng.uniform(2500, 4200), .6, .006)], .4), a) for w, a in ((0, 1), (.09, .7), (.16, .6), (.21, .4), (.25, .3), (.28, .2))]
    return mische(.4, k)


# ------------------------------------------------------------- Schalter
@ton
def schalter_an():
    return mische(.12, [(0, modal(.05, [(2600, 1, .004), (900, .8, .008)], .6), .5), (.022, modal(.08, [(1500, 1, .007), (420, 1, .012)], .8), 1)])


@ton
def schalter_aus():
    return mische(.12, [(0, modal(.05, [(2000, 1, .004), (700, .8, .008)], .6), .5), (.026, modal(.08, [(1100, 1, .007), (330, 1, .014)], .8), 1)])


@ton
def taste():
    return modal(.07, [(1700, .8, .005), (520, 1, .010)], .5)


# ------------------------------------------------------------- Rauchen
@ton
def feuerzeug_auf():
    return modal(.45, [(3150, 1, .08), (5230, .7, .06), (7900, .4, .035), (1200, .5, .01)], .5)


@ton
def feuerzeug_zu():
    return mische(.25, [(0, modal(.25, [(1400, 1, .015), (2700, .6, .02), (480, .8, .015)], .7), 1)])


@ton
def feuerzeug_rad():
    t = zeit(.32)
    kratz = hoch(rausch(.32), 2200) * (np.sin(2 * np.pi * 210 * t) > .2) * np.exp(-((t - .035) / .022) ** 2)
    wusch = band(rausch(.32), 120, 1400) * np.clip((t - .06) / .04, 0, 1) * ab(np.clip(t - .1, 0, None), .06) * .8
    return kratz + wusch


@ton
def glut():
    s = 1.6
    y = band(rausch(s), 2500, 7000) * .05
    for _ in range(70):
        i = int(rng.random() * (s - .01) * SR)
        n = int(rng.uniform(.0005, .002) * SR)
        y[i:i + n] += rng.standard_normal(n) * rng.uniform(.3, 1)
    return schleife(y, .2)


@ton
def ausatmen():
    t = zeit(1.5)
    return band(rausch(1.5), 350, 2600) * np.sin(np.pi * np.clip(t / 1.5, 0, 1) ** .55) ** 1.4


@ton
def ausdruecken():
    t = zeit(.45)
    return hoch(rausch(.45), 2500) * ab(t, .08) * (.5 + .5 * np.sin(2 * np.pi * 17 * t) ** 2)


# ------------------------------------------------------------- Trinken und Wasser
def blasen(s, n, f0, f1):
    teile = []
    for _ in range(n):
        d = rng.uniform(.015, .05)
        t = zeit(d * 3)
        f = rng.uniform(f0, f1)
        teile.append((rng.random() * (s - .1), np.sin(2 * np.pi * (f * t + f * 3 * t * t)) * ab(t, d) * an(t, .002), rng.uniform(.2, .8)))
    return mische(s, teile)


@ton
def giessen():
    return schleife(blasen(2.0, 130, 380, 1700) * .5 + band(rausch(2.0), 900, 5000) * .10, .25)


@ton
def schluck():
    t = zeit(.3)
    return mische(.3, [(0, np.sin(2 * np.pi * (170 * t + 260 * t * t)) * ab(t, .05) * an(t, .01), 1), (.09, np.sin(2 * np.pi * (260 * t - 200 * t * t)) * ab(t, .035) * an(t, .008), .8)]) + tief(rausch(.3), 500) * ab(t, .04) * .5


@ton
def eis():
    return mische(.4, [(0, modal(.3, [(3300, 1, .05), (5600, .7, .035), (8100, .4, .02)], .4), 1), (.07, modal(.2, [(3900, 1, .035), (6700, .5, .02)], .3), .6), (.13, modal(.2, [(2900, 1, .03)], .2), .35)])


@ton
def hahn():
    return schleife(band(rausch(2.2), 700, 7000) * .5 + blasen(2.2, 90, 500, 2200) * .35, .25)


@ton
def spuelung():
    t = zeit(4.6)
    huelle = an(t, .12) * np.where(t < 2.2, 1, ab(t - 2.2, .75))
    y = band(rausch(4.6), 150, 4500) * huelle * (1 + .3 * np.sin(2 * np.pi * 7 * t))
    return y + mische(4.6, [(2.2, blasen(1.8, 60, 90, 420), 1.6)])


@ton
def foen():
    t = zeit(2.0)
    return schleife(band(rausch(2.0), 250, 5000) * .6 + sum(np.sin(2 * np.pi * 118 * k * t) / k for k in range(1, 7)) * .16, .3)


@ton
def kaffee():
    t = zeit(3.0)
    pumpe = sum(np.sin(2 * np.pi * 50 * k * t) / k for k in (1, 2, 3, 5)) * (.75 + .25 * np.sin(2 * np.pi * 6 * t))
    return schleife(pumpe * .30 + band(rausch(3.0), 600, 4000) * .16 + blasen(3.0, 60, 500, 1400) * .25, .3)


@ton
def dampf():
    t = zeit(1.4)
    return hoch(rausch(1.4), 2500) * an(t, .05) * ab(t, .45)


@ton
def spirale():
    t = zeit(1.3)
    ph = np.cumsum(140 + 12 * np.sin(2 * np.pi * 3 * t)) / SR * 2 * np.pi
    return (np.sign(np.sin(ph)) * .25 + np.sin(ph * 3) * .2 + band(rausch(1.3), 300, 2000) * .15) * np.sin(np.pi * np.clip(t / 1.3, 0, 1)) ** .25


@ton
def fach():
    return mische(.6, [(0, modal(.3, [(140, 1.4, .04), (330, .8, .05), (900, .4, .02)], .6), 1), (.16, modal(.3, [(180, 1, .03), (520, .6, .03)], .4), .6)])


# ------------------------------------------------------------- Flipper
def spule(f, d, hart=1.0):
    t = zeit(.16)
    return np.sin(2 * np.pi * (f * t + 3 * (1 - ab(t, .006)))) * ab(t, d) + rausch(.16) * ab(t, .004) * hart + band(rausch(.16), 800, 3500) * ab(t, .014) * .5 * hart


@ton
def fl_hebel():
    return spule(105, .022, 1.0)


@ton
def fl_hebel_ab():
    return spule(150, .012, .35) * .6


@ton
def fl_bumper():
    return mische(.4, [(0, spule(88, .035, 1.2), 1), (.004, modal(.35, [(1240, 1, .07), (1870, .5, .05)], 0), .28)])


@ton
def fl_schleuder():
    return spule(128, .024, 1.3)


@ton
def fl_ziel():
    return modal(.2, [(880, 1, .02), (2050, .7, .012), (3300, .4, .008)], .7)


@ton
def fl_wand():
    return modal(.12, [(1900, .7, .008), (3600, .5, .006), (420, .8, .010)], .5)


@ton
def fl_gummi():
    t = zeit(.12)
    return np.sin(2 * np.pi * 240 * t) * ab(t, .014) + band(rausch(.12), 300, 1800) * ab(t, .008)


@ton
def fl_klick():
    return modal(.15, [(4100, 1, .018), (6900, .6, .012)], .3)


@ton
def fl_rollen():
    y = band(rausch(2.0), 110, 700) + band(rausch(2.0), 1200, 2600) * .15
    return schleife(y * (1 + .15 * np.sin(2 * np.pi * 11 * zeit(2.0))), .3)


@ton
def fl_schiene():
    t = zeit(1.6)
    return schleife(band(rausch(1.6), 900, 3800) * .4 + sum(np.sin(2 * np.pi * f * t) for f in (720, 1090, 1630)) * band(rausch(1.6), 5, 60) * .5, .3)


@ton
def fl_abschuss():
    t = zeit(.5)
    feder = sum(np.sin(2 * np.pi * f * t) * ab(t, .10) for f in (310, 470, 940)) * .4
    return np.concatenate([spule(75, .04, 1.4), np.zeros(int(.34 * SR))])[:len(t)] + feder * an(t, .002)


@ton
def fl_kreuz():
    return modal(.05, [(2700, 1, .004), (4200, .6, .003)], .6)


@ton
def fl_aufzug():
    t = zeit(1.95)
    f = 95 + 150 * np.clip(t / 1.7, 0, 1) ** .8
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = (np.sin(ph) + .5 * np.sin(2 * ph) + .3 * np.sin(4 * ph)) * an(t, .15) * np.clip((1.85 - t) / .15, 0, 1) * .4
    return y


KLANG = [(1, 1, 1.0), (2, .35, .6), (3, .18, .4), (4.2, .10, .25)]


def glocke(f, s=.7, d=.22):
    return modal(s, [(f * k, a, d * q) for k, a, q in KLANG])


def synth(f, s, art="pul", d=None):
    t = zeit(s)
    ph = f * t % 1
    y = {"pul": np.where(ph < .28, 1.0, -.4), "dreieck": 4 * np.abs(ph - .5) - 1, "sinus": np.sin(2 * np.pi * f * t)}[art]
    return y * an(t, .004) * (ab(t, d) if d else np.clip((s - t) / .02, 0, 1))


N = lambda n: 440 * 2 ** ((n - 69) / 12)


def melodie(noten, tempo, art="pul", bass=(), d=.16, s=None):
    dauer = s or sum(l for _, l in noten) * tempo + .5
    teile, w = [], 0
    for n, l in noten:
        for m in (n if isinstance(n, tuple) else (n,)):
            if m:
                teile.append((w, tief(synth(N(m), l * tempo * .95 + .1, art, d * 1.6), 5200), .32))
                teile.append((w, glocke(N(m + 12), .5, .10), .10))
        w += l * tempo
    w = 0
    for n, l in bass:
        if n:
            teile.append((w, synth(N(n), l * tempo * .9, "dreieck", .3), .55))
        w += l * tempo
    return mische(dauer, teile)


@ton
def fl_ding():
    return mische(1.0, [(0, glocke(N(88), .9, .30), .8), (.16, glocke(N(84), .8, .35), .8)])


@ton
def fl_punkt():
    return glocke(N(84), .25, .06)


@ton
def fl_gasse():
    return mische(.4, [(0, synth(N(76), .07), .4), (.07, synth(N(83), .16, d=.08), .5)])


@ton
def fl_an():
    t = zeit(1.6)
    summ = sum(np.sin(2 * np.pi * 50 * k * t) / k for k in (1, 2, 3)) * ab(t, .5) * .5
    return mische(1.6, [(0, spule(60, .05, 1.5), 1), (.0, summ, .5)] + [(.25 + i * .09, spule(140 + i * 25, .015, .7), .5) for i in range(8)] + [(1.05, glocke(N(72), .5, .2), .4), (1.15, glocke(N(79), .5, .2), .4)])


@ton
def fl_start():
    return melodie([(60, 1), (64, 1), (67, 1), (72, 2), (71, 1), (74, 1), (79, 3)], .105, bass=[(36, 3), (43, 2), (38, 2), (43, 3)])


@ton
def fl_etage():
    return melodie([((67, 71), 1), ((69, 72), 1), ((71, 74), 1), ((72, 76), 1), ((74, 77), 1), ((76, 79, 84), 4)], .10, bass=[(43, 2), (41, 2), (43, 1), (36, 4)], d=.22)


@ton
def fl_mehrkugel():
    return melodie([(76, 1), (72, 1), (76, 1), (79, 1), (76, 1), (79, 1), (84, 1), (79, 1), (84, 1), (88, 1), (84, 1), (88, 1), ((84, 88, 91), 4)], .085, bass=[(36, 2), (36, 2), (41, 2), (41, 2), (43, 2), (43, 2), (48, 4)], d=.14)


@ton
def fl_jackpot():
    return melodie([((72, 76, 79), 2), ((74, 77, 81), 1), ((76, 79, 84), 5)], .12, bass=[(36, 2), (43, 1), (48, 5)], d=.4)


@ton
def fl_verloren():
    return melodie([(67, 1), (66, 1), (65, 1), (64, 1), (60, 4)], .14, "dreieck", bass=[(43, 4), (36, 4)], d=.3)


@ton
def fl_ende():
    return melodie([(72, 1), (67, 1), (69, 1), (71, 1), (72, 2), (76, 2), ((60, 64, 72), 5)], .14, bass=[(36, 2), (41, 2), (43, 4), (36, 5)], d=.35)


@ton
def fl_tilt():
    t = zeit(1.0)
    return np.sign(np.sin(2 * np.pi * (170 - 60 * t) * t)) * .5 * np.clip((1 - t) / .2, 0, 1) * (np.sin(2 * np.pi * 6 * t) > -.4)


# ------------------------------------------------------------- Putzroboter
@ton
def robo_fahrt():
    t = zeit(2.0)
    return schleife((np.sin(2 * np.pi * 210 * t) * .3 + np.sin(2 * np.pi * 423 * t) * .15 + band(rausch(2.0), 400, 2400) * .22) * (1 + .1 * np.sin(2 * np.pi * 9 * t)), .3)


@ton
def robo_saug():
    t = zeit(.35)
    return band(rausch(.35), 500, 5000) * np.sin(np.pi * t / .35) + mische(.35, [(.14, modal(.1, [(2300, 1, .01), (3800, .5, .008)], .4), .8), (.2, modal(.1, [(1900, 1, .01)], .4), .6)])


@ton
def robo_froh():
    return mische(.55, [(0, synth(N(84), .08, "sinus"), .5), (.09, synth(N(88), .08, "sinus"), .5), (.18, synth(N(91), .22, "sinus", .09), .6)])


@ton
def robo_los():
    return mische(.4, [(0, synth(N(79), .09, "sinus"), .5), (.11, synth(N(84), .2, "sinus", .08), .6)])


# ------------------------------------------------------------- Umgebung
@ton
def raumton():
    t = zeit(9.0)
    y = tief(rausch(9.0), 180) * 1.4 + band(rausch(9.0), 300, 1200) * .05 + np.sin(2 * np.pi * 50 * t) * .02 + np.sin(2 * np.pi * 100 * t) * .012
    return schleife(y, 1.0)


@ton
def stadt():
    t = zeit(14.0)
    y = band(rausch(14.0), 40, 380) * (.8 + .3 * np.sin(2 * np.pi * t / 14 * 2) + .2 * np.sin(2 * np.pi * t / 14 * 5)) + band(rausch(14.0), 400, 1500) * .06
    for w, f in ((2.5, 392), (6.8, 330), (10.3, 440)):
        h = zeit(.7)
        i = int(w * SR)
        y[i:i + len(h)] += tief((np.sin(2 * np.pi * f * h) + np.sin(2 * np.pi * f * 1.25 * h)) * np.sin(np.pi * h / .7), 600) * .10
    return schleife(y, 1.5)


@ton
def schritt1():
    t = zeit(.18)
    return np.sin(2 * np.pi * 95 * t) * ab(t, .02) + band(rausch(.18), 200, 1800) * ab(t, .012) * .8 + np.roll(band(rausch(.18), 300, 2500) * ab(t, .010), int(.05 * SR)) * .4


@ton
def schritt2():
    t = zeit(.18)
    return np.sin(2 * np.pi * 82 * t) * ab(t, .022) + band(rausch(.18), 180, 1500) * ab(t, .014) * .8 + np.roll(band(rausch(.18), 300, 2200) * ab(t, .012), int(.055 * SR)) * .35


@ton
def aquarium():
    return schleife(blasen(5.0, 90, 250, 900) * .6 + band(rausch(5.0), 90, 400) * .15, .5)


@ton
def server():
    t = zeit(4.0)
    return schleife(band(rausch(4.0), 200, 3000) * .35 + sum(np.sin(2 * np.pi * f * t) * a for f, a in ((180, .12), (361, .08), (1240, .02))), .5)


@ton
def pendel():
    return modal(.16, [(3400, 1, .022), (5900, .6, .014), (8800, .3, .008)], .35)


@ton
def tick():
    return modal(.04, [(2900, 1, .003), (5200, .5, .002)], .4)


@ton
def flamme():
    return schleife(band(rausch(1.6), 90, 700) * (1 + .4 * band(rausch(1.6), 3, 20)), .3)


@ton
def radio():
    """Ruhige Schleife: vier Akkorde, gezupfter Bass, Besen"""
    schlag = 60 / 74
    s = 16 * schlag
    teile = []
    for a, (akk, bass) in enumerate((((60, 64, 67, 71), 36), ((57, 60, 64, 67), 33), ((62, 65, 69, 72), 38), ((55, 59, 62, 65), 43))):
        w = a * 4 * schlag
        for k, n in enumerate(akk):
            t = zeit(3.9 * schlag)
            f = N(n)
            teile.append((w + k * .018, (np.sin(2 * np.pi * f * t + 1.2 * np.sin(2 * np.pi * f * t) * ab(t, .5)) * (1 + .12 * np.sin(2 * np.pi * 4.6 * t))) * ab(t, 1.3) * an(t, .008), .13))
        for b, q in ((0, 0), (1.5, 7), (2, 12), (3.5, 7)):
            teile.append((w + b * schlag, synth(N(bass + q), .5, "dreieck", .22), .26))
        for b in range(8):
            t = zeit(.09)
            teile.append((w + (b / 2 + (.08 if b % 2 else 0)) * schlag, hoch(rausch(.09), 5000) * ab(t, .018), .035 if b % 2 else .055))
        for b in (1, 3):
            t = zeit(.2)
            teile.append((w + b * schlag, band(rausch(.2), 900, 5000) * ab(t, .045), .09))
        for b, n in ((.5, akk[3] + 12), (1, akk[2] + 12), (2.5, akk[1] + 12), (3, akk[2] + 12)):
            if (a + int(b * 2)) % 3:
                teile.append((w + b * schlag, glocke(N(n), .8, .25), .055))
    y = mische(s, teile)
    y = band(y, 130, 4300)
    return y + hoch(rausch(s), 3000)[:len(y)] * .002


# ------------------------------------------------------------- Etage 43 und Wald
@ton
def gong():
    s = 7.0
    t = zeit(s)
    y = sum(a * np.sin(2 * np.pi * f * t + 1.2 * np.sin(2 * np.pi * v * t) + rng.uniform(0, 6)) * ab(t, d) * (1 - np.exp(-t / e))
            for f, a, d, v, e in [(86, 1, 2.6, .7, .01), (131, .7, 2.2, 1.1, .03), (172, .6, 2.0, .9, .05), (229, .5, 1.7, 1.6, .09), (311, .4, 1.3, 2.1, .14), (407, .3, 1.0, 2.7, .20), (563, .22, .8, 3.1, .25)])
    return y + tief(rausch(s), 900) * ab(t, .05) * .5


@ton
def klangschale():
    s = 9.0
    t = zeit(s)
    y = sum(a * np.sin(2 * np.pi * f * t) * (1 + .35 * np.sin(2 * np.pi * v * t + p)) * ab(t, d) for f, a, d, v, p in [(261, 1, 3.4, .9, 0), (262.1, .5, 3.4, .6, 1), (716, .45, 2.2, 1.7, 2), (1339, .22, 1.3, 2.6, 0), (2088, .10, .8, 3.3, 1)])
    return y * an(t, .004)


@ton
def windspiel():
    s = 5.0
    toene_ = [784, 880, 1047, 1175, 1397, 1568, 1760, 2093]
    return mische(s, [(w, modal(2.4, [(f, 1, .9), (f * 2.76, .35, .35), (f * 5.4, .12, .12)], .05), k) for w, f, k in [(i * .11 + rng.uniform(0, .09), toene_[i % 8] * (1 if i < 8 else .5), rng.uniform(.3, .9)) for i in range(15)]])


@ton
def plasma():
    s = 4.0
    t = zeit(s)
    y = band(rausch(s), 260, 1500) * .5 + tief(rausch(s), 220) * .6
    y += .30 * np.sin(2 * np.pi * 118 * t + 2 * np.sin(2 * np.pi * 3 * t)) + .16 * np.sin(2 * np.pi * 236 * t + np.sin(2 * np.pi * 5 * t))
    return schleife(y, .5)


@ton
def fahrstuhl():
    s = 3.4
    t = zeit(s)
    h = np.clip(np.minimum(t / .7, (s - t) / .7), 0, 1)
    f = 52 + 16 * h
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = (np.sin(ph) + .4 * np.sin(2.01 * ph) + .2 * np.sin(5.02 * ph)) * h * .7 + band(rausch(s), 90, 700) * h * .35
    pling = modal(.9, [(1319, 1, .28), (1976, .4, .18)])
    return mische(s, [(0, y, 1), (s - .9, pling, .55)])


@ton
def fahrstuhl_tuer():
    s = .95
    t = zeit(s)
    h = np.sin(np.pi * np.clip(t / .85, 0, 1)) ** .6
    return band(rausch(s), 200, 1600) * h * .4 + np.sin(2 * np.pi * (170 + 40 * h) * t) * h * .12 + mische(s, [(.84, modal(.1, [(210, 1, .02), (90, 1, .03)], .4), .8)])


@ton
def bach():
    s = 9.0
    y = band(rausch(s), 300, 3200) * .30 + band(rausch(s), 90, 420) * .35
    y *= 1 + .25 * np.interp(np.arange(len(y)), np.linspace(0, len(y), 60), rng.uniform(-1, 1, 60))
    blub = []
    for _ in range(520):                                     # platzende Blasen: kurze steigende Töne
        d = rng.uniform(.012, .05)
        t = zeit(d)
        f = rng.uniform(380, 1700)
        blub.append((rng.uniform(0, s - .06), np.sin(2 * np.pi * (f * t + f * 5 * t * t)) * ab(t, d * .35) * an(t, .002), rng.uniform(.05, .28)))
    return schleife(y + mische(s, blub), .8)


def _pfiff(d, f0, f1, triller=0.0, tempo=28, obert=.12):
    t = zeit(d)
    f = np.interp(t, np.linspace(0, d, 5), [f0, (f0 + f1) / 2 * 1.06, f1, f1 * .98, f1 * .92]) * (1 + triller * np.sin(2 * np.pi * tempo * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) + obert * np.sin(2 * ph)) * np.sin(np.pi * t / d) ** .7


@ton
def vogel_meise():
    s = 1.9
    return mische(s, [(i * .30, _pfiff(.12, 4700, 4500), .8) for i in range(6)] + [(i * .30 + .14, _pfiff(.13, 3500, 3350), .7) for i in range(6)])


@ton
def vogel_amsel():
    s = 3.2
    teile, w = [], 0
    while w < 2.7:
        d = rng.uniform(.10, .34)
        a = rng.uniform(1700, 3100)
        teile.append((w, _pfiff(d, a, a * rng.uniform(.75, 1.35), rng.choice([0, 0, .05]), 34, .18), rng.uniform(.4, .9)))
        w += d + rng.uniform(.02, .10)
    return mische(s, teile)


@ton
def vogel_kuckuck():
    s = 1.6
    return mische(s, [(0, _pfiff(.22, 690, 665, 0, 1, .05), 1), (.38, _pfiff(.30, 555, 535, 0, 1, .05), .95)])


@ton
def specht():
    n = 17
    return mische(1.3, [(sum(.045 + .0012 * j for j in range(i)), modal(.05, [(820, 1, .007), (1450, .5, .004), (310, .6, .012)], .5), .5 + .5 * math_sin(i / n)) for i in range(n)])


@ton
def eule():
    s = 2.8
    return mische(s, [(0, _pfiff(.35, 390, 372, .01, 9, .10), .8), (.95, _pfiff(.16, 372, 380, 0, 1, .1), .5), (1.2, _pfiff(.9, 395, 360, .02, 7, .12), 1)])


@ton
def wind_wald():
    s = 10.0
    y = band(rausch(s), 160, 1100) + .5 * band(rausch(s), 1400, 4200)
    k = np.interp(np.arange(len(y)), np.linspace(0, len(y), 14), rng.uniform(.25, 1, 14))
    return schleife(tief(y, 3800) * k, 1.0)


@ton
def zikaden():
    s = 6.0
    t = zeit(s)
    y = band(rausch(s), 3900, 5600) * (np.sin(2 * np.pi * 26 * t) > .1) * (.6 + .4 * np.sin(2 * np.pi * .5 * t))
    return schleife(y, .5)


@ton
def frosch():
    s = .75
    t = zeit(s)
    return mische(s, [(w, band(np.sign(np.sin(2 * np.pi * 74 * zeit(.24))) * np.sin(np.pi * zeit(.24) / .24), 420, 1700), k) for w, k in ((0, 1), (.34, .8))])


@ton
def wagen_auf():
    """Zwei kurze Pieper, dann gehen die Schlösser auf"""
    pieps = lambda f: np.sin(2 * np.pi * f * zeit(.07)) * np.sin(np.pi * zeit(.07) / .07)
    klack = modal(.16, [(140, 1, .03), (420, .5, .02), (1250, .25, .008)], .6)
    return mische(.75, [(0, pieps(1870), .30), (.12, pieps(2350), .30), (.30, klack, 1), (.36, klack, .6)])


@ton
def wagen_start():
    """Anlasser, ein kurzes Aufbrüllen, dann rollt der Wagen los und entfernt sich"""
    s = 5.2
    t = zeit(s)
    an_ = t > .62
    dreh = np.interp(t, [0, .62, .72, 1.05, 1.7, 2.2, 3.4, 4.3, 5.2], [0, 0, 38, 92, 40, 44, 88, 64, 96])
    ph = 2 * np.pi * np.cumsum(dreh) / SR
    motor = sum(a * np.sin(k * ph + p) for k, a, p in ((1, 1, 0), (1.5, .75, 1.1), (2, .55, .4), (3, .60, 2.0), (4.5, .32, .7), (6, .26, 1.9), (9, .14, .2), (12, .08, 1.0)))
    motor = np.tanh(motor * 1.5) + band(rausch(s), 80, 900) * (.16 + dreh / 700)
    motor = tief(motor, 1500) * an_ * an(np.clip(t - .62, 0, None), .10)
    motor *= np.interp(t, [0, .7, 1.1, 1.9, 2.6, 5.2], [0, .8, 1, .55, .8, 0])
    anl = band(rausch(s), 250, 1700) * (np.sin(2 * np.pi * 11 * t) > -.1) * (t < .66) * .5 + np.sin(2 * np.pi * 320 * t) * (t < .66) * .12
    return motor * .8 + anl * .5


@ton
def wagen_zu():
    return mische(.7, [(0, modal(.5, [(72, 1, .10), (128, .8, .06), (310, .3, .03)], .5), 1), (.02, band(rausch(.2), 200, 1200) * ab(zeit(.2), .04), .35)])


@ton
def wohnungstuer():
    """Schlüssel, Klinke, schwere Tür"""
    schl = mische(.5, [(w, modal(.12, [(3100 + 400 * k, .5, .02), (5200 - 300 * k, .3, .015)], .1), .4) for k, w in enumerate((0, .07, .15, .21, .30))])
    klinke = modal(.16, [(620, .7, .03), (1430, .4, .02), (230, .8, .03)], .5)
    tuer = modal(.5, [(95, 1, .09), (180, .6, .06), (420, .2, .03)], .3)
    schwung = band(rausch(.8), 120, 700) * np.sin(np.pi * zeit(.8) / .8) ** 2
    return mische(1.9, [(0, schl, .55), (.52, klinke, .6), (.62, schwung, .22), (1.35, tuer, 1)])


@ton
def nadel():
    return mische(.6, [(0, modal(.12, [(180, 1, .03), (900, .4, .01)], .4), .5), (.14, tief(rausch(.42), 2600) * ab(zeit(.42), .12), .22), (.30, rausch(.02), .3)])


@ton
def platte():
    """Ruhige Schleife vom Plattenspieler: weiche Akkorde, ein leises Schlagzeug, Knistern. Eigene kleine Folge"""
    bpm, takte = 76, 8
    b = 60 / bpm
    s = takte * 4 * b
    n = int(s * SR)
    y = np.zeros(n + SR * 3)

    def e_piano(f, dauer, k):
        t = zeit(dauer + 1.2)
        h = ab(t, 1.1) * an(t, .006) * (1 - an(np.clip(t - dauer, 0, None), .5))
        m = np.sin(2 * np.pi * f * 2 * t) * ab(t, .25) * .9
        return (np.sin(2 * np.pi * f * t + m) + .3 * np.sin(2 * np.pi * f * 1.003 * t)) * h * k * (1 + .12 * np.sin(2 * np.pi * 4.6 * t))

    hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    folge = [[50, 57, 60, 64, 65], [43, 53, 59, 62, 64], [48, 55, 59, 62, 64], [45, 55, 60, 64, 67], [53, 57, 60, 64, 67], [52, 55, 59, 62, 67], [50, 57, 60, 65, 69], [43, 55, 59, 65, 69]]
    dazu = lambda wann, x, k=1.0: y.__setitem__(slice(int(wann * SR), int(wann * SR) + len(x)), y[int(wann * SR):int(wann * SR) + len(x)] + x[:max(0, len(y) - int(wann * SR))] * k)
    for i, ak in enumerate(folge):
        t0 = i * 4 * b
        for j, m in enumerate(ak[1:]):
            dazu(t0 + j * .018, e_piano(hz(m), 2.4 * b, .16))
            dazu(t0 + 2.5 * b + j * .012, e_piano(hz(m), 1.2 * b, .10))
        for w, m, d in ((0, ak[0] - 12, 1.4), (1.75, ak[0] - 12, .4), (2.5, ak[0] - 5, 1.1)):
            t = zeit(d * b + .2)
            dazu(t0 + w * b, np.sin(2 * np.pi * hz(m) * t) * an(t, .01) * ab(t, .7) * .42)
        for w, m in (((1.0, ak[3] + 12), (1.5, ak[4] + 12), (3.25, ak[2] + 12)) if i % 2 else ((.75, ak[4] + 12), (3.0, ak[3] + 12))):
            dazu(t0 + w * b, e_piano(hz(m), .5 * b, .07))
        for w in (0, 2.25):
            t = zeit(.3)
            dazu(t0 + w * b, np.sin(2 * np.pi * (46 * t + 5 * (1 - np.exp(-t / .03)))) * ab(t, .10) * .55)
        for w in (1, 3):
            dazu(t0 + w * b + .012, band(rausch(.2), 900, 5200) * ab(zeit(.2), .055), .16)
        for k in range(8):
            dazu(t0 + (k * .5 + (.09 if k % 2 else 0)) * b, hoch(rausch(.06), 6500) * ab(zeit(.06), .012), .05 if k % 2 else .08)
    y[:SR * 3] += y[n:n + SR * 3]                            # der Nachhall des Endes gehört an den Anfang
    y = tief(y[:n], 5200)
    knist = np.zeros(n)
    for w in rng.uniform(0, s - .01, 260):
        k = int(w * SR)
        knist[k:k + 24] += rng.standard_normal(24) * rng.uniform(.02, .16)
    return y + band(knist, 500, 9000) + tief(rausch(s), 3500)[:n] * .006


@ton
def abendstadt():
    """Weit unten: Verkehr, ab und zu eine Hupe, Schwalben"""
    s = 24.0
    n = int(s * SR)
    t = zeit(s)
    y = band(rausch(s), 45, 420) * (.55 + .25 * np.sin(2 * np.pi * t / 12 + 1)) + band(rausch(s), 300, 1400) * .07
    for w in rng.uniform(0, s - 4, 7):                      # vorbeifahrende Autos
        d = rng.uniform(2.5, 4)
        k = int(w * SR)
        x = band(rausch(d), 90, 900) * np.sin(np.pi * zeit(d) / d) ** 2 * rng.uniform(.3, .7)
        y[k:k + len(x)] += x[:n - k]
    for w, f in ((6.2, 392), (15.4, 440)):
        x = (np.sin(2 * np.pi * f * zeit(.35)) + np.sin(2 * np.pi * f * 1.26 * zeit(.35))) * np.sin(np.pi * zeit(.35) / .35) ** .5
        k = int(w * SR)
        y[k:k + len(x)] += tief(x, 900) * .05
    for w in rng.uniform(0, s - 1, 26):
        d = rng.uniform(.05, .14)
        tt = zeit(d)
        x = np.sin(2 * np.pi * (4200 * tt + rng.uniform(-9000, 9000) * tt ** 2)) * np.sin(np.pi * tt / d)
        k = int(w * SR)
        y[k:k + len(x)] += x * rng.uniform(.01, .05)
    return schleife(y, 1.0)


if __name__ == "__main__":
    os.makedirs(AUS, exist_ok=True)
    nur = sys.argv[1:]
    summe = 0
    for name, f in TOENE.items():
        if nur and name not in nur:
            continue
        rng = np.random.default_rng(sum(map(ord, name)))
        y = np.asarray(f(), np.float64)
        y = y - y.mean()
        y = y / max(np.abs(y).max(), 1e-9) * .85
        if name not in ("giessen", "hahn", "foen", "kaffee", "fl_rollen", "fl_schiene", "robo_fahrt", "raumton", "stadt", "aquarium", "server", "flamme", "radio", "glut", "bach", "wind_wald", "zikaden", "plasma", "platte", "abendstadt"):
            n = min(len(y), int(.012 * SR))
            y[-n:] *= np.linspace(1, 0, n)
        ziel = os.path.join(AUS, name + ".ogg")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "2", ziel], input=y.astype(np.float32).tobytes(), check=True)
        summe += os.path.getsize(ziel)
    print(len(TOENE), "Töne,", summe // 1024, "KB")
