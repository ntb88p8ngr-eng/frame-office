"""Apartment „Atelier 07“: nimmt das Originalmodell des Hausherrn und berechnet dafür das Licht. Formen, Farben, Texturen, Pflanzen und
Aussicht stammen aus der Datei, hier kommen nur Lichtkarten, Lichtpunkte für Kleinteile und Spiegelbilder dazu.

  python3 atelier.py vorschau ORIGINAL.glb AUS              Kontrollbilder (NUR=0,3 wählt aus)
  python3 atelier.py backen   ORIGINAL.glb AUS ASSETS       Licht a: Lampen, b: Neon in seinen Farben, c: Himmel und Sonne

Danach lichtkarten.gd über AUS laufen lassen, dann karte_u1.py und sitze.py.
"""
import os
import pickle
import time

import cv2
import faulthandler

faulthandler.enable()
from szene import *  # noqa: F403
import netze
import original as og

MODUS, QUELLE, AUS = sys.argv[1:4]
ASSETS = sys.argv[4] if len(sys.argv) > 4 else None
TEMPO = float(os.environ.get("TEMPO", "1"))
NUR = [x for x in os.environ.get("NUR", "").split(",") if x]
os.makedirs(AUS, exist_ok=True)
t0 = time.time()


def sag(*a):
    print(f"[{time.time() - t0:6.0f}s]", *a, flush=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
Z0 = og.Z0
B = lambda p: np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)      # App -> Blender
A = lambda x, y, z=0.0: (x, -(Z0 - y), z)                           # Grundriss des Originals (x nach Osten, y nach Norden) -> Blender

# ------------------------------------------------------------------ Netze
orig = og.Original(QUELLE)
lager = os.path.join(AUS, "netze.pkl")
if os.path.exists(lager):
    raeume, anker_ = pickle.load(open(lager, "rb"))
else:
    raeume, anker_ = og.aufbereiten(orig, sag=sag)
    raeume = og.sichtbare(raeume, sag=sag)
    pickle.dump((raeume, anker_), open(lager, "wb"))
RAEUME = list(raeume)
GROESSE = {"wohnen": (2048, 1024, 3072), "schlafen": (1536, 512, 2048), "bad": (1536, 512, 1024), "balkon": (1024, 512, 2048)}
TEIL = int(os.environ.get("KLEIN", "1"))                    # Probelauf mit kleinen Karten
GROESSE = {k: tuple(x // TEIL for x in v) for k, v in GROESSE.items()}
PUNKTE = {"wohnen": 512, "schlafen": 256, "bad": 256, "balkon": 256}


def stoff(name, obj=""):
    """Blender-Material: Textur des Originals mal Eckenfarbe, Blätter und Vorhänge lassen Licht durch"""
    vorhang = obj == "Leinenvorhaenge"
    n = name + ("_vorhang" if vorhang else "")
    if n in bpy.data.materials:
        return bpy.data.materials[n]
    m = bpy.data.materials.new(n)
    t = m.node_tree
    t.nodes.clear()
    aus, c = t.nodes.new("ShaderNodeOutputMaterial"), t.nodes.new("ShaderNodeAttribute")
    c.attribute_name = "Col"
    farbe = c.outputs[0]
    if name.startswith("Glow_"):
        e = t.nodes.new("ShaderNodeEmission")
        e.name = "leucht"
        t.links.new(farbe, e.inputs[0])
        t.links.new(e.outputs[0], aus.inputs[0])
        return m
    s = orig.stoff(name)
    if s["farbe"]:
        p = os.path.join(AUS, "tex", s["farbe"] + ".png")
        if not os.path.exists(p):
            os.makedirs(os.path.dirname(p), exist_ok=True)
            b = orig.bild(s["farbe"])
            cv2.imwrite(p, cv2.resize(b, None, fx=min(1, 1024 / max(b.shape)), fy=min(1, 1024 / max(b.shape)), interpolation=cv2.INTER_AREA))
        i, u, x = t.nodes.new("ShaderNodeTexImage"), t.nodes.new("ShaderNodeUVMap"), t.nodes.new("ShaderNodeMix")
        i.image = bpy.data.images.load(p, check_existing=True)
        u.uv_map = "UV"
        x.data_type, x.blend_type = "RGBA", "MULTIPLY"
        x.inputs[0].default_value = 1
        t.links.new(u.outputs[0], i.inputs[0])
        t.links.new(farbe, x.inputs[6])
        t.links.new(i.outputs[0], x.inputs[7])
        farbe = x.outputs[2]
    if name in og.LAUB or vorhang:
        d, l, x = t.nodes.new("ShaderNodeBsdfDiffuse"), t.nodes.new("ShaderNodeBsdfTranslucent"), t.nodes.new("ShaderNodeMixShader")
        x.inputs[0].default_value = .36
        for q in (d, l):
            t.links.new(farbe, q.inputs[0])
        t.links.new(d.outputs[0], x.inputs[1])
        t.links.new(l.outputs[0], x.inputs[2])
        t.links.new(x.outputs[0], aus.inputs[0])
    else:
        b = t.nodes.new("ShaderNodeBsdfPrincipled")
        b.name = "bsdf"
        b.inputs["Roughness"].default_value = max(.25, s["rauheit"] * .7) if name != "Spiegel" else .03
        b.inputs["Metallic"].default_value = s["metall"] if MODUS == "vorschau" or name == "Spiegel" else 0
        t.links.new(farbe, b.inputs["Base Color"])
        t.links.new(b.outputs[0], aus.inputs[0])
    return m


def zusammen(l):
    """Mehrere Teile zu einem Netz; stoffe je Dreieck"""
    o, P, N, C_, U, T_, M, namen = 0, [], [], [], [], [], [], []
    for x in l:
        s = (x["mat"], x["obj"] if x["obj"] == "Leinenvorhaenge" else "")
        if s not in namen:
            namen.append(s)
        P.append(x["P"]), N.append(x["N"]), C_.append(x["C"]), U.append(x["U"]), T_.append(x["T"] + o)
        M.append(np.full(len(x["T"]), namen.index(s)))
        o += len(x["P"])
    return np.concatenate(P), np.concatenate(N), np.concatenate(C_), np.concatenate(U), np.concatenate(T_), np.concatenate(M), namen


def netz(name, l):
    P, N, C_, U, T_, M, namen = zusammen(l)
    gut = (T_[:, 0] != T_[:, 1]) & (T_[:, 1] != T_[:, 2]) & (T_[:, 0] != T_[:, 2])
    T_, M = T_[gut], M[gut]
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(P))
    me.vertices.foreach_set("co", B(P).astype(np.float32).ravel())
    me.loops.add(T_.size)
    me.loops.foreach_set("vertex_index", T_.astype(np.int32).ravel())
    me.polygons.add(len(T_))
    me.polygons.foreach_set("loop_start", np.arange(0, T_.size, 3, dtype=np.int32))
    me.polygons.foreach_set("material_index", M.astype(np.int32))
    me.update(calc_edges=True)
    uv = me.uv_layers.new(name="UV")
    uv.data.foreach_set("uv", np.stack([U[:, 0], 1 - U[:, 1]], 1)[T_.ravel()].astype(np.float32).ravel())
    c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.concatenate([C_, np.ones((len(C_), 1))], 1).astype(np.float32).ravel())
    me.polygons.foreach_set("use_smooth", np.ones(len(T_), bool))
    me.normals_split_custom_set_from_vertices(B(N).astype(np.float32).tolist())
    for s, ob_ in namen:
        me.materials.append(stoff(s, ob_))
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    return o


