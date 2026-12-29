"""Etage 44: Filmfoyer mit Aufzügen und Popcorn, Animationsstudio mit acht Plätzen und Trickfilmbühne, Kino, Modellgalerie. 120 m südlich des Büros.

Aufruf wie anbau.py:
  python3 filmetage.py vorschau AUS STADT.npy                     Kontrollbilder (NUR=0,3 wählt aus)
  NUR=filmfoyer,atelier python3 filmetage.py backen AUS STADT.npy ASSETS
  FILM=1 NUR=kino,galerie python3 filmetage.py backen AUS STADT.npy ASSETS    dort ist das „Stadtlicht“ der Schein der Leinwand und der Projektion
"""
import os

HIER = os.path.dirname(os.path.abspath(__file__))
q_ = open(os.path.join(HIER, "anbau.py")).read()
exec(q_[:q_.index("# ================================================================== Empfang")].replace("Y0 = -60.0", "Y0 = -120.0").replace("random.seed(43)", "random.seed(44)")
     .replace("aufzug43_", "aufzug44_").replace("aufzugtuer43_", "aufzugtuer44_"))
for n_, fs_ in (("fluegel.py", ("stuhl", "sofa", "rundtisch", "tastatur", "rechner", "regal")), ("dinge.py", ("schrift",)), ("anbau.py", ("neonzahl",))):
    t_ = open(os.path.join(HIER, n_)).read()
    for f_ in fs_:
        i_ = t_.index(f"def {f_}(")
        e_ = t_.index("\n\n\n", i_)
        exec(t_[i_:e_])
FILM = os.environ.get("FILM") == "1"
lichter["film"] = []
schalten_ = schalten


def schalten(bg, a, b, c, farbe=(1, 1, 1)):
    """Im Kino zählt statt der Stadt der Schein der Leinwand, und nur im dritten Durchgang"""
    schalten_(bg, a, b, c and not FILM, farbe)
    for x in lichter["film"]:
        x.hide_render = not (FILM and c and not a and not b)


STRICHE = {"4": [[(.45, 0), (.45, 1), (0, .32), (.62, .32)]],
           "K": [[(0, 0), (0, 1)], [(.55, 1), (0, .42), (.58, 0)]], "I": [[(.28, 0), (.28, 1)]], "N": [[(0, 0), (0, 1), (.58, 0), (.58, 1)]],
           "O": [[(.30 + .30 * math.sin(a), .5 + .5 * math.cos(a)) for a in [i * math.pi / 10 for i in range(21)]]],
           "B": [[(0, 0), (0, 1), (.36, 1), (.52, .88), (.50, .64), (.34, .54), (0, .54)], [(.34, .54), (.58, .42), (.58, .14), (.38, 0), (0, 0)]],
           "L": [[(0, 1), (0, 0), (.52, 0)]], "D": [[(0, 0), (0, 1), (.30, 1), (.56, .78), (.58, .24), (.32, 0), (0, 0)]],
           "F": [[(.54, 1), (0, 1), (0, 0)], [(0, .52), (.44, .52)]], "U": [[(0, 1), (0, .24), (.14, .03), (.30, 0), (.46, .03), (.60, .24), (.60, 1)]],
           "R": [[(0, 0), (0, 1), (.38, 1), (.56, .86), (.54, .62), (.36, .50), (0, .50)], [(.30, .50), (.58, 0)]], "M": [[(0, 0), (0, 1), (.34, .36), (.68, 1), (.68, 0)]], "E": [[(.52, 1), (0, 1), (0, 0), (.52, 0)], [(0, .52), (.42, .52)]], " ": []}


def leuchtschrift(r, text, M, h, dick=.014):
    breite = sum((.82 if c != " " else .5) * h for c in text) - .22 * h
    x = -breite / 2
    for c in text:
        for s in STRICHE[c]:
            rohr(r.a, [M @ V((x + p[0] * h, p[1] * h, 0)) for p in s], dick, "licht_akzent", (1, 1, 1), 8)
        x += (.82 if c != " " else .5) * h
    return breite


SAMT, TIEFROT, MESS = (.17, .012, .016), (.095, .010, .013), (.62, .40, .16)

# ================================================================== Filmfoyer
FN = Y0 + 6.0
foyer = Zimmer("filmfoyer", (5, Y0 - 4), (9.4, FN), 1024)
g = foyer.g
boden(foyer, "estrich", (.050, .046, .050))
decke(foyer, (.16, .15, .15))
wand(g, (9.4, Y0 - 4), (9.4, FN), "matt", (.045, .040, .046), [(2.66, 5.34, 0, 2.24), (7.0, 8.4, 0, 2.4)], sockel=DUNKEL)
for y, b in ((-1.40, .20), (0, .28), (1.40, .20)):
    kiste(g, (9.30, Y0 + y, 1.12), (.18, b, 2.24), "holz", NUSS, .004)
kiste(g, (9.30, Y0, 2.72), (.18, 3.0, .96), "holz", NUSS, .004)
kiste(g, (9.18, Y0, 1.15), (.02, .10, .22), "chrom", MESS, .004)
for i, y in enumerate((-.72, .72)):
    aufzug(foyer, i, Y0 + y)
neonzahl(foyer, "44", T((9.17, Y0 + .42, 2.38)) @ dreh_z(-math.pi / 2) @ R(math.pi / 2, 4, "X"), .62)
fensterwand(foyer, (5, Y0 - 4), (9.4, Y0 - 4), 2.2)
glaswand(foyer, (9.4, FN), (5, FN), (1.6, 2.8))             # zum Animationsstudio
wand(g, (5, FN), (5, Y0 - 4), "stoff", SAMT, [(7.0, 8.4, 0, 2.5)], sockel=DUNKEL)
kiste(g, (7.2, FN + .03, .004), (4.44, .12, .008), "stahl", DUNKEL, .002)      # Schwelle und Sturz zwischen Foyer und Studio
kiste(g, (7.2, FN + .03, H - .01), (4.44, .12, .06), "stahl", DUNKEL, .002)
for x in (4.99, 9.41):
    kiste(g, (x, FN + .03, H / 2), (.04, .12, H), "stahl", DUNKEL, .002)
TX, T0, T1 = 5.0, Y0 - 2.4, Y0 - 1.0                        # Durchgang ins Kino
zarge(g, (4.95, T0), (4.95, T1), h=2.5, tief=.20, farbe=(.30, .19, .07))
flaeche(g, [(4.86, T0, .001), (5.04, T0, .001), (5.04, T1, .001), (4.86, T1, .001)], "stoff", TIEFROT)
for s, y in ((1, T0), (-1, T1)):                            # Portiere aus Samt, zur Seite gerafft
    for k in range(6):
        w = .030 + .010 * (k % 2)
        yy = y + s * (.035 + k * .045)
        rohr(g, [(5.05, yy, 2.62), (5.055 + .02 * (k % 2), yy - s * k * .012, 1.25), (5.05, yy - s * k * .004, .02)], [w, w * .72, w * 1.1], "stoff", SAMT, 8, False)
    kiste(g, (5.06, y + s * .13, 1.25), (.09, .24, .05), "chrom", MESS, .01)
rohr(g, [(5.05, T0 - .25, 2.64), (5.05, T1 + .25, 2.64)], .018, "chrom", MESS, 10)
leuchtschrift(foyer, "KINO", T((5.03, (T0 + T1) / 2, 2.80)) @ dreh_z(math.pi / 2) @ R(math.pi / 2, 4, "X"), .36, .015)
licht("akzent", "AREA", (5.25, (T0 + T1) / 2, 2.95), 12, groesse=(1.3, .05), ziel=(6.4, (T0 + T1) / 2, 0))
# Läufer vom Aufzug zum Kino, mit Absperrkordeln
kiste(g, (7.0, (T0 + T1) / 2, .006), (3.9, 1.10, .012), "stoff", TIEFROT, .003)
for s in (-1, 1):
    kiste(g, (7.0, (T0 + T1) / 2 + s * .56, .007), (3.9, .025, .014), "chrom", MESS, .003)
    ps = [(5.55, (T0 + T1) / 2 + s * .74), (6.75, (T0 + T1) / 2 + s * .74), (7.95, (T0 + T1) / 2 + s * .74)]
    for x, y in ps:
        dreh(g, [(0, 0), (.15, 0), (.15, .012), (.05, .03), (.018, .05), (.018, .90), (.035, .93), (.035, .96), (0, .985)], "chrom", MESS, 20, T((x, y, 0)))
    for (x0, y0), (x1, y1) in zip(ps, ps[1:]):
        rohr(g, [(x0 + (x1 - x0) * t, y0, .90 - .26 * 4 * t * (1 - t)) for t in [i / 12 for i in range(13)]], .019, "stoff", SAMT, 8, False)
