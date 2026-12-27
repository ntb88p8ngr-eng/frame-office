"""Zeichnet Spielfeld, Kopfbild und Seiten des Flippers „Aufzug 42“ aus dem Plan (blender/flipper_plan.py). Alles eigene Entwürfe.

Aufruf: python3 app/werkzeuge/flipper_bild.py    schreibt app/assets/flipper_bild.png und app/assets/flipper_lampen.png
"""
import io
import math
import os
import random
import sys

import cairosvg
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, grey_dilation

W = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(W, "..", "..", "blender"))
import flipper_plan as P  # noqa: E402

AUS = os.path.join(W, "..", "assets")
G = 2048
K = G / P.L                                       # Pixel je Meter
FB = round(P.B * K)                               # Breite des Spielfelds im Bild
KOPF = (1012, 0, 1036, 1134)                      # x, y, b, h
SEITE = (1012, 1142, 1036, 420)
FRONT = (1012, 1570, 1036, 470)
X, Y = lambda x: x * K, lambda y: G - y * K
rnd = random.Random(42)
NACHT, PETROL, ORANGE, MESSING, CREME, TUERKIS, ROT = "#0b1530", "#0c5a63", "#ff7a2a", "#e6a64a", "#fff0d6", "#28d3d8", "#e8412e"
T = lambda x, y, s, g, f=CREME, a="middle", font="Anton", extra="": f'<text x="{x:.1f}" y="{y:.1f}" font-family="{font}" font-size="{g}" fill="{f}" text-anchor="{a}" {extra}>{s}</text>'


def haus(x, y, b, h, f, fenster=(4, 10), an=.5, licht="#ffd58a"):
    s = f'<rect x="{x}" y="{y}" width="{b}" height="{h}" fill="{f}"/>'
    nx, ny = fenster
    for i in range(nx):
        for j in range(ny):
            if rnd.random() < an:
                s += f'<rect x="{x + b * (i + .22) / nx:.1f}" y="{y + h * (j + .25) / ny:.1f}" width="{b * .5 / nx:.1f}" height="{h * .45 / ny:.1f}" fill="{licht}" opacity="{rnd.uniform(.35, 1):.2f}"/>'
    return s


def stern(x, y, r, f, zacken=12, innen=.55):
    p = [(x + math.cos(i * math.pi / zacken) * (r if i % 2 == 0 else r * innen), y + math.sin(i * math.pi / zacken) * (r if i % 2 == 0 else r * innen)) for i in range(2 * zacken)]
    return f'<polygon points="{" ".join(f"{a:.1f},{b:.1f}" for a, b in p)}" fill="{f}"/>'


