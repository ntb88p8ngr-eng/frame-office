"""Tiefgarage unter dem Hochhaus, 180 m südlich des Büros: Aufzüge, zwölf Stellplätze, wenige Autos, ein Rolltor zur Rampe.

Aufruf wie filmetage.py:
  python3 garage.py vorschau AUS STADT.npy                 Kontrollbilder (NUR=0,3 wählt aus)
  python3 garage.py backen AUS STADT.npy ASSETS
"""
import os

import mapbox_earcut
import shapely

HIER = os.path.dirname(os.path.abspath(__file__))
q_ = open(os.path.join(HIER, "anbau.py")).read()
exec(q_[:q_.index("# ================================================================== Empfang")].replace("Y0 = -60.0", "Y0 = -180.0").replace("random.seed(43)", "random.seed(71)")
     .replace("aufzug43_", "aufzugU1_").replace("aufzugtuer43_", "aufzugtuerU1_"))
import autos  # noqa: E402

GX0, GX1, GU, GO, HG = -7.6, 9.4, Y0 - 8.4, Y0 + 8.4, 2.95
GRAU, HELL, GELB, PETROL, ROT = (.235, .235, .24), (.60, .60, .58), (.62, .40, .035), (.028, .13, .14), (.42, .030, .018)
STRICHE = {"U": [[(0, 1), (0, .24), (.14, .03), (.30, 0), (.46, .03), (.60, .24), (.60, 1)]], "1": [[(.06, .78), (.32, 1), (.32, 0)]], "0": [[(.30 + .28 * math.sin(a), .5 + .5 * math.cos(a)) for a in [i * math.pi / 10 for i in range(21)]]],
           "2": [[(.04, .74), (.10, .92), (.30, 1), (.50, .92), (.54, .72), (.44, .50), (.02, 0), (.56, 0)]], "3": [[(.05, .88), (.28, 1), (.50, .90), (.50, .64), (.24, .53), (.52, .42), (.54, .14), (.28, 0), (.03, .10)]],
           "4": [[(.45, 0), (.45, 1), (0, .32), (.62, .32)]], "5": [[(.52, 1), (.08, 1), (.05, .56), (.30, .62), (.54, .46), (.54, .16), (.28, 0), (.03, .08)]], "6": [[(.48, .92), (.26, 1), (.06, .72), (.03, .26), (.20, .01), (.42, .02), (.56, .22), (.52, .48), (.32, .58), (.14, .48)]],
           "7": [[(.02, 1), (.56, 1), (.20, 0)]], "8": [[(.28, .53), (.08, .66), (.08, .90), (.28, 1), (.48, .90), (.48, .66), (.28, .53), (.04, .36), (.06, .08), (.28, 0), (.50, .08), (.52, .36), (.28, .53)]],
           "9": [[(.08, .08), (.30, 0), (.50, .28), (.53, .74), (.36, .99), (.14, .98), (0, .78), (.04, .52), (.24, .42), (.42, .52)]],
           "A": [[(0, 0), (.31, 1), (.62, 0)], [(.12, .36), (.50, .36)]], "S": [[(.52, .88), (.28, 1), (.06, .88), (.08, .62), (.48, .42), (.52, .14), (.28, 0), (.03, .10)]], "F": [[(.54, 1), (0, 1), (0, 0)], [(0, .52), (.44, .52)]],
           "H": [[(0, 0), (0, 1)], [(.58, 0), (.58, 1)], [(0, .52), (.58, .52)]], "R": [[(0, 0), (0, 1), (.38, 1), (.56, .86), (.54, .62), (.36, .50), (0, .50)], [(.30, .50), (.58, 0)]], "T": [[(0, 1), (.62, 1)], [(.31, 1), (.31, 0)]],
           "P": [[(0, 0), (0, 1), (.38, 1), (.57, .86), (.55, .60), (.36, .48), (0, .48)]], "I": [[(.28, 0), (.28, 1)]], "V": [[(0, 1), (.31, 0), (.62, 1)]], "N": [[(0, 0), (0, 1), (.58, 0), (.58, 1)]], "E": [[(.52, 1), (0, 1), (0, 0), (.52, 0)], [(0, .52), (.42, .52)]], " ": []}