# Drei Schaukästen, die Plakate hängt die App hinein
for i, y in enumerate((Y0 - .35, Y0 + .67, Y0 + 1.69)):
    kiste(g, (5.03, y, 1.62), (.06, .90, 1.28), "gloss", LACK, .008)
    for s in (-1, 1):
        kiste(foyer.w, (5.064, y + s * .425, 1.62), (.008, .016, 1.20), "licht_warm", (1, 1, 1))
        kiste(foyer.w, (5.064, y, 1.62 + s * .615), (.008, .84, .016), "licht_warm", (1, 1, 1))
    licht("warm", "AREA", (5.09, y, 1.62), 7, NW, (.8, 1.1), (6.5, y, 1.4))
    ort(f"filmplakat{i}", (5.063, y, 1.62), (1, 0, 0))
    anker[f"filmplakat{i}"].append(.78)
# Durchgang nach Osten zur Modellgalerie, über der Öffnung ein Schriftzug
D0, D1, GX = Y0 + 3.0, Y0 + 4.4, 11.1
wand(g, (9.38, D0), (GX, D0), "matt", (.020, .024, .034), z1=2.4)
wand(g, (GX, D1), (9.38, D1), "matt", (.020, .024, .034), z1=2.4)
flaeche(g, [(9.38, D0, 0), (GX, D0, 0), (GX, D1, 0), (9.38, D1, 0)], "gummi", (.030, .032, .038))
flaeche(g, [(9.38, D1, 2.4), (GX, D1, 2.4), (GX, D0, 2.4), (9.38, D0, 2.4)], "matt", (.020, .024, .034))
for x in (9.62, 10.24, 10.86):                              # Tor aus Licht
    for y in (D0 + .012, D1 - .012):
        kiste(foyer.a, (x, y, 1.2), (.016, .010, 2.36), "licht_akzent", (1, 1, 1))
    kiste(foyer.a, (x, (D0 + D1) / 2, 2.388), (.016, D1 - D0, .010), "licht_akzent", (1, 1, 1))
    licht("akzent", "AREA", (x, (D0 + D1) / 2, 2.36), 5, groesse=(.03, 1.3), ziel=(x, (D0 + D1) / 2, 0))
leuchtschrift(foyer, "MODELLE", T((9.37, (D0 + D1) / 2, 2.62)) @ dreh_z(-math.pi / 2) @ R(math.pi / 2, 4, "X"), .26, .011)
# Popcorntresen
PY = Y0 + 3.95
kiste(g, (5.36, PY, .50), (.66, 2.30, 1.0), "holz", NUSS, .012)
kiste(g, (5.38, PY, 1.02), (.74, 2.40, .045), "gloss", (.055, .050, .052), .008)
kiste(g, (5.70, PY, .045), (.03, 2.20, .09), "satin", LACK, .004)
kiste(foyer.a, (5.742, PY, .985), (.006, 2.3, .010), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (5.80, PY, .95), 6, groesse=(2.2, .03), ziel=(6.1, PY, 0))
for k in range(9):
    kiste(g, (5.695, PY - 1.0 + k * .25, .52), (.012, .10, .82), "satin", SAMT if k % 2 else (.60, .56, .47), .004)
MY = PY + .62
for sx in (-1, 1):
    for sy in (-1, 1):
        kiste(g, (5.36 + sx * .22, MY + sy * .30, 1.42), (.022, .022, .76), "chrom", MESS, .003)
kiste(g, (5.36, MY, 1.085), (.50, .66, .08), "satin", SAMT, .010)
kiste(g, (5.36, MY, 1.83), (.52, .68, .09), "satin", SAMT, .012)
dreh(g, [(.30, 0), (.20, .10), (.06, .16), (0, .17)], "satin", SAMT, 28, T((5.36, MY, 1.875)))
kugel(g, (5.36, MY, 2.06), .03, "chrom", MESS, 14, 8)
for sx in (-1, 1):
    flaeche(foyer.glas, [(5.36 + sx * .22, MY - .29, 1.13), (5.36 + sx * .22, MY + .29, 1.13), (5.36 + sx * .22, MY + .29, 1.78), (5.36 + sx * .22, MY - .29, 1.78)], "glas_innen", (1, 1, 1))
for sy in (-1, 1):
    flaeche(foyer.glas, [(5.15, MY + sy * .30, 1.13), (5.57, MY + sy * .30, 1.13), (5.57, MY + sy * .30, 1.78), (5.15, MY + sy * .30, 1.78)], "glas_innen", (1, 1, 1))
dreh(g, [(.075, 0), (.12, .06), (.13, .13), (.125, .14), (.10, .13)], "chrom", CHROM, 24, T((5.36, MY, 1.55)))
rohr(g, [(5.36, MY, 1.70), (5.36, MY, 1.80)], .010, "chrom", CHROM, 8)
kiste(foyer.w, (5.36, MY, 1.778), (.30, .44, .012), "licht_warm", (1, 1, 1))
licht("warm", "AREA", (5.36, MY, 1.76), 9, WW, (.3, .4), (5.36, MY, 1.1))
MAIS = [(.78, .66, .38), (.82, .72, .48), (.74, .58, .28)]
kugel(g, (5.36, MY, 1.12), .20, "matt", MAIS[0], 18, 8, None, .62)
for k in range(150):
    a, r_ = random.uniform(0, 6.283), math.sqrt(random.random()) * .19
    z = 1.12 + .125 * math.sqrt(max(0, 1 - (r_ / .205) ** 2))
    kugel(g, (5.36 + math.cos(a) * r_ * .98, MY + math.sin(a) * r_ * 1.3, z - (.05 if r_ > .17 else 0) + random.uniform(-.004, .010)), random.uniform(.010, .016), "matt", random.choice(MAIS), 6, 4)


def tuete(p, voll=True, k=1.0):
    """Gestreifter Becher, oben Popcorn"""
    M = T(p)
    n = 16
    for i in range(n):
        a0, a1 = i * 2 * math.pi / n, (i + 1) * 2 * math.pi / n
        e_ = [M @ V((math.cos(a) * r_ * k, math.sin(a) * r_ * k, z * k)) for a, r_, z in ((a0, .048, 0), (a1, .048, 0), (a1, .070, .17), (a0, .070, .17))]
        flaeche(g, e_, "satin", SAMT if i % 2 else (.66, .62, .54))
    if voll:
        for _ in range(26):
            a, r_ = random.uniform(0, 6.283), math.sqrt(random.random()) * .062
            kugel(g, M @ V((math.cos(a) * r_ * k, math.sin(a) * r_ * k, (.172 + .035 * (1 - (r_ / .066) ** 2)) * k)), .0135 * k, "matt", random.choice(MAIS), 6, 4)


for x, y, v_ in ((5.52, PY - .15, True), (5.44, PY - .36, True), (5.58, PY - .50, True), (5.26, PY + .05, False)):
    tuete((x, y, 1.045), v_)
for k in range(5):
    tuete((5.24, PY - .28, 1.045 + k * .028), False)