def spielfeld():
    s = f'<defs><linearGradient id="n" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1a1440"/><stop offset=".35" stop-color="#3a1c4f"/><stop offset=".55" stop-color="#8a2f45"/><stop offset=".72" stop-color="#d8602f"/><stop offset=".86" stop-color="#1c3a52"/><stop offset="1" stop-color="{NACHT}"/></linearGradient>'
    s += '<radialGradient id="g"><stop offset="0" stop-color="#ffd08a" stop-opacity=".95"/><stop offset="1" stop-color="#ff8a3a" stop-opacity="0"/></radialGradient></defs>'
    s += f'<clipPath id="f"><rect width="{FB}" height="{G}"/></clipPath><g clip-path="url(#f)"><rect width="{FB}" height="{G}" fill="url(#n)"/>'
    cx = X(P.M)
    s += f'<circle cx="{cx}" cy="{Y(.40)}" r="430" fill="url(#g)"/>'
    for i in range(22):                              # Strahlen hinter dem Turm
        a = i * math.pi / 11
        s += f'<polygon points="{cx},{Y(.40)} {cx + math.cos(a - .06) * 1500:.0f},{Y(.40) + math.sin(a - .06) * 1500:.0f} {cx + math.cos(a + .06) * 1500:.0f},{Y(.40) + math.sin(a + .06) * 1500:.0f}" fill="#ffb060" opacity=".10"/>'
    for _ in range(120):
        s += f'<circle cx="{rnd.uniform(0, FB):.0f}" cy="{rnd.uniform(0, 760):.0f}" r="{rnd.uniform(1, 3):.1f}" fill="#fff" opacity="{rnd.uniform(.3, .9):.2f}"/>'
    # Skyline in zwei Ebenen
    x = -10
    while x < FB:
        b, h = rnd.uniform(60, 120), rnd.uniform(200, 520)
        s += haus(x, Y(.47) - h, b, h + 260, "#2a1d47", (4, int(h / 34)), .35, "#ffb27a")
        x += b + rnd.uniform(-6, 14)
    x = -30
    while x < FB:
        b, h = rnd.uniform(80, 150), rnd.uniform(90, 330)
        if not cx - 190 < x + b / 2 < cx + 190:
            s += haus(x, Y(.36) - h, b, h + 330, "#141d3a", (4, int((h + 260) / 38)), .5)
        x += b + rnd.uniform(-4, 10)
    # Turm mit gläsernem Aufzugschacht, Etagen führen zu den Lampen
    y0, y1 = Y(.500), Y(.160)
    s += f'<rect x="{cx - 128}" y="{y0}" width="256" height="{y1 - y0}" fill="#0d2434" stroke="{MESSING}" stroke-width="5"/>'
    s += f'<polygon points="{cx - 128},{y0} {cx + 128},{y0} {cx + 70},{y0 - 60} {cx - 70},{y0 - 60}" fill="#123a4a" stroke="{MESSING}" stroke-width="5"/><line x1="{cx}" y1="{y0 - 60}" x2="{cx}" y2="{y0 - 130}" stroke="{MESSING}" stroke-width="7"/><circle cx="{cx}" cy="{y0 - 134}" r="10" fill="{ROT}"/>'
    s += f'<rect x="{cx - 40}" y="{y0 + 8}" width="80" height="{y1 - y0 - 16}" fill="#071018" stroke="#2d7f8a" stroke-width="3"/>'
    ETAGEN = ["EMPFANG", "POST", "KANTINE", "SERVER", "FITNESS", "ARCHIV", "GARTEN", "CHEF"]
    for i in range(8):
        y = Y(.235 + i * .0315)
        s += f'<line x1="{cx - 126}" x2="{cx - 42}" y1="{y + 31}" y2="{y + 31}" stroke="#2d7f8a" stroke-width="3"/><line x1="{cx + 42}" x2="{cx + 126}" y1="{y + 31}" y2="{y + 31}" stroke="#2d7f8a" stroke-width="3"/>'
        s += T(cx - 84, y + 11, str([1, 7, 13, 19, 25, 31, 37, 42][i]), 32, MESSING)
        s += T(cx + 84, y + 8, ETAGEN[i], 17, CREME)
    # Obere Gassen
    for i, x in enumerate(P.GASSEN):
        s += f'<rect x="{X(x) - 38}" y="{Y(.905)}" width="76" height="{Y(.845) - Y(.905)}" rx="16" fill="#0d2434" stroke="{MESSING}" stroke-width="4"/>'
        s += T(X(x), Y(.8525), "AUF"[i], 42, ORANGE)
    s += f'<path d="M{X(.05)} {Y(.80)} A{.205 * K:.0f} {.205 * K:.0f} 0 0 1 {X(.468)} {Y(.80)}" fill="none" stroke="{TUERKIS}" stroke-width="5" stroke-dasharray="26 18" opacity=".7"/>'
    s += T(X(.259), Y(.965), "AUFZUG 42", 84, ORANGE, extra=f'stroke="{NACHT}" stroke-width="14" paint-order="stroke"')
    s += T(X(.259), Y(.965), "AUFZUG 42", 84, ORANGE)
    # Bumper: Kaffee, Kopierer, Klingel
    for i, (x, y) in enumerate(P.BUMPER):
        f = (ROT, MESSING, TUERKIS)[i]
        s += stern(X(x), Y(y), 118, f, 14, .72) + f'<circle cx="{X(x)}" cy="{Y(y)}" r="80" fill="{NACHT}"/><circle cx="{X(x)}" cy="{Y(y)}" r="66" fill="{f}" opacity=".45"/>'
    # Fallziele, Aufzug, Rampe
    x, y = P.ZUG[1]
    s += f'<polygon points="{X(x) - 86},{Y(y) + 26} {X(x) + 86},{Y(y) - 2 + 28} {X(x) + 70},{Y(y) + 116} {X(x) - 70},{Y(y) + 116}" fill="{NACHT}" opacity=".78"/>'
    s += f'<rect x="{X(P.LX) - 46}" y="{Y(.585)}" width="92" height="118" rx="10" fill="{NACHT}" opacity=".85"/>' + T(X(P.LX), Y(.512), "AUFZUG", 24, TUERKIS)
    s += f'<circle cx="{X(P.LX)}" cy="{Y(.624)}" r="31" fill="#04070c" stroke="{MESSING}" stroke-width="5"/>'
    s += f'<rect x="{X(P.RX) - 48}" y="{Y(.505)}" width="96" height="112" rx="10" fill="{NACHT}" opacity=".85"/>' + T(X(P.RX), Y(.4545), "RAMPE", 24, MESSING)
    # Umläufe
    for x, t in ((.031, "RUNDE"), (.447, "RUNDE")):
        s += f'<rect x="{X(x) - 33}" y="{Y(.72)}" width="66" height="{Y(.52) - Y(.72)}" rx="20" fill="{NACHT}" opacity=".72"/>'
        s += f'<text transform="translate({X(x) + 11:.0f} {Y(.655):.0f}) rotate(-90)" font-family="Anton" font-size="34" fill="{TUERKIS}" text-anchor="middle">{t}</text>'
    # Seitenziele 4 und 2
    for x, t in ((.054, "4"), (P.spiegel(.054), "2")):
        s += stern(X(x), Y(.378), 48, NACHT, 10, .8) + T(X(x) + (44 if t == "4" else -44), Y(.392), t, 54, MESSING)
    # Schleudern
    for f in (lambda x: x, P.spiegel):
        p = " ".join(f"{X(f(a)):.0f},{Y(b):.0f}" for a, b in P.SCHL)
        s += f'<polygon points="{p}" fill="{PETROL}" stroke="{ORANGE}" stroke-width="6"/>'
    for x, t in ((.069, "EIN"), (P.spiegel(.069), "EIN"), (.0285, "AUS"), (P.spiegel(.0285), "AUS")):
        s += T(X(x), Y(.247 if t == "EIN" else .224), t, 25, TUERKIS if t == "EIN" else ROT)
    # Kreise neben dem Turm
    for x, t, u in ((.150, "JACK", "POT"), (P.spiegel(.150), "MEHR", "KUGEL")):
        s += f'<circle cx="{X(x)}" cy="{Y(.398)}" r="44" fill="{NACHT}" stroke="{MESSING}" stroke-width="4"/>' + T(X(x), Y(.398) + 72, t, 24, MESSING) + T(X(x), Y(.398) + 98, u, 24, MESSING)
    # Zwischen den Flippern
    s += f'<ellipse cx="{cx}" cy="{Y(.112)}" rx="122" ry="66" fill="{NACHT}" stroke="{MESSING}" stroke-width="5"/>' + T(cx, Y(.092), "NOCHMAL", 24, CREME)
    for x, t in ((-.030, "2x"), (0, "3x"), (.030, "4x")):
        s += T(cx + x * K, Y(.1755), t, 20, CREME)
    # Abschussbahn
    s += f'<rect x="{X(.474)}" y="0" width="{FB - X(.474)}" height="{G}" fill="#0a1a26"/>'
    for i in range(14):
        y = .14 + i * .042
        s += f'<polygon points="{X(.491) - 20},{Y(y)} {X(.491)},{Y(y) - 26} {X(.491) + 20},{Y(y)} {X(.491) + 20},{Y(y) + 12} {X(.491)},{Y(y) - 14} {X(.491) - 20},{Y(y) + 12}" fill="{ORANGE}" opacity="{.25 + i * .05:.2f}"/>'
    # Lampenfelder unbeleuchtet
    for i, (x, y, form, gr, farbe, name, w) in enumerate(P.lampen):
        s += lampe(x, y, form, gr, farbe, .30, True)
    return s + "</g>"


