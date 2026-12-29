"""Der Flügel hinter dem Chefbüro: Flur, Teamraum, Büroleitung, Fitness, Cafeteria, Toiletten und Deko.

Aufruf:
  python3 fluegel.py vorschau AUS STADT.npy              Kontrollbilder (NUR=0,3 wählt aus)
  python3 fluegel.py backen   AUS STADT.npy ASSETS       Lightmaps, Spiegelbilder, GLB und Anker (NUR=team,wc)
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
random.seed(42)
T, R = Matrix.Translation, Matrix.Rotation


def dreh_z(w):
    return R(w, 4, "Z")


# ================================================================== Möbel
def stuhl(g, S, farbe=FILZ, stoff="stoff"):
    """Bürostuhl, Blick nach +x."""
    for k in range(5):
        a = k * 2 * math.pi / 5
        p = (math.cos(a) * .29, math.sin(a) * .29, .075)
        rohr(g, [S @ V((0, 0, .10)), S @ V(p)], [.022, .014], "satin", (.03, .03, .033), 8)
        kugel(g, (p[0], p[1], .03), .03, "satin", (.02, .02, .022), 10, 6, S)
    zyl(g, (0, 0, .09), .026, .33, "chrom", CHROM, 12, S)
    kissen(g, (0, 0, .46), (.49, .50, .09), stoff, farbe, S, .04)
    B = S @ T((-.24, 0, .52)) @ R(-.14, 4, "Y")
    kissen(g, (0, 0, .30), (.07, .46, .56), stoff, farbe, B, .035)
    kiste(g, (-.045, 0, .10), (.03, .10, .34), "satin", (.03, .03, .033), .008, B)
    for s in (-1, 1):
        rohr(g, [S @ V((-.02, s * .25, .44)), S @ V((-.02, s * .29, .62))], .012, "satin", (.03, .03, .033), 8)
        kiste(g, (.02, s * .29, .635), (.24, .055, .025), "satin", (.03, .03, .033), .01, S)


def hocker(g, S, h=.72, farbe=COGNAC):
    zyl(g, (0, 0, h), .17, .05, "leder", farbe, 28, S, .018)
    for k in range(4):
        a = k * math.pi / 2 + .785
        rohr(g, [S @ V((math.cos(a) * .11, math.sin(a) * .11, h)), S @ V((math.cos(a) * .19, math.sin(a) * .19, 0))], .011, "stahl", DUNKEL, 8)
    rohr(g, [S @ V((math.cos(a) * .168, math.sin(a) * .168, .24)) for a in [i * math.pi / 10 for i in range(21)]], .008, "stahl", DUNKEL, 6, False)


def esstuhl(g, S, farbe):
    kissen(g, (0, 0, .45), (.42, .42, .05), "satin", farbe, S, .022)
    kissen(g, (-.19, 0, .70), (.04, .40, .30), "satin", farbe, S @ T((-.19, 0, .55)) @ R(-.12, 4, "Y") @ T((.19, 0, -.55)), .018)
    for a, b in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        rohr(g, [S @ V((a * .15, b * .15, .43)), S @ V((a * .21, b * .20, 0))], .012, "holz", EICHE, 8)


def rundtisch(g, S, r=.45, h=.74, farbe=NUSS):
    zyl(g, (0, 0, h - .03), r, .03, "holz", farbe, 40, S, .008)
    zyl(g, (0, 0, 0), r * .55, .015, "stahl", DUNKEL, 32, S, .005)
    zyl(g, (0, 0, .01), .03, h - .04, "stahl", DUNKEL, 14, S)


def sofa(g, S, breite=1.9, farbe=(.10, .17, .19)):
    """Blick nach +x."""
    kiste(g, (0, 0, .13), (.80, breite - .1, .10), "holz", NUSS, .01, S)
    for a in (-1, 1):
        for b in (-1, 1):
            zyl(g, (a * .33, b * (breite / 2 - .12), 0), .016, .09, "chrom", MESSING, 8, S)
    n = max(1, round(breite / .85))
    b = (breite - .3) / n
    for i in range(n):
        y = -breite / 2 + .15 + b * (i + .5)
        kissen(g, (.03, y, .29), (.74, b - .01, .20), "stoff", farbe, S, .06)
        kissen(g, (-.32, y, .55), (.18, b - .01, .42), "stoff", farbe, S, .07)
    for s in (-1, 1):
        kissen(g, (0, s * (breite / 2 - .08), .40), (.84, .15, .36), "stoff", farbe, S, .06)


def tastatur(g, S):
    kiste(g, (0, 0, .008), (.13, .43, .014), "satin", (.05, .05, .056), .004, S)
    for r_ in range(5):
        kiste(g, (-.050 + r_ * .025, 0, .017), (.020, .41 if r_ != 4 else .24, .005), "satin", (.022, .022, .026), .002, S)
    kugel(g, (0, .31, .008), .030, "satin", (.03, .03, .034), 12, 8, S, .55)


def rechner(g, a, S):
    kiste(g, (0, 0, .24), (.44, .20, .44), "gloss", LACK, .008, S)
    for z in (.12, .24, .36):
        rohr(a, [S @ V((.224, math.cos(w) * .046, z + math.sin(w) * .046)) for w in [i * math.pi / 10 for i in range(21)]], .0035, "licht_akzent", (1, 1, 1), 5, False)


def pflanze_gross(r, x, y, art, h, topf_r=.24, farbe=WEISS, mat_="gloss", n=None):
    q = topf(r.g, (x, y, 0), topf_r, topf_r * 1.65, farbe, mat_)
    {"palme": lambda: palme(r.p, q, h, n or 9), "ficus": lambda: ficus(r.p, q, h, "geige", n or 70, .22), "monstera": lambda: monstera(r.p, q, h, n or 13),
     "hanf": lambda: bogenhanf(r.p, q, h, n or 14)}[art]()


def kasten_pflanzen(r, x, y, bx, by, n, laengs="y"):
    kiste(r.g, (x, y, .24), (bx, by, .48), "holz", NUSS, .01)
    kiste(r.g, (x, y, .475), (bx - .06, by - .06, .02), "matt", (.025, .017, .012))
    for i in range(n):
        t = (i + .5) / n - .5
        p = (x + (t * bx if laengs == "x" else 0), y + (t * by if laengs == "y" else 0), .47)
        [lambda: farn(r.p, p, .30, 14), lambda: bogenhanf(r.p, p, .7, 10), lambda: busch(r.p, p, .24, 22, .10)][i % 3]()


def regal(r, S, breite=1.8, hoehe=2.0, faecher=4, tief=.32):
    """Offenes Regal an der Wand, Vorderseite +x."""
    g = r.g
    for s in (-1, 1):
        kiste(g, (0, s * (breite / 2 - .015), hoehe / 2), (tief, .03, hoehe), "holz", EICHE, .003, S)
    for i in range(faecher + 1):
        z = .06 + i * (hoehe - .09) / faecher
        kiste(g, (0, 0, z), (tief, breite - .06, .03), "holz", EICHE, .003, S)
        if i < faecher:
            y = -breite / 2 + .10
            while y < breite / 2 - .35:
                if random.random() < .72:
                    for _ in range(random.randint(3, 8)):
                        d, h = random.uniform(.02, .045), random.uniform(.20, .32)
                        if y > breite / 2 - .12:
                            break
                        kiste(g, (-.02, y + d / 2, z + .015 + h / 2), (random.uniform(.16, .22), d * .94, h), "satin", random.choice(BUNT), .003, S)
                        y += d
                    y += random.uniform(.03, .12)
                else:
                    q = topf(g, S @ V((0, y + .10, z + .015)), .065, .10, random.choice([WEISS, (.40, .13, .05)]), "gloss")
                    busch(r.p, q, .10, 12, .05)
                    y += .30


STRICHE = {"L": [[(0, 1), (0, 0), (.55, 0)]], "E": [[(.55, 1), (0, 1), (0, 0), (.55, 0)], [(0, .5), (.45, .5)]], "V": [[(0, 1), (.32, 0), (.64, 1)]],
           "4": [[(.45, 0), (.45, 1), (0, .32), (.62, .32)]], "2": [[(0, .78), (.08, .95), (.28, 1), (.48, .93), (.54, .75), (.46, .55), (0, 0), (.58, 0)]], " ": []}


def neonschrift(r, text, M, h=.30, dick=.013):
    x = 0
    breite = sum(.80 * h if c != " " else .45 * h for c in text) - .2 * h
    for c in text:
        for s in STRICHE[c]:
            rohr(r.a, [M @ V((x - breite / 2 + p[0] * h, p[1] * h, 0)) for p in s], dick, "licht_akzent", (1, 1, 1), 8)
        x += (.80 if c != " " else .45) * h
    return breite


# ================================================================== Flur, Aufzüge, Durchgang
gang = Zimmer("gang", (5, -31), (9.4, 10), 2048)
G_ = gang.g
boden(gang, "estrich", (.055, .058, .066), (5, -31), (9.4, -6))
boden(gang, "estrich", (.055, .058, .066), (5, 6), (9.4, 10))
decke(gang, von=(4.9, -31), bis=(9.5, -6))
decke(gang, von=(4.9, 6), bis=(9.5, 10))
for y0, y1 in ((-6, -6.2), (-15.8, -16.2), (-23.3, -23.7), (-30.5, -31)):
    wand(G_, (5, y0), (5, y1), "matt", PUTZ)
    wand(G_, (9.4, y1), (9.4, y0), "matt", PUTZ)
wand(G_, (7.2, -31), (9.4, -31), "holz", NUSS)
wand(G_, (5, -23.7), (5, -30.5), "holz", NUSS, [(1.6, 2.7, 0, 2.3)], sockel=DUNKEL)
zarge(G_, (4.975, -26.4), (4.975, -25.3), tief=.12)
for n, x, y, s in (("schild_b", 5.03, -9.95, 1), ("schild_a", 9.37, -12.05, -1), ("schild_leiter", 5.03, -18.62, 1), ("schild_fit", 9.37, -18.62, -1),
                   ("schild_archiv", 5.0, -26.75, 1), ("schild_meeting", 9.37, -26.82, -1)):
    bild(gang, n, (x, y, 1.62), .30, (s, 0, 0), ("stahl", DUNKEL))
bild(gang, "plakat4", (5, -24.5, 1.66), .62, (1, 0, 0), ("satin", LACK))
bild(gang, "plakat6", (5, -28.0, 1.66), .62, (1, 0, 0), ("satin", LACK))
bild(gang, "plakat3", (5, -29.2, 1.66), .62, (1, 0, 0), ("satin", LACK))
for y in (-8.4, -11, -13.6, -17.4, -19.8, -22.2, -25.0, -27.4, -29.8):                             # Rahmen aus Licht quer durch den Flur
    linie(gang, (5.1, y), (9.3, y), watt=5)
linie(gang, (7.2, -30.8), (7.2, -6.1), H - .30, 6, True, .06)
rohr(G_, [(5.45, -31, 2.98), (5.45, -6, 2.98)], .10, "metall", (.36, .37, .38), 14)
rohr(G_, [(5.72, -31, 3.05), (5.72, -6, 3.05)], .04, "satin", ROST, 10)
for y in (-7.5, -14.6, -21.0, -28.2):
    kasten_pflanzen(gang, 7.2, y, 1.5, .36, 5, "x")
# Aufzugskern neu, jetzt mit offenen Kabinen
wand(G_, (9.4, -6), (9.4, 6), "matt", (.05, .05, .055), [(4.66, 7.34, 0, 2.24)])
for y, b in ((-1.40, .20), (0, .28), (1.40, .20)):
    kiste(G_, (9.30, y, 1.12), (.18, b, 2.24), "holz", NUSS, .004)
kiste(G_, (9.30, 0, 2.72), (.18, 3.0, .96), "holz", NUSS, .004)
kiste(G_, (9.18, 0, 1.15), (.02, .10, .22), "chrom", MESSING, .004)
for i, y in enumerate((-.72, .72)):
    a, b = y - .58, y + .58
    flaeche(G_, [(9.2, a, 0), (10.9, a, 0), (10.9, b, 0), (9.2, b, 0)], "gummi", (.03, .03, .034))
    flaeche(G_, [(9.4, b, 2.3), (10.9, b, 2.3), (10.9, a, 2.3), (9.4, a, 2.3)], "stahl", (.25, .25, .26))
    wand(G_, (10.9, b), (9.38, b), "holz", NUSS, z1=2.3)
    wand(G_, (9.38, a), (10.9, a), "holz", NUSS, z1=2.3)
    wand(G_, (10.9, a), (10.9, b), "chrom", (.6, .6, .62), z1=2.3)
    rohr(G_, [(10.85, a + .1, .95), (10.85, b - .1, .95)], .016, "chrom", MESSING, 10)
    kiste(gang.w, (10.15, y, 2.29), (.9, .06, .01), "licht_warm", (1, 1, 1))
    licht("warm", "AREA", (10.15, y, 2.27), 14, NW, (.9, .2), (10.15, y, 0))
    ort(f"aufzug{i}", (10.2, y, 0), (-1, 0, 0))
    ort(f"aufzugtuer{i}", (9.215, y, 1.12), (-1, 0, 0))
# Durchgang nach Norden
wand(G_, (5, 10), (5, 6), "matt", PUTZ, sockel=DUNKEL)
wand(G_, (9.4, 6), (9.4, 10), "matt", PUTZ, [(1.4, 2.5, 0, 2.3)], sockel=DUNKEL)
zarge(G_, (9.5, 7.4), (9.5, 8.5))
flaeche(G_, [(9.38, 7.4, 0), (9.62, 7.4, 0), (9.62, 8.5, 0), (9.38, 8.5, 0)], "estrich", (.055, .058, .066))
bild(gang, "schild_wc", (9.4, 7.12, 1.55), .30, (-1, 0, 0), ("stahl", DUNKEL))
bild(gang, "zettel", (9.4, 9.3, 1.55), 1.15, (-1, 0, 0), ("holz", EICHE))
for y, n in ((6.45, "plakat1"), (7.25, "plakat3"), (8.05, "plakat6"), (8.85, "plakat4"), (9.62, "plakat5")):
    bild(gang, n, (5, y, 1.72), .60, (1, 0, 0), ("satin", LACK))
    licht("warm", "SPOT", (5.75, y, 3.2), 26, WW, (.03,), (5, y, 1.7), 46, .7)
    zyl(G_, (5.75, y, H - .12), .035, .12, "stahl", DUNKEL, 12)
    zyl(gang.w, (5.75, y, H - .126), .026, .006, "licht_warm", (1, 1, 1), 12)
linie(gang, (7.2, 6.1), (7.2, 9.9), H - .06, 7)
spot(gang, 7.2, 8, 80)
schalter(gang, "gang", (9.39, -6.10, 1.15), (-1, 0, 0))
# Nerdkram in der Lobby: Roboter, Rechnerturm, Rakete
RB = T((8.35, -30.40, 0))


def roboter(r, S, k=1.0, f=(.55, .10, .03)):
    g, S = r.g, S @ Matrix.Scale(k, 4)
    zyl(g, (0, 0, 0), .42, .10, "gloss", LACK, 40, S, .02)
    rohr(r.a, [S @ V((math.cos(a) * .425, math.sin(a) * .425, .05)) for a in [i * math.pi / 20 for i in range(41)]], .008, "licht_akzent", (1, 1, 1), 6, False)
    for s in (-1, 1):
        kiste(g, (s * .15, 0, .16), (.17, .30, .12), "gloss", f, .03, S)
        for z in (.26, .33, .40, .47, .54):
            zyl(g, (s * .15, -.02, z - .03), .062, .05, "satin", (.03, .03, .034), 16, S, .015)
        rohr(g, [S @ V((s * .33, 0, 1.12)), S @ V((s * .44, .02, .92)), S @ V((s * .40, .16, .74))], .045, "satin", (.03, .03, .034), 10)
        kugel(g, (s * .33, 0, 1.13), .095, "gloss", f, 20, 12, S)
        for w in (-.4, .4):
            kiste(g, (s * .40 + w * .06, .19, .70), (.03, .10, .05), "chrom", CHROM, .01, S)
    kissen(g, (0, 0, .90), (.56, .40, .62), "gloss", f, S, .10)
    kiste(g, (0, .205, .95), (.30, .02, .22), "gloss", LACK, .01, S)
    for i in range(3):
        kiste(r.a, (-.08 + i * .08, .218, .95), (.045, .006, .10 - i * .025), "licht_akzent", (1, 1, 1), 0, S)
    zyl(g, (0, 0, 1.20), .07, .08, "satin", (.03, .03, .034), 16, S)
    kissen(g, (0, 0, 1.43), (.50, .38, .34), "gloss", f, S, .09)
    kiste(g, (0, .185, 1.44), (.38, .03, .20), "gloss", LACK, .03, S)
    for s in (-1, 1):
        zyl(r.a, (0, 0, 0), .040, .01, "licht_akzent", (1, 1, 1), 20, S @ T((s * .10, .206, 1.45)) @ R(-math.pi / 2, 4, "X"))
        zyl(g, (0, 0, 0), .07, .04, "chrom", CHROM, 18, S @ T((s * .25, 0, 1.44)) @ R(s * math.pi / 2, 4, "Y"))
    rohr(g, [S @ V((0, 0, 1.58)), S @ V((.03, 0, 1.76))], .008, "chrom", CHROM, 8)
    kugel(r.a, (.03, 0, 1.78), .024, "licht_akzent", (1, 1, 1), 12, 8, S)


roboter(gang, RB)
licht("warm", "SPOT", (8.0, -28.6, 3.1), 70, WW, (.05,), (8.35, -30.4, 1.0), 42, .6)

# ================================================================== Teamraum (steht zweimal im Büro, Ost um 180 Grad gedreht)
team = Zimmer("team", (-2, -15.8), (5, -6.2))
g = team.g
boden(team, "parkett", (.20, .115, .062))
decke(team)
wand(g, (5, -6.2), (-2, -6.2), "matt", (.05, .07, .09), sockel=DUNKEL)
wand(g, (-2, -15.8), (5, -15.8), "beton", BETON, sockel=DUNKEL)
fensterwand(team, (-2, -6.2), (-2, -15.8), 2.4)
glaswand(team, (5, -15.8), (5, -6.2), (4.25, 5.35))
for i in range(4):
    y = -7.55 - i * 2.30
    ort(f"platz{i}", (.10, y, 0), (-1, 0, 0))
    schirmrahmen(team, f"team_pc{i}", (-1.22, y, 1.40), (1, 0, 0), 1.15, False)
    rohr(g, [(-1.30, y, .76), (-1.30, y, 1.38)], .024, "stahl", DUNKEL, 12)
    kiste(g, (-1.27, y, 1.36), (.05, .14, .14), "stahl", DUNKEL, .005)
    kiste(g, (-1.28, y, .756), (.22, .34, .012), "stahl", DUNKEL, .004)
    kiste(g, (-1.02, y, .735), (.86, 1.80, .034), "holz", EICHE, .006)
    kiste(team.a, (-.60, y, .712), (.008, 1.72, .008), "licht_akzent", (1, 1, 1))
    for s in (-1, 1):
        kiste(g, (-1.02, y + s * .84, .36), (.70, .045, .70), "stahl", DUNKEL, .005)
        kiste(g, (-1.02, y + s * .84, .015), (.80, .06, .03), "stahl", DUNKEL, .005)
    tastatur(g, T((-.76, y - .04, .752)))
    kiste(g, (-.80, y, .7535), (.34, .84, .003), "leder", (.03, .032, .036), .001)
    rechner(g, team.a, T((-1.12, y - .62, .02)))
    stuhl(g, T((.16, y, 0)) @ dreh_z(math.pi), [(.075, .085, .10), (.30, .10, .03), (.04, .13, .14), (.16, .13, .30)][i])
    q = topf(g, (-1.18, y + .76, .752), .065, .10, [WEISS, (.40, .13, .05), (.10, .14, .15), WEISS][i], "gloss")
    [lambda: busch(team.p, q, .15, 18, .06), lambda: bogenhanf(team.p, q, .30, 8), lambda: farn(team.p, q, .18, 12), lambda: busch(team.p, q, .14, 16, .06)][i]()
    pendel(team, -.45, y, 2.30, 34)
    if i < 3:                                             # Pflanzen zwischen den Plätzen
        kiste(g, (-1.25, y - 1.15, .30), (.70, .26, .60), "holz", NUSS, .01)
        farn(team.p, (-1.42, y - 1.15, .58), .30, 14)
        bogenhanf(team.p, (-1.08, y - 1.15, .58), .55, 9)
licht("akzent", "AREA", (-1.02, -11, .70), 26, groesse=(.6, 8.6), ziel=(-1.02, -11, 0))
schirmrahmen(team, "tv_team", (2.0, -6.26, 1.72), (0, -1, 0), 1.75)
kiste(team.a, (2.0, -6.215, 1.72), (1.86, .012, 1.08), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (2.0, -6.33, 2.32), 7, groesse=(1.7, .03), ziel=(2, -6.2, 2.9))
bild(team, "tafel1", (1.55, -15.8, 1.62), 2.3, (0, 1, 0), ("chrom", (.6, .6, .62)))
kiste(g, (1.55, -15.74, 1.01), (1.2, .07, .02), "chrom", CHROM, .004)
for k, f in enumerate(((.5, .03, .02), (.02, .10, .4), (.02, .02, .02))):
    zyl(g, (0, 0, 0), .009, .12, "satin", f, 8, T((1.3 + k * .18, -15.73, 1.03)) @ R(math.pi / 2, 4, "Y"))
bild(team, "plakat2", (3.62, -15.8, 1.66), .62, (0, 1, 0), ("satin", LACK))
bild(team, "plakat1", (-.95, -15.8, 1.66), .62, (0, 1, 0), ("satin", LACK))
kiste(g, (3.35, -13.55, .008), (2.2, 2.6, .016), "stoff", (.16, .07, .045), .004)
sofa(g, T((4.15, -13.6, 0)) @ dreh_z(math.pi), 2.0)
rundtisch(g, T((3.0, -13.6, 0)), .36, .40)
rundtisch(g, T((2.9, -8.3, 0)), .52, 1.02)
for k in range(3):
    a = k * 2.094 + .5
    hocker(g, T((2.9 + math.cos(a) * .72, -8.3 + math.sin(a) * .72, 0)), .70, [(.27, .098, .032), (.04, .13, .14), (.07, .08, .1)][k])
regal(team, T((4.0, -6.40, 0)) @ dreh_z(-math.pi / 2), 1.5, 2.05)
pflanze_gross(team, 4.55, -15.25, "palme", 1.9)
pflanze_gross(team, -1.5, -6.65, "ficus", 2.1, .22, (.10, .11, .12), "beton", 56)
for x in (1.0, 3.6):
    linie(team, (x, -15.4), (x, -6.6), H - .10, 9, True, .05)
linie(team, (2.3, -15.5), (2.3, -6.5), H - .10, 4)
for y in (-13.4, -8.6):                                   # Akustiksegel
    for k in range(9):
        kiste(g, (-.55 + 0, y - 1.6 + k * .40, 3.02), (1.7, .04, .26), "stoff", (.09, .10, .12))
schalter(team, "team", (4.955, -10.28, 1.15), (-1, 0, 0))

# ================================================================== Büroleitung
leiter = Zimmer("leiter", (-2, -23.3), (5, -16.2))
g = leiter.g
boden(leiter, "parkett", (.10, .055, .032))
decke(leiter)
wand(g, (5, -16.2), (-2, -16.2), "matt", (.045, .055, .05), sockel=DUNKEL)
wand(g, (-2, -23.3), (5, -23.3), "holz", NUSS, sockel=DUNKEL)
fensterwand(leiter, (-2, -16.2), (-2, -23.3), 2.4)
glaswand(leiter, (5, -23.3), (5, -16.2), (5.1, 6.2))
kiste(g, (1.1, -20.0, .008), (4.6, 4.2, .016), "stoff", (.06, .075, .07), .004)
S = T((.35, -20.0, 0))                                    # großer Tisch, Blick nach Westen
kiste(g, (0, 0, .735), (1.0, 2.6, .04), "holz", NUSS, .008, S)
kiste(leiter.a, (.49, 0, .708), (.008, 2.5, .008), "licht_akzent", (1, 1, 1), 0, S)
for s in (-1, 1):
    kiste(g, (0, s * 1.15, .36), (.84, .08, .70), "gloss", LACK, .008, S)
schirmrahmen(leiter, "leiter_pc0", (-.02, -20.0, 1.42), (1, 0, 0), 1.35, False)
schirmrahmen(leiter, "leiter_pc1", (.16, -21.08, 1.38), (.88, .47, 0), .80, False)
schirmrahmen(leiter, "leiter_pc2", (.16, -18.92, 1.38), (.88, -.47, 0), .80, False)
rohr(g, [(-.10, -20.0, .76), (-.10, -20.0, 1.42)], .026, "stahl", DUNKEL, 12)
rohr(g, [(-.06, -21.3, 1.36), (-.12, -20.0, 1.30), (-.06, -18.7, 1.36)], .018, "stahl", DUNKEL, 10)
kiste(g, (-.10, -20.0, .757), (.26, .5, .012), "stahl", DUNKEL, .004)
tastatur(g, T((.62, -20.04, .756)))
kiste(g, (.58, -20.0, .757), (.36, 1.0, .003), "leder", (.035, .022, .018), .001)
stuhl(g, T((1.45, -20.0, 0)) @ dreh_z(math.pi), COGNAC, "leder")
ort("platz_leiter", (1.42, -20.0, 0), (-1, 0, 0))
q = topf(g, (.05, -21.35 + .25, .755), .07, .10, WEISS, "gloss")
busch(leiter.p, q, .16, 20, .06)
schirmrahmen(leiter, "ziel_tafel", (1.75, -16.27, 1.78), (0, -1, 0), 2.7)
kiste(leiter.a, (1.75, -16.215, 1.78), (2.84, .012, 1.64), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (1.75, -16.35, 2.65), 10, groesse=(2.6, .03), ziel=(1.75, -16.2, 3.2))
schirmrahmen(leiter, "tv_leiter", (3.3, -23.23, 1.70), (0, 1, 0), 1.75)
bild(leiter, "tafel2", (.75, -23.3, 1.62), 2.2, (0, 1, 0), ("chrom", (.6, .6, .62)))
bild(leiter, "plan", (-.9, -16.2, 1.70), 1.25, (0, -1, 0), ("satin", LACK))
rundtisch(g, T((3.55, -21.6, 0)), .55, .74)
for k in range(3):
    a = k * 2.094 + .4
    esstuhl(g, T((3.55 + math.cos(a) * .86, -21.6 + math.sin(a) * .86, 0)) @ dreh_z(a + math.pi), [(.30, .10, .03), (.04, .13, .14)][k % 2])
pendel(leiter, 3.55, -21.6, 2.05, 42, .32, (.40, .13, .05), "satin")
pendel(leiter, .55, -20.0, 2.45, 48, .30)
# Serverschrank mit Blinklicht
kiste(g, (4.52, -16.62, 1.0), (.62, .68, 2.0), "gloss", LACK, .01)
bild(leiter, "server", (4.52, -16.96, 1.06), .52, (0, -1, 0))
bild(leiter, "server", (4.52, -16.96, .36), .52, (0, -1, 0))
random.seed(3)
for i in range(30):
    kiste(leiter.a, (4.31 + random.randint(0, 5) * .018, -16.976, .12 + (i % 28) * .0495 * 1.27), (.008, .004, .008), "licht_akzent", (1, 1, 1))
ort("server", (4.52, -16.98, 1.0), (0, -1, 0))
pflanze_gross(leiter, -1.4, -22.6, "palme", 2.0, .26, WEISS, "gloss", 10)
pflanze_gross(leiter, -1.4, -16.85, "monstera", 1.4, .26, (.10, .11, .12), "beton")
pflanze_gross(leiter, 4.5, -19.5, "ficus", 2.1, .22, WEISS, "gloss", 56)
linie(leiter, (-1.6, -18.1), (4.6, -18.1), H - .10, 8, True)
linie(leiter, (-1.6, -22.0), (4.6, -22.0), H - .10, 8, True)
linie(leiter, (-1.6, -20.0), (4.6, -20.0), H - .10, 4)
schalter(leiter, "leiter", (4.955, -18.32, 1.15), (-1, 0, 0))

# ================================================================== Fitness
gym = Zimmer("gym", (9.4, -23.3), (16.4, -16.2))
g = gym.g
boden(gym, "gummi", (.045, .047, .052))
decke(gym, (.10, .10, .105))
wand(g, (16.4, -16.2), (9.4, -16.2), "matt", (.10, .035, .018), sockel=DUNKEL)
wand(g, (9.4, -23.3), (16.4, -23.3), "beton", BETON, sockel=DUNKEL)
glaswand(gym, (9.4, -16.2), (9.4, -23.3), (.9, 2.0))
fensterwand(gym, (16.4, -23.3), (16.4, -16.2), 2.4)
flaeche(g, [(15.7, -16.215, .35), (10.1, -16.215, .35), (10.1, -16.215, 2.35), (15.7, -16.215, 2.35)][::-1], "spiegel", (.86, .88, .9))
kiste(g, (12.9, -16.207, 1.35), (5.66, .010, 2.06), "stahl", DUNKEL)
kiste(gym.a, (12.9, -16.22, 2.42), (5.6, .02, .02), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (12.9, -16.4, 2.42), 34, groesse=(5.5, .04), ziel=(12.9, -17.4, 0))
# Hantelbank: Ablage mit zwei Etagen
for z, y in ((.42, -16.62), (.82, -16.50)):
    for s in (-.10, .10):
        rohr(g, [(10.4, y + s, z - abs(s) * .1 + (.02 if s > 0 else 0)), (13.4, y + s, z + (.02 if s > 0 else 0))], .02, "stahl", (.05, .05, .056), 10)
for x in (10.5, 13.3):
    kiste(g, (x, -16.55, .45), (.06, .42, .90), "stahl", (.05, .05, .056), .006)
    kiste(g, (x, -16.62, .02), (.08, .62, .04), "stahl", (.05, .05, .056), .006)
ort("hanteln", (10.75, -16.62, .45), (0, -1, 0))
ort("hanteln2", (10.75, -16.50, .85), (0, -1, 0))
# Flachbank mit Ablage für die Langhantel
S = T((12.0, -19.9, 0))
kissen(g, (0, 0, .43), (.30, 1.25, .09), "leder", (.02, .02, .022), S, .035)
kiste(g, (0, 0, .34), (.08, 1.15, .06), "stahl", (.30, .06, .02), .006, S)
for y in (-.48, .48):
    kiste(g, (0, y, .17), (.40, .06, .06), "stahl", (.30, .06, .02), .006, S @ T((0, 0, -.14)))
    kiste(g, (0, y, .19), (.06, .06, .32), "stahl", (.30, .06, .02), .006, S)
for x in (-.50, .50):
    kiste(g, (x, .72, .52), (.06, .06, 1.04), "stahl", (.30, .06, .02), .006, S)
    kiste(g, (x, .66, .025), (.08, .5, .05), "stahl", (.30, .06, .02), .006, S)
    kiste(g, (x, .66, .93), (.05, .13, .03), "stahl", (.05, .05, .056), .004, S)
    kiste(g, (x, .60, .97), (.05, .02, .08), "stahl", (.05, .05, .056), .004, S)
kiste(g, (0, .74, .10), (1.0, .05, .05), "stahl", (.30, .06, .02), .006, S)
ort("langhantel", (12.0, -19.9 + .66, .967), (0, -1, 0))
# Gerüst mit Klimmzugstange
for x in (14.2, 15.5):
    for y in (-18.2, -17.2):
        kiste(g, (x, y, 1.2), (.07, .07, 2.4), "stahl", (.05, .05, .056), .006)
    kiste(g, (x, -17.7, 2.37), (.07, 1.0, .07), "stahl", (.05, .05, .056), .006)
    kiste(g, (x, -17.7, .035), (.07, 1.3, .07), "stahl", (.05, .05, .056), .006)
for y in (-18.2, -17.2):
    rohr(g, [(14.2, y, 2.32), (15.5, y, 2.32)], .018, "chrom", CHROM, 12)
kiste(gym.a, (14.85, -17.7, 2.41), (1.2, .02, .01), "licht_akzent", (1, 1, 1))
# Boxsack hängt am Träger (der Sack selbst ist beweglich)
kiste(g, (10.9, -21.7, 3.25), (.16, 1.4, .16), "stahl", DUNKEL, .006)
ort("boxsack", (10.9, -21.7, 3.15), (0, -1, 0))
# Laufbänder vor dem Fenster
for y in (-20.3, -21.9):
    S = T((15.2, y, 0)) @ dreh_z(math.pi / 2)
    kiste(g, (0, 0, .11), (.72, 1.75, .14), "gloss", LACK, .02, S)
    kiste(g, (0, .02, .183), (.48, 1.62, .012), "gummi", (.016, .016, .018), .003, S)
    for s in (-1, 1):
        kiste(gym.a, (s * .30, .02, .187), (.012, 1.6, .008), "licht_akzent", (1, 1, 1), 0, S)
        rohr(g, [S @ V((s * .33, -.72, .15)), S @ V((s * .33, -.62, 1.20)), S @ V((s * .33, -.10, 1.05))], .022, "chrom", CHROM, 10)
    kiste(g, (0, -.66, 1.22), (.72, .16, .30), "gloss", LACK, .02, S @ T((0, -.66, 1.22)) @ R(.5, 4, "X") @ T((0, .66, -1.22)))
# Matten, Sprossenwand, Reifen
for k, f in enumerate(((.10, .20, .26), (.26, .07, .12))):
    kiste(g, (10.15 + k * .78, -19.7, .008), (.62, 1.75, .016), "stoff", f, .004)
for x in (13.6, 14.6):
    kiste(g, (x, -23.23, 1.25), (.05, .12, 2.5), "holz", EICHE, .004)
for i in range(11):
    rohr(g, [(13.6, -23.19, .35 + i * .20), (14.6, -23.19, .35 + i * .20)], .018, "holz", EICHE, 10)
rohr(g, [V((15.85 + math.cos(a) * .28, -22.8 + math.sin(a) * .28, .12)) for a in [i * math.pi / 14 for i in range(29)]], .12, "gummi", (.02, .02, .022), 14, False)
schirmrahmen(gym, "tv_gym", (12.1, -23.23, 2.05), (0, 1, 0), 1.55)
bild(gym, "plakat2", (10.35, -23.3, 1.66), .62, (0, 1, 0), ("satin", LACK))
pflanze_gross(gym, 16.0, -16.75, "hanf", 1.1, .20, WEISS)
pflanze_gross(gym, 9.85, -22.9, "palme", 1.7, .22, (.40, .13, .05), "satin", 8)
for y in (-18.0, -20.0, -22.0):
    linie(gym, (9.8, y), (16.0, y), H - .10, 7, y != -20.0)
ort("matte", (10.15, -19.7, 0), (0, -1, 0))
ort("kugelhanteln", (13.9, -16.7, 0), (0, -1, 0))
schalter(gym, "gym", (9.445, -18.32, 1.15), (1, 0, 0))

# ================================================================== Archiv mit Vorführung
archiv = Zimmer("archiv", (-2, -30.5), (5, -23.7))
g = archiv.g
boden(archiv, "parkett", (.075, .045, .032))
decke(archiv, (.12, .12, .125))
wand(g, (5, -23.7), (-2, -23.7), "matt", (.055, .040, .075))
wand(g, (4.95, -30.5), (4.95, -23.7), "holz", (.085, .045, .025), [(4.1, 5.2, 0, 2.3)], sockel=DUNKEL)
wand(g, (-2, -30.5), (5, -30.5), "matt", (.035, .030, .050), sockel=DUNKEL)
fensterwand(archiv, (-2, -23.7), (-2, -30.5), 2.3)
for s in range(7):                                        # Regalwand: 6 Spalten, 4 Reihen
    kiste(g, (4.45 - s * .90, -23.88, 1.30), (.035, .36, 2.50), "holz", NUSS, .003)
for z in (.10, .68, 1.26, 1.84, 2.52):
    kiste(g, (1.75, -23.88, z), (5.4, .36, .035), "holz", NUSS, .003)
for z in (.68, 1.26, 1.84, 2.52):
    kiste(archiv.w, (1.75, -23.74, z - .024), (5.3, .014, .010), "licht_warm", (1, 1, 1))
    licht("warm", "AREA", (1.75, -23.76, z - .035), 20, WW, (5.2, .015), (1.75, -23.9, z - .6))
kiste(archiv.a, (1.75, -24.07, .06), (5.4, .010, .010), "licht_akzent", (1, 1, 1))
ort("archiv", (4.0, -23.90, .118), (0, -1, 0))             # erstes Fach unten rechts, Raster .90 x .58
kiste(g, (3.3, -25.35, .52), (.10, .10, 1.04), "chrom", CHROM, .01)
zyl(g, (3.3, -25.35, 0), .24, .02, "gloss", LACK, 32, None, .006)
schirmrahmen(archiv, "archiv_pc", (3.3, -25.40, 1.26), (0, -1, 0), .72, False)
schirmrahmen(archiv, "praesentation", (1.5, -30.43, 1.82), (0, 1, 0), 3.4)
kiste(archiv.a, (1.5, -30.485, 1.82), (3.54, .012, 2.04), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (1.5, -30.35, .78), 12, groesse=(3.2, .03), ziel=(1.5, -30.5, .3))
kiste(g, (1.5, -29.85, .06), (5.4, 1.20, .12), "gloss", (.05, .02, .03), .01)          # Bühne
kiste(archiv.a, (1.5, -29.243, .05), (5.4, .012, .012), "licht_akzent", (1, 1, 1))
ort("buehne", (3.85, -29.65, .12), (0, 1, 0))
zyl(g, (3.35, -29.45, .12), .03, 1.0, "chrom", CHROM, 14)                               # Pult
kiste(g, (3.35, -29.45, 1.14), (.46, .34, .03), "gloss", LACK, .006, T((3.35, -29.45, 1.14)) @ R(-.25, 4, "X") @ T((-3.35, 29.45, -1.14)))
for x in (.25, 2.55):
    sofa(g, T((x, -27.3, 0)) @ dreh_z(-math.pi / 2), 2.0, (.16, .05, .09))
rundtisch(g, T((1.4, -28.35, 0)), .32, .40)
ort("archiv_sitz", (.25, -27.25, 0), (0, -1, 0))
kiste(g, (1.5, -27.9, .008), (5.2, 2.6, .016), "stoff", (.07, .05, .10), .004)
for x in (-1.2, 4.3):
    spot(archiv, x, -28.6, 60, (1.5 + (x - 1.5) * .5, -30.4, 1.5), 60)
spot(archiv, 3.85, -28.0, 60, (3.85, -29.7, 1.0), 38)
linie(archiv, (-1.6, -25.6), (4.6, -25.6), H - .10, 8, True)
linie(archiv, (-1.6, -27.6), (4.6, -27.6), H - .10, 4)
pflanze_gross(archiv, -1.45, -29.0, "palme", 1.8, .24, (.10, .11, .12), "beton", 9)
pflanze_gross(archiv, 4.55, -27.6, "monstera", 1.2, .22, WEISS, "gloss", 10)
schalter(archiv, "archiv", (4.94, -26.62, 1.15), (-1, 0, 0))

# ================================================================== Besprechung
treff = Zimmer("treff", (9.4, -30.5), (16.4, -23.7))
g = treff.g
boden(treff, "parkett", (.22, .135, .075))
decke(treff)
wand(g, (16.4, -23.7), (9.4, -23.7), "matt", (.05, .085, .10), sockel=DUNKEL)
wand(g, (9.4, -30.5), (16.4, -30.5), "holz", NUSS, sockel=DUNKEL)
glaswand(treff, (9.4, -23.7), (9.4, -30.5), (1.6, 2.7))
fensterwand(treff, (16.4, -30.5), (16.4, -23.7), 2.3)
schirmrahmen(treff, "tv_treff", (12.9, -30.43, 1.75), (0, 1, 0), 2.6)
kiste(treff.a, (12.9, -30.485, 1.75), (2.74, .012, 1.58), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (12.9, -30.35, .86), 10, groesse=(2.5, .03), ziel=(12.9, -30.5, .4))
bild(treff, "plan", (12.2, -23.7, 1.66), 2.0, (0, -1, 0), ("chrom", (.6, .6, .62)))
bild(treff, "plakat5", (14.6, -23.7, 1.66), .62, (0, -1, 0), ("satin", LACK))
kiste(g, (12.9, -27.0, .008), (3.9, 5.0, .016), "stoff", (.10, .11, .125), .004)
kiste(g, (12.9, -27.0, .735), (1.30, 3.3, .04), "gloss", (.075, .038, .020), .018)
kiste(g, (12.9, -27.0, .705), (1.16, 3.1, .03), "stahl", DUNKEL, .004)
for y in (-28.1, -25.9):
    kiste(g, (12.9, y, .35), (.62, .09, .69), "stahl", DUNKEL, .006)
kiste(treff.a, (12.9, -27.0, .688), (1.05, 3.0, .006), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (12.9, -27.0, .67), 14, groesse=(1.0, 2.8), ziel=(12.9, -27.0, 0))
kiste(g, (12.9, -27.0, .758), (.14, 1.1, .008), "satin", (.03, .03, .033), .002)
for k in range(8):
    s, y = (-1 if k < 4 else 1), -28.2 + (k % 4) * .80
    stuhl(g, T((12.9 + s * 1.02, y, 0)) @ dreh_z(0 if s < 0 else math.pi), COGNAC if k % 2 else (.06, .075, .09), "leder")
    ort(f"treff{k}", (12.9 + s * .98, y, 0), (-s, 0, 0))
for y in (-28.2, -27.0, -25.8):
    pendel(treff, 12.9, y, 2.05, 34, .22, LACK)
linie(treff, (10.4, -30.1), (10.4, -24.1), H - .10, 8, True)
linie(treff, (15.4, -30.1), (15.4, -24.1), H - .10, 8, True)
linie(treff, (12.9, -30.1), (12.9, -24.1), H - .10, 4)
pflanze_gross(treff, 15.85, -24.3, "ficus", 2.2, .25, WEISS, "gloss", 62)
pflanze_gross(treff, 9.95, -29.9, "monstera", 1.3, .24, (.40, .13, .05), "satin", 11)
regal(treff, T((9.62, -28.2, 0)), 1.3, 1.3, 3)
ort("treff_tisch", (12.9, -27.0, .757), (0, 1, 0))
schalter(treff, "treff", (9.445, -26.52, 1.15), (1, 0, 0))

# ================================================================== Cafeteria
kantine = Zimmer("kantine", (5, 10), (16.4, 18.5))
g = kantine.g
boden(kantine, "fliese", (.16, .155, .145))
decke(kantine)
wand(g, (9.4, 10), (16.4, 10), "fliese", (.045, .10, .095))
wand(g, (9.4, 10), (9.4, 9.99), "matt", PUTZ)
fensterwand(kantine, (5, 18.5), (5, 10), 2.1)
fensterwand(kantine, (16.4, 18.5), (5, 18.5), 2.3)
fensterwand(kantine, (16.4, 10), (16.4, 18.5), 2.1)
# Küchenzeile
kiste(g, (12.7, 10.32, .44), (6.0, .60, .84), "satin", (.05, .06, .062), .006)
for i in range(10):
    kiste(g, (9.75 + (i + .5) * .6, 10.627, .44), (.585, .018, .80), "satin", (.055, .068, .07), .004)
    kiste(g, (9.75 + (i + .5) * .6, 10.642, .80), (.18, .012, .012), "chrom", MESSING, .003)
kiste(g, (12.7, 10.33, .88), (6.04, .66, .04), "beton", (.30, .30, .29), .006)
kiste(kantine.a, (12.7, 10.655, .855), (6.0, .008, .008), "licht_akzent", (1, 1, 1))
for z in (1.55, 1.95):
    kiste(g, (11.0, 10.14, z), (2.5, .26, .035), "holz", NUSS, .004)
    kiste(kantine.w, (11.0, 10.05, z - .022), (2.4, .012, .008), "licht_warm", (1, 1, 1))
    licht("warm", "AREA", (11.0, 10.06, z - .03), 12, WW, (2.4, .015), (11.0, 10.2, z - .6))
ort("flaschen", (9.9, 10.14, 1.57), (0, 1, 0))
ort("tassen", (9.9, 10.14, 1.97), (0, 1, 0))
S = T((13.1, 10.33, .90))                                 # Spüle
kiste(g, (0, 0, .004), (.56, .42, .012), "chrom", (.5, .5, .52), .004, S)
kiste(g, (0, 0, .011), (.48, .34, .004), "satin", (.05, .05, .054), 0, S)
rohr(g, [S @ V(p) for p in ((0, -.22, 0), (0, -.22, .28), (0, -.17, .34), (0, -.08, .34), (0, -.04, .28))], .013, "chrom", CHROM, 10)
kiste(g, (15.35, 10.40, 1.05), (.92, .74, 2.10), "metall", (.42, .43, .44), .02)       # Kühlschrank
kiste(g, (15.35, 10.778, 1.05), (.006, .006, 2.04), "matt", (0, 0, 0))
for s in (-1, 1):
    rohr(g, [(15.35 + s * .05, 10.81, .8), (15.35 + s * .05, 10.81, 1.5)], .012, "chrom", CHROM, 8)
# Kaffeemaschine
S = T((11.95, 10.32, .90))
kiste(g, (0, 0, .21), (.50, .40, .40), "chrom", (.55, .55, .57), .03, S)
kiste(g, (0, .02, .43), (.54, .44, .05), "gloss", (.30, .06, .02), .015, S)
kiste(g, (0, .22, .30), (.44, .06, .10), "gloss", LACK, .01, S)
kiste(g, (0, .26, .02), (.44, .22, .035), "satin", (.05, .05, .055), .005, S)
for x in (-.11, .11):
    zyl(g, (x, .25, .20), .032, .05, "chrom", CHROM, 16, S)
    rohr(g, [S @ V((x, .27, .22)), S @ V((x, .42, .21))], .014, "satin", (.02, .02, .022), 8)
ort("kaffee", (11.95, 10.32 + .25, .94), (0, 1, 0))
ort("kaffee_knopf", (11.95, 10.32 + .252, 1.20), (0, 1, 0))
schirmrahmen(kantine, "tv_kantine", (13.75, 10.09, 1.92), (0, 1, 0), 1.65)
# Tresen mit Hockern
kiste(g, (12.6, 12.55, .52), (4.4, .52, 1.04), "holz", NUSS, .01)
kiste(g, (12.6, 12.62, 1.06), (4.6, .78, .05), "gloss", LACK, .01)
kiste(kantine.a, (12.6, 12.98, 1.02), (4.5, .010, .010), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (12.6, 13.0, 1.0), 16, groesse=(4.4, .05), ziel=(12.6, 13.6, 0))
for i in range(28):
    kiste(g, (10.47 + i * .158, 12.822, .52), (.05, .03, 1.0), "holz", EICHE)
for i in range(5):
    hocker(g, T((10.9 + i * .85, 13.35, 0)), .74, [(.27, .098, .032), (.04, .13, .14)][i % 2])
    pendel(kantine, 10.9 + i * .85, 12.6, 2.15, 26, .17, MESSING, "chrom")
ort("tresen", (12.6, 12.62, 1.085), (0, 1, 0))
# Tische
for k, (x, y, w) in enumerate(((7.2, 13.0, .3), (7.4, 16.4, 1.0), (10.6, 16.5, .1), (13.6, 16.6, .7))):
    rundtisch(g, T((x, y, 0)), .50, .74, EICHE)
    for i in range(4):
        a = w + i * math.pi / 2
        esstuhl(g, T((x + math.cos(a) * .80, y + math.sin(a) * .80, 0)) @ dreh_z(a + math.pi), [(.40, .13, .05), (.05, .16, .17), (.42, .27, .08), (.5, .49, .46)][(i + k) % 4])
    pendel(kantine, x, y, 2.05, 36, .30, [(.40, .13, .05), (.05, .16, .17), (.42, .27, .08), LACK][k], "satin")
    ort(f"tisch{k}", (x, y, .74), (0, 1, 0))
# Aquarium als Raumteiler neben dem Eingang
kiste(g, (9.15, 11.3, .42), (.50, 1.9, .84), "gloss", LACK, .008)
kiste(g, (9.15, 11.3, 1.56), (.50, 1.9, .05), "gloss", LACK, .008)
for a in (-1, 1):
    for b in (-1, 1):
        kiste(g, (9.15 + a * .238, 11.3 + b * .938, 1.18), (.02, .02, .74), "stahl", DUNKEL)
kiste(g, (9.15, 11.3, .865), (.46, 1.84, .05), "beton", (.42, .34, .22), .01)
for i in range(9):
    kugel(g, (9.15 + random.uniform(-.14, .14), 10.5 + i * .2, .89), random.uniform(.03, .07), "beton", (.20, .19, .18), 10, 6)
    bogenhanf(kantine.p, (9.15 + random.uniform(-.12, .12), 10.5 + i * .2, .88), random.uniform(.25, .5), 4)
licht("warm", "AREA", (9.15, 11.3, 1.52), 16, (.75, .95, 1.0), (.4, 1.8), (9.15, 11.3, 0))
ort("aquarium", (9.15, 11.3, 1.20), (1, 0, 0))
# Spielecke: Automat, Getränke, alte Rechner
S = T((15.72, 17.82, 0)) @ dreh_z(2.356)
for s in (-1, 1):
    kiste(g, (s * .335, 0, .92), (.03, .74, 1.84), "gloss", LACK, .006, S)
kiste(g, (0, -.10, .45), (.64, .54, .90), "gloss", (.07, .02, .10), .006, S)
kiste(g, (0, -.22, 1.35), (.64, .30, .95), "gloss", LACK, .006, S)
kiste(g, (0, .26, .94), (.64, .34, .06), "gloss", LACK, .01, S @ T((0, .26, .94)) @ R(-.18, 4, "X") @ T((0, -.26, -.94)))
kiste(g, (0, .04, 1.72), (.64, .30, .22), "gloss", LACK, .006, S)
n_ = (S.to_3x3() @ V((0, 1, 0)))
bild(kantine, "spiel_kopf", S @ V((0, .19, 1.72)), .60, n_, None, .003)
for s in (-1, 1):
    bild(kantine, "spiel_seite", S @ V((s * .350, -.02, .95)), .62, S.to_3x3() @ V((s, 0, 0)), None, .002)
rohr(g, [S @ V((-.16, .24, .96)), S @ V((-.16, .24, 1.05))], .010, "chrom", CHROM, 8)
kugel(g, (-.16, .24, 1.07), .026, "gloss", (.5, .02, .02), 14, 10, S)
for k in range(3):
    zyl(kantine.a, (.02 + k * .09, .25 + k * .012, .965), .022, .014, "licht_akzent", (1, 1, 1), 16, S)
ort("automat_schirm", S @ V((0, .06, 1.32)), n_)
bild(kantine, "automat", (16.4 - .82, 11.75, .98), .90, (-1, 0, 0), None, .002)
kiste(g, (16.4 - .42, 11.75, .95), (.78, .94, 1.88), "gloss", (.25, .07, .02), .015)
ort("snack", (16.4 - .83, 11.75, 1.0), (-1, 0, 0))
for i, (dx, f) in enumerate(((0, (.42, .39, .32)), (.05, (.34, .33, .31)), (-.03, (.42, .40, .36)))):   # Turm aus alten Rechnern
    S = T((5.65 + dx, 17.9, i * .52)) @ dreh_z(-.75 + i * .22)
    kiste(g, (0, 0, .26), (.50, .44, .44), "satin", f, .03, S)
    kiste(g, (.255, 0, .29), (.012, .36, .28), "satin", (.10, .10, .095), .01, S)
    kiste(kantine.a, (.262, 0, .29), (.004, .27, .19), "licht_akzent", (1, 1, 1), 0, S)
    kiste(g, (.256, .11, .08), (.01, .12, .02), "satin", (.05, .05, .05), 0, S)
pflanze_gross(kantine, 15.8, 14.6, "ficus", 2.3, .26, WEISS, "gloss", 70)
pflanze_gross(kantine, 5.6, 14.8, "palme", 2.1, .26)
pflanze_gross(kantine, 5.6, 10.6, "monstera", 1.4, .26, (.10, .11, .12), "beton")
kasten_pflanzen(kantine, 9.1, 18.1, 2.2, .36, 6, "x")
for y in (11.4, 14.9, 17.2):
    linie(kantine, (5.4, y), (16.0, y), H - .08, 6, y != 14.9)
neonschrift(kantine, "LEVEL 42", T((7.2, 10.02, 2.62)) @ R(math.pi / 2, 4, "X") @ dreh_z(0), .34)
rohr(g, [(5.6, 10.02, 2.55), (8.8, 10.02, 2.55)], .012, "stahl", DUNKEL, 8)
schalter(kantine, "kantine", (9.62, 10.007, 1.25), (0, 1, 0))

# ================================================================== Toiletten
wc = Zimmer("wc", (9.6, 6.2), (16.4, 9.8), 1024)
g = wc.g
boden(wc, "fliese", (.10, .105, .115))
decke(wc, (.45, .44, .42), "matt", h=2.9)
FL = (.36, .42, .42)
wand(g, (9.6, 9.8), (9.6, 6.2), "fliese", FL, [(1.3, 2.4, 0, 2.3)], z1=2.9)
wand(g, (9.6, 6.2), (16.4, 6.2), "fliese", (.05, .13, .14), z1=2.9)
wand(g, (16.4, 6.2), (16.4, 9.8), "fliese", FL, z1=2.9)
wand(g, (16.4, 9.8), (9.6, 9.8), "fliese", FL, z1=2.9)
flaeche(g, [(10.4, 6.22, 1.05), (13.8, 6.22, 1.05), (13.8, 6.22, 2.15), (10.4, 6.22, 2.15)][::-1], "spiegel", (.86, .88, .9))
kiste(wc.w, (12.1, 6.23, 2.20), (3.4, .03, .025), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (12.1, 6.30, 2.18), 46, NW, (3.3, .05), (12.1, 7.4, 0))
kiste(g, (12.1, 6.48, .84), (3.4, .54, .05), "gloss", (.03, .032, .036), .008)
kiste(g, (12.1, 6.44, .70), (3.4, .44, .22), "holz", NUSS, .006)
for i, x in enumerate((11.0, 12.1, 13.2)):
    S = T((x, 6.50, .865))
    dreh(g, [(.10, 0), (.19, .05), (.215, .13), (.205, .135), (.18, .06), (.03, .02), (0, .02)], "gloss", WEISS, 32, S)
    zyl(g, (0, 0, .02), .02, .004, "chrom", CHROM, 14, S)
    rohr(g, [S @ V(p) for p in ((0, -.235, 0), (0, -.235, .26), (0, -.18, .30), (0, -.08, .28))], .013, "chrom", CHROM, 10)
    kiste(g, (.0, -.235, .29), (.02, .02, .06), "chrom", CHROM, .004, S)
    ort(f"hahn{i}", S @ V((0, -.08, .27)), (0, 1, 0))
    zyl(g, (.33, -.10, 0), .028, .13, "gloss", (.25, .07, .02), 16, S, .008)
    rohr(g, [S @ V((.33, -.10, .13)), S @ V((.33, -.10, .16)), S @ V((.33, -.05, .16))], .006, "chrom", CHROM, 6)
kiste(g, (14.15, 6.30, 1.25), (.26, .20, .32), "gloss", WEISS, .03)                     # Händetrockner
kiste(g, (14.15, 6.30, 1.085), (.14, .08, .012), "satin", (.05, .05, .05))
ort("trockner", (14.15, 6.32, 1.08), (0, 1, 0))
for i, x in enumerate((13.0, 14.13, 15.26, 16.38)):                                      # Kabinen
    kiste(g, (x, 9.05, 1.12), (.035, 1.48, 1.96), "satin", (.05, .13, .14), .004)
    if i < 3:
        kiste(g, (x + .10, 8.32, 1.12), (.16, .03, 1.96), "satin", (.05, .13, .14), .004)
        D = T((x + .18, 8.32, 0)) @ dreh_z([-1.15, -.25, -1.35][i])
        kiste(g, (.38, 0, 1.12), (.74, .03, 1.94), "satin", (.06, .15, .16), .004, D)
        kugel(g, (.69, -.03, 1.05), .02, "chrom", CHROM, 12, 8, D)
        S = T((x + .565, 9.8, 0)) @ dreh_z(math.pi)                                     # Schüssel, Blick nach +y lokal
        dreh(g, [(.11, 0), (.10, .10), (.13, .22), (.185, .37), (.19, .40), (.15, .40), (.12, .30), (.05, .20), (0, .19)], "gloss", WEISS, 32, S @ T((0, .44, 0)) @ Matrix.Diagonal((1, 1.28, 1, 1)))
        rohr(g, [S @ V((math.cos(a) * .165, .44 + math.sin(a) * .215, .412)) for a in [k * math.pi / 14 for k in range(29)]], .022, "gloss", (.50, .49, .47), 10, False)
        zyl(g, (0, .44, .215), .10, .003, "wasser", (.10, .14, .15), 24, S)
        kiste(g, (0, .13, .20), (.24, .26, .40), "gloss", WEISS, .03, S)
        kiste(g, (0, .10, .60), (.40, .18, .40), "gloss", WEISS, .03, S)
        kissen(g, (0, .23, .64), (.37, .035, .46), "gloss", (.50, .49, .47), S @ T((0, .23, .42)) @ R(-.12, 4, "X") @ T((0, -.23, -.42)), .015)
        zyl(g, (0, .10, .80), .032, .012, "chrom", CHROM, 18, S, .003)
        ort(f"spuelung{i}", S @ V((0, .10, .82)), (0, -1, 0))
        ort(f"schuessel{i}", S @ V((0, .44, .22)), (0, -1, 0))
        rohr(g, [S @ V((.42, .50, .70)), S @ V((.50, .50, .70))], .008, "chrom", CHROM, 8)
        rohr(g, [S @ V((.40, .50, .70)), S @ V((.49, .50, .70))], .055, "stoff", (.62, .61, .60), 18)
for i, x in enumerate((10.5, 11.35, 12.2)):                                              # Urinale mit Trennwand
    S = T((x, 9.79, 0)) @ dreh_z(math.pi)
    dreh(g, [(.03, .42), (.13, .50), (.175, .66), (.18, .80), (.15, .80), (.13, .66), (.06, .55), (0, .54)], "gloss", WEISS, 28, S @ T((0, .16, 0)))
    kiste(g, (0, .05, .92), (.36, .10, .62), "gloss", WEISS, .04, S)
    zyl(g, (0, .06, 1.27), .022, .05, "chrom", CHROM, 14, S)
    if i < 2:
        kiste(g, (x + .425, 9.55, 1.05), (.025, .48, .80), "satin", (.05, .13, .14), .004)
schirmrahmen(wc, "tv_wc", (11.35, 9.74, 1.80), (0, -1, 0), .80)
q = topf(g, (10.1, 6.75, 0), .20, .34, WEISS, "gloss")
bogenhanf(wc.p, q, .95, 13)
q = topf(g, (13.62, 6.42, .865), .06, .09, WEISS, "gloss")
busch(wc.p, q, .13, 16, .05)
for x in (10.6, 12.6, 14.6, 15.9):
    spot(wc, x, 7.5, 46, z=2.9)
kiste(wc.a, (13.0, 9.78, 2.30), (6.7, .02, .02), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (13.0, 9.70, 2.32), 26, groesse=(6.6, .04), ziel=(13.0, 9.6, 2.9))
schalter(wc, "wc", (9.607, 7.15, 1.15), (1, 0, 0))

# ================================================================== Deko im Chefbüro und offene Glastür
deko = Zimmer("deko", (-5, -4), (9.4, 6), 1024)
g = deko.g
for y0, y1 in ((-4, -3.55), (-2.45, 4)):                  # Glaswand mit Türöffnung
    kiste(g, (5, (y0 + y1) / 2, .04), (.06, y1 - y0, .06), "stahl", (.018, .018, .02), .004)
    flaeche(deko.glas, [(5, y0, 0), (5, y1, 0), (5, y1, 2.35), (5, y0, 2.35)], "glas_innen", (1, 1, 1))
flaeche(deko.glas, [(5, -4, 2.35), (5, 4, 2.35), (5, 4, H), (5, -4, H)], "glas_innen", (1, 1, 1))
D = T((5.03, -2.50, 0)) @ dreh_z(-.12)                    # Türblatt, in den Flur geöffnet
flaeche(deko.glas, [D @ V(p) for p in ((0, 0, .02), (1.02, 0, .02), (1.02, 0, 2.31), (0, 0, 2.31))], "glas_innen", (1, 1, 1))
for z in (.05, 2.28):
    kiste(g, (.51, 0, z), (1.02, .035, .07), "stahl", (.018, .018, .02), .004, D)
for s in (-1, 1):
    rohr(g, [D @ V((.94, s * .05, .85)), D @ V((.94, s * .05, 1.45))], .013, "chrom", MESSING, 10)
    for z in (.9, 1.4):
        rohr(g, [D @ V((.94, 0, z)), D @ V((.94, s * .05, z))], .008, "chrom", MESSING, 6)
S = T((.22, 3.30, 0))                                     # Rakete auf Startplatte
zyl(g, (0, 0, 0), .26, .05, "gloss", LACK, 40, S, .01)
rohr(deko.a, [S @ V((math.cos(a) * .262, math.sin(a) * .262, .025)) for a in [i * math.pi / 20 for i in range(41)]], .006, "licht_akzent", (1, 1, 1), 6, False)
dreh(g, [(.07, .20), (.10, .26), (.125, .50), (.128, .80), (.115, 1.05), (.08, 1.28), (.035, 1.45), (0, 1.52)], "gloss", (.62, .60, .56), 36, S)
dreh(g, [(.129, .72), (.130, .80), (.122, .95)], "gloss", (.55, .10, .03), 36, S @ Matrix.Diagonal((1.01, 1.01, 1, 1)))
dreh(g, [(0, .12), (.075, .12), (.05, .20)], "chrom", CHROM, 28, S)
for k in range(4):
    F = S @ dreh_z(k * math.pi / 2 + .5)
    kiste(g, (.20, 0, .27), (.17, .014, .26), "gloss", (.55, .10, .03), .004, F @ T((.2, 0, .27)) @ R(.35, 4, "Y") @ T((-.2, 0, -.27)))
    rohr(g, [F @ V((.27, 0, .16)), F @ V((.28, 0, .05))], .010, "chrom", CHROM, 8)
kugel(g, (0, 0, 0), .035, "chrom", MESSING, 18, 12, S @ T((0, -.115, 1.0)))
neonschrift(deko, "LEVEL 42", T((4.93, .1, 2.60)) @ dreh_z(-math.pi / 2) @ R(math.pi / 2, 4, "X"), .36)
for y in (-1.0, 1.2):
    rohr(g, [(4.93, y, 2.96), (4.93, y, H)], .003, "stahl", DUNKEL, 5, False)
licht("akzent", "AREA", (4.7, .1, 2.8), 16, groesse=(.05, 2.4), ziel=(3.5, .1, 2.6), laengs=(0, 1, 0))
schalter(deko, "chef", (4.955, -2.36, 1.15), (-1, 0, 0))
ort("flipper", (-3.95, .55, 0), (1, 0, 0))

# ================================================================== Rückseiten: Wandstücke, die von der anderen Seite zu sehen sind
seite = Zimmer("seite", (5, -6), (5.2, 6), 256)            # Lobby neben der Glaswand des Chefbüros
for y0, y1 in ((-4, -6), (6, 4)):
    wand(seite.g, (5.002, y0), (5.002, y1), "matt", PUTZ, sockel=(.02, .018, .016))
nische = Zimmer("nische", (-.8, -31), (5, -30.6), 512)     # hinter der Glaswand des zweiten Chefbüros: Holzwand mit Licht von oben
wand(nische.g, (5, -30.62), (-.8, -30.62), "holz", NUSS, sockel=(.02, .018, .016))
wand(nische.g, (-.8, -30.62), (-.8, -31), "matt", PUTZ)
wand(nische.g, (5, -31), (5, -30.62), "matt", PUTZ)
flaeche(nische.g, [(-.8, -31, .001), (5, -31, .001), (5, -30.62, .001), (-.8, -30.62, .001)], "matt", (.10, .10, .10))
flaeche(nische.g, [(-.8, -31, H - .001), (5, -31, H - .001), (5, -30.62, H - .001), (-.8, -30.62, H - .001)][::-1], "matt", (.03, .03, .03))
kiste(nische.w, (2.1, -30.67, H - .03), (5.7, .04, .03), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (2.1, -30.80, H - .05), 60, WW, (5.6, .05), (2.1, -30.62, 1.2))

# ================================================================== Rechnen
if MODUS == "anker":                                       # nur die Orte schreiben
    json.dump(anker, open(os.path.join(AUS, "fluegel.json"), "w"), indent=0)
    sys.exit(0)
alt = chefbuero(os.path.dirname(os.path.abspath(__file__)))
ob = bauen([x for r in zimmer for x in r.gruppen()] + alt)
for r in zimmer:
    print(f"{r.name:9}", {x.name.split('_')[0]: sum(len(f) - 2 for f in x.f) for x in r.gruppen()}, flush=True)
if MODUS == "roh":                                         # nur die Form, zum schnellen Prüfen in der App
    for r in zimmer:
        bpy.ops.object.select_all(action="DESELECT")
        for x in r.gruppen():
            ob[x.name].select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(AUS, f"raum_{r.name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                                  export_all_vertex_colors=False, export_animations=False, export_image_format="NONE")
    sys.exit(0)
bg, env = welt(STADT)
# Der zweite Teamraum steht als Kopie im Bild, damit Flur und Fenster stimmen
W2 = T((14.4, -22, 0)) @ dreh_z(math.pi)
for x in team.gruppen():
    o = bpy.data.objects.new(x.name + "_ost", ob[x.name].data)
    o.matrix_world = W2
    o.visible_diffuse, o.visible_shadow = ob[x.name].visible_diffuse, ob[x.name].visible_shadow
    sc.collection.objects.link(o)
W3 = T((3.2, -36, 0)) @ dreh_z(math.pi / 2)                 # zweites Chefbüro am Ende des Flurs
for x in alt:
    o = bpy.data.objects.new(x.name + "_zwei", ob[x.name].data)
    o.matrix_world = W3
    o.visible_diffuse, o.visible_shadow = ob[x.name].visible_diffuse, ob[x.name].visible_shadow
    if x.name not in ("alt_raum", "alt_moebel", "akz_alt", "warm_alt", "alt_pflanze", "alt_boden"):
        sc.collection.objects.link(o)
sperre = bpy.data.meshes.new("sperre")                     # schließt das Flurende gegen Himmelslicht
sperre.from_pydata([(4.9, -31.3, 0), (7.4, -31.3, 0), (7.4, -31.3, H), (4.9, -31.3, H)], [], [(0, 1, 2, 3)])
o = bpy.data.objects.new("sperre", sperre)
sc.collection.objects.link(o)
for art in ("warm", "akzent"):
    for l in list(lichter[art]):
        if -2 <= l.location.x <= 5 and -15.8 <= l.location.y <= -6.2:
            k = l.copy()
            k.matrix_world = W2 @ Matrix.LocRotScale(l.location, l.rotation_euler, None)
            sc.collection.objects.link(k)
            lichter[art].append(k)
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
    for i, (p, z, w) in enumerate([
            ((7.2, -6.5, 1.65), (7.4, -20, 1.2), 80), ((3.0, -17.2, 1.7), (.2, -22.5, 1.1), 95), ((-1.0, -17.2, 1.7), (4.5, -23, 1.1), 95),
            ((9.7, -17.6, 1.7), (15.5, -22.5, .9), 95), ((15.9, -23.0, 1.8), (10.5, -16.5, 1.0), 95), ((4.6, -25.8, 1.65), (-.5, -30.2, 1.2), 95),
            ((-1.2, -29.6, 1.7), (3.6, -24, 1.2), 95), ((9.8, -25.8, 1.65), (15, -29.8, 1.1), 95), ((7.2, -22.5, 1.65), (7.0, -31, 1.3), 80),
            ((3.9, -2.9, 1.6), (.5, 2.8, 1.5), 90), ((-3.2, -1.2, 1.6), (5.2, .4, 1.8), 85), ((6.9, 0, 1.6), (10.9, .2, 1.3), 70), ((7.6, 4.0, 1.65), (6.6, 12, 1.4), 80)]):
        if NUR and str(i) not in NUR:
            continue
        kamera(p, z, w)
        sc.render.filepath = os.path.join(AUS, f"fl{i:02}.jpg")
        bpy.ops.render.render(write_still=True)
    sys.exit(0)

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "fluegel_backen.py")).read())