zyl(g, (5.32, PY - .82, 1.045), .085, .17, "chrom", CHROM, 24, None, .01)          # Klingel und Kasse
dreh(g, [(.05, 0), (.05, .012), (.042, .016), (.034, .034), (0, .044)], "chrom", MESS, 20, T((5.56, PY - .90, 1.043)))
kiste(g, (8.3, Y0 - 3.45, .22), (1.8, .58, .44), "holz", NUSS, .015)
kissen(g, (8.3, Y0 - 3.45, .50), (1.76, .56, .14), "stoff", SAMT)
topf(g, (5.5, Y0 - 3.45, 0), .24, .40, (.05, .05, .055), "gloss")
for y in (-2.7, .6, 4.2):
    linie(foyer, (5.3, Y0 + y), (9.1, Y0 + y), watt=5)
spot(foyer, 7.2, Y0 - 1.7, 80)
spot(foyer, 6.4, PY, 65, (5.5, PY, 1.0))
spot(foyer, 7.4, Y0 + 2.2, 60)
spot(foyer, 6.3, Y0 + .7, 55, (5.0, Y0 + .7, 1.6))
schalter(foyer, "filmfoyer", (9.39, Y0 - 1.95, 1.15), (-1, 0, 0))

# ================================================================== Kino
KU, KO, KX, KE, HK = Y0 - 4.0, Y0 + 5.0, -8.0, 4.9, 5.2
KM = (KU + KO) / 2
kino = Zimmer("kino", (KX, KU), (KE, KO), 2048)
g = kino.g
boden(kino, "stoff", (.052, .010, .013))
decke(kino, (.010, .010, .014), "matt", h=HK)
wand(g, (KX, KU), (KE, KU), "stoff", TIEFROT, z1=HK)
wand(g, (KE, KO), (KX, KO), "stoff", TIEFROT, z1=HK)
wand(g, (KE, KU), (KE, KO), "stoff", TIEFROT, [(T0 - KU, T1 - KU, 0, 2.5)], z1=HK)
wand(g, (KX, KO), (KX, KU), "matt", (.008, .008, .010), z1=HK)
# Leinwand mit schwarzem Rahmen, davor eine flache Bühne
LB, LZ = 7.4, 2.72
LH = LB * 9 / 16
ort("kino1", (KX + .30, KM, LZ), (1, 0, 0))
anker["kino1"].append(LB)
kiste(g, (KX + .27, KM, LZ), (.03, LB + .16, LH + .16), "satin", (.006, .006, .007), .006)
for s in (-1, 1):
    kiste(g, (KX + .30, KM + s * (LB / 2 + .10), LZ), (.09, .16, LH + .34), "stoff", (.010, .010, .012), .004)
    kiste(g, (KX + .30, KM, LZ + s * (LH / 2 + .10)), (.09, LB + .34, .16), "stoff", (.010, .010, .012), .004)
x = bpy.data.lights.new("film", "AREA")
x.shape, x.size, x.size_y, x.energy = "RECTANGLE", LB, LH, 210
x = bpy.data.objects.new("film", x)
x.location = (KX + .36, KM, LZ)
x.rotation_euler = V((1, 0, 0)).to_track_quat("-Z", "Y").to_euler()
x.visible_camera = False
sc.collection.objects.link(x)
lichter["film"].append(x)
kiste(g, (KX + .62, KM, .19), (1.24, KO - KU, .38), "tischholz", (.035, .020, .014), .012)
kiste(kino.a, (KX + 1.246, KM, .335), (.006, KO - KU - .3, .010), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (KX + 1.30, KM, .33), 16, groesse=(KO - KU - .4, .03), ziel=(KX + 2.0, KM, 0))
kiste(kino.a, (KX + 1.05, KM, .386), (.03, LB + .6, .010), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (KX + 1.05, KM, .40), 30, groesse=(LB + .4, .03), ziel=(KX + .6, KM, 2.4))
# Sofitte und Schiene, der Vorhang selbst kommt aus der App
kiste(g, (KX + .72, KM, HK - .16), (.62, KO - KU, .32), "stoff", SAMT, .02)
for k in range(56):
    y = KU + .08 + k * (KO - KU - .16) / 55
    rohr(g, [(KX + 1.03, y, HK), (KX + 1.05, y, HK - .34), (KX + 1.04, y, HK - .46 - .05 * math.sin(k * 1.35) ** 2)], .055, "stoff", SAMT, 6, False)
rohr(g, [(KX + .78, KU + .05, HK - .36), (KX + .78, KO - .05, HK - .36)], .016, "stahl", DUNKEL, 8)
ort("vorhang", (KX + .78, KM, HK - .38), (1, 0, 0))
# Reihen: vorn eben, dahinter zwei Stufen; die Gänge an den Seiten bleiben auf Bodenhöhe
RB = 5.60
REIHEN = [(-1.70, 0.0), (.30, .26), (2.30, .52)]
for x0, x1, h in ((-.62, 1.38, .26), (1.38, 3.40, .52)):
    kiste(g, ((x0 + x1) / 2, KM, h / 2), (x1 - x0, RB + .35, h), "stoff", (.060, .012, .015), .006)
    kiste(g, (x0 + .015, KM, h - .012), (.05, RB + .36, .03), "chrom", MESS, .004)
    kiste(kino.a, (x0 - .006, KM, h - .045), (.006, RB + .2, .010), "licht_akzent", (1, 1, 1))
    licht("akzent", "AREA", (x0 - .03, KM, h - .05), 2.4, groesse=(RB, .02), ziel=(x0 - .4, KM, 0))
    for s in (-1, 1):
        kiste(kino.a, ((x0 + x1) / 2, KM + s * (RB / 2 + .181), .05), (x1 - x0 - .1, .006, .010), "licht_akzent", (1, 1, 1))
        licht("akzent", "AREA", ((x0 + x1) / 2, KM + s * (RB / 2 + .21), .06), 3, groesse=(x1 - x0 - .2, .02), ziel=((x0 + x1) / 2, KM + s * (RB / 2 + .6), 0))


def kinosessel(S, f):
    """Breiter Sessel, Blick nach +x"""
    kiste(g, (-.02, 0, .15), (.60, .62, .22), "satin", (.018, .018, .020), .02, S)
    kissen(g, (.06, 0, .36), (.66, .64, .20), "leder", f, S, .07)
    B = S @ T((-.28, 0, .40)) @ R(-.24, 4, "Y")
    kissen(g, (0, 0, .34), (.20, .64, .72), "leder", f, B, .08)
    kissen(g, (.055, 0, .62), (.15, .50, .20), "leder", tuple(c * 1.12 for c in f), B, .07)
    for z in (.18, .40):
        kiste(g, (.098, 0, z), (.006, .50, .010), "satin", tuple(c * .45 for c in f), 0, B)
    kissen(g, (.40, 0, .22), (.12, .60, .26), "leder", f, S, .05)


def lehne(S):
    kissen(g, (.02, 0, .44), (.74, .20, .34), "leder", (.075, .018, .014), S, .05)
    zyl(g, (.30, 0, .60), .046, .018, "chrom", MESS, 20, S)
    zyl(g, (.30, 0, .605), .037, .015, "matt", (.006, .006, .007), 18, S)


for x, h in REIHEN:
    S = T((x, KM, h)) @ dreh_z(math.pi)
    for k in range(5):
        kinosessel(S @ T((0, (k - 2) * 1.06, 0)), (.24, .045, .028))
    for k in range(6):
        lehne(S @ T((0, (k - 2.5) * 1.06, 0)))
tuete((-1.70 - .30, KM + .53, .615), True, .62)
tuete((.30 - .30, KM - .53, .26 + .615), True, .62)
# Seitenwände: Rippen aus Nussbaum und Wandleuchten
for s, y in ((1, KU), (-1, KO)):
    kiste(g, ((KX + KE) / 2 + .6, y + s * .03, .16), (KE - KX - 1.4, .06, .32), "holz", NUSS, .006)
    k = 0
    xx = KX + 1.6
    while xx < KE - .15:
        if (k + 3) % 7:
            kiste(g, (xx, y + s * .045, 2.62), (.055, .09, 4.40), "holz", (.12, .056, .028), .006)
        else:
            kiste(g, (xx, y + s * .05, 2.10), (.17, .10, .62), "chrom", MESS, .012)
            for o_ in (-1, 1):
                kiste(kino.w, (xx, y + s * .055, 2.10 + o_ * .312), (.13, .07, .006), "licht_warm", (1, 1, 1))
                licht("warm", "SPOT", (xx, y + s * .11, 2.10 + o_ * .34), 95, WW, (.03,), (xx, y + s * .20, 2.10 + o_ * 3), 95, .7)
        xx += .30
        k += 1
