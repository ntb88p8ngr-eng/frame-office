# Wird von buero.py ausgeführt: UVs, Lightmaps, Spiegelbild, Export.
import time

GROESSE = {"boden": 1024, "raum": 2048, "moebel": 2048, "tisch": 1024, "studio": 1024}
NUR = [x for x in os.environ.get("NUR", "").split(",") if x]          # leer = alles neu rechnen
PROBEN = max(4, int(32 * TEMPO))
t0 = time.time()


def sag(*a):
    print(f"[{time.time() - t0:6.0f}s]", *a, flush=True)


def waehle(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o


# ---- zweite UV-Ebene
for n in GROESSE:
    o = ob[n]
    uv = o.data.uv_layers.new(name="Licht")
    o.data.uv_layers.active = uv
    if n == "boden":
        ko = {0: (-5, -6)}
        for l in o.data.loops:
            p = o.data.vertices[l.vertex_index].co
            uv.data[l.index].uv = ((p.x + 5) / 14.4, (p.y + 6) / 12.0)
        continue
    waehle(o)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=.0012, area_weight=0, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    sag("UV", n)

for m in mats.values():                                # Metall streut nicht: fürs Backen matt rechnen
    b = m.node_tree.nodes.get("bsdf")
    if b:
        b.inputs["Metallic"].default_value = 0
sc.cycles.use_denoising = False
sc.cycles.max_bounces = 5
sc.cycles.diffuse_bounces = 4
sc.cycles.samples = PROBEN
sc.render.bake.margin = 6
sc.render.bake.margin_type = "EXTEND"
ob["glas"].hide_render = True


def entrauschen(a, lightmap=True):
    """OIDN mit dem Filter für Lightmaps."""
    import ctypes as C
    import oidn
    a = np.ascontiguousarray(a.astype(np.float32))
    aus = np.zeros_like(a)
    d = oidn.NewDevice()
    oidn.CommitDevice(d)
    f = oidn.NewFilter(d, "RTLightmap" if lightmap else "RT")
    oidn.SetSharedFilterImage(f, "color", a, oidn.FORMAT_FLOAT3, a.shape[1], a.shape[0])
    oidn.SetSharedFilterImage(f, "output", aus, oidn.FORMAT_FLOAT3, a.shape[1], a.shape[0])
    for name, wert in (("hdr", True),):
        if not lightmap:
            oidn.SetFilter1b(f, name, wert) if hasattr(oidn, "SetFilter1b") else oidn.SetFilter1f(f, name, wert)
    oidn.CommitFilter(f)
    oidn.ExecuteFilter(f)
    fehler = oidn.GetDeviceError(d) if hasattr(oidn, "GetDeviceError") else None
    oidn.ReleaseFilter(f)
    oidn.ReleaseDevice(d)
    return aus if aus.max() > 0 else a


def lightmap(name, pass_):
    o, s = ob[name], int(GROESSE[name] * (1 if TEMPO >= .5 else .5)) // (2 if pass_ == "c" else 1)
    img = bpy.data.images.new(f"{name}_{pass_}", s, s, float_buffer=True, alpha=True)
    img.colorspace_settings.name = "Linear Rec.709"
    knoten = []
    for m in o.data.materials:
        k = m.node_tree.nodes.new("ShaderNodeTexImage")
        k.image = img
        m.node_tree.nodes.active = k
        knoten.append((m, k))
    waehle(o)
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, use_clear=True)
    a = np.empty(s * s * 4, np.float32)
    img.pixels.foreach_get(a)
    a = a.reshape(s, s, 4)[::-1]
    leer, a = a[..., 3] < .5, a[..., :3].copy()
    if leer.any():
        from scipy.ndimage import distance_transform_edt
        iy, ix = distance_transform_edt(leer, return_distances=False, return_indices=True)
        a = a[iy, ix]
    for m, k in knoten:
        m.node_tree.nodes.remove(k)
    bpy.data.images.remove(img)
    a = np.clip(entrauschen(a), 0, 60)
    a.astype(np.float16).tofile(os.path.join(AUS, f"licht_{name}_{pass_}_{s}x{s}.raw"))
    v = np.clip(a, 0, None)
    from PIL import Image
    Image.fromarray((np.clip(v / (v + .5), 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)).save(os.path.join(AUS, f"licht_{name}_{pass_}.png"))
    sag("Lightmap", name, pass_, "Mittel", round(float(a.mean()), 4), "max", round(float(a.max()), 2))


pf = ob["pflanze"]
for k in ("A", "B", "C"):
    pf.data.color_attributes.new("Bake" + k, "FLOAT_COLOR", "POINT")

for pass_, a, w in (("a", True, False), ("b", False, True), ("c", True, False)):
    schalten(a, w)
    if pass_ == "c":                                       # nur die Stadt, damit sich die Lampen wirklich ausschalten lassen
        for x in lichter["warm"]:
            x.hide_render = True
        mats["licht_warm"].node_tree.nodes["leucht"].inputs[1].default_value = 0
    for n in GROESSE:
        if (not NUR or n in NUR or (pass_ == "c" and "stadt" in NUR)):
            lightmap(n, pass_)
    pf.data.color_attributes.active_color = pf.data.color_attributes["Bake" + pass_.upper()]
    pf.data.color_attributes.render_color_index = pf.data.color_attributes.find("Bake" + pass_.upper())
    waehle(pf)
    sc.cycles.samples = PROBEN * 3
    bpy.ops.object.bake(type="COMBINED", target="VERTEX_COLORS")
    sc.cycles.samples = PROBEN
    sag("Pflanzen", pass_)

# ---- Spiegelbild des Raums (Equirect) für glänzende Flächen
for m, (r, me) in ART.items():
    if m in mats and mats[m].node_tree.nodes.get("bsdf"):
        mats[m].node_tree.nodes["bsdf"].inputs["Metallic"].default_value = me
ob["tisch"].hide_render = ob["studio"].hide_render = True
sc.cycles.use_denoising = True
sc.cycles.samples = int(48 * TEMPO) + 4
k = kamera((.2, 0, 1.45), (.2, 5, 1.45), 90)
k.data.type = "PANO"
k.data.panorama_type = "EQUIRECTANGULAR"
sc.render.resolution_x, sc.render.resolution_y = 2048, 1024
sc.render.image_settings.file_format = "OPEN_EXR"
sc.render.image_settings.color_depth = "16"
for pass_, a, w in (("a", True, False), ("b", False, True)):
    if NUR and "spiegel" not in NUR:
        continue
    schalten(a, w)
    sc.render.filepath = os.path.join(AUS, f"spiegel_{pass_}.exr")
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(sc.render.filepath)
    im.colorspace_settings.name = "Linear Rec.709"
    q = np.empty(2048 * 1024 * 4, np.float32)
    im.pixels.foreach_get(q)
    np.clip(q.reshape(1024, 2048, 4)[::-1, :, :3], 0, 60).astype(np.float16).tofile(os.path.join(AUS, f"spiegel_{pass_}_2048x1024.raw"))
    sag("Spiegelbild", pass_)
ob["tisch"].hide_render = ob["studio"].hide_render = ob["glas"].hide_render = False

# ---- Export
me = pf.data
n = len(me.vertices)
A, B_, C_ = (np.empty(n * 4, np.float32) for _ in range(3))
me.color_attributes["BakeA"].data.foreach_get("color", A)
me.color_attributes["BakeB"].data.foreach_get("color", B_)
me.color_attributes["BakeC"].data.foreach_get("color", C_)
A, B_, C_ = A.reshape(-1, 4), B_.reshape(-1, 4), C_.reshape(-1, 4)
A = np.clip(A - C_, 0, None)                             # Lampen ohne Stadt
uv = me.uv_layers.new(name="Licht")
vi = np.empty(len(me.loops), np.int32)
me.loops.foreach_get("vertex_index", vi)
lum = np.clip(B_[:, :3].mean(1), 0, 8)
uv.data.foreach_set("uv", np.stack([lum[vi], 1 - np.clip(C_[:, :3].mean(1), 0, 8)[vi]], 1).astype(np.float32).ravel())
F = np.ones((n, 4), np.float32)
F[:, :3] = np.clip(A[:, :3] / 4, 0, 1) ** (1 / 2.2)     # 8 Bit reichen nur mit Gammakurve
for name in ("Col", "BakeA", "BakeB", "BakeC"):
    me.color_attributes.remove(me.color_attributes[name])
c = me.color_attributes.new("Farbe", "FLOAT_COLOR", "POINT")
c.data.foreach_set("color", F.ravel())
me.color_attributes.active_color_index = me.color_attributes.render_color_index = me.color_attributes.find("Farbe")
for g in GROESSE:
    d = ob[g].data
    k = d.color_attributes["Col"]
    q = np.empty(len(k.data) * 4, np.float32)
    k.data.foreach_get("color", q)
    k.data.foreach_set("color", np.clip(q, 0, 1) ** (1 / 2.2))
    d.color_attributes.active_color = k
import json
json.dump({k: [round(v[0], 4), round(v[2], 4), round(-v[1], 4)] for k, v in anker.items()}, open(os.path.join(ASSETS, "anker.json"), "w"), indent=1)
bpy.ops.object.select_all(action="DESELECT")
for o in ob.values():
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(ASSETS, "buero.glb"), export_format="GLB", use_selection=True, export_yup=True,
                          export_normals=True, export_texcoords=True, export_materials="EXPORT", export_vertex_color="ACTIVE",
                          export_all_vertex_colors=False, export_apply=False, export_animations=False)
sag("GLB fertig")
schalten(True, True, AKZENT_FARBE)
for x in lichter["warm"] + lichter["akzent"]:
    x.hide_render = False
env.image = None                                      # Skyline liegt separat; hält die Datei klein
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])), "buero.blend"), compress=True)
sag("fertig")
