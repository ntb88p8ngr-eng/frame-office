"""ChefAI, der fliegende Helfer: eigene kleine Figur in Einzelteilen, damit die App sie bewegen kann.

Aufruf: python3 blender/helfer.py [ORDNER]   (Standard: app/assets) schreibt helfer.glb, helfer_kugel.glb und helfer_geist.glb
Teile: koerper, visier (Gesicht zeichnet ein Shader), fluegel (App spiegelt ihn), ring, hand, duese, antenne. Vorderseite nach -y, in der App +z.
"""
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
ORDNER = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HIER, "..", "app", "assets")
quelle = open(os.path.join(HIER, "dinge.py")).read()
kopf = quelle[:re.search(r"\n# =+ [^\n]*\n", quelle).start()] if re.search(r"\n# =+ [^\n]*\n", quelle) else quelle
__file__ = os.path.join(HIER, "dinge.py")
exec(kopf)
objekte.clear()

SCHALE, HELL, FUGE = (.62, .175, .045), (.80, .74, .64), (.03, .028, .03)
RX, RY = .066, .060                                         # Halbachsen des Körpers
S = Matrix.Diagonal((1, RY / RX, 1, 1))


def r_bei(z):
    return UMRISS(z)


def auf(w, h, gross=1.0):
    """Punkt auf dem Körper: Winkel zur Seite, Höhe"""
    r = r_bei(h) * gross
    return V((math.sin(w) * r, -math.cos(w) * r * RY / RX, h))


def umriss(a, breit=.98, hoch=.0285, eck=2.9):
    c, s_ = math.cos(a), math.sin(a)
    q = (abs(c) ** eck + abs(s_) ** eck) ** (-1 / eck)
    return c * q * breit, .030 + s_ * q * hoch


def visier(breit=.98, hoch=.0285, eck=2.9, rand_=(.30, .30, .33), dick=.0026):
    """Gesicht auf dem Körper und Rahmen darum"""
    g = Ding("visier")
    n, ringe = 64, 14
    vs, fs = [], []
    for k in range(ringe + 1):
        f = k / ringe
        for i in range(n):
            w, h = umriss(i * 2 * math.pi / n, breit, hoch, eck)
            vs.append(auf(w * f, .030 + (h - .030) * f, 1.030 + .016 * (1 - f ** 4)))
    for k in range(ringe):
        for i in range(n):
            a, b = k * n + i, k * n + (i + 1) % n
            fs.append((a, b, b + n, a + n) if k else (a, b + n, a + n))
    me_ = [V((0, 0, 0)) for _ in vs]
    for f_ in fs:
        c = [vs[q] for q in f_]
        nn = (c[1] - c[0]).cross(c[-1] - c[0])
        for q in f_:
            me_[q] += nn
    ns = [(-m if m.dot(V((v.x, v.y, 0))) < 0 else m).normalized() if m.length > 0 else V((0, -1, 0)) for m, v in zip(me_, vs)]
    kehr = (vs[fs[n][1]] - vs[fs[n][0]]).cross(vs[fs[n][2]] - vs[fs[n][0]]).y > 0
    g.netz(vs, ns, [f_[::-1] for f_ in fs] if kehr else fs, "gloss", (.01, .01, .014))
    g = Ding("rahmen")
    rahmen = [auf(*umriss(i * 2 * math.pi / n, breit, hoch, eck), 1.018) for i in range(n)]
    rohr(g, rahmen + [rahmen[0]], dick, "stahl", rand_, 10)


def blatt(g, l, b, z0, a, farbe, wölb=.012, dick=.0030, kante=(1, .4, .1), stoff_="gloss"):
    """Flügelblatt nach +x, a = Neigung nach oben"""
    N = 22
    pts = [(k / N, b * math.sin(math.pi * min(k / N * .86 + .10, 1)) ** .8) for k in range(N + 1)]
    for seite in (1, -1):
        v0, n0, f0 = [], [], []
        for t, br in pts:
            for q in range(7):
                u = q / 6 * 2 - 1
                v0.append(V((l * t, seite * dick * (1 - u * u) ** .5 * (1 - t * .55) + wölb * t * t, z0 + math.sin(a) * l * t + u * br * .5 + .010 * t * t)))
                n0.append(V((0, seite * 1.0, u * .55)).normalized())
        for k in range(N):
            for q in range(6):
                i = k * 7 + q
                f = (i, i + 7, i + 8, i + 1)
                f0.append(f[::-1] if seite > 0 else f)
        g.netz(v0, n0, f0, stoff_, farbe)
    rohr(g, [(l * t, wölb * t * t, z0 + math.sin(a) * l * t + .5 * br + .010 * t * t) for t, br in pts], .0011, "akzent", kante, 6)


