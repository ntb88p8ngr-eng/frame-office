"""Etage 43: Empfang mit Aufzügen, Statistikraum und Meditationsraum. Eigene Szene, 60 m südlich des Büros.

Aufruf:
  python3 anbau.py vorschau AUS STADT.npy              Kontrollbilder (NUR=0,3 wählt aus)
  python3 anbau.py backen   AUS STADT.npy ASSETS       Lightmaps, Spiegelbilder, GLB und anbau.json
"""
import random

from szene import *  # noqa: F403

MODUS, AUS, STADT = sys.argv[1:4]
ASSETS = sys.argv[4] if len(sys.argv) > 4 else None
TEMPO = float(os.environ.get("TEMPO", "1"))
NUR = [x for x in os.environ.get("NUR", "").split(",") if x]
os.makedirs(AUS, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
random.seed(43)
T, R = Matrix.Translation, Matrix.Rotation
Y0 = -60.0                                                  # in der App z = +60


def dreh_z(w):
    return R(w, 4, "Z")


def stoff(r, nr, ecken, normale, teil=(0, 0, 1, 1)):
    """Fläche mit einem der vier Stoffmuster, Ecken links unten, rechts unten, rechts oben, links oben"""
    x, y = nr % 2, nr // 2
    i = .003
    u = lambda a: (x + i + a * (1 - 2 * i)) / 2
    w = lambda a: 1 - (y + 1 - i - a * (1 - 2 * i)) / 2
    r.b.netz([V(e) for e in ecken], [V(normale).normalized()] * 4, [(0, 1, 2, 3)], "muster", (.45, .30, .22))
    r.b.uvs += [(u(teil[0]), w(teil[1])), (u(teil[2]), w(teil[1])), (u(teil[2]), w(teil[3])), (u(teil[0]), w(teil[3]))]


def rundstoff(r, nr, mitte, rad, seg=48, h=.012):
    """Runder Teppich"""
    x, y = nr % 2, nr // 2
    m = V(mitte)
    ps = [m + V((0, 0, h))] + [m + V((math.cos(a) * rad, math.sin(a) * rad, h)) for a in [i * 2 * math.pi / seg for i in range(seg)]]
    f = [(0, i + 1, (i + 1) % seg + 1) for i in range(seg)]
    r.b.netz(ps, [V((0, 0, 1))] * len(ps), f, "muster", (.4, .2, .2))
    uv = [(.5, .5)] + [(.5 + .488 * math.cos(a), .5 + .488 * math.sin(a)) for a in [i * 2 * math.pi / seg for i in range(seg)]]
    for t in f:
        for k in t:
            r.b.uvs.append(((x + uv[k][0]) / 2, 1 - (y + 1 - uv[k][1]) / 2))
    dreh(r.g, [(rad, 0), (rad + .012, .004), (rad + .006, h), (rad - .02, h + .002)], "stoff", (.30, .16, .06), seg, T(m))


def tuch(r, a, b, haengt, breite, f, n=14, quer=(0, 1, 0)):
    """Stoffbahn, die zwischen zwei Punkten unter der Decke durchhängt"""
    a, b, q = V(a), V(b), V(quer) * breite / 2
    ps, ns, fs = [], [], []
    for i in range(n + 1):
        t = i / n
        m = a.lerp(b, t) - V((0, 0, 1)) * haengt * 4 * t * (1 - t)
        for k in range(5):
            s = (k - 2) / 2
            ps.append(m + q * s - V((0, 0, .06 * (1 - s * s))))
            ns.append(V((0, 0, -1)))
    for i in range(n):
        for k in range(4):
            c = i * 5 + k
            fs.append((c, c + 5, c + 6, c + 1))
    r.g.netz(ps, ns, fs, "stoff", f)
    r.g.netz([p + V((0, 0, .012)) for p in ps], [-x for x in ns], [x[::-1] for x in fs], "stoff", f)


def lichterkette(r, punkte, haengt=.25, abstand=.24):
    for a, b in zip(punkte, punkte[1:]):
        a, b = V(a), V(b)
        L = (b - a).length
        n = max(3, int(L / abstand))
        ps = [a.lerp(b, i / n) - V((0, 0, haengt * 4 * (i / n) * (1 - i / n))) for i in range(n + 1)]
        rohr(r.g, ps, .0035, "satin", (.05, .04, .03), 4, False)
        for p in ps[:-1]:
            kugel(r.w, p - V((0, 0, .022)), .017, "licht_warm", (1, 1, 1), 7, 4)


def aufzug(r, i, y):
    a, b = y - .58, y + .58
    flaeche(r.g, [(9.2, a, 0), (10.9, a, 0), (10.9, b, 0), (9.2, b, 0)], "gummi", (.03, .03, .034))
    flaeche(r.g, [(9.4, b, 2.3), (10.9, b, 2.3), (10.9, a, 2.3), (9.4, a, 2.3)], "stahl", (.25, .25, .26))
    wand(r.g, (10.9, b), (9.38, b), "holz", NUSS, z1=2.3)
    wand(r.g, (9.38, a), (10.9, a), "holz", NUSS, z1=2.3)
    wand(r.g, (10.9, a), (10.9, b), "chrom", (.6, .6, .62), z1=2.3)
    rohr(r.g, [(10.85, a + .1, .95), (10.85, b - .1, .95)], .016, "chrom", MESSING, 10)
    kiste(r.w, (10.15, y, 2.29), (.9, .06, .01), "licht_warm", (1, 1, 1))
    licht("warm", "AREA", (10.15, y, 2.27), 14, NW, (.9, .2), (10.15, y, 0))
    ort(f"aufzug43_{i}", (10.2, y, 0), (-1, 0, 0))
    ort(f"aufzugtuer43_{i}", (9.215, y, 1.12), (-1, 0, 0))


# ================================================================== Empfang
foyer = Zimmer("foyer", (5, Y0 - 4), (9.4, Y0 + 4), 1024)
g = foyer.g
boden(foyer, "estrich", (.055, .058, .066))
decke(foyer)
wand(g, (9.4, Y0 - 4), (9.4, Y0 + 4), "matt", (.05, .05, .055), [(2.66, 5.34, 0, 2.24), (6.35, 7.15, 0, 2.1)])
zarge(g, (9.5, Y0 + 2.35), (9.5, Y0 + 3.15), h=2.1, tief=.24, farbe=(.05, .05, .055))
flaeche(g, [(9.38, Y0 + 2.35, .001), (9.62, Y0 + 2.35, .001), (9.62, Y0 + 3.15, .001), (9.38, Y0 + 3.15, .001)], "stahl", (.10, .10, .11))
for y, b in ((-1.40, .20), (0, .28), (1.40, .20)):
    kiste(g, (9.30, Y0 + y, 1.12), (.18, b, 2.24), "holz", NUSS, .004)
kiste(g, (9.30, Y0, 2.72), (.18, 3.0, .96), "holz", NUSS, .004)
kiste(g, (9.18, Y0, 1.15), (.02, .10, .22), "chrom", MESSING, .004)
for i, y in enumerate((-.72, .72)):
    aufzug(foyer, i, Y0 + y)
glaswand(foyer, (9.4, Y0 + 4), (5, Y0 + 4), (3.0, 4.1))       # zum Testraum
glaswand(foyer, (5, Y0 + 4), (5, Y0 - 4), (5.2, 6.4))       # zum Statistikraum
wand(g, (5, Y0 - 4), (9.4, Y0 - 4), "holz", NUSS, [(1.6, 2.8, 0, 2.3)], sockel=DUNKEL)
zarge(g, (6.6, Y0 - 4.1), (7.8, Y0 - 4.1), tief=.26, farbe=(.30, .17, .08))
flaeche(g, [(6.6, Y0 - 4.42, .001), (7.8, Y0 - 4.42, .001), (7.8, Y0 - 3.98, .001), (6.6, Y0 - 3.98, .001)], "holz", (.22, .11, .05))
STRICHE = {"4": [[(.45, 0), (.45, 1), (0, .32), (.62, .32)]], "3": [[(0, .85), (.14, .97), (.36, .98), (.52, .84), (.50, .64), (.30, .52), (.52, .40), (.56, .18), (.40, .03), (.16, .02), (0, .14)]]}


def neonzahl(r, zahl, M, h, dick=.02):
    x = 0
    for c in zahl:
        for s in STRICHE[c]:
            rohr(r.a, [M @ V((x + p[0] * h, p[1] * h, 0)) for p in s], dick, "licht_akzent", (1, 1, 1), 8)
        x += .82 * h


neonzahl(foyer, "43", T((9.17, Y0 + .42, 2.38)) @ dreh_z(-math.pi / 2) @ R(math.pi / 2, 4, "X"), .62)
for y in (-2.6, 0, 2.6):
    linie(foyer, (5.2, Y0 + y), (9.2, Y0 + y), watt=6)
spot(foyer, 7.2, Y0 - 1.3, 80)
spot(foyer, 7.2, Y0 + 1.3, 80)
kiste(g, (7.9, Y0 + 3.35, .22), (2.2, .62, .44), "holz", NUSS, .015)
kissen(g, (7.9, Y0 + 3.35, .50), (2.16, .60, .14), "leder", COGNAC)
schalter(foyer, "foyer", (9.39, Y0 - 1.95, 1.15), (-1, 0, 0))

# ================================================================== Statistikraum
SU = Y0 - 3.95                                              # Südwand; dahinter liegt der Meditationsraum
stat = Zimmer("statistik", (-8, SU), (5, Y0 + 5), 1536)
g = stat.g
boden(stat, "gummi", (.030, .032, .038))
decke(stat, (.030, .032, .037), "matt")
wand(g, (-8, Y0 + 5), (-8, SU), "matt", (.028, .030, .036), sockel=DUNKEL)
wand(g, (-8, SU), (5, SU), "holz", NUSS, sockel=DUNKEL)
wand(g, (5, Y0 + 4), (5, Y0 + 5), "matt", PUTZ)
fensterwand(stat, (5, Y0 + 5), (-8, Y0 + 5), 2.15)
for i in range(3):                                          # Bildwand im Westen, 3 x 2
    for k in range(2):
        schirmrahmen(stat, f"stat{i + k * 3}", (-7.90, Y0 + 2.55 - i * 2.13 - .42, 2.22 - k * 1.215), (1, 0, 0), 2.08)
kiste(stat.a, (-7.95, Y0, .36), (.03, 7.0, .02), "licht_akzent", (1, 1, 1))
kiste(stat.a, (-7.95, Y0, 2.94), (.03, 7.0, .02), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (-7.85, Y0, 2.97), 46, groesse=(.05, 7.0), ziel=(-7.4, Y0, 3.4), laengs=(0, 1, 0))
licht("akzent", "AREA", (-7.85, Y0, .33), 34, groesse=(.05, 7.0), ziel=(-7.3, Y0, 0), laengs=(0, 1, 0))
for i, x in enumerate((-4.9, -1.9)):                          # zwei große an der Holzwand
    schirmrahmen(stat, f"stat{6 + i}", (x, SU + .10, 1.72), (0, 1, 0), 2.7)
kiste(stat.w, (-3.4, SU + .07, 2.66), (6.2, .02, .02), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (-3.4, SU + .14, 2.70), 90, WW, (6.0, .04), (-3.4, SU + .5, 3.4))
schirmrahmen(stat, "stat8", (1.9, SU + .10, 1.62), (0, 1, 0), 1.7)
# Leitstand: gebogener Tisch mit drei Schirmen, Blick nach Westen
M_ = V((-2.6, Y0, 0))
RADIUS, W_ = 2.15, .92
ringe = [M_ + V((math.cos(math.pi + a) * RADIUS * .0, 0, 0)) for a in (0,)]
n = 18
for q in range(n):
    a0, a1 = math.pi - W_ + 2 * W_ * q / n, math.pi - W_ + 2 * W_ * (q + 1) / n
    p = lambda a, rr, z: M_ + V((math.cos(a) * rr, math.sin(a) * rr, z))
    for z, nn in ((.76, 1), (.72, -1)):
        e = [p(a0, RADIUS, z), p(a0, RADIUS + .78, z), p(a1, RADIUS + .78, z), p(a1, RADIUS, z)]
        flaeche(g, e if nn < 0 else e[::-1], "tischholz" if nn > 0 else "satin", NUSS if nn > 0 else LACK)
    for rr, s in ((RADIUS, -1), (RADIUS + .78, 1)):
        e = [p(a0, rr, .72), p(a1, rr, .72), p(a1, rr, .76), p(a0, rr, .76)]
        flaeche(g, e if s > 0 else e[::-1], "tischholz", NUSS)
    e = [p(a0, RADIUS + .70, 0), p(a1, RADIUS + .70, 0), p(a1, RADIUS + .70, .72), p(a0, RADIUS + .70, .72)]
    flaeche(g, e, "satin", (.03, .032, .036))
    flaeche(g, e[::-1], "satin", (.03, .032, .036))
    kiste(stat.a, p((a0 + a1) / 2, RADIUS + .715, .10), (.012, .22, .012), "licht_akzent", (1, 1, 1), 0, None) if q % 2 == 0 else None
licht("akzent", "AREA", M_ + V((-RADIUS - .9, 0, .12)), 14, groesse=(.05, 3.4), ziel=M_ + V((-RADIUS - 1.6, 0, 0)), laengs=(0, 1, 0))
for i, a in enumerate((-.60, 0, .60)):
    w = math.pi + a
    c = M_ + V((math.cos(w) * (RADIUS + .46), math.sin(w) * (RADIUS + .46), 0))
    nach = (M_ - c).normalized()
    schirmrahmen(stat, f"stat{9 + i}", c + V((0, 0, 1.12)) - nach * .05, nach, .98, False)
    kiste(g, (0, 0, .765), (.26, .20, .012), "chrom", (.5, .5, .52), .003, T(c - nach * .10) @ dreh_z(math.atan2(nach.y, nach.x) - math.pi / 2))
    rohr(g, [c - nach * .12 + V((0, 0, .77)), c - nach * .12 + V((0, 0, 1.05))], .018, "chrom", (.5, .5, .52), 10)


def sessel(S, f):
    for i in range(5):
        a = i * 2 * math.pi / 5
        rohr(g, [S @ V((0, 0, .10)), S @ V((math.cos(a) * .28, math.sin(a) * .28, .06))], .016, "stahl", DUNKEL, 8)
        kugel(g, (math.cos(a) * .28, math.sin(a) * .28, .028), .026, "gummi", (.02, .02, .02), 10, 6, S)
    rohr(g, [S @ V((0, 0, .08)), S @ V((0, 0, .44))], .026, "chrom", CHROM, 10)
    kissen(g, (0, 0, .49), (.52, .52, .10), "leder", f, S)
    kissen(g, (0, -.25, .86), (.50, .09, .66), "leder", f, S @ T((0, -.25, .5)) @ R(-.14, 4, "X") @ T((0, .25, -.5)))
    for s in (-1, 1):
        rohr(g, [S @ V((s * .29, -.16, .50)), S @ V((s * .31, -.14, .68)), S @ V((s * .31, .14, .68))], .013, "stahl", DUNKEL, 8)


for a in (-.62, 0, .62):
    w = math.pi + a
    c = M_ + V((math.cos(w) * (RADIUS - .42), math.sin(w) * (RADIUS - .42), 0))
    sessel(T(c) @ dreh_z(w - math.pi / 2), (.055, .06, .07) if a else COGNAC)
ort("leitstand", M_ + V((-RADIUS + .42, 0, 0)), (-1, 0, 0))
# Runder Tisch: darauf stehen die Balken aus der App
HT = V((1.9, Y0 + .4, 0))
dreh(g, [(0, 0), (.42, 0), (.44, .02), (.30, .06), (.26, .70), (.62, .80), (.66, .84), (.66, .88), (.60, .885), (0, .885)], "gloss", LACK, 48, T(HT))
rohr(stat.a, [HT + V((math.cos(a) * .665, math.sin(a) * .665, .86)) for a in [i * math.pi / 32 for i in range(65)]], .006, "licht_akzent", (1, 1, 1), 6, False)
licht("akzent", "AREA", HT + V((0, 0, .95)), 9, groesse=(.8, .8), ziel=HT + V((0, 0, 3)))
ort("stat_modell", HT + V((0, 0, .887)), (0, 1, 0))
# Serverschrank, Regal, Sitzbank
for i in range(2):
    S = T((4.55 - i * .72, SU + .38, 0))
    kiste(g, (0, 0, 1.0), (.66, .66, 2.0), "gloss", LACK, .012, S)
    bild(stat, "server", S @ V((0, .335, 1.02)), .60, (0, 1, 0), None, .003) if i == 9 else None
    for z in range(12):
        kiste(g, (0, .334, .16 + z * .15), (.58, .012, .125), "satin", (.05, .052, .058), .004, S)
        for k in range(3):
            kiste(stat.a, (-.24 + k * .035, .342, .16 + z * .15), (.012, .004, .012), "licht_akzent", (1, 1, 1), 0, S)
kiste(g, (-1.5, Y0 + 4.35, .22), (4.6, .50, .44), "holz", NUSS, .012)
kissen(g, (-1.5, Y0 + 4.35, .49), (4.56, .48, .12), "stoff", FILZ)
for x in (-6, -3.4, -.8, 1.8, 4.2):
    linie(stat, (x, SU + .4), (x, Y0 + 4.6), H - .06, 8, x in (-3.4, 1.8))
for x, y in ((-4.7, 0), (1.9, .4), (3.4, -2.6), (-6.4, 1.8), (-6.4, -1.8)):
    spot(stat, x, Y0 + y, 85)
for x, y, h in ((4.45, 4.35, .24), (-7.4, 4.4, .26)):
    topf(g, (x, Y0 + y, 0), h, h * 1.65, (.10, .11, .12), "beton")
schalter(stat, "statistik", (4.965, Y0 + 4.5, 1.15), (-1, 0, 0))

# ================================================================== Meditationsraum
X0, X1, U, O = 2.0, 12.0, Y0 - 14.2, Y0 - 4.2
medi = Zimmer("medi", (X0, U), (X1, O), 2048)
g = medi.g
HONIG, LEHM, SAND = (.36, .19, .085), (.42, .25, .16), (.52, .42, .30)
boden(medi, "parkett", HONIG)
decke(medi, (.34, .22, .14), "holz")
wand(g, (X1, O), (X0, O), "matt", LEHM, [(X1 - 7.8, X1 - 6.6, 0, 2.3)], sockel=(.20, .10, .05))
wand(g, (X1, U), (X1, O), "matt", LEHM, sockel=(.20, .10, .05))
fensterwand(medi, (X0, U), (X1, U), 2.5)
fensterwand(medi, (X0, O), (X0, U), 2.5)
for i in range(11):                                         # Balken an der Decke
    kiste(g, (X0 + .5 + i * .9, (U + O) / 2, H - .07), (.10, O - U, .14), "holz", (.20, .10, .045), .008)
MI = V((6.6, U + 4.6, 0))
rundstoff(medi, 0, MI, 2.0)
stoff(medi, 2, [(8.9, U + 1.0, .014), (11.7, U + 1.0, .014), (11.7, U + 4.6, .014), (8.9, U + 4.6, .014)], (0, 0, 1))
kiste(g, (10.3, U + 2.8, .006), (2.82, 3.62, .010), "stoff", (.30, .10, .06))
# Leinwand an der Nordwand: ein Tuch an einem Stab, der Projektor steht im Regal gegenüber
LX, LB = 9.55, 3.3
rohr(g, [(LX - LB / 2 - .22, O - .10, 2.86), (LX + LB / 2 + .22, O - .10, 2.86)], .022, "holz", (.24, .12, .05), 10)
for s in (-1, 1):
    kugel(g, (LX + s * (LB / 2 + .24), O - .10, 2.86), .042, "holz", (.24, .12, .05), 14, 9)
    rohr(g, [(LX + s * LB * .42, O - .10, 2.86), (LX + s * LB * .42, O - .02, 3.10)], .006, "stoff", SAND, 5)
kiste(g, (LX, O - .10, 1.90), (LB + .12, .012, 1.92), "stoff", (.60, .57, .52), .002)
rohr(g, [(LX - LB / 2 - .05, O - .10, .95), (LX + LB / 2 + .05, O - .10, .95)], .016, "holz", (.24, .12, .05), 8)
ort("tv_medi", (LX, O - .112, 1.915), (0, -1, 0))
anker["tv_medi"].append(LB)
# Projektor auf Bücherstapel im niedrigen Regal
S = T((LX, U + 1.0, 0))
# Stoffe an den Wänden
stoff(medi, 1, [(X1 - .012, U + 8.4, .80), (X1 - .012, U + 6.1, .80), (X1 - .012, U + 6.1, 3.05), (X1 - .012, U + 8.4, 3.05)], (-1, 0, 0))
rohr(g, [(X1 - .03, U + 5.95, 3.06), (X1 - .03, U + 8.55, 3.06)], .018, "holz", (.24, .12, .05), 8)
stoff(medi, 3, [(2.9, O - .012, .95), (5.6, O - .012, .95), (5.6, O - .012, 2.95), (2.9, O - .012, 2.95)], (0, -1, 0))
rohr(g, [(2.75, O - .03, 2.97), (5.75, O - .03, 2.97)], .018, "holz", (.24, .12, .05), 8)
# Hängende Tücher und Lichterketten
for i, (x, f) in enumerate(((3.6, (.45, .13, .05)), (5.1, (.50, .30, .08)), (6.6, (.30, .07, .16)), (8.1, (.06, .22, .22)))):
    tuch(medi, (x, U + .5, H - .16), (x, O - .4, H - .16), .42 - .04 * (i % 2), 1.05, f, quer=(1, 0, 0))
for a in range(6):
    w = a * math.pi / 3 + .3
    lichterkette(medi, [MI + V((0, 0, 2.86)), MI + V((math.cos(w) * 2.9, math.sin(w) * 2.9, 3.12))], .22, .26)
for i in range(4):
    licht("warm", "POINT", MI + V((math.cos(i * 1.57 + .5) * 1.7, math.sin(i * 1.57 + .5) * 1.7, 2.75)), 20, (1.0, .62, .30), (.3,))
lichterkette(medi, [(X0 + .15, O - .3, 2.9), (X0 + .15, U + 5, 3.0), (X0 + .15, U + .3, 2.9), (7.0, U + .15, 3.0), (X1 - .2, U + .15, 2.9)], .28, .30)
# Sitzkreis: Kissen und niedriger Tisch
rng = random.Random(5)
FARBEN = [(.42, .10, .05), (.46, .25, .06), (.05, .20, .21), (.28, .06, .16), (.14, .10, .28), (.36, .30, .20)]
for i in range(6):
    w = i * math.pi / 3 + .52
    c = MI + V((math.cos(w) * 1.38, math.sin(w) * 1.38, .014))
    dreh(g, [(0, 0), (.24, .0), (.29, .035), (.305, .085), (.29, .135), (.23, .165), (.10, .172), (.012, .150), (0, .150)], "stoff", FARBEN[i], 28, T(c))
    for k in range(14):
        a = k * 2 * math.pi / 14
        rohr(g, [c + V((math.cos(a) * .015, math.sin(a) * .015, .154)), c + V((math.cos(a) * .22, math.sin(a) * .22, .170))], .0025, "stoff", tuple(x * .55 for x in FARBEN[i]), 3, False)
TM = MI + V((0, 0, .014))
dreh(g, [(0, .30), (.52, .30), (.535, .312), (.535, .338), (.52, .35), (0, .35)], "tischholz", (.24, .11, .045), 40, T(TM))
for a in range(4):
    w = a * math.pi / 2 + .785
    rohr(g, [TM + V((math.cos(w) * .30, math.sin(w) * .30, .30)), TM + V((math.cos(w) * .40, math.sin(w) * .40, 0))], [.024, .016], "holz", (.20, .09, .04), 8)
ort("medi_tisch", TM + V((0, 0, .35)), (0, 1, 0))
ort("raeucher", TM + V((.10, -.24, .35)), (0, 1, 0))
ort("klangschale", TM + V((-.22, .16, .35)), (0, 1, 0))
for p, h, rr in (((.28, .20), .11, .032), ((.36, .10), .07, .034), ((-.34, -.12), .13, .03), ((.02, .38), .08, .036)):      # Kerzen
    c = TM + V((*p, .35))
    dreh(g, [(0, 0), (rr * 1.5, 0), (rr * 1.6, .008), (rr * 1.1, .010)], "keramik" if False else "gloss", (.20, .12, .07), 20, T(c))
    dreh(g, [(rr, .008), (rr, h), (rr * .86, h + .003), (rr * .3, h - .008), (0, h - .009)], "satin", (.58, .50, .38), 18, T(c))
    ort(f"kerze{len([k for k in anker if k.startswith('kerze')])}", c + V((0, 0, h)), (0, 1, 0))
licht("warm", "POINT", TM + V((0, 0, .62)), 9, (1.0, .52, .18), (.05,))
# Liegeecke unter dem Westfenster
kiste(g, (3.05, U + 2.6, .17), (1.7, 3.6, .34), "holz", (.26, .13, .055), .02)
kissen(g, (3.05, U + 2.6, .42), (1.66, 3.56, .20), "stoff", (.50, .44, .34))
for i in range(9):
    f = FARBEN[i % 6]
    S = T((2.45 + rng.uniform(-.1, .25), U + 1.05 + i * .39, .66 + rng.uniform(0, .05))) @ R(rng.uniform(-.25, .25), 4, "X") @ R(-1.05 + rng.uniform(-.2, .2), 4, "Y") @ dreh_z(rng.uniform(-.2, .2))
    kissen(g, (0, 0, 0), (.44, .44, .15), "stoff", f, S)
kiste(g, (3.2, U + 1.3, .535), (1.3, .75, .035), "stoff", (.44, .15, .06), .015)
# Salzlampen und Laternen
for x, y, s in ((4.35, U + .55, 1.0), (11.55, O - .6, 1.25), (X0 + .4, O - .55, .85), (11.5, U + 5.3, .8)):
    M = T((x, y, 0))
    zyl(g, (0, 0, 0), .11 * s, .025, "holz", (.20, .10, .05), 18, M)
    pr = [(.0, .025), (.105, .03), (.12, .08), (.105, .16), (.085, .23), (.05, .29), (.0, .31)]
    vs, ns, fs = [], [], []
    se = 9
    for i, (rr, h) in enumerate(pr):
        for k in range(se):
            a = k * 2 * math.pi / se
            z = 1 + .16 * math.sin(k * 2.7 + i * 1.9)
            vs.append(M @ V((math.cos(a) * rr * z * s, math.sin(a) * rr * z * s, h * s)))
            ns.append(V((math.cos(a), math.sin(a), .3)).normalized())
    for i in range(len(pr) - 1):
        for k in range(se):
            fs.append((i * se + k, i * se + (k + 1) % se, (i + 1) * se + (k + 1) % se, (i + 1) * se + k))
    medi.w.netz(vs, ns, fs, "licht_salz", (1, 1, 1))
    licht("warm", "POINT", (x + (.25 if x < 7 else -.25), y, .35 * s + .1), 11 * s, (1.0, .42, .16), (.12,))
# Zengarten vor dem Südfenster
ZX, ZY = 7.6, U + 1.0
for a, b, c, d in ((0, -.50, 2.0, .06), (0, .50, 2.0, .06), (-.97, 0, .06, .94), (.97, 0, .06, .94)):
    kiste(g, (ZX + a, ZY + b, .09), (c, d, .18), "holz", (.20, .10, .045), .008)
nx, ny = 60, 28
vs, ns, fs = [], [], []
steine = [(-.50, .10, .20), (.42, -.12, .15), (.62, .16, .09)]
for j in range(ny + 1):
    for i in range(nx + 1):
        a, b = -.94 + 1.88 * i / nx, -.47 + .94 * j / ny
        d = min(math.hypot(a - s[0], b - s[1]) - s[2] for s in steine)
        z = .115 + (.010 * math.cos(d * 60) if d < .20 else .008 * math.cos(b * 62))
        vs.append(V((ZX + a, ZY + b, z)))
        ns.append(V((0, 0, 1)))
for j in range(ny):
    for i in range(nx):
        c = j * (nx + 1) + i
        fs.append((c, c + 1, c + nx + 2, c + nx + 1))
g.netz(vs, ns, fs, "beton", (.62, .55, .44))
for a, b, s in steine:
    kugel(g, (0, 0, 0), s * .86, "beton", (.17, .17, .175), 18, 12, T((ZX + a, ZY + b, .12)) @ dreh_z(a * 5) @ Matrix.Diagonal((1.05, .8, .75, 1)))
ort("zengarten", (ZX, ZY, .13), (0, 1, 0))
# Bambus und Brunnen in der Ecke
for i in range(9):
    x, y = X1 - .30 - rng.uniform(0, .75), U + .30 + rng.uniform(0, .55)
    h = rng.uniform(2.3, 3.1)
    lean = V((rng.uniform(-.12, .12), rng.uniform(-.05, .12), 0))
    P = [V((x, y, 0)) + lean * t + V((0, 0, h * t)) for t in [k / 7 for k in range(8)]]
    rohr(g, P, .021, "satin", (.16, .24, .06), 8)
    for q in P[1:-1]:
        zyl(g, q - V((0, 0, .008)), .0255, .014, "satin", (.24, .30, .11), 10)
BR = V((10.75, U + .62, 0))
dreh(g, [(0, 0), (.24, 0), (.30, .08), (.31, .26), (.29, .30), (.25, .30), (.22, .22), (0, .20)], "beton", (.20, .195, .185), 32, T(BR))
dreh(g, [(.245, .262), (0, .262)], "wasser", (.03, .06, .07), 32, T(BR))
rohr(g, [BR + V((.62, .10, 0)), BR + V((.62, .10, .72))], .028, "satin", (.30, .26, .10), 10)
rohr(g, [BR + V((.72, .11, .64)), BR + V((.10, .01, .46))], .020, "satin", (.33, .29, .12), 10)
ort("brunnen", BR + V((.10, .01, .45)), (-1, 0, 0))
# Gong
GX, GY = 11.4, U + 4.95
for s in (-1, 1):
    rohr(g, [(GX, GY + s * .42 - .15, 0), (GX, GY + s * .42 - .15, 1.35)], .024, "holz", (.22, .08, .04), 10)
    kiste(g, (GX, GY + s * .42 - .15, .025), (.42, .06, .05), "holz", (.22, .08, .04), .01)
rohr(g, [(GX, GY - .66, 1.32), (GX, GY + .36, 1.32)], .028, "holz", (.22, .08, .04), 10)
ort("gong", (GX, GY - .15, .80), (-1, 0, 0))
# Hängesessel
HS = V((4.0, O - 1.7, 0))
for k in range(12):
    a = k * math.pi / 12
    P = []
    for i in range(15):
        t = i / 14 * math.pi
        P.append(HS + V((math.sin(t) * .50 * math.cos(a), math.sin(t) * .50 * math.sin(a), 1.02 + .62 * math.cos(t))))
    if k not in (2, 3, 4):
        rohr(g, P, .010, "holz", (.42, .28, .14), 5, False)
for z, rr in ((.62, .36), (.80, .46), (1.02, .50), (1.24, .46), (1.42, .36)):
    A = [math.radians(d) for d in range(-60 + 90 + 38, 360 + 90 - 38 - 60 + 1, 10)]
    rohr(g, [HS + V((math.cos(a + .9) * rr, math.sin(a + .9) * rr, z)) for a in A], .009, "holz", (.42, .28, .14), 5, False)
kissen(g, HS + V((0, 0, .60)), (.66, .66, .16), "stoff", (.52, .46, .36))
rohr(g, [HS + V((0, 0, 1.64)), HS + V((0, 0, H - .1))], .010, "stahl", DUNKEL, 6)
# Regal mit Projektor, Büchern, Klangkram
SX, SY = LX, U + .55
kiste(g, (SX, SY, .36), (1.9, .40, .05), "holz", (.24, .12, .05), .008)
for s in (-1, 0, 1):
    kiste(g, (SX + s * .90, SY, .17), (.05, .38, .34), "holz", (.24, .12, .05), .006)
for i in range(10):
    h = rng.uniform(.018, .034)
    kiste(g, (SX - .62 + rng.uniform(-.02, .02), SY, .385 + .03 * i * .9 + h / 2), (.26, .19, h), "satin", BUNT[i % 8], .003, None) if i < 4 else kiste(g, (SX + .25 + i * .045, SY, .10 + .115), (.034, .20, rng.uniform(.20, .26)), "satin", BUNT[i % 8], .003)
P_ = V((SX, SY, .385))
kiste(g, P_ + V((0, 0, .075)), (.30, .22, .12), "gloss", (.55, .54, .52), .02)
zyl(g, (0, 0, 0), .042, .03, "chrom", (.4, .4, .42), 20, T(P_ + V((.06, .11, .080))) @ R(-math.pi / 2, 4, "X"))
zyl(medi.w, (0, 0, 0), .030, .034, "licht_warm", (1, 1, 1), 18, T(P_ + V((.06, .11, .080))) @ R(-math.pi / 2, 4, "X"))
ort("projektor", P_ + V((.06, .15, .080)), (0, 1, 0))
# Perlenvorhang in der Tür zum Empfang
for i in range(13):
    x = 6.66 + i * .09
    rohr(g, [(x, O + .05, 2.27), (x, O + .05, .35)], .0022, "stoff", (.30, .22, .12), 3, False)
    for k in range(11):
        kugel(g, (x, O + .05, .42 + k * .175 + (i % 2) * .08), .016 + .006 * ((i + k) % 3 == 0), "satin", FARBEN[(i + k) % 6], 7, 4)
# Töpfe für Pflanzen, Traumfänger, Wandrad
for n_, x, y, h, f in (("a", 2.5, O - .5, .26, (.36, .13, .06)), ("b", 5.0, U + .5, .22, (.50, .46, .40)), ("c", 11.45, O - 3.3, .25, (.10, .20, .20)), ("d", 6.1, U + .45, .20, (.36, .13, .06))):
    topf(g, (x, y, 0), h, h * 1.6, f, "beton")
ort("traumfaenger", (6.1, U + .42, 1.95), (0, 1, 0))
rohr(g, [(6.1, U + .42, 2.62), (6.1, U + .42, H - .12)], .003, "stoff", SAND, 4, False)
WX, WY = X1 - .03, U + 9.2
rohr(g, [V((WX, WY + math.cos(a) * .34, 1.9 + math.sin(a) * .34)) for a in [i * math.pi / 24 for i in range(49)]], .022, "holz", (.26, .13, .055), 8, False)
for a in (math.pi / 2, -math.pi / 2, -math.pi / 4, -3 * math.pi / 4):
    rohr(g, [(WX, WY, 1.9), (WX, WY + math.cos(a) * .34, 1.9 + math.sin(a) * .34)], .018, "holz", (.26, .13, .055), 8)
schalter(medi, "medi", (X1 - 5.75, O - .008, 1.15), (0, -1, 0))

# ================================================================== Gaming-Kammer: eng, früher ein Putzraum
KX0, KX1, KU, KO, KH = 9.6, 12.5, Y0 + 1.55, Y0 + 3.95, 2.55
kam = Zimmer("kammer", (KX0, KU), (KX1, KO), 1024)
g = kam.g
boden(kam, "gummi", (.045, .045, .05))
decke(kam, (.10, .10, .105), "beton", h=KH)
DW = (.040, .036, .055)
wand(g, (KX0, KO), (KX0, KU), "matt", DW, [(.80, 1.60, 0, 2.1)], z1=KH)
wand(g, (KX0, KU), (KX1, KU), "beton", (.13, .13, .14), z1=KH)
wand(g, (KX1, KU), (KX1, KO), "matt", DW, z1=KH)
wand(g, (KX1, KO), (KX0, KO), "beton", (.13, .13, .14), z1=KH)
# Lichtband rundum unter der Decke und hinter dem Schirm
for a, b in (((KX0 + .04, KU + .04), (KX1 - .04, KU + .04)), ((KX0 + .04, KO - .04), (KX1 - .04, KO - .04))):
    kiste(kam.a, ((a[0] + b[0]) / 2, a[1], KH - .10), (b[0] - a[0], .014, .020), "licht_akzent", (1, 1, 1))
    licht("akzent", "AREA", ((a[0] + b[0]) / 2, a[1] + (.03 if a[1] < KU + 1 else -.03), KH - .10), 13, groesse=(b[0] - a[0], .03), ziel=((a[0] + b[0]) / 2, (KU + KO) / 2, KH + .4))
kiste(kam.a, (KX1 - .04, (KU + KO) / 2, KH - .10), (.014, KO - KU - .1, .020), "licht_akzent", (1, 1, 1))
KM = (KU + KO) / 2
schirmrahmen(kam, "tv_kammer", (KX1 - .09, KM, 1.12), (-1, 0, 0), 1.42)
kiste(kam.a, (KX1 - .035, KM, 1.12), (.012, 1.30, .012), "licht_akzent", (1, 1, 1))
kiste(kam.a, (KX1 - .035, KM, .76), (.012, 1.30, .012), "licht_akzent", (1, 1, 1))
kiste(kam.a, (KX1 - .035, KM, 1.48), (.012, 1.30, .012), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (KX1 - .07, KM, 1.12), 20, groesse=(.8, 1.4), ziel=(KX1, KM, 1.12))
# Schaumstoff an der Wand
for i in range(5):
    for k in range(3):
        kissen(g, (KX0 + .62 + i * .36 + 0, KU + .03, 1.42 + k * .33), (.31, .055, .29), "stoff", (.05, .05, .055) if (i + k) % 2 else (.16, .035, .06), None, .025)
bild(kam, "plakat2", (KX0 + .85, KO, 1.72), .52, (0, -1, 0), ("satin", LACK))
bild(kam, "plakat5", (KX0 + 1.55, KO, 1.72), .52, (0, -1, 0), ("satin", LACK))
# Teppich, Sitzsack, niedriger Tisch
stoff(kam, 2, [(KX0 + .75, KU + .35, .010), (KX1 - .35, KU + .35, .010), (KX1 - .35, KO - .35, .010), (KX0 + .75, KO - .35, .010)], (0, 0, 1), (0, 0, 1, .7))
SM = V((KX0 + 1.0, KM + .02, 0))
vs, ns, fs = [], [], []
pr = [(0, .0), (.40, .0), (.49, .08), (.50, .18), (.44, .30), (.30, .37), (.0, .36)]
se = 26
for i, (rr, h) in enumerate(pr):
    for k in range(se):
        a = k * 2 * math.pi / se
        c, s = math.cos(a), math.sin(a)
        lehne = max(0, -c) ** 1.6                              # hinten höher
        falte = 1 + .035 * math.sin(a * 7 + i * 1.3) + .02 * math.sin(a * 13 + i)
        z = h * (1 + 1.15 * lehne * min(1, h / .2)) * (1 - .25 * max(0, c) * (h > .25))
        vs.append(SM + V((c * rr * falte * (1 + .12 * lehne) - .10 * lehne * (h > .2), s * rr * falte, z)))
        ns.append(V((c * (1 if h < .3 else .4), s * (1 if h < .3 else .4), .2 + h * 2)).normalized())
for i in range(len(pr) - 1):
    for k in range(se):
        fs.append((i * se + k, i * se + (k + 1) % se, (i + 1) * se + (k + 1) % se, (i + 1) * se + k))
g.netz(vs, ns, fs, "stoff", (.20, .055, .035))
TI = V((KX1 - .82, KM, 0))
kiste(g, TI + V((0, 0, .235)), (.42, 1.10, .035), "tischholz", NUSS, .008)
for s in (-1, 1):
    kiste(g, TI + V((0, s * .48, .11)), (.36, .035, .22), "stahl", DUNKEL, .004)
kiste(kam.a, TI + V((-.212, 0, .235)), (.004, 1.06, .008), "licht_akzent", (1, 1, 1))
kiste(g, TI + V((-.02, .10, .262)), (.15, .40, .020), "satin", (.03, .03, .034), .006)
for r_ in range(4):
    for c_ in range(13):
        kiste(g, TI + V((-.068 + r_ * .032, -.075 + c_ * .0285, .276)), (.026, .024, .010), "satin", (.055, .055, .062) if (r_ * c_) % 5 else (.30, .09, .03), .002)
kiste(g, TI + V((-.01, -.30, .254)), (.30, .30, .003), "stoff", (.02, .02, .023))
kissen(g, TI + V((-.02, -.30, .272)), (.105, .062, .036), "satin", (.05, .05, .055), None, .016)
# Kleiner PC in der Ecke: Glasseite, drei Lüfter
PC = V((KX1 - .24, KO - .34, .0))
kiste(g, PC + V((0, 0, .16)), (.34, .18, .32), "satin", (.62, .61, .60), .012)
kiste(g, PC + V((-.004, -.0915, .165)), (.30, .004, .26), "gloss", (.012, .012, .016))
for i, (dx, dz) in enumerate(((-.085, .235), (.055, .235), (-.085, .095))):
    M = T(PC + V((dx, -.096, dz))) @ R(math.pi / 2, 4, "X")
    rohr(kam.a, [M @ V((math.cos(a) * .052, math.sin(a) * .052, 0)) for a in [q * math.pi / 14 for q in range(29)]], .0045, "licht_akzent", (1, 1, 1), 5, False)
    for b_ in range(7):
        a = b_ * 2 * math.pi / 7
        kiste(g, (.026, 0, 0), (.040, .014, .003), "satin", (.10, .10, .11), .001, M @ R(a, 4, "Z"))
kiste(kam.a, PC + V((.055, -.096, .095)), (.10, .003, .012), "licht_akzent", (1, 1, 1))
licht("akzent", "POINT", PC + V((0, -.25, .20)), 4, groesse=(.06,))
rohr(g, [PC + V((.13, 0, .30)), PC + V((.15, -.10, .55)), V((KX1 - .06, KO - .62, .80))], .006, "gummi", (.02, .02, .02), 5, False)
# Regal darüber mit Schachteln, Konsole, Helm
for z in (1.02, 1.42, 1.82):
    kiste(g, (KX1 - .55, KO - .15, z), (.98, .27, .022), "holz", EICHE, .003)
    kiste(kam.a, (KX1 - .55, KO - .284, z - .014), (.96, .005, .005), "licht_akzent", (1, 1, 1))
rk = random.Random(9)
for z in (1.031, 1.431, 1.831):
    x = KX1 - 1.0
    while x < KX1 - .14:
        b_, h = rk.uniform(.018, .034), rk.uniform(.17, .235)
        if rk.random() < .15:
            x += .06
            continue
        kiste(g, (x + b_ / 2, KO - .13, z + h / 2), (b_ * .93, .14, h), "satin", rk.choice(BUNT + [(.06, .20, .32), (.30, .06, .22)]), .001)
        x += b_
# Vom Putzraum übrig: Besen, Eimer, Kartons
rohr(g, [(KX0 + .16, KU + .16, .22), (KX0 + .10, KU + .08, 1.55)], .012, "holz", (.42, .28, .14), 8)
kiste(g, (KX0 + .17, KU + .17, .12), (.09, .30, .16), "stoff", (.35, .28, .14), .02)
dreh(g, [(0, 0), (.105, 0), (.14, .24), (.146, .245), (.132, .245), (.10, .02), (0, .02)], "satin", (.05, .16, .30), 24, T((KX0 + .42, KU + .20, 0)))
for i, (a, h) in enumerate(((.02, .30), (-.12, .26), (.09, .22))):
    kiste(g, (0, 0, h / 2), (.40 - .04 * i, .32 - .03 * i, h), "matt", (.33, .23, .13), .004, T((KX0 + .26, KO - .23, sum((.30, .26, .22)[:i]))) @ dreh_z(a))
    kiste(g, (0, 0, h + .0005), (.40 - .04 * i, .05, .001), "satin", (.45, .36, .22), 0, T((KX0 + .26, KO - .23, sum((.30, .26, .22)[:i]))) @ dreh_z(a))
zyl(g, (KX0 + 1.2, KM, KH - .06), .10, .06, "satin", (.08, .08, .085), 22)
zyl(kam.w, (KX0 + 1.2, KM, KH - .064), .086, .006, "licht_warm", (1, 1, 1), 22)
licht("warm", "AREA", (KX0 + 1.2, KM, KH - .08), 11, WW, (.16, .16), (KX0 + 1.2, KM, 0))
ort("kammer_platz", (KX0 + 1.02, KM, 0), (1, 0, 0))
ort("kammer_tisch", TI + V((0, 0, .253)), (-1, 0, 0))
schalter(kam, "kammer", (KX0 + .007, KO - .42, 1.15), (1, 0, 0))

# ================================================================== Testraum: Hier laufen die Spiele der Agents, der Schirm steckt in einem Container
for n_, q_ in (("fluegel.py", ("sofa", "pflanze_gross", "kasten_pflanzen")), ("dinge.py", ("schrift",))):
    t_ = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), n_)).read()
    for f_ in q_:
        i_ = t_.index(f"def {f_}(")
        exec(t_[i_:t_.index("\n\n\n", i_)])