def band(g, ps, dick, M, mat, farbe):
    """Flacher Strich entlang eines Linienzugs, mit Gehrung: nichts liegt doppelt übereinander"""
    P = [V((*p, 0)) for p in ps]
    zu = (P[0] - P[-1]).length < 1e-6
    if zu:
        P = P[:-1]
    n = len(P)
    li, re = [], []
    for i, p in enumerate(P):
        a = P[i - 1] if i or zu else None
        b = P[(i + 1) % n] if i < n - 1 or zu else None
        d0 = (p - a).normalized() if a is not None else None
        d1 = (b - p).normalized() if b is not None else None
        d0, d1 = d0 or d1, d1 or d0
        q = V((-(d0 + d1).y, (d0 + d1).x, 0))
        q = q.normalized() if q.length > 1e-6 else V((-d0.y, d0.x, 0))
        k = min(1 / max(q.dot(V((-d0.y, d0.x, 0))), .35), 2.2)
        e = 0 if zu else (-dick / 2 if a is None else dick / 2 if b is None else 0)
        li.append(p + d1 * e + q * k * dick / 2)
        re.append(p + d1 * e - q * k * dick / 2)
    N = (M.to_3x3() @ V((0, 0, 1))).normalized()
    fs = [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n if zu else n - 1)]
    g.netz([M @ x for x in li + re], [N] * (2 * n), fs, mat, farbe)


def malschrift(g, text, M, h, dick, mat, farbe, art="band"):
    """Buchstaben aus Strichen, in der Ebene von M; aufgemalt oder als leuchtendes Rohr"""
    b = sum((.82 if c != " " else .5) * h for c in text) - .22 * h
    x = -b / 2
    N = (M.to_3x3() @ V((0, 0, 1))).normalized()
    for c in text:
        zuege = [[(x + p[0] * h, p[1] * h) for p in s] for s in STRICHE[c]]
        if art == "rohr":
            for ps in zuege:
                rohr(g, [M @ V((*p, 0)) for p in ps], dick / 2, mat, farbe, 8)
        elif zuege:                                         # ein Buchstabe ist eine einzige Fläche: kein Strich liegt über dem anderen
            f = shapely.union_all([shapely.LineString(ps).buffer(dick / 2, cap_style="square", join_style="mitre", mitre_limit=2.2) for ps in zuege]).simplify(dick * .01)
            for q in getattr(f, "geoms", [f]):
                ringe = [np.array(r.coords)[:-1] for r in (q.exterior, *q.interiors)]
                P = np.concatenate(ringe)
                D = mapbox_earcut.triangulate_float64(P, np.cumsum([len(r) for r in ringe]).astype(np.uint32)).reshape(-1, 3)
                e1, e2 = P[D[:, 1]] - P[D[:, 0]], P[D[:, 2]] - P[D[:, 0]]
                D = np.where((e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0])[:, None] < 0, D[:, ::-1], D)
                g.netz([M @ V((*p, 0)) for p in P], [N] * len(P), [tuple(int(i) for i in d) for d in D], mat, farbe)
        x += (.82 if c != " " else .5) * h


BODEN = lambda x, y, w=0: T((x, y, .003)) @ dreh_z(w)
WAND = {"S": lambda x, y, z: T((x, y, z)) @ R(math.pi / 2, 4, "X"),                                   # blickt nach Süden (-y)
        "N": lambda x, y, z: T((x, y, z)) @ dreh_z(math.pi) @ R(math.pi / 2, 4, "X"), "W": lambda x, y, z: T((x, y, z)) @ dreh_z(-math.pi / 2) @ R(math.pi / 2, 4, "X"),
        "O": lambda x, y, z: T((x, y, z)) @ dreh_z(math.pi / 2) @ R(math.pi / 2, 4, "X")}