def handschuh(farbe, licht=(1, .4, .1)):
    g = Ding("hand")                                        # Fäustling, Finger nach +x
    dreh(g, [(0, -.017), (.007, -.0155), (.0118, -.009), (.0135, 0), (.0125, .009), (.008, .0155), (0, .0175)], "gloss", farbe, 26, R(math.pi / 2, 4, "Y") @ Matrix.Diagonal((.70, 1, 1, 1)))
    dreh(g, [(.0050, -.0095), (.0052, -.004), (.0052, .004), (.0040, .0085), (0, .0105)], "gloss", farbe, 18, T((.001, -.0125, .001)) @ R(1.15, 4, "Y") @ R(.75, 4, "X"))
    dreh(g, [(.0098, -.002), (.0112, 0), (.0098, .002)], "akzent", licht, 24, T((-.0125, 0, 0)) @ R(math.pi / 2, 4, "Y"))


def ei_umriss(z):
    if z > -.002:
        return RX * max(1 - ((z + .002) / .0842) ** 2.25, 0) ** .5
    return RX * (.40 + .60 * max(1 - ((-.002 - z) / .070) ** 2.3, 0) ** .62)


def geist_umriss(z):
    if z > .012:
        return max(RX * (1 - ((z - .012) / .1205) ** 1.45), .0016)
    return RX * (1 + .10 * ((.012 - z) / .098) ** 1.6 - .05 * math.sin(math.pi * min((.012 - z) / .098, 1)))


def kugel_umriss(z):
    return .0665 * max(1 - ((z - .012) / .0685) ** 2, 0) ** .5


def funke():
    g = Ding("koerper")
    oben = [(r_bei(z), z) for z in np.linspace(-.024, .082, 30)]
    dreh(g, oben, "gloss", SCHALE, 56, S)
    unten = [(r_bei(z), z) for z in np.linspace(-.070, -.028, 14)]
    dreh(g, unten, "satin", HELL, 56, S)
    rf = r_bei(-.026)
    dreh(g, [(r_bei(-.028), -.028), (rf - .0022, -.0272), (rf - .0022, -.0248), (r_bei(-.024), -.024)], "satin", FUGE, 56, S)
    # leuchtender Streifen und Nieten rundum
    dreh(g, [(r_bei(-.040) + .0001, -.0402), (r_bei(-.0385) + .0008, -.0385), (r_bei(-.037) + .0001, -.0368)], "akzent", (1, .4, .1), 56, S)
    for k in range(8):
        w = k * math.pi / 4 + .39
        zyl(g, (0, 0, 0), .0024, .0018, "metall", (.62, .60, .56), 12, T((math.sin(w) * r_bei(-.050), -math.cos(w) * r_bei(-.050) * RY / RX, -.050)) @ R(w, 4, "Z") @ R(math.pi / 2 + .45, 4, "X"), .0004)
    # kleine Kappe oben als Sockel der Antenne
    dreh(g, [(.014, .0795), (.0135, .0825), (.009, .0850), (0, .0855)], "satin", FUGE, 28)
    # seitliche Gelenke
    for s in (-1, 1):
        dreh(g, [(.0125, 0), (.0125, .004), (.010, .0062), (0, .0066)], "stahl", (.42, .42, .44), 26, T((s * .0600, .004, .012)) @ R(s * math.pi / 2, 4, "Y"))


    visier()

    g = Ding("fluegel")                                         # rechter Flügel, Gelenk im Ursprung
    blatt(g, .060, .022, .012, .42, HELL)
    blatt(g, .044, .016, -.004, .02, SCHALE)

    g = Ding("ring")
    R1 = .098
    dreh(g, [(R1 - .0030, -.0030), (R1 + .0030, -.0030), (R1 + .0042, 0), (R1 + .0030, .0030), (R1 - .0030, .0030), (R1 - .0042, 0), (R1 - .0030, -.0030)], "metall", (.66, .60, .50), 72)
    for k in range(12):
        w = k * math.pi / 6
        kiste(g, (R1 + .0037, 0, 0), (.0020, .012, .0024), "akzent", (1, .4, .1), .0004, R(w, 4, "Z"))

    handschuh(HELL)

    g = Ding("duese")                                           # Plasmatriebwerk unten
    dreh(g, [(.0300, -.0650), (.0320, -.0700), (.0300, -.0745), (.0262, -.0775), (.0245, -.0850), (.0285, -.0935), (.0262, -.0940), (.0215, -.0855), (.0200, -.0780), (0, -.0770)], "metall", (.40, .38, .37), 44)
    for z in (-.0800, -.0832, -.0864):
        rad = np.interp(-z, [.0775, .0850, .0935], [.0262, .0245, .0285])
        dreh(g, [(rad, z - .0008), (rad + .0014, z), (rad, z + .0008)], "stahl", (.55, .36, .22), 44)
    dreh(g, [(0, -.0792), (.0195, -.0797)], "leucht", (.35, .75, 1.0), 36)

    g = Ding("antenne")                                         # Ursprung am Fuß
    rohr(g, [(0, 0, 0), (0, .002, .012), (0, .007, .024)], .0011, "metall", (.6, .58, .55), 8)
    dreh(g, [(0, -.0052), (.0036, -.0037), (.0052, 0), (.0036, .0037), (0, .0052)], "akzent", (1, .4, .1), 18, T((0, .008, .0285)))