TX0, TX1, TU, TO = 5.0, 12.5, Y0 + 4.06, Y0 + 13.0
test = Zimmer("test", (TX0, TU), (TX1, TO), 1536)
g = test.g
boden(test, "estrich", (.070, .072, .078))
decke(test)
wand(g, (9.4, TU), (TX1, TU), "matt", (.05, .055, .065), sockel=DUNKEL)
wand(g, (TX0 + .025, TO), (TX0 + .025, TU), "matt", (.05, .055, .065), sockel=DUNKEL)       # nicht in derselben Ebene wie die Wand des Statistikraums
wand(g, (TX1, TO), (TX0, TO), "beton", (.20, .20, .205), sockel=DUNKEL)
fensterwand(test, (TX1, TU), (TX1, TO), 2.2)
PETROL, INNEN = (.016, .082, .125), (.042, .046, .052)
CX, CB, CT, CH = 8.72, 5.6, 2.44, 2.62
CV = TO - .12 - CT                                          # Vorderkante, offen zum Raum


def wellblech(a, b, z0, z1, farbe, innen):
    """Trapezblech zwischen zwei Punkten, von beiden Seiten; links liegt außen."""
    a, b = V((*a, 0)), V((*b, 0))
    L = (b - a).length
    d = (b - a) / L
    n = V((-d.y, d.x, 0))
    w = L / max(1, round(L / .28))
    ps = [(0, 0)]
    x = 0.0
    while x < L - 1e-4:
        ps += [(x + w * .32, 0), (x + w * .46, .034), (x + w * .82, .034), (x + w * .96, 0)]
        x += w
    ps.append((L, 0))
    for (x0, t0), (x1, t1) in zip(ps, ps[1:]):
        if x1 - x0 < 1e-5:
            continue
        p0, p1 = a + d * x0 + n * t0, a + d * x1 + n * t1
        e_ = [p0 + V((0, 0, z0)), p1 + V((0, 0, z0)), p1 + V((0, 0, z1)), p0 + V((0, 0, z1))]
        flaeche(g, e_[::-1], "satin", farbe)
        flaeche(g, [q - n * .003 for q in e_], "satin", innen)