def lampe(x, y, form, gr, farbe, k, rand=False):
    r = gr * K
    st = f'stroke="{CREME}" stroke-width="4" stroke-opacity=".75"' if rand else ""
    f = f'fill="{farbe}" fill-opacity="{k}"'
    grund = "#0a0f18" if rand else None
    X_, Y_ = X(x), Y(y)
    if form == "ring":
        return f'<circle cx="{X_}" cy="{Y_}" r="{r * .92:.1f}" fill="none" stroke="{farbe}" stroke-opacity="{k}" stroke-width="{r * .30:.1f}"/>'
    if form == "pfeil":
        d = f'M{X_ - r * .75:.1f} {Y_ + r * .55:.1f} L{X_:.1f} {Y_ - r:.1f} L{X_ + r * .75:.1f} {Y_ + r * .55:.1f} L{X_:.1f} {Y_ + r * .22:.1f} Z'
        e = lambda q: f'<path d="{d}" stroke-linejoin="round" {q}/>'
    elif form == "etage":
        e = lambda q: f'<rect x="{X_ - 32}" y="{Y_ - 20}" width="64" height="40" rx="8" {q}/>'
    else:
        e = lambda q: f'<circle cx="{X_:.1f}" cy="{Y_:.1f}" r="{r:.1f}" {q}/>'
    return (e(f'fill="{grund}"') if grund else "") + e(f + " " + st)


