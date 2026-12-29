# Wird von atelier.py ausgeführt: Lichtkarten für Flächen, Licht je Ecke für Kleinteile und Blätter, Spiegelbilder, Export.
# Fertige Dateien werden übersprungen.
import lichtlage as ll

RAND = 3
BACKEN = {"wohnen": 1920, "schlafen": 1344, "bad": 1152, "balkon": 1024}      # Proben alle zwei Zentimeter, geglättet wird im Raum
sc.cycles.use_denoising = False
sc.cycles.max_bounces = 5
sc.cycles.diffuse_bounces = 4
sc.render.bake.margin_type = "EXTEND"
for k, r in list(ob):
    if k == "spiegel":
        ob[k, r].hide_render = True


def waehle(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


# ------------------------------------------------------------------ Flächen: zweite UV-Ebene
licht_uv, flaechen, stuecke_ = {}, {}, {}
for r in RAEUME:
    p = os.path.join(AUS, f"uv_{r}.npy")
    l = [x for x in raeume[r] if x["klasse"] == "flach"]
    if os.path.exists(p):
        u = np.load(p)
    else:
        u = ll.auslegen([(x["P"], x["T"]) for x in l], GROESSE[r][2], RAND, sag=sag).astype(np.float32)
        np.save(p, u)
    flaechen[r] = np.concatenate([x["P"][x["T"]] for x in l]), np.concatenate([x["N"][x["T"]] for x in l])
    o_, stk = 0, []
    for x in l:
        stk.append(ll.stueck_nr(x["P"], x["T"]) + o_)
        o_ = stk[-1].max() + 1
    stuecke_[r] = np.concatenate(stk)
    me = ob["flach", r].data
    assert len(me.loops) == len(u) * 3, (r, len(me.loops), len(u))
    uv = me.uv_layers.new(name="Licht")
    me.uv_layers.active = uv
    uv.data.foreach_set("uv", u.astype(np.float32).ravel())
    licht_uv[r] = u.reshape(-1, 2)
    sag("UV", r, len(me.polygons))

# ------------------------------------------------------------------ Kleinteile: gleiche Lage und Richtung teilen sich einen Lichtpunkt
punkte = {}
for r in RAEUME:
    l = [x for x in raeume[r] if x["klasse"] in ("punkt", "schrift")]
    P, N, C_, U, T_, M, namen = zusammen(l)
    _, erst, inv = np.unique(np.concatenate([np.round(P, 4), np.round(N * 6)], 1), axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    sch = [n for n, (m, _) in enumerate(namen) if m in og.SCHRIFT]
    fest = ~np.isin(M, sch)
    t = inv[T_]
    for k in ("punkt",):
        bpy.data.objects.remove(ob[k, r])
    q = [{"P": P[erst], "N": N[erst], "C": C_[erst], "U": U[erst], "T": t[fest], "mat": "", "obj": ""}]
    # ein Netz mit den Stoffen der Teile, Beschriftungen als eigenes unsichtbares, damit sie nichts abdecken
    def bau(name, w):
        me = bpy.data.meshes.new(name)
        f = t[w]
        gut = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])
        f, m = f[gut], M[w][gut]
        me.vertices.add(len(erst))
        me.vertices.foreach_set("co", B(P[erst]).astype(np.float32).ravel())
        me.loops.add(f.size)
        me.loops.foreach_set("vertex_index", f.astype(np.int32).ravel())
        me.polygons.add(len(f))
        me.polygons.foreach_set("loop_start", np.arange(0, f.size, 3, dtype=np.int32))
        me.polygons.foreach_set("material_index", m.astype(np.int32))
        me.update(calc_edges=True)
        uv = me.uv_layers.new(name="UV")
        uv.data.foreach_set("uv", np.stack([U[erst][:, 0], 1 - U[erst][:, 1]], 1)[f.ravel()].astype(np.float32).ravel())
        for n, c in (("Col", C_[erst]), ("Bake", np.zeros((len(erst), 3)))):
            a = me.color_attributes.new(n, "FLOAT_COLOR", "POINT")
            a.data.foreach_set("color", np.concatenate([c, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
        me.polygons.foreach_set("use_smooth", np.ones(len(f), bool))
        me.normals_split_custom_set_from_vertices(B(N[erst]).astype(np.float32).tolist())
        for s, ob_ in namen:
            me.materials.append(stoff(s if s not in og.SCHRIFT else "Uni", ob_))
        me.color_attributes.active_color = me.color_attributes["Bake"]
        me.color_attributes.render_color_index = me.color_attributes.find("Bake")
        o = bpy.data.objects.new(name, me)
        sc.collection.objects.link(o)
        return o
    blatt = np.isin(M, [n for n, (m, _) in enumerate(namen) if m in og.LAUB])
    ob["punkt", r] = bau("punkt_" + r, fest & ~blatt)
    if blatt.any():
        ob["laub", r] = bau("laub_" + r, blatt)
    if (~fest).any():
        ob["schrift", r] = bau("schrift_" + r, ~fest)
        ob["schrift", r].visible_shadow = ob["schrift", r].visible_diffuse = ob["schrift", r].visible_glossy = False
    S = PUNKTE[r]
    while S * S < len(erst):
        S *= 2
    punkte[r] = {"inv": inv, "zahl": len(erst), "S": S, "T": t, "P": P[erst], "N": N[erst], "laub": np.isin(np.arange(len(erst)), t[blatt])}
    sag("Lichtpunkte", r, len(erst), "von", len(P), "Ecken, Bild", S)


# Was sieht eine Stelle? Proben, die in einem anderen Teil stecken oder verdeckt anliegen, sind schwarz und würden als Schatten in die
# sichtbaren Nachbarn laufen. Sie zählen nicht mit.
_szene = ll.szene([x["P"][x["T"]] for l in raeume.values() for x in l if x["klasse"] in ("flach", "punkt") and x["mat"] not in og.LAUB])
frei = lambda P, N: ll.frei(_szene, P, N)


def lightmap(r, k, s, proben):
    pfad = os.path.join(AUS, f"licht_{r}_{k}_{s}x{s}.raw")
    if os.path.exists(pfad):
        return
    b = BACKEN[r] if k != "b" or r == "wohnen" else 512
    roh = os.path.join(AUS, f"roh_{r}_{k}_{b}.npy")
    if not os.path.exists(roh):
        o = ob["flach", r]
        o.data.uv_layers.active = o.data.uv_layers["Licht"]
        img = bpy.data.images.new("ziel", b, b, float_buffer=True, alpha=True)
        img.colorspace_settings.name = "Linear Rec.709"
        knoten = []
        for m in o.data.materials:
            q = m.node_tree.nodes.new("ShaderNodeTexImage")
            q.image = img
            m.node_tree.nodes.active = q
            knoten.append((m, q))
        sc.cycles.samples = proben
        sc.render.bake.margin = 0
        waehle(o)
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, use_clear=True)
        a = np.empty(b * b * 4, np.float32)
        img.pixels.foreach_get(a)
        for m, q in knoten:
            m.node_tree.nodes.remove(q)
        bpy.data.images.remove(img)
        np.save(roh, a.reshape(b, b, 4)[::-1].astype(np.float16))
        sag("Gebacken", r, k, b)
    a = np.load(roh).astype(np.float32)
    if (r, b) not in stellen:
        o_, n_, art, nr = ll.bildpunkte(licht_uv[r].reshape(-1, 3, 2), *flaechen[r], b, 0)
        w = art == 2
        w[w] = frei(o_[w], n_[w])
        stellen[r, b] = o_[w], n_[w], w, stuecke_[r][nr[w]]
        sag("Proben", r, b, int(w.sum()), "von", int((art == 2).sum()))
    P_, N_, w, S_ = stellen[r, b]
    da = a[w][:, 3] > .5
    O_, R_, art, nr = ll.bildpunkte(licht_uv[r].reshape(-1, 3, 2), *flaechen[r], s, RAND)
    z = art > 0
    aus = np.zeros((s, s, 3), np.float32)
    aus[z] = ll.ruhig(P_[da], N_[da], np.clip(a[w][da][:, :3], 0, 60), O_[z], R_[z], S_[da], stuecke_[r][nr[z]])
    from scipy.ndimage import distance_transform_edt
    iy, ix = distance_transform_edt(~z, return_distances=False, return_indices=True)
    aus = aus[iy, ix]
    aus.astype(np.float16).tofile(pfad + ".neu")
    os.rename(pfad + ".neu", pfad)
    sag("Lichtkarte", r, k, s, "belegt", round(float(z.mean()), 2), "Mittel", round(float(aus[z].mean()), 4), "max", round(float(aus.max()), 2))


stellen = {}


def lichtpunkte(r, k, proben):
    q = punkte[r]
    S = q["S"]
    pfad = os.path.join(AUS, f"punkt_{r}_{k}_{S}x{S}.raw")
    if os.path.exists(pfad):
        return
    w = np.zeros((q["zahl"], 3), np.float32)
    for n in ("punkt", "schrift", "laub"):
        o = ob.get((n, r))
        if o is None or not len(o.data.polygons):
            continue
        for x in RAEUME:                                     # Blätter beschatten einander, aber nicht den Raum
            if ("laub", x) in ob:
                ob["laub", x].visible_shadow = n == "laub"
        waehle(o)
        o.data.color_attributes.active_color = o.data.color_attributes["Bake"]
        sc.cycles.samples = proben
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, target="VERTEX_COLORS")
        a = np.empty(q["zahl"] * 4, np.float32)
        o.data.color_attributes["Bake"].data.foreach_get("color", a)
        i = np.empty(len(o.data.loops), np.int32)
        o.data.loops.foreach_get("vertex_index", i)
        i = np.unique(i)
        w[i] = a.reshape(-1, 4)[i, :3]
    for x in RAEUME:
        if ("laub", x) in ob:
            ob["laub", x].visible_shadow = False
    if "frei" not in q:
        q["frei"] = frei(q["P"], q["N"]) | q["laub"]
    f, w = q["frei"], np.clip(w, 0, 60)
    neu = np.zeros_like(w)
    for g, rad, n in ((q["laub"], .008, 6), (~q["laub"], .012, 12)):
        if g.any():
            neu[g] = ll.glaetten(q["P"][g & f], q["N"][g & f], w[g & f], q["P"][g], q["N"][g], rad, .5, min(n, int((g & f).sum())))[0]
    a = np.zeros((S * S, 3), np.float32)
    a[:len(w)] = neu
    a.reshape(S, S, 3).astype(np.float16).tofile(pfad + ".neu")
    os.rename(pfad + ".neu", pfad)
    sag("Lichtpunkte", r, k, "Mittel", round(float(neu.mean()), 4), "max", round(float(neu.max()), 2), "steckt", int((~f).sum()))


for (n, r), o in ob.items():
    if n == "laub":                                          # gesprenkelte Blattschatten auf jeder Fläche sahen aus wie Flecken
        o.visible_shadow = False
for k, was in (("c", (False, False, True)), ("a", (True, False, False)), ("b", (False, True, False))):
    an(*was)
    for r in RAEUME:
        s = GROESSE[r]["abc".index(k)]
        lightmap(r, k, s, max(4, int({"a": 26, "b": 16, "c": 24}[k] * TEMPO)))
        lichtpunkte(r, k, max(8, int(48 * TEMPO)))

# ------------------------------------------------------------------ Spiegelbilder
for k, r in list(ob):
    if k in ("glas", "spiegel"):
        ob[k, r].hide_render = k == "glas"
sc.cycles.use_denoising = True
sc.cycles.samples = int(36 * TEMPO) + 6
sc.render.image_settings.file_format = "OPEN_EXR"
sc.render.image_settings.color_depth = "16"
MITTE = {"wohnen": A(4.6, 4.3, 1.5), "schlafen": A(8.7, 5.2, 1.6), "bad": A(9.3, 1.75, 1.5), "balkon": A(5.0, 9.1, 1.5), "flur": A(7.24, .453, 1.53)}
ob["spiegel", "wohnen"].hide_render = True
for r, m in MITTE.items():
    for k, was in (("a", (True, False, True)), ("b", (False, True, False))) if r != "flur" else (("", (True, True, True)),):
        b = 2048 if r == "flur" else 1024
        pfad = os.path.join(AUS, f"spiegel_{r}{'_' + k if k else ''}_{b}x{b // 2}.raw")
        if os.path.exists(pfad):
            continue
        an(*was)
        c = kamera(m, (m[0], m[1] + 5, m[2]), 90)
        c.data.type, c.data.panorama_type = "PANO", "EQUIRECTANGULAR"
        sc.render.resolution_x, sc.render.resolution_y = b, b // 2
        sc.render.filepath = os.path.join(AUS, f"spiegel_{r}_{k}.exr")
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath)
        im.colorspace_settings.name = "Linear Rec.709"
        q = np.empty(b * b // 2 * 4, np.float32)
        im.pixels.foreach_get(q)
        np.clip(q.reshape(b // 2, b, 4)[::-1, :, :3], 0, 60).astype(np.float16).tofile(pfad)
        sag("Spiegelbild", r, k)

# ------------------------------------------------------------------ Export
stoffe = sorted({x["mat"] for l in raeume.values() for x in l if x["klasse"] in ("flach", "punkt", "schrift")})
werte, lage, zahl = og.tafeln(orig, stoffe, ASSETS)
gamma = lambda c: np.clip(c, 0, 1) ** (1 / 2.2)
PLATTE = np.array([3.971, .925, Z0 - 5.544])


def ist_platte(x):
    if x["obj"] != "Schallplattenspieler":
        return np.zeros(len(x["T"]), bool)
    m = x["P"][x["T"]].mean(1) - PLATTE
    return (np.hypot(m[:, 0], m[:, 2]) < .146) & (np.abs(m[:, 1]) < .0045)



# Tastatur und Maus auf dem Schreibtisch werden bedienbar: Kappen mit Nummer, Maus als eigenes Netz
def lokal(p, mitte, gier):
    """Welt -> Tischgerät: x nach rechts, z zum Benutzer, wie Basis(UP, gier) in der App"""
    d = p - mitte
    c, s = math.cos(gier), math.sin(gier)
    return np.stack([d[..., 0] * c - d[..., 2] * s, d[..., 1], d[..., 0] * s + d[..., 2] * c], -1)


def geraete():
    kappen, maus = [], []
    for nr, x in enumerate(raeume["wohnen"]):
        if x["obj"] != "Eingabegeraete" or x["klasse"] not in ("punkt", "flach"):
            continue
        k, _ = og.stuecke(x["P"], x["T"])
        for i in range(k.max() + 1):
            p = x["P"][np.unique(x["T"][k == i])]
            lo, hi = p.min(0), p.max(0)
            if x["mat"] == "Kunststoff" and abs(lo[1] - .814) < .002 and abs(hi[1] - .830) < .002:
                kappen.append((nr, i, lo, hi, p, x["C"][x["T"][k == i][0, 0]]))
            elif x["mat"] == "Kunststoff" and hi[0] - lo[0] > .10:
                maus.append((lo, hi, p))
    assert len(kappen) == 85 and len(maus) == 1, (len(kappen), len(maus))
    M = np.array([(a[2] + a[3]) / 2 for a in kappen])
    # Richtung: die beiden äußersten Kappen der obersten Reihe (Esc links, Entf rechts)
    oben = M[M[:, 0] > M[:, 0].max() - .018]
    a, b = oben[oben[:, 2].argmin()], oben[oben[:, 2].argmax()]
    gier = math.atan2(-(b - a)[2], (b - a)[0])
    mitte = np.array([(M[:, 0].min() + M[:, 0].max()) / 2, .830, (M[:, 2].min() + M[:, 2].max()) / 2])
    q = lokal(M, mitte, gier)
    reihe = np.round((q[:, 2] - q[:, 2].min()) / .0215).astype(int)
    ordnung = np.lexsort((q[:, 0], reihe))
    assert np.bincount(reihe).tolist() == [15, 15, 15, 15, 15, 10], np.bincount(reihe)
    plaetze, nummern = [], {}
    for n, i in enumerate(ordnung):
        p = lokal(kappen[i][4], mitte, gier)
        lo, hi = p.min(0), p.max(0)
        plaetze.append([round(float(v), 4) for v in ((lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2, hi[0] - lo[0], hi[2] - lo[2])])
        nummern[kappen[i][0], kappen[i][1]] = n
    P = np.array(plaetze)
    gross = [round(float((np.abs(P[:, k]) + P[:, k + 2] / 2).max() * 2), 4) for k in (0, 1)]
    # Maus: lange Achse, Nase dahin, wo das Kabel ankommt (+x)
    lo, hi, p = maus[0]
    m = (lo + hi) / 2
    d = p[:, [0, 2]] - m[[0, 2]]
    e = np.linalg.eigh(d.T @ d)[1][:, 1]
    e = e if e[0] > 0 else -e
    mlage = [round(float(m[0]), 4), round(float(lo[1]), 4), round(float(m[2]), 4), round(math.atan2(-e[0], -e[1]), 4)]
    return nummern, plaetze, [*np.round(mitte, 4).tolist(), round(gier, 4), *gross], mlage, (lo - .003, hi + (.003, .003, .003))


kappen_nr, kappen_platz, tast_lage, maus_lage, maus_kasten = geraete()
tast_mitte = np.array(tast_lage[:3])


def taste_unter(p):
    """Nummer der Taste unter einem Punkt der Beschriftung"""
    q = lokal(p, tast_mitte, tast_lage[3])
    K = np.array(kappen_platz)
    d = np.maximum(np.abs(q[0] - K[:, 0]) - K[:, 2] / 2, np.abs(q[2] - K[:, 1]) - K[:, 3] / 2)
    return int(d.argmin()) if d.min() < .001 and abs(q[1]) < .002 else -1


def tasten(x):
    """Je Dreieck die Nummer der Taste oder -1"""
    n = np.full(len(x["T"]), -1)
    if x["obj"] != "Eingabegeraete":
        return n
    k, _ = og.stuecke(x["P"], x["T"])
    for i in range(k.max() + 1):
        w = k == i
        if x["klasse"] == "schrift":
            n[w] = taste_unter(x["P"][np.unique(x["T"][w])].mean(0))
        else:
            nr = next(j for j, y in enumerate(raeume["wohnen"]) if y is x)
            n[w] = kappen_nr.get((nr, i), -1)
    return n


def ist_maus(x):
    if x["obj"] != "Eingabegeraete":
        return np.zeros(len(x["T"]), bool)
    k, _ = og.stuecke(x["P"], x["T"])
    aus = np.zeros(len(k), bool)
    for i in range(k.max() + 1):
        p = x["P"][np.unique(x["T"][k == i])]
        aus[k == i] = bool((p >= maus_kasten[0]).all() and (p <= maus_kasten[1]).all())
    return aus


for r in RAEUME:
    teile = {}

    def dazu(x, art, L, T_=None):
        """L: Lichtlage je Dreiecksecke"""
        T_ = x["T"] if T_ is None else T_
        if not len(T_) or x["mat"] == "System":             # auf dem zweiten Monitor läuft ein echter Bildschirm
            return
        nr = stoffe.index(x["mat"]) if x["mat"] in stoffe else 0
        if r in ("bad", "wohnen") and art in ("atelier", "atelier_punkt", "atelier_punkt_zwei"):
            # Was hinter der Spiegelfläche liegt, darf durch die Spiegel nicht zu sehen sein: eigener Shader, siehe LOCH
            p = x["P"][T_]
            w = (p[..., 2].max(1) > og.SPIEGEL_Z - .001) & (p[..., 0].max(1) > 7.7) & (p[..., 0].min(1) < 10.7) & (p[..., 1].max(1) > .6)
            if w.any() and not w.all():
                dazu({**x, "loch": True}, art, L[w], T_[w])
                T_, L = T_[~w], L[~w]
            if w.all() or x.get("loch"):
                art += "_loch"
        c = np.concatenate([gamma(x["C"]), np.full((len(x["C"]), 1), nr / 255)], 1)
        k = T_.ravel()
        q = og.straff({"P": x["P"][k], "N": x["N"][k], "C": c[k], "U": x["U"][k], "L": L.reshape(-1, 2), "T": np.arange(len(k)).reshape(-1, 3)})
        # Noch einmal vereinfachen, jetzt samt Lichtlage: Das Licht ist berechnet, dafür braucht es die feinen Dreiecke nicht mehr
        if art.startswith("atelier") and "tasten" not in art and "schrift" not in art and x["obj"] != "Platte":
            punkt = "punkt" in art
            A_ = np.concatenate([q["N"], q["C"][:, :3], q["U"]] + ([] if punkt else [q["L"]]), 1)
            w = [.004] * 3 + ([.004] * 3 if x["mat"] in og.LAUB else [.002] * 3) + [.004] * 2 + ([] if punkt else [.25] * 2)
            grenze = .0012 if x["mat"] in og.LAUB else .0011 if punkt else .0008
            q = og.straff(q, og.vereinfachen(q["T"], q["P"], A_, w, grenze))
            if not len(q["T"]):
                return
        teile.setdefault(x["obj"], {}).setdefault(art, []).append(q)

    # Reihenfolge wie in netz(): erst alle Flächen, dann alle Kleinteile
    o = 0
    for x in raeume[r]:
        if x["klasse"] == "flach":
            n = len(x["T"])
            u = licht_uv[r][o * 3:(o + n) * 3].reshape(-1, 3, 2)
            o += n
            dazu(x, "atelier" + ("_zwei" if x["zwei"] else ""), np.stack([u[..., 0], 1 - u[..., 1]], -1))
    assert o * 3 == len(licht_uv[r]), (o * 3, len(licht_uv[r]))
    o, S = 0, punkte[r]["S"]
    for x in raeume[r]:
        if x["klasse"] in ("punkt", "schrift"):
            i = punkte[r]["inv"][o:o + len(x["P"])][x["T"]]
            o += len(x["P"])
            L = np.stack([(i % S + .5) / S, (i // S + .5) / S], -1)
            art = "atelier_schrift" if x["klasse"] == "schrift" else "atelier_punkt" + ("_zwei" if x["zwei"] else "")
            p, t, m = ist_platte(x), tasten(x), ist_maus(x)
            rest = ~p & (t < 0) & ~m
            dazu(x, art, L[rest], x["T"][rest])
            if p.any():
                dazu({**x, "obj": "Platte"}, art, L[p], x["T"][p])
            if m.any():
                dazu({**x, "obj": "Maus"}, art, L[m], x["T"][m])
            if (t >= 0).any():
                # Farbe trägt hier: r Helligkeit der Schrift, g Nummer der Taste, b Sorte der Kappe
                w = np.flatnonzero(t >= 0)
                T_ = np.arange(len(w) * 3).reshape(-1, 3)
                e = x["T"][w].ravel()
                c = x["C"][x["T"][w][:, 0]]
                sorte = np.where(c[:, 0] > 2.2 * c[:, 1], 1.0, np.where(c.mean(1) < .25, .75, 0.0)) if art != "atelier_schrift" else np.zeros(len(w))
                f = np.stack([gamma(c.mean(1)), t[w] / 255, sorte], 1)
                y = {**x, "obj": "Tasten", "P": x["P"][e], "N": x["N"][e], "U": x["U"][e], "C": np.repeat(f, 3, 0) ** 2.2, "T": T_}
                dazu(y, "atelier_tastenschrift" if art == "atelier_schrift" else "atelier_tasten", L[w])
        elif x["klasse"] in ("glas", "warm", "neon", "spiegel"):
            art = {"glas": "glas", "warm": "licht_warm", "neon": "licht_neon", "spiegel": "atelier_spiegel"}[x["klasse"]]
            dazu(x, art, np.zeros((len(x["T"]), 3, 2)))
    # Hülle für Zusammenstöße: die großen Flächen, auf einen Zentimeter genau
    h = [x for x in raeume[r] if x["klasse"] in ("flach", "glas")]
    P_ = np.concatenate([x["P"] for x in h])
    u_, inv_ = np.unique(np.round(P_, 3), axis=0, return_inverse=True)
    o = np.cumsum([0] + [len(x["P"]) for x in h])
    T_ = inv_.ravel()[np.concatenate([x["T"] + k for x, k in zip(h, o)])]
    T_ = T_[(T_[:, 0] != T_[:, 1]) & (T_[:, 1] != T_[:, 2]) & (T_[:, 0] != T_[:, 2])]
    T_ = og.vereinfachen(T_, u_, np.zeros((len(u_), 1)), [0.0], .008)
    hk = np.unique(T_)
    um = np.zeros(len(u_), np.int64)
    um[hk] = np.arange(len(hk))
    netze_ = {"Huelle": [{"mat": "huelle", "idx": um[T_], "POSITION": u_[hk], "NORMAL": np.tile([0., 1, 0], (len(hk), 1))}]}
    sag("Hülle", r, len(T_))
    for name, arten in teile.items():
        prims = []
        for art, l in arten.items():
            p = {"mat": art, "idx": [], "POSITION": [], "NORMAL": [], "TEXCOORD_0": [], "TEXCOORD_1": [], "COLOR_0": []}
            o = 0
            for q in l:
                for f, k in (("P", "POSITION"), ("N", "NORMAL"), ("U", "TEXCOORD_0"), ("L", "TEXCOORD_1"), ("C", "COLOR_0")):
                    p[k].append(q[f])
                p["idx"].append(q["T"] + o)
                o += len(q["P"])
            prims.append({k: v if k == "mat" else np.concatenate(v) for k, v in p.items()})
        netze_[name] = prims
    netze.schreiben(os.path.join(ASSETS, f"raum_{r}.glb"), netze_)
    sag("Export", r, sum(len(p["idx"]) for ps in netze_.values() for p in ps), "Dreiecke,", len(netze_), "Teile,", sum(len(ps) for ps in netze_.values()), "Flächen")

# Aussicht: Netze wie sie sind. Oben schließt eine Kuppel: der Himmel des Originals nach oben gespiegelt, zum Scheitel hin eine Farbe
prims = []
for q in aussicht:
    c = np.concatenate([gamma(q["C"]), np.ones((len(q["C"]), 1))], 1)
    prims.append({"mat": "aussicht_" + q["mat"].lower(), "idx": q["T"], "POSITION": q["P"], "NORMAL": q["N"], "TEXCOORD_0": q["U"], "COLOR_0": c})
h = next(q for q in aussicht if q["mat"] == "Sonnenhimmel")
hoch = h["P"][:, 1].max()
rad = np.hypot(h["P"][:, 0] - 5.9, h["P"][:, 2] - (Z0 - 4.1)).max()
oben = (himmel[:200].astype(np.float32).mean((0, 1)) / 255)
n, m = 64, 10
P_, U_, F_ = [], [], []
for i in range(m + 1):
    t = i / m
    for a in range(n + 1):
        w = a / n * 2 * np.pi - np.pi
        rr = (rad - .15) * np.cos(t * np.pi / 2)
        P_.append((5.9 + np.sin(w) * rr, hoch - 1.0 + 27 * np.sin(t * np.pi / 2), Z0 - 4.1 - np.cos(w) * rr))
        U_.append((a / n, abs(.0125 - .25 * t)))
        F_.append((*oben, 1 - np.clip(t / .8, 0, 1) ** 1.3))
idx = [(i * (n + 1) + a + p, i * (n + 1) + a + q, i * (n + 1) + a + s_) for i in range(m) for a in range(n) for p, q, s_ in ((0, 1, n + 1), (1, n + 2, n + 1))]
prims.append({"mat": "aussicht_sonnenhimmel", "idx": np.array(idx), "POSITION": np.array(P_), "NORMAL": np.tile([0., -1, 0], (len(P_), 1)), "TEXCOORD_0": np.array(U_), "COLOR_0": np.array(F_)})
netze.schreiben(os.path.join(ASSETS, "raum_aussicht.glb"), {f"{p['mat']}_{i}": [p] for i, p in enumerate(prims)})
cv2.imwrite(os.path.join(ASSETS, "atelier_himmel.jpg"), orig.bild("Sonnenhimmel"), [cv2.IMWRITE_JPEG_QUALITY, 92])
cv2.imwrite(os.path.join(ASSETS, "atelier_fassade.jpg"), orig.bild("Fassade"), [cv2.IMWRITE_JPEG_QUALITY, 90])
for n_, d in (("Abendsee", "apartment_see"), ("Pixelmeer", "apartment_nacht")):
    cv2.imwrite(os.path.join(ASSETS, d + ".jpg"), orig.bild(n_)[..., :3], [cv2.IMWRITE_JPEG_QUALITY, 93])

# ------------------------------------------------------------------ Orte
orte = {"_stoffe": [[n, *werte[n]] for n in stoffe], "_tasten": kappen_platz, "tastatur07": tast_lage, "maus07": maus_lage}
print("Stapel", lage)
t, p = anker_["Abendsee"], anker_["Pixelmeer"]
orte["tv_wohnen"] = [round(t["lo"][0] + .004, 4), round((t["lo"][1] + t["hi"][1]) / 2, 4), round((t["lo"][2] + t["hi"][2]) / 2, 4), round(math.pi / 2, 4), round(t["hi"][2] - t["lo"][2], 4)]
s_, c_ = p["hi"][0] - p["lo"][0], (p["hi"][2] - p["lo"][2]) / 2
orte["pc_wohnen"] = [round(p["hi"][0], 4), round((p["lo"][1] + p["hi"][1]) / 2, 4), round((p["lo"][2] + p["hi"][2]) / 2, 4), round(-math.pi / 2, 4), round(2 * c_, 4), round((c_ * c_ + s_ * s_) / (2 * s_), 3), round(p["hi"][1] - p["lo"][1], 4)]
q = next(q for q in orig.teile() if q["mat"] == "System")          # steht hochkant und schräg
lo, hi, m, n_ = q["P"].min(0), q["P"].max(0), (q["P"].min(0) + q["P"].max(0)) / 2, q["N"].mean(0)
orte["pc2_wohnen"] = [*np.round(m + n_ * .0008, 4).tolist(), round(math.atan2(n_[0], n_[2]), 4), round(float(np.hypot(hi[0] - lo[0], hi[2] - lo[2])), 4), round(float(hi[1] - lo[1]), 4)]
orte["wohnungstuer"] = [6.48, 1.10, round(Z0 - .06, 3), round(math.pi, 4)]
orte["plattenteller"] = [*np.round(PLATTE, 4).tolist(), 0]
orte["schalter_wohnen"] = [7.405, 1.19, round(Z0 - 3.197, 3), round(-math.pi / 2, 4)]
orte["schalter_bad"] = [7.60, 1.19, round(Z0 - .826, 3), round(math.pi / 2, 4)]
orte["schalter_schlafen"] = [7.60, 1.21, round(Z0 - 4.757, 3), round(math.pi / 2, 4)]
json.dump(orte, open(os.path.join(ASSETS, "wohnung.json"), "w"), indent=0)
sag("fertig")