for x, y in ((3.9, KM - 2.4), (3.9, KM + 2.2), (1.6, KM - 1.5), (1.6, KM + 1.5), (-.6, KM - 2.6), (-.6, KM + 2.6), (-3.6, KM - 2.2), (-3.6, KM + 2.2)):
    zyl(kino.w, (x, y, HK - .012), .05, .008, "licht_warm", (1, 1, 1), 16)
    zyl(g, (x, y, HK - .03), .068, .03, "chrom", MESS, 18)
    licht("warm", "SPOT", (x, y, HK - .05), 520, WW, (.05,), (x, y, 0), 80, .9)
for _ in range(260):                                        # Sternenhimmel
    x, y = random.uniform(KX + 1.6, KE - .2), random.uniform(KU + .2, KO - .2)
    s = random.choice((.007, .008, .010, .014))
    kiste(kino.a, (x, y, HK - .003), (s, s, .004), "licht_akzent", (1, 1, 1))
# Vorführfenster
kiste(g, (KE - .02, KM, 3.55), (.05, .84, .50), "satin", LACK, .01)
kiste(g, (KE - .05, KM, 3.55), (.03, .62, .30), "gloss", (.02, .02, .025), .006)
zyl(g, (0, 0, 0), .085, .05, "chrom", CHROM, 26, T((KE - .06, KM, 3.55)) @ R(-math.pi / 2, 4, "Y"), .008)
zyl(g, (0, 0, 0), .066, .053, "gloss", (.03, .035, .06), 26, T((KE - .06, KM, 3.55)) @ R(-math.pi / 2, 4, "Y"))
ort("projektor", (KE - .12, KM, 3.55), (-1, 0, 0))
flaeche(g, [(4.70, T0, .0015), (4.90, T0, .0015), (4.90, T1, .0015), (4.70, T1, .0015)], "stoff", TIEFROT)
schalter(kino, "kino", (KE - .007, T1 + .35, 1.15), (-1, 0, 0))

# ================================================================== Animationsstudio
AU, AO, AW, AE = Y0 + 6.06, Y0 + 16.3, -3.5, 11.5
at = Zimmer("atelier", (AW, AU), (AE, AO), 2048)
g = at.g
boden(at, "parkett", (.30, .19, .105))
decke(at, (.40, .39, .38))
wand(g, (AW, AU), (5, AU), "matt", (.055, .075, .092), sockel=DUNKEL)
wand(g, (9.4, AU), (AE, AU), "matt", (.055, .075, .092), sockel=DUNKEL)
wand(g, (AW, AO), (AW, AU), "beton", (.27, .265, .26), sockel=DUNKEL)
fensterwand(at, (AE, AU), (AE, AO), 2.4)
fensterwand(at, (AE, AO), (AW, AO), 2.5)


def arbeitsplatz(i, x, y):
    """Zeichenplatz, Blick nach Norden: M ist der Tisch, +x die Blickrichtung"""
    M = T((x, y, 0)) @ dreh_z(math.pi / 2)
    ort(f"atelier_platz{i}", M @ V((-1.12, 0, 0)), (0, 1, 0))
    schirmrahmen(at, f"atelier_pc{i}", M @ V((.20, 0, 1.40)), (0, -1, 0), 1.15, False)
    rohr(g, [M @ V((.28, 0, .76)), M @ V((.28, 0, 1.38))], .024, "stahl", DUNKEL, 12)
    kiste(g, (.25, 0, 1.36), (.05, .14, .14), "stahl", DUNKEL, .005, M)
    kiste(g, (.26, 0, .756), (.22, .34, .012), "stahl", DUNKEL, .004, M)
    kiste(g, (0, 0, .735), (.86, 1.80, .034), "tischholz", EICHE, .006, M)
    kiste(at.a, (-.42, 0, .712), (.008, 1.72, .008), "licht_akzent", (1, 1, 1), 0, M)
    for s in (-1, 1):
        kiste(g, (0, s * .84, .36), (.70, .045, .70), "stahl", (.40, .39, .37), .005, M)
        kiste(g, (0, s * .84, .015), (.80, .06, .03), "stahl", (.40, .39, .37), .005, M)
    kiste(g, (.426, 0, .52), (.014, 1.64, .36), "stoff", BUNT_[i % 4], .004, M)
    # Zeichentablett schräg auf dem Tisch, Stift, Skizzen
    K = M @ T((-.20, -.05, .795)) @ R(-.22, 4, "Y")
    kiste(g, (0, 0, 0), (.32, .56, .018), "gloss", (.018, .019, .022), .006, K)
    kiste(at.a, (0, 0, .0095), (.25, .46, .0015), "licht_akzent", (1, 1, 1), 0, K) if i % 3 == 0 else kiste(g, (0, 0, .0095), (.25, .46, .0015), "satin", (.42, .44, .46), 0, K)
    kiste(g, (.10, 0, -.034), (.03, .40, .050), "satin", (.03, .03, .033), .004, K)
    rohr(g, [K @ V((-.04, .06, .014)), K @ V((-.10, .11, .125))], [.0025, .006], "satin", (.03, .03, .034), 8)
    tastatur(g, M @ T((-.18, .56, .752)) @ Matrix.Scale(.72, 4))
    for k in range(3):
        a = random.uniform(-.3, .3)
        P = M @ T((.10 + random.uniform(-.05, .05), -.62 + k * .10, .7535 + k * .0012)) @ dreh_z(a)
        kiste(g, (0, 0, 0), (.15, .21, .001), "matt", (.74, .72, .66), 0, P)
        for z in range(3):
            kiste(g, (-.045 + z * .045, 0, .0008), (.034, .17, .0006), "matt", random.choice([(.30, .30, .31), (.52, .20, .08), (.10, .26, .30), (.56, .42, .16)]), 0, P)
    dreh(g, [(.036, 0), (.040, .002), (.040, .095), (.036, .095), (.034, .01), (0, .008)], "satin", BUNT_[(i + 1) % 4], 20, M @ T((.16, -.80, .752)))
    for k in range(6):
        a, r_ = k * 1.05, .018
        rohr(g, [M @ T((.16, -.80, .762)) @ V((math.cos(a) * r_ * .5, math.sin(a) * r_ * .5, 0)), M @ T((.16, -.80, .762)) @ V((math.cos(a) * .034, math.sin(a) * .034, .15 + .01 * (k % 3)))], .0035, "satin", BUNT[(k + i) % len(BUNT)], 6)
    stuhl(g, M @ T((-1.18, 0, 0)), BUNT_[i % 4])
    pendel(at, *(M @ V((-.55, 0, 0)))[:2], 2.35, 32, .22, (.60, .57, .50) if i % 2 else (.10, .22, .25), "satin")


BUNT_ = [(.44, .13, .035), (.045, .17, .19), (.40, .27, .09), (.17, .13, .27)]
for i in range(8):
    arbeitsplatz(i, 2.1 + (i % 4) * 2.4, Y0 + (10.3 if i < 4 else 13.7))
licht("akzent", "AREA", (5.7, Y0 + 10.0, .70), 24, groesse=(8.6, .6), ziel=(5.7, Y0 + 10.0, 0))
licht("akzent", "AREA", (5.7, Y0 + 13.4, .70), 24, groesse=(8.6, .6), ziel=(5.7, Y0 + 13.4, 0))
# Storyboardwand: Korkplatte mit Licht, der große Schirm zeigt die Bilder des Projekts
kiste(g, (2.55, AU + .020, 1.66), (4.50, .035, 2.36), "matt", (.40, .245, .125), .004)
for z in (.47, 2.85):
    kiste(g, (2.55, AU + .024, z), (4.56, .05, .05), "holz", NUSS, .005)
