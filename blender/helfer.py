"""ChefAI, der fliegende Helfer: eigene kleine Figur in Einzelteilen, damit die App sie bewegen kann.

Aufruf: python3 blender/helfer.py [ZIEL.glb]   (Standard: app/assets/helfer.glb)
Teile: koerper, visier (Gesicht zeichnet ein Shader), fluegel (App spiegelt ihn), ring, hand, duese, antenne. Vorderseite nach -y, in der App +z.
"""
import os
import re
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
ZIEL_H = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HIER, "..", "app", "assets", "helfer.glb")
quelle = open(os.path.join(HIER, "dinge.py")).read()
kopf = quelle[:re.search(r"\n# =+ [^\n]*\n", quelle).start()] if re.search(r"\n# =+ [^\n]*\n", quelle) else quelle
__file__ = os.path.join(HIER, "dinge.py")
exec(kopf)
objekte.clear()

SCHALE, HELL, FUGE = (.62, .175, .045), (.80, .74, .64), (.03, .028, .03)
RX, RY = .066, .060                                         # Halbachsen des Körpers
S = Matrix.Diagonal((1, RY / RX, 1, 1))


def r_bei(z):
    """Umriss: unten schlank, oben rund"""
    if z > -.002:
        return RX * max(1 - ((z + .002) / .0842) ** 2.25, 0) ** .5
    return RX * (.40 + .60 * max(1 - ((-.002 - z) / .070) ** 2.3, 0) ** .62)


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


def auf(w, h, gross=1.0):
    """Punkt auf dem Körper: Winkel zur Seite, Höhe"""
    r = r_bei(h) * gross
    return V((math.sin(w) * r, -math.cos(w) * r * RY / RX, h))


g = Ding("visier")
n, ringe = 64, 14
rand_ = []
vs, ns, fs = [], [], []


def umriss(a):
    c, s_ = math.cos(a), math.sin(a)
    q = (abs(c) ** 2.9 + abs(s_) ** 2.9) ** (-1 / 2.9)
    return c * q * .98, .030 + s_ * q * .0285


for k in range(ringe + 1):
    f = k / ringe
    for i in range(n):
        w, h = umriss(i * 2 * math.pi / n)
        p = auf(w * f, .030 + (h - .030) * f, 1.030 + .016 * (1 - f ** 4))
        vs.append(p)
for k in range(ringe):
    for i in range(n):
        a, b = k * n + i, k * n + (i + 1) % n
        fs.append((a, b, b + n, a + n) if k else (a, b + n, a + n))
me_ = [V((0, 0, 0)) for _ in vs]
for f_ in fs:
    c = [vs[q] for q in f_]
    nn = (c[1] - c[0]).cross(c[-1] - c[0]) if len(c) > 2 else V((0, 0, 0))
    for q in f_:
        me_[q] += nn
ns = [(-m if m.dot(V((v.x, v.y, 0))) < 0 else m).normalized() if m.length > 0 else V((0, -1, 0)) for m, v in zip(me_, vs)]
kehr = (vs[fs[n][1]] - vs[fs[n][0]]).cross(vs[fs[n][2]] - vs[fs[n][0]]).y > 0
g.netz(vs, ns, [f_[::-1] for f_ in fs] if kehr else fs, "gloss", (.01, .01, .014))
rahmen = [auf(umriss(i * 2 * math.pi / n)[0], umriss(i * 2 * math.pi / n)[1], 1.018) for i in range(n)]

g = Ding("rahmen")
rohr(g, rahmen + [rahmen[0]], .0026, "stahl", (.30, .30, .33), 10)