ob = {}
for r, l in raeume.items():
    for k in ("flach", "punkt", "glas", "warm", "neon", "spiegel", "schrift"):
        t = [x for x in l if x["klasse"] == k]
        if k == "schrift":
            continue
        if t:
            ob[k, r] = netz(f"{k}_{r}", t)
sag("Netze", {f"{a} {b}": len(o.data.polygons) for (a, b), o in ob.items()})
for (k, r), o in ob.items():
    if k in ("glas", "warm", "neon"):
        o.visible_shadow = False
    if k == "glas":
        o.hide_render = True

# ------------------------------------------------------------------ Aussicht: Himmel und Häuser des Originals als Umgebungslicht
aussicht = []
for q in orig.teile():
    if q["gruppe"] == "Aussicht" or q["obj"] in ("Stadthimmel", "Dachlandschaft"):
        aussicht.append(q)
himmel = orig.bild("Sonnenhimmel")[..., ::-1]


def panorama(b=2048):
    """Rundbild vom Balkon aus: Zylinderhimmel, darunter die Häuser der Datei"""
    p = os.path.join(AUS, f"aussicht_{b}.npy")
    if os.path.exists(p):
        return np.load(p)
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
    h = b // 2
    az, el = np.meshgrid((np.arange(b) + .5) / b * 2 * np.pi - np.pi, np.pi / 2 - (np.arange(h) + .5) / h * np.pi)
    D = np.stack([np.sin(az) * np.cos(el), np.sin(el), -np.cos(az) * np.cos(el)], -1).reshape(-1, 3).astype(np.float32)
    S = rtcore_scene.EmbreeScene()
    for q in aussicht:
        TriangleMesh(S, q["P"][q["T"]].astype(np.float32))
    O = np.tile(np.array([5.9, 1.5, Z0 - 9.2], np.float32), (len(D), 1))
    t = S.run(O, D, query="INTERSECT", output=True)
    F = np.zeros((len(D), 3), np.float32)
    lin = lambda a: (a.astype(np.float32) / 255) ** 2.2
    oben = lin(himmel[:24]).mean(0)
    kopf = oben.mean(0)
    k = t["primID"] < 0
    F[k] = kopf
    fassade = lin(orig.bild("Fassade")[..., ::-1])
    for g, q in enumerate(aussicht):
        w = np.flatnonzero((t["geomID"] == g) & ~k)
        if not len(w):
            continue
        e = q["T"][t["primID"][w]]
        u, v = t["u"][w][:, None], t["v"][w][:, None]
        misch = lambda x: x[e[:, 0]] * (1 - u - v) + x[e[:, 1]] * u + x[e[:, 2]] * v
        c = misch(q["C"])
        bild = {"Sonnenhimmel": lin(himmel), "Fassade": fassade}.get(q["mat"])
        if bild is not None:
            z = misch(q["U"]) % 1.0
            c = c * bild[np.minimum((z[:, 1] * bild.shape[0]).astype(int), bild.shape[0] - 1), np.minimum((z[:, 0] * bild.shape[1]).astype(int), bild.shape[1] - 1)]
        F[w] = c
    F = F.reshape(h, b, 3)
    np.save(p, F)
    return F