xl, xr, yh = CX - CB / 2, CX + CB / 2, TO - .12
wellblech((xl, CV), (xl, yh), .12, CH - .05, PETROL, INNEN)      # links
wellblech((xr, yh), (xr, CV), .12, CH - .05, PETROL, INNEN)      # rechts
flaeche(g, [(xl, yh - .02, .1), (xr, yh - .02, .1), (xr, yh - .02, CH - .08), (xl, yh - .02, CH - .08)], "satin", INNEN)
kiste(g, (CX, (CV + yh) / 2, .07), (CB, CT, .10), "tischholz", (.12, .070, .040), .004)
kiste(g, (CX, (CV + yh) / 2, CH - .05), (CB, CT, .07), "satin", PETROL, .006)
for x in (xl, xr):
    for y in (CV + .06, yh - .06):
        kiste(g, (x, y, CH / 2), (.13, .13, CH), "satin", PETROL, .008)
        for z in (.07, CH - .07):
            kiste(g, (x, y, z), (.17, .17, .14), "stahl", (.10, .10, .105), .010)
            zyl(g, (0, 0, 0), .030, .004, "matt", (.004, .004, .004), 14, T((x, y - .087, z)) @ R(math.pi / 2, 4, "X"))
kiste(g, (CX, CV + .05, CH - .10), (CB, .11, .20), "satin", PETROL, .008)
kiste(g, (CX, CV + .05, .06), (CB, .11, .13), "stahl", (.09, .09, .095), .006)
schrift(g, "TESTRAUM 43", T((CX, CV - .008, CH - .098)) @ R(math.pi / 2, 4, "X"), .155, "satin", (.70, .68, .64))
# Türflügel, weit offen, mit Riegelstangen
for s, x in ((1, xl), (-1, xr)):
    M = T((x - s * .03, CV - .02, 0)) @ dreh_z(math.radians(-122) if s > 0 else math.radians(-58))
    kiste(g, (.62, 0, CH / 2), (1.20, .05, CH - .22), "satin", PETROL, .006, M)
    for z in (.62, 1.31, 2.0):
        kiste(g, (.62, 0, z), (1.06, .066, .44), "satin", tuple(c * .82 for c in PETROL), .012, M)
    for u in (.32, .92):
        for t in (-.055, .055):
            rohr(g, [M @ V((u, t, .10)), M @ V((u, t, CH - .10))], .014, "stahl", (.42, .43, .44), 8)
        for z in (.35, 1.05, 2.25):
            kiste(g, (u, 0, z), (.07, .15, .05), "stahl", (.30, .31, .32), .004, M)
    kiste(g, (.45, s * .075, 1.12), (.34, .016, .035), "stahl", (.42, .43, .44), .004, M)
    schrift(g, "01" if s > 0 else "02", M @ T((.62, s * .038, 1.66)) @ R(math.pi / 2, 4, "X") @ (R(math.pi, 4, "Y") if s > 0 else Matrix()), .30, "satin", (.70, .68, .64))
