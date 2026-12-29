"""Schreibt alle Sitzplätze nach app/assets/sitze.json. Die Orte stehen wie in den Bauskripten, die Höhe wird an den fertigen Modellen gemessen.

Aufruf: python3 sitze.py ../app/assets
Je Platz: [Raum, x, Sitzhöhe, z, Gier, Art] in den Koordinaten der App. „team“ und „chef“ stehen zweimal im Haus, die App verdoppelt sie.
Art: stuhl, sofa, hocker, bank, kissen, wc
"""
import json
import math
import os
import sys

import numpy as np

import netze

ZIEL = sys.argv[1]
pi = math.pi
plaetze = []


def platz(raum, x, y, w, art, modell=None, soll=None):
    """x, y in Blender, w: Blickrichtung dort, gemessen von +x"""
    plaetze.append([raum, x, soll, -y, math.atan2(-math.cos(w), math.sin(w)), art, modell or "raum_" + raum])


# Chefbüro: Sessel am Schreibtisch und am Studio, Ecksofa
platz("chef", .42, .43, pi, "stuhl")
platz("chef", 2.37, -2.14, pi / 2, "stuhl")
for i in range(3):
    platz("chef", 3.86, .80 + i * .755, pi, "sofa")
for i in range(2):
    platz("chef", 2.18 + i * .84, 2.86, -pi / 2, "sofa")
platz("chef", 3.95, 2.88, -.75 * pi, "sofa")
# Lobby
for x in (5.65, 6.35):
    platz("gang", x, 4.75, -pi / 2, "bank", "raum_lobby")
# Teamraum
for y in (-7.55, -9.85, -12.15, -14.45):
    platz("team", .16, y, pi, "stuhl")
for y in (-.425, .425):
    platz("team", 4.12, -13.6 + y, pi, "sofa")
for k in range(3):
    a = k * 2.094 + .5
    platz("team", 2.9 + math.cos(a) * .72, -8.3 + math.sin(a) * .72, a + pi, "hocker")
# Büroleitung
platz("leiter", 1.45, -20.0, pi, "stuhl")
for k in range(3):
    a = k * 2.094 + .4
    platz("leiter", 3.55 + math.cos(a) * .86, -21.6 + math.sin(a) * .86, a + pi, "stuhl")
platz("gym", 12.0, -20.15, 0, "bank")
# Archiv, Blick zur Bühne
for x in (.25, 2.55):
    for s in (-.425, .425):
        platz("archiv", x + s, -27.27, -pi / 2, "sofa")
for k in range(8):
    s, y = (-1 if k < 4 else 1), -28.2 + (k % 4) * .80
    platz("treff", 12.9 + s * 1.02, y, 0 if s < 0 else pi, "stuhl")
# Cafeteria
for i in range(5):
    platz("kantine", 10.9 + i * .85, 13.35, -pi / 2, "hocker")
for x, y, w in ((7.2, 13.0, .3), (7.4, 16.4, 1.0), (10.6, 16.5, .1), (13.6, 16.6, .7)):
    for i in range(4):
        a = w + i * pi / 2
        platz("kantine", x + math.cos(a) * .80, y + math.sin(a) * .80, a + pi, "stuhl")
for x in (13.0, 14.13, 15.26):
    platz("wc", x + .565, 9.33, -pi / 2, "wc", soll=.43)       # die Brille ist ein Ring, in der Mitte ist nichts zu messen
# Etage 43
Y0 = -60.0
U, O = Y0 - 14.2, Y0 - 4.2
for x in (7.4, 8.4):
    platz("foyer", x, Y0 + 3.35, -pi / 2, "bank")
for a in (-.62, 0, .62):
    w = pi + a
    platz("statistik", -2.6 + math.cos(w) * 1.73, Y0 + math.sin(w) * 1.73, w, "stuhl")
for x in (-3.0, -1.5, 0):
    platz("statistik", x, Y0 + 4.35, -pi / 2, "bank")
for i in range(6):
    w = i * pi / 3 + .52
    platz("medi", 6.6 + math.cos(w) * 1.38, U + 4.6 + math.sin(w) * 1.38, w + pi, "kissen")
for y in (2.0, 2.75, 3.6):
    platz("medi", 3.45, U + y, 0, "sofa")