ga = Zimmer("garage", (GX0, GU), (GX1, GO), 2560)
g = ga.g
boden(ga, "estrich", (.066, .070, .076))
decke(ga, GRAU, h=HG)
# Wände: unten ein Farbband, darüber Beton
for a, b, l in (((GX1, GO), (GX0, GO), ()), ((GX0, GU), (GX1, GU), ()), ((GX0, GO), (GX0, GU), [(5.4, 11.4, 0, 2.5)]), ((GX1, GU), (GX1, GO), [(8.4 - 1.34, 8.4 + 1.34, 0, 2.24)])):
    unten = [(p, q, 0, 1.05) for p, q, _, _ in l]
    oben = [(p, q, 1.05, o) for p, q, _, o in l]
    wand(g, a, b, "satin", PETROL, unten, z1=1.05)
    wand(g, a, b, "beton", (.36, .355, .35), oben, z0=1.05, z1=HG)
    A, B = V((*a, 0)), V((*b, 0))
    d = (B - A).normalized()
    n_ = V((-d.y, d.x, 0))
    L = (B - A).length
    stuecke = [(0, L)] if not l else [(0, l[0][0]), (l[0][1], L)]
    for p, q in stuecke:
        c = A + d * (p + q) / 2 + n_ * .004
        kiste(g, (c.x, c.y, 1.075), (abs(d.x) * (q - p) + abs(n_.x) * .008, abs(d.y) * (q - p) + abs(n_.y) * .008, .05), "satin", (.55, .24, .05))
# Unterzüge und Stützen
SX = (-2.35, 5.68)
for x in SX:
    kiste(g, (x, Y0, HG - .13), (.42, GO - GU, .26), "beton", GRAU, .015)
    for s in (-1, 1):
        y = Y0 + s * 3.75
        kiste(g, (x, y, HG / 2), (.40, .56, HG), "beton", (.33, .325, .32), .02)
        kiste(g, (x, y, .56), (.412, .572, 1.0), "satin", PETROL, .02)
        for k in range(6):                                  # schräge Warnstreifen als Kanten
            kiste(g, (x, y, .14 + k * .17), (.418, .578, .075), "satin", GELB if k % 2 else (.02, .02, .022), .02)
        malschrift(g, "PR"[0] + ("1" if x < 0 else "2"), WAND["S" if s > 0 else "N"](x, y - s * .283, 1.62), .22, .035, "satin", HELL)
# Decke: Lüftungskanal, Sprinkler, Kabeltrasse
kiste(g, ((GX0 + GX1) / 2, Y0 - 1.9, HG - .44), (GX1 - GX0 - .2, .62, .30), "stahl", (.42, .43, .44), .01)
for k in range(14):
    kiste(g, (GX0 + .7 + k * 1.24, Y0 - 1.9, HG - .44), (.03, .66, .34), "stahl", (.36, .37, .38), .004)
for x in (-5.4, .3, 5.6):                                   # Auslässe
    kiste(g, (x, Y0 - 1.9, HG - .598), (.60, .34, .016), "stahl", DUNKEL, .003)
    for k in range(6):
        kiste(g, (x, Y0 - 2.03 + k * .052, HG - .610), (.56, .012, .012), "stahl", (.42, .43, .44))
for y, r_, f in ((Y0 + 1.55, .030, ROT), (Y0 + 1.72, .016, (.50, .51, .53)), (Y0 + 1.80, .016, (.50, .51, .53))):
    rohr(g, [(GX0 + .02, y, HG - .33), (GX1 - .02, y, HG - .33)], r_, "satin", f, 10, False)
for x in np.arange(GX0 + .9, GX1, 1.9):
    kiste(g, (x, Y0 + 1.66, HG - .28), (.035, .40, .03), "stahl", DUNKEL)
    rohr(g, [(x, Y0 + 1.48, HG - .27), (x, Y0 + 1.48, HG)], .006, "stahl", DUNKEL, 6, False)
for x in (-5.6, -.9, 4.4, 7.6):
    for y, y1 in ((Y0 + 1.55, Y0 + 5.6), (Y0 + 1.55, Y0 - 5.4)):
        rohr(g, [(x, y, HG - .33), (x, y, HG - .10), (x, y1, HG - .10)], .014, "satin", ROT, 8, False)
        zyl(g, (x, y1, HG - .19), .016, .09, "chrom", CHROM, 10)
        zyl(g, (x, y1, HG - .195), .036, .006, "chrom", CHROM, 16)


def roehre(x, y, l=1.5, laengs="x", watt=52):
    s = (l, .11) if laengs == "x" else (.11, l)
    kiste(g, (x, y, HG - .335 if laengs == "x" else HG - .045), (s[0], s[1], .06), "satin", (.60, .60, .60), .012)
    z = (HG - .335 if laengs == "x" else HG - .045) - .036
    kiste(ga.w, (x, y, z), (s[0] - .06, s[1] - .035, .014), "licht_warm", (1, 1, 1), .004)
    licht("warm", "AREA", (x, y, z - .015), watt, (1.0, .93, .84), (s[0] - .06, s[1] - .03), (x, y, 0))


