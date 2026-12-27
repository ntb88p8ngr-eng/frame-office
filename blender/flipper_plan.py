"""Grundriss des Flippers „Aufzug 42“. Eine Quelle für alles: Physik (app/assets/flipper.json), Bild (app/werkzeuge/flipper_bild.py) und Modell (dinge.py).

Maße in Metern: x nach rechts, y vom Spieler weg, h senkrecht zum Spielfeld.
Aufruf: python3 blender/flipper_plan.py  schreibt app/assets/flipper.json
"""
import json
import math
import os

B, L, R = .510, 1.040, .0135                     # Breite, Länge, Kugelradius
NEIGUNG = math.radians(6.5)
M = .239                                          # Mitte zwischen linker Wand und Abschussbahn
strecken, boegen, kreise, sensoren, lampen, bahnen, pfosten = [], [], [], [], [], [], []


def spiegel(x):
    return 2 * M - x


def zug(punkte, r=.0025, art="wand", id_=""):
    for a, b in zip(punkte, punkte[1:]):
        strecken.append([*a, *b, r, art, id_])


def beide(punkte, **k):
    zug(punkte, **k)
    zug([(spiegel(x), y) for x, y in punkte], **k)


# ---------------------------------------------------------------- Außen
BOGEN = (.259, .785, .249)
strecken += [[.008, -.05, .008, .785, .002, "wand", ""], [.510, -.05, .510, .785, .002, "wand", ""]]
boegen.append([*BOGEN, 0, 180, .0, "bogen", ""])
zug([(.471, -.05), (.471, .745)], r=.003)         # Wand der Abschussbahn
tor = [.4715, .752, .5056, .8197]                 # Klappe: Kugel kommt heraus, aber nicht zurück
# ---------------------------------------------------------------- Unten
FL = dict(x=M - .096, y=.150, l=.081, r0=.0105, r1=.0068, ruhe=-28.0, hoch=27.0)
beide([(.049, .345), (.049, .2091), (.1325, .1647)])
for x in (.049, spiegel(.049)):
    kreise.append([x, .347, .0045, "gummi", ""])
SCHL = [(.089, .332), (.089, .245), (.139, .2145)]
for s, f in (("l", lambda x: x), ("r", spiegel)):
    P = [(f(x), y) for x, y in SCHL]
    zug([P[0], P[1], P[2]], r=.004, art="gummi")
    zug([P[2], P[0]], r=.004, art="schleuder", id_="schleuder_" + s)
# ---------------------------------------------------------------- Seiten: Abweiser mit den Zielen 4 und 2
NASE = [(.008, .472), (.039, .426), (.039, .411)]
beide(NASE, r=.002)
beide([(.012, .376), (.008, .366)], r=.002)
zug([(.039, .411), (.012, .376)], r=.003, art="ziel", id_="z4")
zug([(spiegel(.039), .411), (spiegel(.012), .376)], r=.003, art="ziel", id_="z2")
# ---------------------------------------------------------------- Umläufe
zug([(.073, .470), (.054, .560), (.054, .785)])
boegen.append([.259, .785, .205, 130, 180, .0025, "wand", ""])
zug([(.405, .470), (.424, .560), (.424, .860), (.391, .942)])
for p in ((.073, .470), (.405, .470)):
    kreise.append([*p, .0045, "gummi", ""])
# ---------------------------------------------------------------- Obere Gassen A U F
zug([(.127, .942), (.181, .912), (.181, .850)], r=.003)
zug([(.391, .942), (.337, .912), (.337, .850)], r=.003)
for x in (.233, .285):
    zug([(x, .902), (x, .852)], r=.005, art="gummi")
GASSEN = [.207, .259, .311]
# ---------------------------------------------------------------- Bumper
BUMPER = [(.195, .770), (.318, .775), (.257, .688)]
for i, p in enumerate(BUMPER):
    kreise.append([*p, .026, "bumper", f"bumper{i}"])
# ---------------------------------------------------------------- Aufzug (Fangloch) und Fallziele Z U G
LX, LB = .130, .024
zug([(LX - LB, .580), (LX - LB, .636), (LX, .662), (LX + LB, .636), (LX + LB, .580)], r=.003)
for s in (-1, 1):
    kreise.append([LX + s * LB, .578, .004, "gummi", ""])
sensoren.append([LX, .624, .012, "aufzug"])
ZUG = [(.207, .5835), (.240, .5765), (.273, .5695)]
for i, (x, y) in enumerate(ZUG):
    d = (.0135, -.00286)
    strecken.append([x - d[0], y - d[1], x + d[0], y + d[1], .0035, "fall", f"zug{i}"])
# ---------------------------------------------------------------- Rampe
RX, RB = .345, .025
zug([(RX - RB, .512), (RX - RB, .655), (RX, .686), (RX + RB, .655), (RX + RB, .512)], r=.003)
for s in (-1, 1):
    kreise.append([RX + s * RB, .510, .004, "gummi", ""])