platz("medi", 4.0, O - 1.7, -.6, "sofa")
platz("kammer", 10.62, -57.25, 0, "kissen")
for x in (8.0, 8.72, 9.44):
    platz("test", x, Y0 + 8.39 + .03, pi / 2, "sofa")
# Etage 44
Y0 = -120.0
for i in range(8):
    platz("atelier", 2.1 + (i % 4) * 2.4, Y0 + (10.3 if i < 4 else 13.7) - 1.18, pi / 2, "stuhl")
platz("atelier", 10.42, Y0 + 6.06 + .52 + 1.02, -pi / 2, "stuhl")
for y in (-.40, .40):
    platz("atelier", -2.92, Y0 + 14.9 + y, 0, "sofa")
for x in (7.85, 8.75):
    platz("filmfoyer", x, Y0 - 3.45, pi / 2, "bank")
for x in (-1.70, .30, 2.30):                                # Kino: drei Reihen, die hinteren auf Stufen
    for k in range(5):
        platz("kino", x - .06, Y0 + .5 + (k - 2) * 1.06, pi, "sofa")
# Apartment: Plätze aus dem Originalmodell, dort zählt y von der Eingangswand nach Norden
heim = lambda y: y - 244.1
for y in (6.92, 6.10, 5.22):
    platz("wohnen", 2.86, heim(y), pi, "sofa")
platz("wohnen", 5.94, heim(6.19), 0, "stuhl")
for x in (2.67, 3.46, 4.27):
    platz("wohnen", x, heim(3.07), -pi / 2, "hocker")
platz("wohnen", 1.06, heim(3.80), -pi / 2, "stuhl")
platz("wohnen", 1.06, heim(2.41), pi / 2, "stuhl")
platz("wohnen", 7.16, heim(.62), pi, "bank")
for y in (6.42, 5.56):
    platz("schlafen", 10.72, heim(y), pi, "sofa")          # im Bett, angelehnt, Blick in den Raum
platz("schlafen", 9.17, heim(5.78), pi, "bank")
platz("schlafen", 8.52, heim(7.22), -.80, "stuhl")
platz("bad", 9.46, heim(2.24), -pi / 2, "wc")
platz("balkon", 1.26, heim(9.12), .38, "stuhl")
platz("balkon", 3.44, heim(9.12), pi - .38, "stuhl")

fehler = 0
gelesen = {}
for p in plaetze:
    datei = p.pop()
    if p[2] is not None:
        continue
    if datei not in gelesen:
        t = [q["POSITION"][q["idx"].reshape(-1, 3)] for n, ps in netze.lesen(os.path.join(ZIEL, datei + ".glb")).items() for q in ps]
        gelesen[datei] = np.concatenate(t).astype(np.float64)
    T = gelesen[datei]
    h = []
    for dx, dz in ((0, 0), (.06, 0), (-.06, 0), (0, .06), (0, -.06)):
        o = np.array([p[1] + dx, p[3] + dz])
        a, b, c = (T[:, i][:, [0, 2]] - o for i in range(3))
        kr = lambda u, v: u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
        wa, wb, wc = kr(b, c), kr(c, a), kr(a, b)
        s = wa + wb + wc
        drin = (np.abs(s) > 1e-10) & (((wa >= 0) & (wb >= 0) & (wc >= 0)) | ((wa <= 0) & (wb <= 0) & (wc <= 0)))
        y = (wa * T[:, 0, 1] + wb * T[:, 1, 1] + wc * T[:, 2, 1])[drin] / s[drin]
        y = y[(y > .10) & (y < (1.06 if p[0] == "kino" else .95))]
        if len(y):
            h.append(y.max())
    if len(h) < 4:
        print("Kein Sitz unter", p)
        fehler += 1
        h = h or [.45]
    p[2] = float(np.median(h))
aus = [[p[0], *(round(v, 3) for v in p[1:5]), p[5]] for p in plaetze]
json.dump(aus, open(os.path.join(ZIEL, "sitze.json"), "w"), separators=(",", ":"))
for r in dict.fromkeys(p[0] for p in aus):
    print(f"{r:10}", *(f"{p[2]:.2f}" for p in aus if p[0] == r))
print(len(aus), "Plätze")
sys.exit(1 if fehler else 0)