# Schirm und Licht im Container
schirmrahmen(test, "test1", (CX, yh - .13, 1.37), (0, -1, 0), 3.9, False)
kiste(test.a, (CX, yh - .035, 2.50), (4.6, .02, .02), "licht_akzent", (1, 1, 1))
kiste(test.a, (CX, yh - .035, .24), (4.6, .02, .02), "licht_akzent", (1, 1, 1))
for s in (-1, 1):
    kiste(test.a, (CX + s * 2.18, yh - .035, 1.37), (.02, .02, 2.2), "licht_akzent", (1, 1, 1))
    licht("akzent", "AREA", (CX + s * 2.16, yh - .08, 1.37), 22, groesse=(.05, 2.1), ziel=(CX + s * 2.8, yh - .4, 1.37))
licht("akzent", "AREA", (CX, yh - .08, 2.48), 26, groesse=(4.4, .05), ziel=(CX, yh - .5, CH))
licht("akzent", "AREA", (CX, yh - .08, .26), 18, groesse=(4.4, .05), ziel=(CX, yh - .5, 0))
kiste(test.w, (CX, CV + .30, CH - .092), (4.8, .035, .012), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (CX, CV + .30, CH - .11), 42, WW, (4.7, .05), (CX, CV + .1, 0))
# Warnstreifen vor der Schwelle
n = 34
for i in range(n):
    x0, b_ = CX - CB / 2 + .1 + i * (CB - .2) / n, (CB - .2) / n
    flaeche(g, [(x0, CV - .34, .003), (x0 + b_, CV - .34, .003), (x0 + b_ + .10, CV - .16, .003), (x0 + .10, CV - .16, .003)], "satin", (.62, .36, .03) if i % 2 == 0 else (.018, .018, .02))