def kugeldrohne():
    g = Ding("koerper")                                         # Kugeldrohne: weiße Schale, dunkler Gürtel
    WEISS, GRAPHIT, BLAU = (.72, .74, .76), (.055, .058, .066), (.25, .75, 1)
    dreh(g, [(r_bei(z), z) for z in np.linspace(-.010, .0799, 34)], "gloss", WEISS, 60, S)
    dreh(g, [(r_bei(z), z) for z in np.linspace(-.0560, -.016, 20)], "satin", GRAPHIT, 60, S)
    rf = r_bei(-.013)
    dreh(g, [(r_bei(-.016), -.016), (rf - .0020, -.0155), (rf - .0020, -.0105), (r_bei(-.010), -.010)], "akzent", BLAU, 60, S)
    for w in (-.62, .62):                                        # zwei Zierstreifen über den Kopf
        rohr(g, [auf(w + math.pi, h, 1.004) for h in np.linspace(.0, .0755, 16)], .0013, "satin", GRAPHIT, 6)
    dreh(g, [(.020, .0765), (.0195, .0800), (.012, .0822), (0, .0826)], "satin", GRAPHIT, 30)
    dreh(g, [(.0085, .0826), (.0070, .0845), (0, .0850)], "akzent", BLAU, 22)
    for s in (-1, 1):
        dreh(g, [(.0150, 0), (.0150, .0050), (.0120, .0072), (0, .0076)], "stahl", (.42, .43, .46), 28, T((s * .0610, .0, .010)) @ R(s * math.pi / 2, 4, "Y"))
    visier(1.02, .0300, 2.2, (.10, .11, .13), .0030)
    g = Ding("fluegel")                                         # Triebwerksgondel an einem Arm
    rohr(g, [(-.004, 0, -.002), (.012, .001, .000), (.026, .002, -.002)], .0058, "stahl", (.42, .43, .46), 12)
    M = T((.041, .002, -.004))
    dreh(g, [(.0135, -.026), (.0165, -.020), (.0180, -.004), (.0172, .010), (.0140, .018), (.0118, .016), (.0128, .006), (.0130, -.010), (.0112, -.024), (.0135, -.026)], "gloss", WEISS, 34, M)
    dreh(g, [(.0176, -.0030), (.0186, -.0010), (.0176, .0010)], "akzent", BLAU, 34, M)
    dreh(g, [(.0035, -.012), (.0050, -.004), (.0040, .006), (0, .010)], "metall", (.5, .5, .52), 18, M)
    for k in range(9):                                           # Schaufeln
        w = k * 2 * math.pi / 9
        kiste(g, (.0080, 0, .002), (.0085, .0010, .0060), "metall", (.42, .43, .46), .0003, M @ R(w, 4, "Z") @ R(.5, 4, "X"))
    g = Ding("ring")
    dreh(g, [(0, 0), (.0001, 0)], "satin", GRAPHIT, 3)
    handschuh(GRAPHIT, BLAU)
    g = Ding("duese")
    dreh(g, [(.0245, -.0545), (.0262, -.0590), (.0240, -.0650), (.0268, -.0735), (.0245, -.0742), (.0205, -.0655), (.0195, -.0590), (0, -.0580)], "metall", (.34, .35, .38), 40)
    dreh(g, [(0, -.0600), (.0190, -.0605)], "leucht", (.35, .75, 1.0), 34)
    g = Ding("antenne")
    for s in (-1, 1):                                            # zwei kurze Ohren
        rohr(g, [(s * .016, .004, -.006), (s * .024, .008, .010), (s * .030, .014, .026)], [.0030, .0022, .0010], "satin", GRAPHIT, 10)


