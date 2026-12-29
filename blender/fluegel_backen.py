# Wird von fluegel.py ausgeführt: UVs, Lightmaps (Lampen, Akzent, Stadt), Spiegelbilder, Export. Fertige Dateien werden übersprungen.
import time

import lichtlage as ll

RAND = 3

PROBEN = max(4, int(32 * TEMPO))
t0 = time.time()
raeume = [r for r in zimmer if not NUR or r.name in NUR]


def sag(*a):
    print(f"[{time.time() - t0:6.0f}s]", *a, flush=True)


def waehle(*os_):
    bpy.ops.object.select_all(action="DESELECT")
    for o in os_:
        o.select_set(True)
    bpy.context.view_layer.objects.active = os_[0]


# ---- Bilder in das Raumnetz, dann zweite UV-Ebene
netz = {}
for r in zimmer:
    o = ob["r_" + r.name]
    if "bild_" + r.name in ob:
        waehle(o, ob.pop("bild_" + r.name))
        bpy.ops.object.join()
    netz[r.name] = o
lage_, stk_ = {}, {}
for r in zimmer:
    o = netz[r.name]
    waehle(o)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris(quad_method="BEAUTY", ngon_method="BEAUTY")
    bpy.ops.object.mode_set(mode="OBJECT")
    me = o.data
    uv = me.uv_layers.new(name="Licht")
    me.uv_layers.active = uv
    n = len(me.polygons)
    assert len(me.loops) == 3 * n
    vi, co, no = np.empty(3 * n, np.int32), np.empty(len(me.vertices) * 3, np.float32), np.empty(9 * n, np.float32)
    me.loops.foreach_get("vertex_index", vi)
    me.vertices.foreach_get("co", co)
    me.corner_normals.foreach_get("vector", no)
    P_, N_ = co.reshape(-1, 3)[vi].reshape(-1, 3, 3), no.reshape(-1, 3, 3)
    u_ = ll.auslegen([(co.reshape(-1, 3), vi.reshape(-1, 3))], r.groesse, RAND, sag=sag)
    uv.data.foreach_set("uv", u_.astype(np.float32).ravel())
    lage_[r.name] = u_, P_, N_
    stk_[r.name] = ll.stueck_nr(co.reshape(-1, 3), vi.reshape(-1, 3))
    sag("UV", r.name, n)

metall = {}
for n, m in mats.items():                                 # Metall streut nicht: fürs Backen matt rechnen
    b = m.node_tree.nodes.get("bsdf")
    if b:
        metall[n] = b.inputs["Metallic"].default_value
        b.inputs["Metallic"].default_value = 0
sc.cycles.use_denoising = False
sc.cycles.max_bounces = 5
sc.cycles.diffuse_bounces = 4
sc.render.bake.margin = 0
for n, o in ob.items():
    if n.startswith("glas_"):
        o.hide_render = True
for o in sc.objects:
    if o.name.startswith("glas_"):
        o.hide_render = True


stellen = {}
szene = ll.szene([P_ for _, P_, _ in lage_.values()])