def kopfbild():
    x0, y0, b, h = KOPF
    s = f'<g transform="translate({x0} {y0})"><defs><linearGradient id="k" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#120f33"/><stop offset=".5" stop-color="#5c2350"/><stop offset=".8" stop-color="#d9622c"/><stop offset="1" stop-color="#2a1230"/></linearGradient></defs>'
    s += f'<rect width="{b}" height="{h}" fill="url(#k)"/><circle cx="{b / 2}" cy="430" r="300" fill="#ffb45a" opacity=".9"/><circle cx="{b / 2}" cy="430" r="250" fill="#ffd58a"/>'
    for i in range(24):
        a = i * math.pi / 12 + .1
        s += f'<polygon points="{b / 2},430 {b / 2 + math.cos(a - .05) * 1100:.0f},{430 + math.sin(a - .05) * 1100:.0f} {b / 2 + math.cos(a + .05) * 1100:.0f},{430 + math.sin(a + .05) * 1100:.0f}" fill="#ffb45a" opacity=".16"/>'
    x = -20
    while x < b:
        w, hh = rnd.uniform(60, 110), rnd.uniform(160, 420)
        if not 330 < x + w / 2 < 700:
            s += haus(x, 790 - hh, w, hh + 60, "#1b1638", (4, int(hh / 30)), .5)
        x += w + 4
    # Turm von unten gesehen
    P0 = [(400, 850), (636, 850), (590, 130), (446, 130)]
    s += f'<polygon points="{" ".join(f"{a},{c}" for a, c in P0)}" fill="#0c2a3a" stroke="{MESSING}" stroke-width="7"/>'
    for i in range(17):
        t = (i / 17) ** 1.25
        y = 850 - t * 720
        l, r_ = 400 + 46 * t, 636 - 46 * t
        s += f'<line x1="{l:.0f}" y1="{y:.0f}" x2="{r_:.0f}" y2="{y:.0f}" stroke="#2d7f8a" stroke-width="3"/>'
        for k in range(6):
            if k in (2, 3) or rnd.random() < .3:
                continue
            u = l + (r_ - l) * (k + .22) / 6
            s += f'<rect x="{u:.0f}" y="{y - 31 + 12 * t:.0f}" width="{(r_ - l) * .56 / 6:.0f}" height="{24 - 10 * t:.0f}" fill="#ffe2a0" opacity="{rnd.uniform(.55, 1):.2f}"/>'
    s += f'<polygon points="482,850 554,850 540,130 496,130" fill="#06121b" stroke="{TUERKIS}" stroke-width="4"/>'
    s += f'<polygon points="446,130 590,130 556,84 480,84" fill="#123a4a" stroke="{MESSING}" stroke-width="6"/><line x1="518" y1="84" x2="518" y2="22" stroke="{MESSING}" stroke-width="8"/><circle cx="518" cy="20" r="12" fill="{ROT}"/>'
    # Kugel als Kabine, die nach oben schießt
    s += '<defs><radialGradient id="m" cx=".35" cy=".3"><stop offset="0" stop-color="#fff"/><stop offset=".4" stop-color="#b9c4d0"/><stop offset="1" stop-color="#2b3340"/></radialGradient></defs>'
    for i in range(6):
        s += f'<line x1="{500 + i * 7}" y1="{470 + (i % 2) * 30}" x2="{500 + i * 7}" y2="{700 + (i * 37) % 90}" stroke="{ORANGE}" stroke-width="5" opacity=".8"/>'
    s += '<circle cx="518" cy="420" r="66" fill="url(#m)" stroke="#fff" stroke-width="4"/>'
    s += T(258, 330, "AUFZUG", 150, CREME, extra=f'stroke="{NACHT}" stroke-width="26" stroke-linejoin="round" transform="rotate(-6 258 330)"') + T(258, 330, "AUFZUG", 150, ORANGE, extra='transform="rotate(-6 258 330)"')
    s += T(820, 400, "42", 330, CREME, extra=f'stroke="{NACHT}" stroke-width="34" stroke-linejoin="round" transform="rotate(5 820 400)"') + T(820, 400, "42", 330, MESSING, extra='transform="rotate(5 820 400)"')
    for q in (f'stroke="{NACHT}" stroke-width="12" stroke-linejoin="round" ', ""):
        s += T(248, 424, "Einsteigen, bitte!", 42, CREME, font="Archivo Black", extra=q + 'transform="rotate(-6 248 424)"')
    # Feld für die Anzeige
    s += f'<rect x="60" y="806" width="{b - 120}" height="276" rx="18" fill="#05070b" stroke="{MESSING}" stroke-width="8"/>'
    return s + "</g>"