for x in (-5.6, -.1, 5.4):
    roehre(x, Y0 + .1, 1.7)
for x in (-5.4, 5.6):
    for s in (-1, 1):
        roehre(x, Y0 + s * 5.9, 1.5, "y", 46)
roehre(.3, Y0 - 5.9, 1.5, "y", 42)
# Aufzüge
for y, b in ((-1.40, .20), (0, .28), (1.40, .20)):
    kiste(g, (9.30, Y0 + y, 1.12), (.18, b, 2.24), "satin", (.55, .24, .05), .004)
kiste(g, (9.30, Y0, 2.58), (.18, 3.0, .68), "satin", (.55, .24, .05), .004)
kiste(g, (9.18, Y0, 1.15), (.02, .10, .22), "chrom", MESSING, .004)
for i, y in enumerate((-.72, .72)):
    aufzug(ga, i, Y0 + y)
malschrift(ga.a, "U1", WAND["W"](9.185, Y0, 2.36), .36, .030, "licht_akzent", (1, 1, 1), art="rohr")
licht("akzent", "AREA", (9.10, Y0, 2.52), 9, groesse=(.05, .6), ziel=(7.2, Y0, 0), laengs=(0, 1, 0))
kiste(ga.w, (9.17, Y0, 2.262), (.03, 2.9, .012), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (9.15, Y0, 2.25), 26, NW, (.04, 2.8), (8.7, Y0, 0), laengs=(0, 1, 0))
# Stellplätze: Linien, Nummern, Gehweg vom Aufzug
PX = [-6.30, -3.72, -.98, 1.62, 4.36, 7.00]
KX = [GX0 + .05, -5.01, -2.35, .32, 2.95, 5.68, 8.32]
for s in (-1, 1):
    for x in KX:
        if s > 0 and x == KX[4]:                            # mitten durch den eigenen, doppelten Platz geht keine Linie
            continue
        kiste(g, (x, Y0 + s * 5.95, .001), (.10, 4.8, .002), "satin", HELL)
    kiste(g, ((KX[0] + KX[-1]) / 2, Y0 + s * 3.50, .001), (KX[-1] - KX[0] + .10, .10, .002), "satin", (.36, .36, .35))
nr = 1
for s in (-1, 1):
    for x in PX:
        if not (s > 0 and x in (PX[3], PX[4])):
            malschrift(g, "%02d" % (nr if s < 0 else nr), BODEN(x, Y0 + s * (3.75 if s > 0 else 3.75), 0 if s > 0 else math.pi), .42, .07, "satin", HELL)
        nr += 1
for x in np.arange(GX0 + .6, 7.7, 2.6):                     # Mittelstrich
    kiste(g, (x + .6, Y0, .001), (1.3, .09, .002), "satin", (.36, .36, .35))
band(g, [(-.75, 0), (.55, 0)], .14, BODEN(-1.6, Y0 - 1.5, math.pi), "satin", HELL)                 # Pfeil zur Ausfahrt
band(g, [(.42, .46), (.86, 0), (.42, -.46)], .14, BODEN(-1.6, Y0 - 1.5, math.pi), "satin", HELL)
for k in range(9):                                          # Gehstreifen vor den Aufzügen
    kiste(g, (8.62, Y0 - 1.6 + k * .40, .0012), (.9, .20, .0024), "satin", (.55, .24, .05))
# Der eigene Platz: doppelt breit, dunkler Boden, Lichtrahmen an der Decke, Regal und Werkbank
EX, EY = 2.99, Y0 + 5.95
kiste(g, (EX, EY, .0008), (5.10, 4.7, .0016), "satin", (.020, .021, .024))
for k in (-1, 1):
    kiste(ga.a, (EX + k * 2.50, EY, .003), (.018, 4.66, .003), "licht_akzent", (1, 1, 1))
    kiste(ga.a, (EX, EY + k * 2.32, .003), (5.0, .018, .003), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (EX, EY - 2.35, .05), 10, groesse=(4.8, .03), ziel=(EX, EY - 2.0, 1.5))