# Sofa mit Tisch, Blick in den Container
SY = CV - 2.05
sofa(g, T((CX, SY, 0)) @ dreh_z(math.pi / 2), 2.45, (.24, .085, .030))
for s, f in ((-1, (.03, .14, .16)), (1, (.40, .30, .16))):
    kissen(g, (CX + s * .92, SY - .13, .56), (.36, .13, .34), "stoff", f, None, .06)
kiste(g, (CX, SY + .92, .33), (1.15, .46, .035), "tischholz", NUSS, .008)
for a in (-1, 1):
    kiste(g, (CX + a * .50, SY + .92, .16), (.04, .40, .32), "stahl", DUNKEL, .004)


def gamepad(M, f):
    kissen(g, (0, 0, .018), (.105, .062, .032), "satin", f, M, .014)
    for s in (-1, 1):
        kissen(g, (s * .055, -.028, .014), (.040, .075, .030), "satin", f, M @ T((s * .055, 0, 0)) @ R(s * .32, 4, "Z") @ T((-s * .055, 0, 0)), .013)
        zyl(g, (s * .024, -.014, .034), .010, .010, "gummi", (.02, .02, .022), 12, M)
    for i in range(4):
        a = i * math.pi / 2
        zyl(g, (.046 + math.cos(a) * .011, .014 + math.sin(a) * .011, .033), .0045, .005, "satin", [(.30, .05, .04), (.05, .22, .08), (.04, .10, .30), (.38, .26, .04)][i], 8, M)
    kiste(g, (-.046, .014, .034), (.026, .008, .005), "satin", (.03, .03, .032), .001, M)
    kiste(g, (-.046, .014, .034), (.008, .026, .005), "satin", (.03, .03, .032), .001, M)