g = Ding("fluegel")                                         # rechter Flügel, Gelenk im Ursprung
for z0, l, b, a in ((.012, .060, .022, .42), (-.004, .044, .016, .02)):
    pts = []
    N = 22
    for k in range(N + 1):
        t = k / N
        pts.append((t, b * math.sin(math.pi * min(t * .86 + .10, 1)) ** .8))
    for seite in (1, -1):
        v0, n0, f0 = [], [], []
        for t, br in pts:
            for q in range(7):
                u = q / 6 * 2 - 1
                x = l * t
                z = z0 + math.sin(a) * l * t + u * br * .5 + .010 * t * t
                y = seite * .0030 * (1 - u * u) ** .5 * (1 - t * .55) + .012 * t * t
                v0.append(V((x, y, z)))
                n0.append(V((0, seite * 1.0, u * .55)).normalized())
        for k in range(N):
            for q in range(6):
                i = k * 7 + q
                f = (i, i + 7, i + 8, i + 1)
                f0.append(f[::-1] if seite > 0 else f)
        g.netz(v0, n0, f0, "gloss", HELL if z0 > 0 else SCHALE)
    kante = [(l * t, .012 * t * t, z0 + math.sin(a) * l * t + .5 * br + .010 * t * t) for t, br in pts]
    rohr(g, kante, .0011, "akzent", (1, .4, .1), 6)

g = Ding("ring")
R1 = .098
dreh(g, [(R1 - .0030, -.0030), (R1 + .0030, -.0030), (R1 + .0042, 0), (R1 + .0030, .0030), (R1 - .0030, .0030), (R1 - .0042, 0), (R1 - .0030, -.0030)], "metall", (.66, .60, .50), 72)
for k in range(12):
    w = k * math.pi / 6
    kiste(g, (R1 + .0037, 0, 0), (.0020, .012, .0024), "akzent", (1, .4, .1), .0004, R(w, 4, "Z"))

g = Ding("hand")                                            # Fäustling, Finger nach +x
dreh(g, [(0, -.017), (.007, -.0155), (.0118, -.009), (.0135, 0), (.0125, .009), (.008, .0155), (0, .0175)], "gloss", HELL, 26, R(math.pi / 2, 4, "Y") @ Matrix.Diagonal((.70, 1, 1, 1)))
dreh(g, [(.0050, -.0095), (.0052, -.004), (.0052, .004), (.0040, .0085), (0, .0105)], "gloss", HELL, 18, T((.001, -.0125, .001)) @ R(1.15, 4, "Y") @ R(.75, 4, "X"))
dreh(g, [(.0098, -.002), (.0112, 0), (.0098, .002)], "akzent", (1, .4, .1), 24, T((-.0125, 0, 0)) @ R(math.pi / 2, 4, "Y"))

g = Ding("duese")                                           # Plasmatriebwerk unten
dreh(g, [(.0300, -.0650), (.0320, -.0700), (.0300, -.0745), (.0262, -.0775), (.0245, -.0850), (.0285, -.0935), (.0262, -.0940), (.0215, -.0855), (.0200, -.0780), (0, -.0770)], "metall", (.40, .38, .37), 44)
for z in (-.0800, -.0832, -.0864):
    rad = np.interp(-z, [.0775, .0850, .0935], [.0262, .0245, .0285])
    dreh(g, [(rad, z - .0008), (rad + .0014, z), (rad, z + .0008)], "stahl", (.55, .36, .22), 44)
dreh(g, [(0, -.0792), (.0195, -.0797)], "leucht", (.35, .75, 1.0), 36)

g = Ding("antenne")                                         # Ursprung am Fuß
rohr(g, [(0, 0, 0), (0, .002, .012), (0, .007, .024)], .0011, "metall", (.6, .58, .55), 8)
dreh(g, [(0, -.0052), (.0036, -.0037), (.0052, 0), (.0036, .0037), (0, .0052)], "akzent", (1, .4, .1), 18, T((0, .008, .0285)))

for g in objekte:
    objekt(netz_aus(g), g.name)
print({g.name: sum(len(f) - 2 for f in g.f) for g in objekte})
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=ZIEL_H, export_format="GLB", use_selection=True, export_yup=True, export_normals=True, export_texcoords=True, export_materials="EXPORT",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False, export_animations=False)
print("GLB", os.path.getsize(ZIEL_H) // 1024, "KB", flush=True)