licht("akzent", "AREA", (EX - 2.52, EY, .05), 8, groesse=(.03, 4.5), ziel=(EX - 1.5, EY, 1.0), laengs=(0, 1, 0))
licht("akzent", "AREA", (EX + 2.52, EY, .05), 8, groesse=(.03, 4.5), ziel=(EX + 1.5, EY, 1.0), laengs=(0, 1, 0))
malschrift(g, "PRIVAT", BODEN(EX, EY - 2.16), .26, .042, "satin", (.55, .24, .05))
malschrift(ga.a, "07", WAND["S"](EX, GO - .03, 1.75), .62, .034, "licht_akzent", (1, 1, 1), art="rohr")
licht("akzent", "AREA", (EX, GO - .12, 2.05), 12, groesse=(1.0, .5), ziel=(EX, GO - 3, 1.2))
for a, b, c, d in ((EX, EY - 1.55, 4.0, .10), (EX, EY + 1.55, 4.0, .10), (EX - 1.95, EY, .10, 3.2), (EX + 1.95, EY, .10, 3.2)):
    kiste(g, (a, b, HG - .30), (c, d, .05), "satin", (.03, .03, .034), .008)
    kiste(ga.w, (a, b, HG - .331), (c - .04, d - .04, .012), "licht_warm", (1, 1, 1))
    licht("warm", "AREA", (a, b, HG - .345), 64 if c > d else 50, (1.0, .95, .88), (c - .05, d - .04), (a, b, 0))
    for k in (-1, 1):
        rohr(g, [(a + (k * 1.7 if c > d else 0), b + (0 if c > d else k * 1.4), HG - .28), (a + (k * 1.7 if c > d else 0), b + (0 if c > d else k * 1.4), HG)], .004, "stahl", DUNKEL, 5, False)
for x in (EX - 2.15, EX + 2.15):                            # Regale an der Rückwand
    for z in (.45, .95, 1.45, 1.95):
        kiste(g, (x, GO - .20, z), (.74, .36, .025), "tischholz", NUSS, .003)
    for a in (-1, 1):
        for b in (-1, 1):
            kiste(g, (x + a * .36, GO - .20 + b * .16, 1.0), (.03, .03, 2.0), "stahl", DUNKEL, .003)
    for z in (.4625, .9625, 1.4625):
        u = -.30
        while u < .24:
            b, h = random.uniform(.09, .17), random.uniform(.12, .26)
            f = random.choice([(.45, .06, .03), (.05, .16, .18), (.50, .33, .06), (.20, .20, .21), (.52, .50, .45), (.05, .05, .055)])
            if random.random() < .45:
                zyl(g, (x + u + b / 2, GO - .20, z), b * .42, h, "satin", f, 18, None, .006)
            else:
                kiste(g, (x + u + b / 2, GO - .20, z + h / 2), (b * .92, .22, h), "satin", f, .008)
            u += b + .02
for k in range(3):                                          # Reifenstapel
    dreh(g, [(.17, 0), (.29, 0), (.315, .03), (.315, .17), (.29, .20), (.17, .20), (.16, .10), (.17, 0)], "gummi", (.014, .014, .015), 34, T((EX - 1.45, GO - .42, k * .202)))
kiste(g, (EX + 1.45, GO - .32, .40), (.62, .42, .74), "satin", ROT, .012)                       # Werkzeugwagen
for k in range(5):
    kiste(g, (EX + 1.45, GO - .535, .14 + k * .125), (.56, .012, .105), "satin", tuple(c * .8 for c in ROT), .004)
    kiste(g, (EX + 1.45, GO - .546, .175 + k * .125), (.40, .010, .014), "chrom", CHROM, .003)
for a in (-1, 1):
    for b in (-1, 1):
        zyl(g, (0, 0, -.015), .04, .03, "gummi", (.02, .02, .02), 14, T((EX + 1.45 + a * .24, GO - .32 + b * .15, .04)) @ R(math.pi / 2, 4, "Y"))