for x in (.29, 4.81):
    kiste(g, (x, AU + .024, 1.66), (.05, .05, 2.43), "holz", NUSS, .005)
schirmrahmen(at, "storyboard", (2.55, AU + .085, 1.66), (0, 1, 0), 3.55, False)
kiste(at.w, (2.55, AU + .20, 2.95), (4.2, .03, .012), "licht_warm", (1, 1, 1))
kiste(g, (2.55, AU + .20, 2.975), (4.3, .07, .035), "stahl", DUNKEL, .004)
licht("warm", "AREA", (2.55, AU + .20, 2.93), 38, WW, (4.2, .04), (2.55, AU + .05, 1.4))
for i in range(16):                                         # Skizzen rund um den Schirm
    if i < 8:
        x, z = .52 + (i % 2) * .16 + random.uniform(-.02, .02), .72 + (i // 2) * .56
    else:
        x, z = 4.44 + (i % 2) * .16 + random.uniform(-.02, .02), .72 + ((i - 8) // 2) * .56
    P = T((x, AU + .040 + i * .0006, z)) @ R(-math.pi / 2, 4, "X") @ dreh_z(random.uniform(-.12, .12))
    kiste(g, (0, 0, 0), (.19, .135, .0012), "matt", (.76, .74, .68), 0, P)
    c1, c2 = random.sample([(.09, .24, .28), (.55, .20, .06), (.55, .42, .15), (.22, .15, .33), (.13, .15, .20)], 2)
    kiste(g, (0, .012, .0009), (.165, .088, .0008), "matt", c1, 0, P)
    kugel(g, (random.uniform(-.05, .05), .004, .0010), random.uniform(.014, .026), "matt", c2, 12, 6, P, .05)
    kiste(g, (-.02, -.048, .0009), (.11, .005, .0006), "matt", (.25, .25, .27), 0, P)
    kugel(g, (0, .058, .006), .0055, "gloss", random.choice([(.5, .04, .03), (.6, .42, .06), (.05, .2, .4)]), 8, 6, P)
schirmrahmen(at, "tv_atelier", (-.75, AU + .06, 1.70), (0, 1, 0), 1.80)
kiste(at.a, (-.75, AU + .012, 1.70), (1.91, .012, 1.11), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (-.75, AU + .12, 2.34), 7, groesse=(1.7, .03), ziel=(-.75, AU, 3.0))
leuchtschrift(at, "BILD FUR BILD", T((AW + .04, Y0 + 11.0, 2.78)) @ dreh_z(math.pi / 2) @ R(math.pi / 2, 4, "X"), .30, .013)
for k in (-1, 1):                                           # die Punkte auf dem Ü
    kugel(at.a, V((AW + .04, Y0 + 11.0, 2.78 + .335)) + V((0, (-.5 * (sum((.82 if c != " " else .5) * .30 for c in "BILD FUR BILD") - .066) + (4 * .82 + .5 + .82) * .30 + .09 + k * .045), 0)), .013, "licht_akzent", (1, 1, 1), 10, 6)
# Trickfilmbühne: Hohlkehle, Tisch mit Miniaturwelt, Kamera, Softboxen
HY0, HY1 = Y0 + 8.7, Y0 + 13.3
prof = [(AW + .07, 2.55)] + [(AW + .07, 2.55 - 1.55 * i / 6) for i in range(1, 7)] + [(AW + .07 + .85 * (1 - math.cos(a)), 1.0 - .985 * math.sin(a)) for a in [i * math.pi / 24 for i in range(1, 13)]] + [(AW + 2.55, .015)]
for (x0, z0), (x1, z1) in zip(prof, prof[1:]):
    n = V((z0 - z1, 0, x1 - x0)).normalized()
    g.netz([V((x0, HY0, z0)), V((x1, HY0, z1)), V((x1, HY1, z1)), V((x0, HY1, z0))], [n] * 4, [(0, 1, 2, 3)], "matt", (.72, .36, .12))
rohr(g, [(AW + .10, HY0 - .10, 2.58), (AW + .10, HY1 + .10, 2.58)], .045, "satin", (.62, .60, .56), 14)
BT = T((AW + 1.45, Y0 + 11.0, 0))
kiste(g, (0, 0, .80), (.95, 1.75, .05), "holz", EICHE, .006, BT)
for a in (-1, 1):
    for b in (-1, 1):
        kiste(g, (a * .40, b * .78, .39), (.06, .06, .78), "holz", EICHE, .004, BT)
kiste(g, (0, 0, .835), (.86, 1.62, .02), "stoff", (.13, .24, .10), .006, BT)
HUEGEL = ((-.24, -.50, .30, .55, (.12, .25, .11)), (-.30, .10, .36, .42, (.10, .21, .10)), (-.22, .58, .28, .60, (.15, .28, .12)))
for x, y, r_, s, f in HUEGEL:
    kugel(g, (x, y, .835), r_, "matt", f, 22, 12, BT, s)
for x, y, h in ((-.10, -.62, .20), (-.02, -.40, .26), (.08, .60, .24), (-.06, .74, .18), (-.30, -.18, .16)):
    z = max([.843] + [.832 + s * math.sqrt(max(0, r_ * r_ - (x - a) ** 2 - (y - b) ** 2)) for a, b, r_, s, _ in HUEGEL])
    zyl(g, (x, y, z), .010, h * .4, "stamm", (.16, .09, .05), 8, BT)
    for k in range(3):
        dreh(g, [(h * (.30 - k * .075), 0), (h * .04, h * .42), (0, h * .44)], "matt", (.05, .16 + .02 * k, .11), 14, BT @ T((x, y, z + h * (.28 + .26 * k))))
H_ = BT @ T((.02, .22, .845)) @ dreh_z(.35)                 # Häuschen
kiste(g, (0, 0, .07), (.17, .20, .14), "satin", (.66, .60, .48), .004, H_)
for s in (-1, 1):
    flaeche(g, [H_ @ V(p) for p in (((s * .115, -.125, .125), (s * .115, .125, .125), (0, .125, .225), (0, -.125, .225)) if s > 0 else ((-.115, .125, .125), (-.115, -.125, .125), (0, -.125, .225), (0, .125, .225)))], "satin", (.42, .10, .04))
flaeche(g, [H_ @ V(p) for p in ((-.085, .1005, .14), (0, .1005, .215), (.085, .1005, .14))], "satin", (.66, .60, .48))
flaeche(g, [H_ @ V(p) for p in ((.085, -.1005, .14), (0, -.1005, .215), (-.085, -.1005, .14))], "satin", (.66, .60, .48))
kiste(g, (.086, .04, .045), (.004, .05, .09), "satin", (.16, .08, .04), .001, H_)
kiste(at.w, (.087, -.045, .085), (.004, .05, .045), "licht_warm", (1, 1, 1), 0, H_)


def knete(M, f, k=1.0, blick=0.0, arm=.5):
    """Eigene kleine Knetfigur: runder Bauch, kurze Beine, ein Fühler mit Kugel"""
    M = M @ Matrix.Scale(k, 4)
    for s in (-1, 1):
        kissen(g, (.012, s * .026, .012), (.052, .034, .024), "satin", tuple(c * .6 for c in f), M, .010)
        rohr(g, [M @ V((0, s * .024, .02)), M @ V((0, s * .026, .05))], .013, "satin", f, 10)
        rohr(g, [M @ V((0, s * .050, .105)), M @ V((.012, s * .078, .105 + .03 * arm * s)), M @ V((.022, s * .092, .105 + .075 * arm * s))], [.013, .011, .012], "satin", f, 10)
    dreh(g, [(0, .035), (.036, .040), (.058, .066), (.060, .092), (.048, .125), (.040, .150), (.043, .175), (.038, .200), (.020, .216), (0, .220)], "satin", f, 26, M)
    for s in (-1, 1):
        a = blick + s * .42
        p = V((math.cos(a) * .036, math.sin(a) * .036, .178))
        kugel(g, p, .0145, "satin", (.80, .79, .75), 14, 8, M)
        kugel(g, p + V((math.cos(blick) * .0098, math.sin(blick) * .0098, .001)), .0072, "gloss", (.01, .01, .012), 12, 7, M)
    rohr(g, [M @ V((math.cos(blick) * .041 + math.sin(blick) * t * -.018, math.sin(blick) * .041 + math.cos(blick) * t * .018, .147 - .006 * (1 - t * t))) for t in (-1, -.5, 0, .5, 1)], .0022, "satin", (.05, .02, .02), 6)
    rohr(g, [M @ V((0, 0, .215)), M @ V((-.006, .004, .245)), M @ V((.004, .010, .272))], .0035, "satin", tuple(c * .7 for c in f), 7)
    kugel(g, (.005, .011, .280), .013, "gloss", (.70, .42, .08), 14, 8, M)


knete(BT @ T((.26, -.16, .845)), (.05, .30, .33), 1.0, .3, .9)
knete(BT @ T((.22, .12, .845)) @ dreh_z(-.5), (.52, .17, .05), .86, -.2, -.4)
knete(BT @ T((.30, -.52, .845)) @ dreh_z(.4), (.46, .33, .08), .74, .1, .2)
SK = T((AW + 3.05, Y0 + 10.85, 0))                          # Kamera auf dem Stativ, Blick nach Westen
for k in range(3):
    a = k * 2.094 + .5
    rohr(g, [SK @ V((0, 0, 1.02)), SK @ V((math.cos(a) * .34, math.sin(a) * .34, .01))], .014, "stahl", DUNKEL, 8)
rohr(g, [SK @ V((0, 0, .95)), SK @ V((0, 0, 1.12))], .022, "stahl", DUNKEL, 12)
kiste(g, (.02, 0, 1.22), (.22, .13, .15), "satin", (.025, .026, .030), .014, SK)
kiste(g, (.10, 0, 1.32), (.10, .07, .05), "satin", (.025, .026, .030), .010, SK)
zyl(g, (0, 0, 0), .052, .16, "gloss", (.02, .02, .024), 24, SK @ T((-.09, 0, 1.22)) @ R(-math.pi / 2, 4, "Y"), .006)
zyl(g, (0, 0, .155), .044, .008, "gloss", (.05, .06, .10), 24, SK @ T((-.09, 0, 1.22)) @ R(-math.pi / 2, 4, "Y"))
kugel(at.a, (.135, .05, 1.27), .006, "licht_akzent", (1, 1, 1), 8, 6, SK)
for s in (-1, 1):                                           # Softboxen
    p, z = V((AW + 2.55, Y0 + 11.0 + s * 1.95, 0)), V((AW + 1.35, Y0 + 11.0, .95))
    for k in range(3):
        a = k * 2.094 + s
        rohr(g, [p + V((0, 0, .50)), p + V((math.cos(a) * .36, math.sin(a) * .36, .01))], .010, "stahl", DUNKEL, 7)
    rohr(g, [p + V((0, 0, .10)), p + V((0, 0, 1.92))], .013, "stahl", DUNKEL, 8)
    d = (z - (p + V((0, 0, 1.95)))).normalized()
    re = d.cross(V((0, 0, 1))).normalized()
    ob_ = re.cross(d)
    M = Matrix([[re.x, ob_.x, -d.x, p.x], [re.y, ob_.y, -d.y, p.y], [re.z, ob_.z, -d.z, 1.95], [0, 0, 0, 1]])
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        e_ = [M @ V((a[0] * .34, a[1] * .34, -.20)), M @ V((b[0] * .34, b[1] * .34, -.20)), M @ V((b[0] * .07, b[1] * .07, .12)), M @ V((a[0] * .07, a[1] * .07, .12))]
        flaeche(g, e_, "satin", (.02, .02, .022))
        flaeche(g, e_[::-1], "satin", (.55, .55, .55))
    kiste(at.w, (0, 0, -.195), (.65, .65, .010), "licht_warm", (1, 1, 1), 0, M)
    licht("warm", "AREA", M @ V((0, 0, -.22)), 42, NW, (.6, .6), z)
KL = T((AW + 2.75, Y0 + 9.55, .0)) @ dreh_z(.6)              # Klappe auf einem Hocker
zyl(g, (0, 0, .46), .19, .04, "holz", EICHE, 26, KL, .008)
for k in range(3):
    a = k * 2.094
    rohr(g, [KL @ V((math.cos(a) * .11, math.sin(a) * .11, .46)), KL @ V((math.cos(a) * .17, math.sin(a) * .17, 0))], .013, "holz", EICHE, 8)
kiste(g, (0, 0, .513), (.26, .20, .014), "satin", (.02, .022, .025), .003, KL)
for t in range(3):
    kiste(g, (0, -.055 + t * .05, .5205), (.22, .0025, .001), "matt", (.6, .6, .58), 0, KL)
KB = KL @ T((-.13, .108, .513)) @ dreh_z(.32)
kiste(g, (.13, .014, 0), (.27, .028, .014), "satin", (.62, .60, .56), .002, KB)
for k in range(5):
    kiste(g, (.025 + k * .054, .014, .0078), (.026, .028, .001), "satin", (.02, .022, .025), 0, KB)
# Regal mit Köpfen: jede Mundform ein eigener Kopf
RG = T((-2.55, AU + .20, 0)) @ dreh_z(math.pi / 2)
for s in (-1, 1):
    kiste(g, (0, s * .74, 1.0), (.30, .03, 2.0), "holz", EICHE, .003, RG)
for i in range(6):
    kiste(g, (0, 0, .06 + i * .385), (.30, 1.46, .028), "holz", EICHE, .003, RG)
KFARBEN = [(.05, .30, .33), (.52, .17, .05), (.46, .33, .08), (.27, .17, .40), (.13, .30, .12)]
for reihe in range(5):
    for k in range(6):
        M = RG @ T((.03, -.60 + k * .24, .075 + reihe * .385))
        if reihe in (0,):
            if k % 2 == 0:
                kiste(g, (0, .12, .13), (.24, .40, .25), "satin", BUNT_[(k // 2) % 4], .012, M)
                kiste(g, (.122, .12, .16), (.004, .14, .05), "matt", (.72, .70, .64), .002, M)
            continue
        f = KFARBEN[(reihe * 2 + k) % 5]
        zyl(g, (0, 0, 0), .035, .012, "holz", NUSS, 16, M)
        rohr(g, [M @ V((0, 0, .01)), M @ V((0, 0, .06))], .005, "stahl", (.4, .4, .42), 6)
        kugel(g, (0, 0, .125), .072, "satin", f, 16, 10, M, .92)
        for s in (-1, 1):
            kugel(g, (.056, s * .030, .145), .022, "satin", (.82, .81, .77), 9, 6, M)
            kugel(g, (.0745, s * .030, .146), .0095, "gloss", (.01, .01, .012), 7, 4, M)
        w = [(.018, .0), (.010, .5), (.022, .2), (.014, 1.0), (.026, .6), (.020, -.5)][k]           # Mundformen
        kugel(g, (.0625, 0, .096), w[0], "gloss", (.09, .012, .012), 8, 5, M, .25 + .55 * abs(w[1]))
# Schnittplatz im Osten der Südwand
SP = T((10.42, AU + .52, 0)) @ dreh_z(-math.pi / 2)         # Blick nach Süden
schirmrahmen(at, "schnitt1", (10.42, AU + .16, 1.47), (0, 1, 0), 1.35, True)
kiste(g, (0, 0, .735), (.80, 1.86, .040), "tischholz", NUSS, .006, SP)
for s in (-1, 1):
    kiste(g, (0, s * .86, .36), (.70, .045, .70), "stahl", DUNKEL, .005, SP)
    M = SP @ T((.16, s * .76, .755))
    kiste(g, (0, 0, .17), (.20, .19, .34), "satin", (.025, .026, .030), .010, M)
    for z, r_ in ((.11, .066), (.26, .030)):
        zyl(g, (0, 0, 0), r_, .012, "gummi", (.05, .05, .055), 24, M @ T((-.100, 0, z)) @ R(-math.pi / 2, 4, "Y"), .004)
        zyl(g, (0, 0, .008), r_ * .38, .008, "chrom", (.5, .32, .12), 18, M @ T((-.100, 0, z)) @ R(-math.pi / 2, 4, "Y"))
MP = SP @ T((-.16, 0, .757)) @ R(-.07, 4, "Y")
kiste(g, (0, 0, .025), (.38, .92, .05), "satin", (.035, .037, .043), .010, MP)
for k in range(8):
    kiste(g, (-.05, -.38 + k * .075, .0505), (.17, .006, .001), "matt", (.005, .005, .006), 0, MP)
    kiste(g, (-.10 + .09 * random.random(), -.38 + k * .075, .058), (.026, .016, .014), "satin", (.62, .60, .56), .003, MP)
    zyl(g, (.10, -.38 + k * .075, .050), .011, .012, "satin", BUNT_[k % 4], 12, MP)
    kiste(at.a, (.145, -.38 + k * .075, .0505), (.010, .010, .001), "licht_akzent", (1, 1, 1), 0, MP)
zyl(g, (0, .33, .050), .062, .016, "chrom", (.5, .5, .52), 32, MP, .004)
zyl(g, (.022, .33, .066), .011, .002, "matt", (.02, .02, .022), 12, MP)
stuhl(g, SP @ T((-1.02, 0, 0)), COGNAC, "leder")
# Sockel für die Wundertrommel, die Trommel dreht sich in der App
ZX, ZY = -.35, Y0 + 14.75
dreh(g, [(0, 0), (.30, 0), (.30, .03), (.12, .07), (.09, .20), (.09, .66), (.15, .76), (.30, .82), (.31, .85), (0, .85)], "holz", NUSS, 40, T((ZX, ZY, 0)))
rohr(at.a, [(ZX + math.cos(a) * .312, ZY + math.sin(a) * .312, .835) for a in [i * math.pi / 24 for i in range(49)]], .004, "licht_akzent", (1, 1, 1), 6, False)
ort("wundertrommel", (ZX, ZY, .852), (0, -1, 0))
# Sofaecke im Nordosten, Pflanzkästen an den Fenstern
kiste(g, (10.2, Y0 + 15.2, .008), (2.3, 1.9, .016), "stoff", (.30, .16, .07), .004)
rundtisch(g, T((-2.3, Y0 + 14.9, 0)), .42, .46)
sofa(g, T((-2.95, Y0 + 14.9, 0)), 1.9, (.045, .17, .19))
for x, y, bx, by in ((5.7, AO - .34, 5.4, .38), (AE - .34, Y0 + 9.2, .38, 3.6)):
    kiste(g, (x, y, .24), (bx, by, .48), "holz", NUSS, .01)
    kiste(g, (x, y, .475), (bx - .06, by - .06, .02), "matt", (.025, .017, .012))
topf(g, (AE - .62, Y0 + 15.6, 0), .27, .45, (.60, .57, .50), "satin")
topf(g, (AW + .55, Y0 + 7.9, 0), .24, .40, (.10, .22, .25), "satin")
for x in (.6, 3.3, 5.7, 8.1, 10.4):
    linie(at, (x, Y0 + 7.0), (x, Y0 + 15.4), H - .10, 6, x in (3.3, 8.1), .05)
spot(at, 7.2, Y0 + 7.4, 70)
spot(at, 10.4, Y0 + 7.6, 65, (10.4, AU + .4, .9))
spot(at, ZX, ZY - .5, 60, (ZX, ZY, .9))
spot(at, -2.5, Y0 + 7.4, 55, (-2.5, AU + .1, 1.2))
schalter(at, "atelier", (5.0 - .35, AU + .007, 1.15), (0, 1, 0))

# ================================================================== Modellgalerie: dunkel, in der Mitte die Projektionsbühne, an den Enden sechs Sockel
GX1, GU, GO, HG = 17.1, Y0 - 4.0, Y0 + 5.9, 4.3
gal = Zimmer("galerie", (GX, GU), (GX1, GO), 1024)
g = gal.g
NACHT, TAFEL = (.016, .020, .030), (.024, .030, .044)
boden(gal, "gummi", (.026, .028, .034))
decke(gal, (.010, .011, .015), "matt", h=HG)
wand(g, (GX, GO), (GX, GU), "stoff", NACHT, [(GO - D1, GO - D0, 0, 2.4)], sockel=DUNKEL, z1=HG)
wand(g, (GX1, GU), (GX1, GO), "stoff", NACHT, sockel=DUNKEL, z1=HG)
wand(g, (GX, GU), (GX1, GU), "stoff", NACHT, sockel=DUNKEL, z1=HG)
wand(g, (GX1, GO), (GX, GO), "stoff", NACHT, sockel=DUNKEL, z1=HG)
flaeche(g, [(GX - .06, D0, .001), (GX + .02, D0, .001), (GX + .02, D1, .001), (GX - .06, D1, .001)], "gummi", (.026, .028, .034))
zarge(g, (GX + .02, D0), (GX + .02, D1), h=2.4, tief=.10, farbe=DUNKEL)
MX, MY_ = 14.1, Y0 + .95
for k in range(9):                                          # Ostwand: Tafeln mit Lichtfugen
    y = GU + .55 + k * 1.10
    kiste(g, (GX1 - .025, y, 2.05), (.05, 1.02, 3.70), "satin", TAFEL, .012)
    if k < 8:
        kiste(gal.a, (GX1 - .012, y + .55, 2.05), (.010, .014, 3.70), "licht_akzent", (1, 1, 1))
        if k % 2:
            licht("akzent", "AREA", (GX1 - .06, y + .55, 2.05), 6, groesse=(.04, 3.6), ziel=(GX1 - 2, y + .55, 2.05))
for s, y in ((1, GU), (-1, GO)):                            # Stirnwände
    for k in range(5):
        x = GX + .60 + k * 1.20
        kiste(g, (x, y + s * .025, 2.05), (1.12, .05, 3.70), "satin", TAFEL, .012)
        if k < 4:
            kiste(gal.a, (x + .60, y + s * .012, 2.05), (.014, .010, 3.70), "licht_akzent", (1, 1, 1))
# Bühne: drei flache Scheiben, Linsenkranz, Lichtringe im Boden
def ringlicht(gr, x, y, z, r_, dick, n=72):
    rohr(gr, [(x + math.cos(a) * r_, y + math.sin(a) * r_, z) for a in [i * 2 * math.pi / n for i in range(n + 1)]], dick, "licht_akzent", (1, 1, 1), 6, False)


BM = T((MX, MY_, 0))
dreh(g, [(0, 0), (1.56, 0), (1.56, .05), (1.53, .07), (1.46, .07), (1.46, .115), (1.43, .135), (1.30, .135), (1.27, .15), (1.10, .15), (1.08, .142), (0, .142)], "gloss", (.020, .021, .025), 96, BM)
ringlicht(gal.a, MX, MY_, .073, 1.495, .008, 96)
ringlicht(gal.a, MX, MY_, .152, 1.185, .006, 96)
for k in range(24):
    a = k * math.pi / 12
    p = BM @ V((math.cos(a) * 1.365, math.sin(a) * 1.365, .132))
    dreh(g, [(.052, 0), (.052, .012), (.044, .016), (.040, .006), (0, .010)], "chrom", (.34, .35, .38), 18, T(p))
    kugel(gal.a, (p[0], p[1], p[2] + .010), .020, "licht_akzent", (1, 1, 1), 10, 5, None, .35)
for r_ in (1.95, 2.40):
    dreh(g, [(r_ - .012, .0012), (r_ + .012, .0012)], "satin", (.10, .11, .13), 96, BM)
licht("akzent", "AREA", (MX, MY_, .30), 30, groesse=(2.3, 2.3), ziel=(MX, MY_, 3))
# Gegenstück unter der Decke
for r_, z in ((1.30, HG - .26), (.86, HG - .20)):
    rohr(g, [(MX + math.cos(a) * r_, MY_ + math.sin(a) * r_, z) for a in [i * math.pi / 36 for i in range(73)]], .045, "stahl", DUNKEL, 12, False)
    ringlicht(gal.a, MX, MY_, z - .046, r_, .010, 72)
for k in range(4):
    a = k * math.pi / 2 + math.pi / 4
    rohr(g, [(MX + math.cos(a) * 1.30, MY_ + math.sin(a) * 1.30, HG - .26), (MX + math.cos(a) * 1.30, MY_ + math.sin(a) * 1.30, HG)], .014, "stahl", DUNKEL, 8)
    rohr(g, [(MX + math.cos(a) * 1.30, MY_ + math.sin(a) * 1.30, HG - .26), (MX, MY_, HG - .16)], .012, "stahl", DUNKEL, 8)
dreh(g, [(0, -.22), (.10, -.22), (.15, -.16), (.15, 0), (0, 0)], "gloss", LACK, 32, T((MX, MY_, HG)))
kugel(gal.a, (MX, MY_, HG - .222), .07, "licht_akzent", (1, 1, 1), 20, 8, None, .3)
licht("akzent", "AREA", (MX, MY_, HG - .34), 46, groesse=(2.2, 2.2), ziel=(MX, MY_, 0))
ort("modell_buehne", (MX, MY_, .150), (-.86, .5, 0))
# Der Schein der Projektion: eigener Durchgang, die App färbt ihn wie das Modell
x = bpy.data.lights.new("projektion", "POINT")
x.energy, x.shadow_soft_size = 190, .55
x = bpy.data.objects.new("projektion", x)
x.location = (MX, MY_, 1.35)
x.visible_camera = False
sc.collection.objects.link(x)
lichter["film"].append(x)
# Pult am Eingang, der Schirm liegt schräg darin
PW = math.radians(152)
PP = V((MX + math.cos(PW) * 2.05, MY_ + math.sin(PW) * 2.05, 0))
PM = T(PP) @ dreh_z(PW)                                      # +x zeigt von der Bühne weg zum Besucher
kiste(g, (0, 0, .035), (.42, .62, .07), "stahl", DUNKEL, .012, PM)
for s in (-1, 1):
    kiste(g, (-.02, s * .24, .46), (.16, .03, .80), "gloss", LACK, .008, PM)
kiste(gal.a, (.062, .24, .46), (.004, .010, .74), "licht_akzent", (1, 1, 1), 0, PM)
kiste(gal.a, (.062, -.24, .46), (.004, .010, .74), "licht_akzent", (1, 1, 1), 0, PM)
PS = PM @ T((.02, 0, .985)) @ R(math.radians(38), 4, "Y")
kiste(g, (0, 0, -.022), (.60, .94, .044), "gloss", LACK, .014, PS)
kiste(g, (0, 0, .001), (.535, .90, .004), "satin", (.012, .012, .014), .002, PS)
ort("modell_pult", PS @ V((0, 0, .006)), (math.cos(PW), math.sin(PW), 0))
anker["modell_pult"].append(.88)
# Sechs Sockel für die neuesten Modelle
for i in range(6):
    x, y = (12.3, 14.1, 15.9)[i % 3], GO - .62 if i < 3 else GU + .62
    dreh(g, [(0, 0), (.25, 0), (.25, .02), (.21, .04), (.19, .10), (.19, .78), (.22, .86), (.265, .90), (.265, .945), (.25, .955), (.20, .955), (.19, .945), (0, .945)], "gloss", (.026, .028, .033), 40, T((x, y, 0)))
    ringlicht(gal.a, x, y, .957, .226, .0045, 40)
    kugel(gal.a, (x, y, .947), .035, "licht_akzent", (1, 1, 1), 12, 5, None, .25)
    ort(f"modell_sockel{i}", (x, y, .955), (0, -1 if i < 3 else 1, 0))
    licht("akzent", "AREA", (x, y, .99), 2.2, groesse=(.3, .3), ziel=(x, y, 3))
# Große Tafel an der Westwand
schirmrahmen(gal, "modell_tafel", (GX + .05, Y0 - 1.55, 1.78), (1, 0, 0), 2.9)
kiste(gal.a, (GX + .012, Y0 - 1.55, 1.78), (.012, 3.02, 1.74), "licht_akzent", (1, 1, 1))
licht("akzent", "AREA", (GX + .10, Y0 - 1.55, 2.72), 7, groesse=(2.8, .03), ziel=(GX, Y0 - 1.55, 3.4))
for x, y in ((12.0, GU + 1.0), (16.2, GU + 1.0), (12.0, GO - 1.1), (16.2, GO - 1.1), (11.7, Y0 - 1.5), (11.9, Y0 + 3.2)):
    zyl(gal.w, (x, y, HG - .012), .045, .008, "licht_warm", (1, 1, 1), 16)
    zyl(g, (x, y, HG - .03), .060, .03, "stahl", DUNKEL, 18)
    licht("warm", "SPOT", (x, y, HG - .05), 210, NW, (.05,), (x, y, 0), 66, .8)
schalter(gal, "galerie", (GX + .007, D0 - .30, 1.15), (1, 0, 0))

# ENDE_MODELL
MITTE = {"filmfoyer": (7.2, Y0 + .8, 1.5), "kino": (-1.6, KM, 2.0), "atelier": (5.0, Y0 + 9.0, 1.6), "galerie": (13.0, Y0 - 1.6, 1.6)}
if MODUS == "anker":
    json.dump(anker, open(os.path.join(ASSETS, "filmetage.json"), "w"), indent=0)
    sys.exit(0)
ob = bauen([x for r in zimmer for x in r.gruppen()])
print({r.name: sum(len(ob[x.name].data.polygons) for x in r.gruppen()) for r in zimmer})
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
    for i, (p, z, w) in enumerate([((8.9, Y0 - 3.4, 1.65), (5.2, Y0 + 2.6, 1.3), 90), ((8.6, Y0 + 5.2, 1.65), (5.6, Y0 - 1.6, 1.3), 85), ((3.9, KM + 1.0, 1.7), (KX, KM - .3, 2.2), 95), ((KX + 2.2, KU + 1.0, 1.7), (3.2, KM + .6, 1.3), 95),
                                   ((.30, KM, 1.25), (KX, KM, 2.4), 90), ((7.3, AU + .5, 1.65), (3.5, Y0 + 14.5, 1.0), 95), ((3.4, Y0 + 12.0, 1.7), (-2.6, Y0 + 10.7, 1.1), 85), ((5.2, Y0 + 9.0, 1.65), (-.2, AU, 1.5), 90),
                                   ((8.2, Y0 + 8.6, 1.65), (11.0, AU + .2, 1.0), 85), ((-3.0, Y0 + 7.0, 1.8), (9.0, Y0 + 14.0, .9), 95), ((AW + 2.35, Y0 + 11.6, 1.25), (AW + 1.3, Y0 + 10.7, .95), 55), ((11.5, Y0 + 3.9, 1.65), (15.2, Y0 - .6, 1.0), 95), ((16.4, GU + 1.3, 1.65), (12.0, Y0 + 2.4, 1.2), 95), ((7.4, Y0 + 1.6, 1.65), (10.6, Y0 + 4.2, 1.5), 90)]):
        if NUR and str(i) not in NUR:
            continue
        kamera(p, z, w)
        sc.render.filepath = os.path.join(AUS, f"film{i}.jpg")
        bpy.ops.render.render(write_still=True)
    sys.exit(0)
exec(open(os.path.join(HIER, "fluegel_backen.py")).read().replace('"fluegel.json"', '"filmetage.json"').replace("MITTE = {", "MITTE_ALT = {"))