pano = panorama()
np.save(os.path.join(AUS, "umgebung.npy"), np.roll(pano, pano.shape[1] // 4, 1))
bg, env = welt(os.path.join(AUS, "umgebung.npy"))

# ------------------------------------------------------------------ Lampen: stehen da, wo im Original etwas leuchtet
SONNE = V((-.66, .735, .215)).normalized()
x = bpy.data.lights.new("sonne", "SUN")
x.energy, x.color, x.angle = 10.5, (1.0, .70, .42), .012
sonne = bpy.data.objects.new("sonne", x)
sonne.rotation_euler = (-SONNE).to_track_quat("-Z", "Y").to_euler()
sc.collection.objects.link(sonne)
WARMTON = (1.0, .76, .48)
zaehl = {}
for r, l in raeume.items():
    for q in l:
        if q["klasse"] != "warm":
            continue
        k, _ = og.stuecke(q["P"], q["T"])
        for i in range(k.max() + 1):
            p = B(q["P"][np.unique(q["T"][k == i])])
            lo, hi = p.min(0), p.max(0)
            m, d = (lo + hi) / 2, hi - lo
            if q["obj"] == "Decke":
                licht("warm", "SPOT", (*m[:2], lo[2] - .02), 90 if r == "bad" else 44, NW, (.06,), (*m[:2], 0), 150, .9)
                art = "Decke"
            elif min(d) > .13:                              # Kugelleuchten
                licht("warm", "POINT", tuple(m), 20 if d[0] > .2 else 15, WARMTON, (float(d[0]) / 2 * .9,))
                art = "Kugel"
            elif q["obj"] == "Lichterkette":
                licht("warm", "POINT", tuple(m), .8, WARMTON, (.02,))
                art = "Kette"
            else:
                art = "glüht"
            zaehl[art, q["obj"]] = zaehl.get((art, q["obj"]), 0) + 1
sag("Lampen", zaehl)
GLUT = {"warm": 11.0, "neon": 34.0}


def an(a, b, c):
    for x in lichter["warm"]:
        x.hide_render = not a
    sonne.hide_render = not c
    bg.inputs[1].default_value = 2.3 if c else 0
    for m in bpy.data.materials:
        if m.name.startswith("Glow_"):
            w = m.name in og.WARM
            m.node_tree.nodes["leucht"].inputs[1].default_value = (GLUT["warm"] if a else 0) if w else (GLUT["neon"] if b else 0)


if MODUS == "vorschau":
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.cycles.use_denoising = True
    sc.cycles.samples = int(40 * TEMPO)
    sc.cycles.max_bounces = 6
    an(True, True, True)
    b, h = (int(x) for x in os.environ.get("MASS", "960x576").split("x"))
    sc.render.resolution_x, sc.render.resolution_y = b, h
    BLICKE = [("wohnen", A(.62, 5.0, 1.75), A(4.9, 6.35, 1.15), 78), ("gaming", A(5.6, 7.2, 1.55), A(7.3, 6.15, 1.18), 80), ("kueche", A(5.6, 4.6, 1.6), A(1.9, .3, 1.15), 75),
              ("schlafen", A(8.0, 4.3, 1.55), A(11.6, 6.9, 1.05), 82), ("bad", A(7.75, 1.95, 1.62), A(10.6, .9, 1.15), 84), ("balkon", A(7.2, 8.7, 1.6), A(1.2, 9.6, .9), 80),
              ("fernsehen", A(4.6, 6.0, 1.45), A(.2, 6.1, 1.15), 80), ("flur", A(3.9, 3.9, 1.6), A(7.2, .9, 1.2), 72)]
    for i, (n, p, z, w) in enumerate(BLICKE):
        if NUR and str(i) not in NUR and n not in NUR:
            continue
        kamera(p, z, w)
        sc.render.filepath = os.path.join(AUS, f"bild_{i}_{n}.png")
        bpy.ops.render.render(write_still=True)
        sag(n)
    if not NUR or "plan" in NUR:
        c = kamera((5.9, -(Z0 - 5.1), 2.93), (5.9, -(Z0 - 5.1) + .0001, 0), 60)
        c.data.type, c.data.ortho_scale = "ORTHO", 13
        c.rotation_euler = (0, 0, 0)
        c.data.clip_start = .001
        sc.render.resolution_x, sc.render.resolution_y = 960, 850
        sc.render.filepath = os.path.join(AUS, "bild_plan.png")
        bpy.ops.render.render(write_still=True)
    sys.exit()

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "atelier_backen.py")).read())