gamepad(T((CX - .28, SY + .95, .348)) @ dreh_z(.3), (.055, .058, .065))
gamepad(T((CX + .24, SY + .88, .348)) @ dreh_z(-.5), (.45, .44, .42))
# Werkbank im Westen: Protokollschirm, Lochwand mit Controllern
WY = Y0 + 7.1
kiste(g, (TX0 + .36, WY, .87), (.70, 2.9, .045), "tischholz", EICHE, .006)
for y in (-1.36, 1.36):
    kiste(g, (TX0 + .36, WY + y, .425), (.62, .06, .85), "stahl", DUNKEL, .006)
kiste(g, (TX0 + .30, WY + .95, .43), (.52, .62, .82), "gloss", (.09, .10, .115), .008)
for z in (.20, .46, .70):
    kiste(g, (TX0 + .564, WY + .95, z), (.010, .56, .20), "satin", (.24, .085, .030), .004)
    kiste(g, (TX0 + .578, WY + .95, z + .055), (.014, .18, .014), "chrom", (.5, .5, .52), .002)
kiste(test.a, (TX0 + .705, WY, .845), (.006, 2.8, .008), "licht_akzent", (1, 1, 1))
schirmrahmen(test, "test2", (TX0 + .11, WY - .42, 1.56), (1, 0, 0), 1.55)
kiste(g, (TX0 + .40, WY - .42, .901), (.15, .42, .016), "satin", (.035, .036, .040), .004)
for r_ in range(5):
    for c_ in range(14):
        kiste(g, (TX0 + .345 + r_ * .028, WY - .60 + c_ * .0275, .912), (.023, .023, .008), "satin", (.075, .078, .085) if (r_ + c_) % 6 else (.30, .10, .03), .002)