def lichtgeist():
    g = Ding("koerper")                                         # Lichtgeist: Tropfen aus Stoff, der nach oben ausläuft
    TEAL, GOLD, INNEN = (.020, .165, .175), (.72, .48, .16), (.55, .95, .80)
    zipfel = lambda z: V((0, .030 * max((z - .055) / .075, 0) ** 1.7, -.016 * max((z - .095) / .035, 0) ** 2))
    vs, ns, fs = [], [], []
    zs = list(np.linspace(-.086, .055, 34)) + list(np.linspace(.060, .130, 18))
    for z in zs:
        r_ = r_bei(z)
        m = zipfel(z)
        for i in range(56):
            w = i * 2 * math.pi / 56
            falte = 1 + (.035 * math.sin(w * 7 + 1.0) * min(max((-.015 - z) / .06, 0), 1))        # unten Falten wie ein Umhang
            saum = -.007 * math.sin(w * 7 + 1.0) if z < -.082 else 0
            vs.append(V((math.sin(w) * r_ * falte, -math.cos(w) * r_ * falte * RY / RX, z + saum)) + m)
    for j in range(len(zs)):
        for i in range(56):
            a, b = vs[j * 56 + (i + 1) % 56] - vs[j * 56 + (i - 1) % 56], vs[min(j + 1, len(zs) - 1) * 56 + i] - vs[max(j - 1, 0) * 56 + i]
            ns.append(a.cross(b).normalized())
    for j in range(len(zs) - 1):
        for i in range(56):
            a, b = j * 56 + i, j * 56 + (i + 1) % 56
            fs.append((a, b, b + 56, a + 56))
    g.netz(vs, ns, fs, "satin", TEAL)
    dreh(g, [(0, -.066), (.050, -.068), (.058, -.080)], "leucht", INNEN, 40, S)                  # leuchtet von innen
    rohr(g, [auf(i * 2 * math.pi / 60, -.030 + .0015 * math.sin(i * 1.2), 1.012) for i in range(61)], .0022, "metall", GOLD, 8)
    for i in range(7):                                           # goldene Tropfen an der Borte
        w = i * 2 * math.pi / 7 + .45
        dreh(g, [(0, -.0065), (.0026, -.0040), (.0028, -.0015), (.0012, .0025), (0, .0050)], "metall", GOLD, 12, T(auf(w, -.0405, 1.035)))
    dreh(g, [(0, -.0050), (.0042, -.0020), (.0046, .0010), (.0028, .0042), (0, .0055)], "akzent", INNEN, 16, T(V((0, 0, .1335)) + zipfel(.130)))
    visier(.90, .0300, 2.0, GOLD, .0024)
    g = Ding("fluegel")
    blatt(g, .105, .040, .022, .55, (.10, .42, .40), .020, .0012, INNEN)
    blatt(g, .078, .030, -.012, -.25, (.10, .42, .40), .014, .0012, INNEN)
    for l, z0, a in ((.095, .022, .55), (.070, -.012, -.25)):   # Adern
        rohr(g, [(l * t, .020 * t * t + .0012, z0 + math.sin(a) * l * t + .010 * t * t) for t in np.linspace(0, 1, 10)], [.0014 * (1 - .8 * t) for t in np.linspace(0, 1, 10)], "akzent", INNEN, 6)
    g = Ding("ring")                                             # schwebende Kristalle
    for k in range(6):
        M = R(k * math.pi / 3, 4, "Z") @ T((.098, 0, .004 * (-1) ** k))
        dreh(g, [(0, -.0110), (.0040, -.0020), (.0036, .0025), (0, .0085)], "gloss" if k % 2 else "akzent", GOLD if k % 2 else INNEN, 6, M)
    handschuh((.030, .22, .22), INNEN)
    g = Ding("duese")
    dreh(g, [(0, 0), (.0001, 0)], "satin", TEAL, 3)
    g = Ding("antenne")
    dreh(g, [(0, 0), (.0001, 0)], "satin", TEAL, 3)


def schreiben(datei):
    bpy.ops.object.select_all(action="DESELECT")
    alt = list(bpy.data.objects)
    for o in alt:
        bpy.data.objects.remove(o)
    for g in objekte:
        objekt(netz_aus(g), g.name)
    print(datei, {g.name: sum(len(f) - 2 for f in g.f) for g in objekte})
    bpy.ops.object.select_all(action="SELECT")
    ziel = os.path.join(ORDNER, datei)
    bpy.ops.export_scene.gltf(filepath=ziel, export_format="GLB", use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_materials="EXPORT",
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False, export_animations=False)
    print("GLB", os.path.getsize(ziel) // 1024, "KB", flush=True)
    objekte.clear()


UMRISS = ei_umriss
funke()
schreiben("helfer.glb")
UMRISS = kugel_umriss
kugeldrohne()
schreiben("helfer_kugel.glb")
UMRISS = geist_umriss
lichtgeist()
schreiben("helfer_geist.glb")