# Autos
autos.keil(g, ga.w, T((EX - .10, EY - .02, 0)) @ dreh_z(-math.pi / 2 - .30))
ort("wagen", (EX - .10, EY - .02, .55), (0, -1, 0))
autos.kompakt(g, ga.w, T((PX[5], Y0 - 5.95, 0)) @ dreh_z(-math.pi / 2))
autos.camper(g, ga.w, T((PX[1], Y0 - 5.90, 0)) @ dreh_z(math.pi / 2))
autos.kombi(g, ga.w, T((PX[3] + .04, Y0 - 5.85, 0)) @ dreh_z(-math.pi / 2))
autos.plane(g, T((PX[0], Y0 + 5.85, 0)) @ dreh_z(-math.pi / 2))
# Ladesäule hinter dem Kombi
wx = PX[3] + 1.05
kiste(g, (wx, GU + .07, 1.30), (.24, .13, .38), "gloss", (.55, .55, .54), .03)
kiste(ga.a, (wx, GU + .138, 1.38), (.14, .006, .012), "licht_akzent", (1, 1, 1))
rohr(g, [(wx, GU + .10, 1.12), (wx + .02, GU + .22, .55), (wx - .10, GU + .34, .16), (wx - .32, GU + .52, .10), (wx - .34, GU + .56, .60), (wx - .16, GU + .72, .80)], .014, "gummi", (.02, .02, .022), 9)
kiste(g, (PX[3] + .90, GU + .74, .80), (.05, .10, .06), "satin", (.03, .03, .032), .015)
for x in PX:                                                # Radstopper
    for s in (-1, 1):
        if not (s > 0 and x in (PX[3], PX[4])):
            kiste(g, (x, Y0 + s * 7.75, .05), (1.5, .14, .10), "gummi", (.03, .03, .032), .02)
            for k in (-1, 0, 1):
                kiste(g, (x + k * .5, Y0 + s * 7.75, .051), (.16, .144, .098), "satin", GELB, .02)
# Rolltor zur Rampe im Westen
TY = Y0
for k in range(24):
    kiste(g, (GX0 - .07, TY, .055 + k * .103), (.05, 6.0, .092), "stahl", (.27, .275, .28), .012)
kiste(g, (GX0 - .02, TY, 2.62), (.26, 6.3, .30), "stahl", (.20, .205, .21), .01)
for s in (-1, 1):
    kiste(g, (GX0 + .01, TY + s * 3.06, 1.25), (.16, .14, 2.5), "satin", GELB, .008)
    for k in range(5):
        kiste(g, (GX0 + .012, TY + s * 3.06, .25 + k * .5), (.166, .146, .22), "satin", (.02, .02, .022), .008)
kiste(ga.a, (GX0 + .115, TY, 2.44), (.012, 5.9, .018), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (GX0 + .13, TY, 2.42), 22, groesse=(.03, 5.8), ziel=(GX0 + .9, TY, 0), laengs=(0, 1, 0))
malschrift(g, "AUSFAHRT", WAND["O"](GX0 + .116, TY, 2.545), .16, .028, "satin", (.60, .60, .58))
for k, f in ((0, (.30, .02, .015)), (1, (.03, .32, .10))):  # Ampel
    kiste(g, (GX0 + .06, TY + 3.42, 2.05 - k * .17), (.09, .15, .15), "satin", (.02, .02, .022), .02)
    kugel(g, (GX0 + .11, TY + 3.42, 2.05 - k * .17), .045, "gloss", f, 16, 8, None, 1.0)
kiste(g, (GX0 + .06, TY - 3.42, 1.22), (.08, .14, .22), "satin", (.55, .24, .05), .012)          # Taster am Tor
zyl(g, (0, 0, 0), .030, .02, "gloss", (.03, .32, .10), 16, T((GX0 + .10, TY - 3.42, 1.26)) @ R(math.pi / 2, 4, "Y"))
zyl(g, (0, 0, 0), .030, .02, "gloss", (.42, .02, .015), 16, T((GX0 + .10, TY - 3.42, 1.18)) @ R(math.pi / 2, 4, "Y"))
# Spiegel an der Ecke, Feuerlöscher, Hydrant, Tonnen, Fluchtwegschild
kugel(g, (GX1 - .20, GU + .20, 2.25), .30, "chrom", (.55, .57, .60), 30, 10, None, .28)
for x, y, d in ((GX1 - .10, Y0 + 2.35, "W"), (-2.35 - .27, Y0 + 3.75, "W")):
    zyl(g, (x - .02, y, .62), .075, .42, "gloss", ROT, 22, None, .03)
    zyl(g, (x - .02, y, 1.04), .022, .08, "satin", (.02, .02, .022), 12)
    rohr(g, [(x - .02, y, 1.09), (x - .09, y + .05, 1.02), (x - .10, y + .07, .74)], .010, "gummi", (.02, .02, .022), 7)
    kiste(g, (x + (.06 if x > 0 else .10) - .02, y, 1.45), (.008, .20, .20), "satin", ROT, 0)