bahnen.append(dict(name="rampe", ein=[RX, .520, .019], punkte=[
    [RX, .520, 0], [RX, .560, .010], [RX, .610, .030], [RX, .660, .046], [RX + .004, .700, .054], [RX + .022, .735, .057], [.392, .742, .057],
    [.409, .715, .055], [.4125, .660, .050], [.4125, .580, .044], [.4115, .500, .037], [.4105, .430, .029], [.4095, .370, .019], [.4090, .328, .004]]))
bahnen.append(dict(name="aufzug", ein=None, punkte=[
    [LX, .630, .092], [LX - .012, .655, .091], [.096, .676, .089], [.077, .668, .086], [.0675, .640, .082], [.0665, .580, .072], [.0672, .500, .057],
    [.0680, .430, .041], [.0687, .370, .023], [.0690, .328, .004]]))
# ---------------------------------------------------------------- Schalter unter der Kugel
sensoren += [[x, .876, .010, f"gasse{i}"] for i, x in enumerate(GASSEN)]
sensoren += [[.069, .285, .011, "innen_l"], [spiegel(.069), .285, .011, "innen_r"], [.0285, .262, .012, "aussen_l"], [spiegel(.0285), .262, .012, "aussen_r"],
             [.031, .620, .014, "drehkreuz"], [.446, .640, .014, "umlauf_r"], [.491, .640, .014, "abschuss"]]
# ---------------------------------------------------------------- Lampen: x, y, Form, Größe, Farbe, Name, Winkel
WARM, ROT, GRUEN, BLAU, CYAN, GELB, WEISS = "#ffb45a", "#ff4a30", "#3dff9a", "#3d8bff", "#35e0ff", "#ffd83a", "#fff2dc"
lampen += [[x, .887, "kreis", .011, GELB, f"gasse{i}", 0] for i, x in enumerate(GASSEN)]
lampen += [[.069, .285, "kreis", .011, CYAN, "innen_l", 0], [spiegel(.069), .285, "kreis", .011, CYAN, "innen_r", 0],
           [.0285, .262, "kreis", .011, ROT, "aussen_l", 0], [spiegel(.0285), .262, "kreis", .011, ROT, "aussen_r", 0]]
lampen += [[.031, .555, "pfeil", .017, CYAN, "pfeil_l", 0], [.447, .555, "pfeil", .017, CYAN, "pfeil_r", 0],
           [LX, .548, "pfeil", .021, GRUEN, "pfeil_aufzug", 0], [RX, .478, "pfeil", .019, GELB, "pfeil_rampe", 0]]
lampen += [[x, y - .030, "kreis", .010, ROT, f"zug{i}", 0] for i, (x, y) in enumerate(ZUG)]
lampen += [[.054, .378, "kreis", .010, WEISS, "z4", 0], [spiegel(.054), .378, "kreis", .010, WEISS, "z2", 0]]
for i in range(8):                                # Etagen als Leiter in der Mitte
    lampen.append([M, .235 + i * .0315, "etage", .013, [GRUEN, CYAN, BLAU, BLAU, GELB, GELB, WARM, ROT][i], f"etage{i}", 0])
lampen += [[M - .030, .195, "kreis", .008, WARM, "bonus2", 0], [M, .195, "kreis", .008, WARM, "bonus3", 0], [M + .030, .195, "kreis", .008, WARM, "bonus4", 0],
           [M, .122, "kreis", .012, GRUEN, "nochmal", 0]]
lampen += [[p[0], p[1], "ring", .034, [ROT, GELB, CYAN][i], f"bumper{i}", 0] for i, p in enumerate(BUMPER)]
lampen += [[.150, .398, "kreis", .012, BLAU, "jackpot", 0], [spiegel(.150), .398, "kreis", .012, BLAU, "mehrkugel", 0]]

PLAN = dict(breite=B, laenge=L, kugel=R, neigung=NEIGUNG, mitte=M, strecken=strecken, boegen=boegen, kreise=kreise, sensoren=sensoren, tor=tor, flipper=FL,
            bahnen=bahnen, lampen=lampen, bumper=BUMPER, zug=ZUG, gassen=GASSEN, aufzug=[LX, .624], rampe=[RX, .520], abschuss=[.491, .062], drehkreuz=[.031, .620],
            schleuder=SCHL)

if __name__ == "__main__":
    ziel = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "app", "assets", "flipper.json")
    rund = lambda o: round(o, 5) if isinstance(o, float) else [rund(x) for x in o] if isinstance(o, (list, tuple)) else {k: rund(v) for k, v in o.items()} if isinstance(o, dict) else o
    json.dump(rund(PLAN), open(ziel, "w"), separators=(",", ":"))
    print(len(strecken), "Strecken", len(boegen), "Bögen", len(kreise), "Kreise", len(lampen), "Lampen")