def seite():
    x0, y0, b, h = SEITE
    s = f'<g transform="translate({x0} {y0})"><clipPath id="c"><rect width="{b}" height="{h}"/></clipPath><g clip-path="url(#c)"><rect width="{b}" height="{h}" fill="#0a2230"/>'
    for i in range(9):
        s += f'<polygon points="{-200 + i * 150},{h} {-60 + i * 150},{h} {260 + i * 150},0 {120 + i * 150},0" fill="{[PETROL, "#0e3b4a", ORANGE, "#0e3b4a", "#113046"][i % 5]}" opacity=".85"/>'
    for i in range(14):
        hh = rnd.uniform(90, 250)
        s += haus(20 + i * 74, h - hh, 62, hh, "#0b1530", (3, int(hh / 26)), .5)
    s += T(330, 235, "AUFZUG", 170, CREME, extra=f'stroke="{NACHT}" stroke-width="22" stroke-linejoin="round"') + T(330, 235, "AUFZUG", 170, ORANGE)
    s += T(800, 285, "42", 270, CREME, extra=f'stroke="{NACHT}" stroke-width="26" stroke-linejoin="round"') + T(800, 285, "42", 270, MESSING)
    return s + "</g></g>"


def front():
    x0, y0, b, h = FRONT
    s = f'<g transform="translate({x0} {y0})"><rect width="{b}" height="{h}" fill="#0a2230"/>'
    for i in range(7):
        s += f'<polygon points="{i * 160 - 80},0 {i * 160 - 10},0 {i * 160 + 60},{h} {i * 160 - 10},{h}" fill="{[PETROL, ORANGE, "#0e3b4a"][i % 3]}" opacity=".7"/>'
    s += T(b / 2, 120, "AUFZUG 42", 104, CREME, extra=f'stroke="{NACHT}" stroke-width="18" stroke-linejoin="round"') + T(b / 2, 120, "AUFZUG 42", 104, ORANGE)
    return s + "</g>"


svg = lambda inhalt, b=G, h=G: f'<svg xmlns="http://www.w3.org/2000/svg" width="{b}" height="{h}" viewBox="0 0 {b} {h}">{inhalt}</svg>'
if __name__ == "__main__":
    bild = Image.open(io.BytesIO(cairosvg.svg2png(svg(kopfbild() + seite() + front() + spielfeld()).encode()))).convert("RGB")
    bild.save(os.path.join(AUS, "flipper_bild.png"), optimize=True)
    # Lampenkarte: rot = Form mit weichem Schein, grün = Nummer (ohne Filter lesen)
    h = 1024
    b = 512
    maske, nummer = np.zeros((h, b), np.float32), np.zeros((h, b), np.uint8)
    for i, l in enumerate(P.lampen):
        x, y, form, gr, farbe, name, w = l
        png = cairosvg.svg2png(svg(f'<g transform="scale({b / FB} {h / G})">{lampe(x, y, form, gr, "#fff", 1)}</g>', b, h).encode())
        a = np.asarray(Image.open(io.BytesIO(png)).convert("RGBA"), np.float32)[..., 3] / 255
        schein = np.clip(a + gaussian_filter(a, 7) * .55, 0, 1)
        neu = schein > maske
        maske = np.maximum(maske, schein)
        nummer[neu & (schein > .02)] = i + 1
    nummer = np.where(nummer == 0, grey_dilation(nummer, size=(5, 5)), nummer)
    Image.fromarray(np.stack([(maske * 255).astype(np.uint8), nummer * 6, np.zeros_like(nummer)], -1)).save(os.path.join(AUS, "flipper_lampen.png"), optimize=True)
    print("ok", len(P.lampen), "Lampen")