kugel(g, (TX0 + .40, WY - .82, .905), .032, "satin", (.05, .05, .055), 14, 8, None, .6)
LY = WY + 1.12
kiste(g, (TX0 + .042, LY, 1.66), (.022, 1.10, .98), "satin", (.17, .175, .185), .004)
for i in range(13):
    for k in range(11):
        kiste(g, (TX0 + .0535, LY - .48 + i * .08, 1.26 + k * .08), (.001, .012, .012), "matt", (.01, .01, .011))
for i, (y, z, f) in enumerate(((-.34, 1.92, (.05, .052, .058)), (0, 1.92, (.46, .45, .43)), (.34, 1.92, (.03, .13, .15)), (-.34, 1.60, (.34, .10, .03)), (0, 1.60, (.05, .052, .058)), (.34, 1.60, (.30, .24, .10)))):
    gamepad(T((TX0 + .084, LY + y, z)) @ R(math.pi / 2, 4, "Z") @ R(math.pi / 2, 4, "X") @ T((0, 0, -.004)), f)
    rohr(g, [(TX0 + .05, LY + y, z - .035), (TX0 + .12, LY + y, z - .035)], .005, "stahl", (.4, .4, .42), 6)
for i, y in enumerate((-.42, -.30, -.18)):                    # Schraubendreher und Zange
    rohr(g, [(TX0 + .067, LY + y, 1.22), (TX0 + .067, LY + y, 1.34)], .004, "stahl", (.45, .45, .47), 6)
    zyl(g, (TX0 + .067, LY + y, 1.34), .012, .075, "satin", [(.40, .05, .03), (.45, .30, .04), (.05, .16, .30)][i], 10)