def lightmap(r, k, s, proben):
    pfad = os.path.join(AUS, f"licht_{r.name}_{k}_{s}x{s}.raw")
    if os.path.exists(pfad):
        return
    o = netz[r.name]
    img = bpy.data.images.new("ziel", s, s, float_buffer=True, alpha=True)
    img.colorspace_settings.name = "Linear Rec.709"
    knoten = []
    for m in o.data.materials:
        q = m.node_tree.nodes.new("ShaderNodeTexImage")
        q.image = img
        m.node_tree.nodes.active = q
        knoten.append((m, q))
    sc.cycles.samples = proben
    waehle(o)
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, use_clear=True)
    a = np.empty(s * s * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(s, s, 4)[::-1]
    for m, q in knoten:
        m.node_tree.nodes.remove(q)
    bpy.data.images.remove(img)
    # Glätten nach der Lage im Raum, siehe lichtlage.py; Proben, die in anderen Teilen stecken, zählen nicht
    if (r.name, s) not in stellen:
        O_, R_, art, nr = ll.bildpunkte(*lage_[r.name], s, RAND)
        w = art == 2
        w[w] = ll.frei(szene, O_[w], R_[w])
        stellen[r.name, s] = O_, R_, art > 0, w, stk_[r.name][nr]
    O_, R_, z, w, nr = stellen[r.name, s]
    w = w & (a[..., 3] > .5)
    v = np.clip(a[..., :3], 0, 60)
    a = np.zeros((s, s, 3), np.float32)
    a[z] = ll.ruhig(O_[w], R_[w], v[w], O_[z], R_[z], nr[w], nr[z])
    from scipy.ndimage import distance_transform_edt
    iy, ix = distance_transform_edt(~z, return_distances=False, return_indices=True)
    a = a[iy, ix]
    a.astype(np.float16).tofile(pfad + ".neu")
    os.rename(pfad + ".neu", pfad)
    sag("Lightmap", r.name, k, s, "Mittel", round(float(a.mean()), 4), "max", round(float(a.max()), 2))


def pflanzen(r, k):
    pfad = os.path.join(AUS, f"pflanze_{r.name}_{k}.npy")
    o = ob.get("pfl_" + r.name)
    if o is None or os.path.exists(pfad):
        return
    ca = o.data.color_attributes.get("Bake") or o.data.color_attributes.new("Bake", "FLOAT_COLOR", "POINT")
    o.data.color_attributes.active_color = ca
    o.data.color_attributes.render_color_index = o.data.color_attributes.find("Bake")
    waehle(o)
    sc.cycles.samples = PROBEN * 2
    bpy.ops.object.bake(type="COMBINED", target="VERTEX_COLORS")
    a = np.empty(len(o.data.vertices) * 4, np.float32)
    o.data.color_attributes["Bake"].data.foreach_get("color", a)
    np.save(pfad, a.reshape(-1, 4)[:, :3])
    sag("Pflanzen", r.name, k)


for k, an in (("a", (True, False, False)), ("b", (False, True, False)), ("c", (False, False, True))):
    schalten(bg, *an)
    for r in raeume:
        s = r.groesse if k == "a" else r.groesse // 2
        lightmap(r, k, s, PROBEN if k == "a" else PROBEN + 6)
        pflanzen(r, k)

# ---- Spiegelbild je Raum
for n, w in metall.items():
    mats[n].node_tree.nodes["bsdf"].inputs["Metallic"].default_value = w
for o in sc.objects:
    if o.name.startswith("glas_"):
        o.hide_render = False
sc.cycles.use_denoising = True
sc.cycles.samples = int(40 * TEMPO) + 6
sc.render.resolution_x, sc.render.resolution_y = 1024, 512
sc.render.image_settings.file_format = "OPEN_EXR"
sc.render.image_settings.color_depth = "16"
MITTE = {"gang": (7.2, -14, 1.5), "team": (2.2, -11, 1.5), "leiter": (2.6, -18.6, 1.6), "gym": (12.6, -21.2, 1.5), "archiv": (1.6, -26.3, 1.5),
         "treff": (10.8, -27.0, 1.5), "kantine": (9.8, 14.2, 1.5), "wc": (12.2, 7.6, 1.5)}
for k, an in (("a", (True, False, True)), ("b", (False, True, False))):
    schalten(bg, *an)
    for r in raeume:
        pfad = os.path.join(AUS, f"spiegel_{r.name}_{k}_1024x512.raw")
        if r.name not in MITTE or os.path.exists(pfad):
            continue
        m = MITTE[r.name]
        c = kamera(m, (m[0], m[1] + 5, m[2]), 90)
        c.data.type, c.data.panorama_type = "PANO", "EQUIRECTANGULAR"
        sc.render.filepath = os.path.join(AUS, f"spiegel_{r.name}_{k}.exr")
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath)
        im.colorspace_settings.name = "Linear Rec.709"
        q = np.empty(1024 * 512 * 4, np.float32)
        im.pixels.foreach_get(q)
        np.clip(q.reshape(512, 1024, 4)[::-1, :, :3], 0, 60).astype(np.float16).tofile(pfad)
        sag("Spiegelbild", r.name, k)

# ---- Export: ein GLB je Raum, Farben mit Gammakurve
for r in raeume:
    o = ob.get("pfl_" + r.name)
    if o is not None:
        me = o.data
        A, B, C = (np.load(os.path.join(AUS, f"pflanze_{r.name}_{k}.npy")) for k in "abc")
        n = len(me.vertices)
        for name in ("Col", "Bake"):
            if name in me.color_attributes:
                me.color_attributes.remove(me.color_attributes[name])
        F = np.ones((n, 4), np.float32)
        F[:, :3] = np.clip(A / 4, 0, 1) ** (1 / 2.2)
        c = me.color_attributes.new("Farbe", "FLOAT_COLOR", "POINT")
        c.data.foreach_set("color", F.ravel())
        me.color_attributes.active_color_index = me.color_attributes.render_color_index = me.color_attributes.find("Farbe")
        uv = me.uv_layers.new(name="Licht")
        vi = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", vi)
        # u: Akzent, v: Stadt (der Export dreht v um)
        uv.data.foreach_set("uv", np.stack([np.clip(B.mean(1), 0, 8)[vi], 1 - np.clip(C.mean(1), 0, 8)[vi]], 1).astype(np.float32).ravel())
    d = netz[r.name].data
    q = np.empty(len(d.color_attributes["Col"].data) * 4, np.float32)
    d.color_attributes["Col"].data.foreach_get("color", q)
    d.color_attributes["Col"].data.foreach_set("color", np.clip(q, 0, 1) ** (1 / 2.2))
    d.color_attributes.active_color = d.color_attributes["Col"]
    teile = [ob[x.name] for x in r.gruppen() if x.name in ob]
    waehle(*teile)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSETS, f"raum_{r.name}.glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_normals=True, export_texcoords=True, export_materials="EXPORT", export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_apply=False, export_animations=False, export_image_format="NONE")
json.dump(anker, open(os.path.join(ASSETS, "fluegel.json"), "w"), indent=0)
sag("fertig")