kiste(g, (GX1 - .10, Y0 - 2.55, 1.05), (.18, .62, .78), "satin", ROT, .01)
malschrift(g, "H", WAND["W"](GX1 - .195, Y0 - 2.55, .95), .26, .045, "satin", (.60, .60, .58))
for i, f in enumerate(((.05, .16, .30), (.30, .24, .02), (.06, .07, .07))):
    x = GX1 - .36
    y = Y0 + 3.05 + i * .60
    kiste(g, (x, y, .52), (.50, .50, .88), "satin", f, .05)
    kiste(g, (x - .02, y, .985), (.56, .54, .07), "satin", tuple(c * .8 for c in f), .03)
    for s in (-1, 1):
        zyl(g, (0, 0, -.025), .09, .05, "gummi", (.02, .02, .022), 18, T((x + .18, y + s * .20, .09)) @ R(math.pi / 2, 4, "X"))
kiste(ga.w, (GX1 - .03, Y0 + 2.35, 2.35), (.03, .44, .17), "licht_warm", (1, 1, 1), .004)
kiste(g, (GX1 - .047, Y0 + 2.35, 2.35), (.006, .43, .16), "satin", (.02, .30, .12))
kiste(g, (GX1 - .052, Y0 + 2.30, 2.35), (.004, .20, .03), "satin", (.6, .6, .58))
for k in (-1, 1):
    kiste(g, (0, 0, 0), (.004, .09, .03), "satin", (.6, .6, .58), 0, T((GX1 - .052, Y0 + 2.23, 2.35 + k * .025)) @ R(k * .8, 4, "X"))
malschrift(g, "U1", WAND["N"](-5.2, GU + .006, 1.42), 1.05, .15, "satin", (.55, .24, .05))
malschrift(g, "P", WAND["S"](-1.0, GO - .006, 1.42), 1.05, .15, "satin", (.55, .24, .05))
schalter(ga, "garage", (GX1 - .007, Y0 - 1.80, 1.15), (-1, 0, 0))

MITTE = {"garage": (2.0, Y0 + .4, 1.4)}
if MODUS == "anker":
    json.dump(anker, open(os.path.join(ASSETS, "garage.json"), "w"), indent=0)
    sys.exit(0)
ob = bauen([x for r in zimmer for x in r.gruppen()])
print({r.name: sum(len(ob[x.name].data.polygons) for x in r.gruppen()) for r in zimmer})
bg, env = welt(STADT)
sc.cycles.use_denoising = True
sc.cycles.sample_clamp_indirect = 3
sc.cycles.max_bounces, sc.cycles.diffuse_bounces = 6, 4
sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False
if MODUS == "vorschau":
    schalten(bg, True, True, False, (1.0, .33, .07))
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = .6
    sc.render.resolution_x, sc.render.resolution_y = 960, 540
    sc.cycles.samples = int(30 * TEMPO)
    sc.render.image_settings.file_format = "JPEG"
    for i, (p, z, w) in enumerate([((8.7, Y0 - .6, 1.65), (0, Y0 + 2.2, .9), 95), ((-.8, Y0 + .6, 1.6), (3.4, Y0 + 6.2, .6), 80), ((-6.6, Y0 - 1.0, 1.7), (6, Y0 + 1.4, .9), 90), ((3.0, Y0 + 1.8, 1.65), (.2, GU, .7), 95),
                                   ((-1.8, Y0 + .4, 1.6), (-7.6, Y0 + 1.2, 1.2), 95), ((6.9, Y0 + 2.0, 1.6), (2.6, Y0 + 7.0, .7), 80)]):
        if NUR and str(i) not in NUR:
            continue
        kamera(p, z, w)
        sc.render.filepath = os.path.join(AUS, f"garage{i}.jpg")
        bpy.ops.render.render(write_still=True)
    sys.exit(0)
np.zeros((16, 16, 3), np.float16).tofile(os.path.join(AUS, "licht_garage_c_16x16.raw"))      # hier unten gibt es kein Tageslicht
exec(open(os.path.join(HIER, "fluegel_backen.py")).read().replace('("c", (False, False, True))', '').replace("(False, True, False)), )", "(False, True, False)))").replace('"fluegel.json"', '"garage.json"').replace("MITTE = {", "MITTE_ALT = {"))