rohr(g, [(TX0 + .072, LY + .10, 1.36), (TX0 + .072, LY + .16, 1.42), (TX0 + .072, LY + .28, 1.42), (TX0 + .072, LY + .34, 1.36), (TX0 + .072, LY + .34, 1.27)], .009, "gummi", (.03, .03, .032), 8)
# Pult mit dem Startknopf, Ampel am Container
BX, BY = CX + 1.95, SY + .18
dreh(g, [(0, 0), (.20, 0), (.20, .03), (.09, .07), (.075, .70), (.15, .78), (.155, .82), (.12, .825), (0, .825)], "satin", (.045, .048, .055), 32, T((BX, BY, 0)))
rohr(test.a, [(BX + math.cos(a) * .157, BY + math.sin(a) * .157, .80) for a in [i * math.pi / 16 for i in range(33)]], .004, "licht_akzent", (1, 1, 1), 6, False)
ort("buzzer", (BX, BY, .825), (0, -1, 0))
AX, AY = xr - .42, CV - .42
zyl(g, (AX, AY, 0), .16, .03, "stahl", DUNKEL, 24, None, .006)
rohr(g, [(AX, AY, .02), (AX, AY, 1.50)], .022, "stahl", DUNKEL, 10)
kiste(g, (AX, AY, 1.76), (.19, .13, .56), "satin", (.035, .037, .042), .016)
for z in (1.93, 1.76, 1.59):
    M = T((AX, AY - .066, z)) @ R(math.pi / 2, 4, "X")
    for i in range(9):                                      # Blende über jeder Lampe
        a0, a1 = math.pi * i / 9, math.pi * (i + 1) / 9
        e_ = [M @ V((math.cos(a) * .070, math.sin(a) * .070, t)) for a, t in ((a0, 0), (a1, 0), (a1, .055 * math.sin(a1) + .02), (a0, .055 * math.sin(a0) + .02))]
        flaeche(g, e_, "satin", (.03, .032, .036))
        flaeche(g, e_[::-1], "satin", (.02, .021, .024))
ort("ampel", (AX, AY - .066, 1.76), (0, -1, 0))
# Kisten in den Ecken neben dem Container
for x, y, z, b_, t_, h_, w_, t in ((TX0 + .44, TO - .48, 0, .72, .72, .62, .05, "PROTOTYP"), (TX0 + .42, TO - .46, .62, .56, .56, .46, -.12, "V 0.9"), (TX1 - .50, TO - .52, 0, .66, .62, .56, -.06, "FERTIG")):
    M = T((x, y, z)) @ dreh_z(w_)
    kiste(g, (0, 0, h_ / 2), (b_ - .03, t_ - .03, h_ - .02), "holz", (.36, .235, .125), .003, M)
    for u in (-1, 1):
        for q_ in (-1, 1):
            kiste(g, (u * (b_ / 2 - .035), q_ * (t_ / 2 - .012), h_ / 2), (.07, .024, h_), "holz", (.30, .19, .10), .003, M)
        kiste(g, (0, -t_ / 2 + .012, h_ / 2 + u * (h_ / 2 - .035)), (b_, .024, .07), "holz", (.30, .19, .10), .003, M)
    schrift(g, t, M @ T((0, -t_ / 2 + .012, h_ / 2)) @ R(math.pi / 2, 4, "X"), .085, "satin", (.02, .02, .022))
# Grün: Kasten am Fenster, Ficus neben der Tür, Ranken vom Containerdach
kasten_pflanzen(test, TX1 - .34, Y0 + 7.3, .40, 2.6, 6)
pflanze_gross(test, TX1 - .62, TU + .62, "ficus", 2.1)
for x, n_, fall in ((xl + .5, 10, .75), (xl + 1.4, 8, .5), (xr - .5, 11, .85)):
    ranke(test.p, (x, CV - .05, CH + .02), n_, fall)
    busch(test.p, (x, CV + .16, CH + .03), .20, 20, .09)
for y in (Y0 + 5.3, Y0 + 8.0):
    linie(test, (5.3, y), (12.1, y), watt=6)
spot(test, CX, SY + .1, 70)
spot(test, TX0 + 1.15, WY - .3, 75, (TX0 + .3, WY, .9))
spot(test, 10.9, Y0 + 5.9, 60)
spot(test, 7.2, Y0 + 5.6, 55)
schalter(test, "test", (TX0 + .032, Y0 + 5.0, 1.15), (1, 0, 0))

# ENDE_MODELL
MITTE = {"foyer": (7.2, Y0, 1.5), "statistik": (-1.0, Y0 + .3, 1.6), "medi": (6.6, U + 4.6, 1.5), "kammer": (KX0 + 1.4, KM, 1.3), "test": (8.6, Y0 + 7.3, 1.5)}
KASTEN = {r.name: (r.von, r.bis) for r in zimmer}
if MODUS == "anker":
    json.dump(anker, open(os.path.join(ASSETS, "anbau.json"), "w"), indent=0)
    sys.exit(0)
ob = bauen([x for r in zimmer for x in r.gruppen()])
print({r.name: sum(len(ob[x.name].data.polygons) for x in r.gruppen()) for r in zimmer})
if MODUS == "roh":
    for r in zimmer:
        bpy.ops.object.select_all(action="DESELECT")
        for x in r.gruppen():
            ob[x.name].select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(AUS, f"raum_{r.name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                                  export_all_vertex_colors=False, export_animations=False, export_image_format="NONE")
    sys.exit(0)
bg, env = welt(STADT)
sc.cycles.use_denoising = True
sc.cycles.sample_clamp_indirect = 3
sc.cycles.max_bounces, sc.cycles.diffuse_bounces = 6, 4
sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False
if MODUS == "vorschau":
    schalten(bg, True, True, True, (1.0, .33, .07))
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = .6
    sc.render.resolution_x, sc.render.resolution_y = 960, 540
    sc.cycles.samples = int(36 * TEMPO)
    sc.render.image_settings.file_format = "JPEG"
    for i, (p, z, w) in enumerate([((3.8, Y0 + 3.2, 1.7), (-6, Y0 - 1.6, 1.2), 85), ((-6.8, Y0 + 3.8, 1.8), (3.5, Y0 - 3.2, 1.0), 90), ((8.6, Y0 - 3.2, 1.65), (5.6, Y0 + 2.2, 1.4), 85),
                                   ((7.2, O - .5, 1.65), (5.6, U + 1.5, 1.0), 95), ((2.6, U + 7.6, 1.7), (11.0, U + 3.4, 1.1), 90), ((6.6, U + 2.4, 1.3), (8.8, O, 1.7), 90), ((KX0 + .25, KU + .5, 1.5), (KX1, KO - .5, .7), 100), ((KX1 - .3, KO - .4, 1.7), (KX0 + .5, KU + .3, .5), 100),
                                   ((7.6, Y0 + 4.5, 1.7), (8.8, Y0 + 12.5, 1.2), 95), ((11.6, Y0 + 9.6, 1.8), (5.2, Y0 + 6.4, 1.0), 90), ((8.72, Y0 + 8.2, 1.3), (8.72, Y0 + 12.8, 1.35), 90), ((6.0, Y0 - 1.0, 1.65), (7.6, Y0 + 6, 1.3), 90)]):
        if NUR and str(i) not in NUR:
            continue
        kamera(p, z, w)
        sc.render.filepath = os.path.join(AUS, f"an{i}.jpg")
        bpy.ops.render.render(write_still=True)
    sys.exit(0)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "fluegel_backen.py")).read().replace('"fluegel.json"', '"anbau.json"').replace("MITTE = {", "MITTE_ALT = {"))
