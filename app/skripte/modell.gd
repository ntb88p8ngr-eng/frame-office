class_name Modell
extends RefCounted
## Liest 3D-Modelle der Agents (GLB) zum Ansehen. Es sind fremde Dateien: Vor dem Laden wird geprüft, ob alles in der Datei selbst
## steckt und wie groß es ist. Übernommen werden nur Netze, Farben und Texturen. Kameras, Lichter, Animationen und alles andere bleibt weg.

const ENDUNGEN := ["glb"]
const MAX_ECKEN := 3000000
const MAX_BILDER := 48
const SCHWER := 400000                 ## ab so vielen Dreiecken ruckelt es auf der Brille
const TEXTUR := 2048


static func ist_modell(name_: String) -> bool:
	return name_.get_extension().to_lower() in ENDUNGEN


## Beschreibung der Datei, ohne sie zu laden: {"dreiecke", "stoffe", "bilder", "mass", "animationen"} oder {"fehler"}
static func pruefen(pfad: String) -> Dictionary:
	var f := FileAccess.open(pfad, FileAccess.READ)
	if f == null or f.get_length() < 28:
		return {"fehler": "Die Datei ist leer oder fehlt."}
	var kopf := f.get_buffer(20)
	if kopf.decode_u32(0) != 0x46546c67 or kopf.decode_u32(4) != 2 or kopf.decode_u32(16) != 0x4e4f534a:
		return {"fehler": "Das ist keine GLB-Datei (glTF 2.0 binär)."}
	var n := kopf.decode_u32(12)
	if n > 64000000 or n > f.get_length() - 20:
		return {"fehler": "Die Datei ist beschädigt."}
	var j := JSON.new()
	if j.parse(f.get_buffer(n).get_string_from_utf8()) != OK or not j.data is Dictionary:
		return {"fehler": "Die Datei ist beschädigt."}
	var d: Dictionary = j.data
	for art in ["buffers", "images"]:
		for x: Variant in d.get(art, []) if d.get(art) is Array else []:
			if x is Dictionary and x.has("uri") and not String(x.uri).begins_with("data:"):
				return {"fehler": "Das Modell verweist auf andere Dateien. Alles muss in der GLB-Datei selbst stecken."}
	for e: Variant in d.get("extensionsRequired", []) if d.get("extensionsRequired") is Array else []:
		if String(e) in ["KHR_draco_mesh_compression", "EXT_meshopt_compression", "KHR_texture_basisu"]:
			return {"fehler": "Das Modell ist mit %s gepackt. Bitte ohne Kompression exportieren." % e}
	var zugriffe: Array = d.get("accessors", []) if d.get("accessors") is Array else []
	var ecken := 0
	var dreiecke := 0
	var zahl := {}                         # wie oft jedes Netz vorkommt
	for k: Variant in d.get("nodes", []) if d.get("nodes") is Array else []:
		if k is Dictionary and k.has("mesh"):
			zahl[int(k.mesh)] = int(zahl.get(int(k.mesh), 0)) + 1
	var netze: Array = d.get("meshes", []) if d.get("meshes") is Array else []
	for i in netze.size():
		for t: Variant in netze[i].get("primitives", []) if netze[i] is Dictionary else []:
			if not t is Dictionary or int(t.get("mode", 4)) != 4 or not t.get("attributes") is Dictionary:
				continue
			var p := int(t.attributes.get("POSITION", -1))
			if p < 0 or p >= zugriffe.size():
				return {"fehler": "Die Datei ist beschädigt."}
			var e := int(zugriffe[p].get("count", 0))
			var c := int(t.get("indices", -1))
			var m := int(zugriffe[c].get("count", 0)) if c >= 0 and c < zugriffe.size() else e
			ecken += e * int(zahl.get(i, 0))
			dreiecke += m / 3 * int(zahl.get(i, 0))
	if dreiecke == 0:
		return {"fehler": "In der Datei steckt kein Netz."}
	if ecken > MAX_ECKEN or dreiecke > MAX_ECKEN or zahl.size() > 20000:
		return {"fehler": "Das Modell ist zu groß: %.1f Millionen Dreiecke. Für die Brille sollten es höchstens 150.000 sein." % (dreiecke / 1e6)}
	var bilder: Array = d.get("images", []) if d.get("images") is Array else []
	if bilder.size() > MAX_BILDER:
		return {"fehler": "Das Modell hat zu viele Texturen (%d)." % bilder.size()}
	return {"dreiecke": dreiecke, "stoffe": (d.get("materials", []) as Array).size() if d.get("materials") is Array else 0, "bilder": bilder.size(), "animationen": (d.get("animations", []) as Array).size() if d.get("animations") is Array else 0}


## Lädt das Modell in einem eigenen Faden. {"teile": [{"netz", "lage", "stoffe": [...]}], "kasten": AABB, "dreiecke", …} oder {"fehler"}
static func laden(pfad: String) -> Dictionary:
	return await Shell.im_hintergrund(_laden.bind(pfad))


static func _laden(pfad: String) -> Dictionary:
	var d := pruefen(pfad)
	if d.has("fehler"):
		return d
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	st.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	st.create_animations = false
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(pfad), "", st) != OK:
		return {"fehler": "Das Modell ließ sich nicht lesen."}
	var wurzel := doc.generate_scene(st)
	if wurzel == null:
		return {"fehler": "Das Modell ließ sich nicht aufbauen."}
	var teile: Array[Dictionary] = []
	var kasten := AABB()
	var bilder := {}
	var stoffe := {}
	var offen: Array = [[wurzel, Transform3D()]]
	while offen:
		var e: Array = offen.pop_back()
		var k: Node = e[0]
		var lage: Transform3D = e[1]
		if k is Node3D:
			lage = lage * (k as Node3D).transform
		for u in k.get_children():
			offen.append([u, lage])
		var netz: Mesh
		if k is MeshInstance3D:
			netz = k.mesh
		elif k is ImporterMeshInstance3D and k.mesh:
			netz = (k.mesh as ImporterMesh).get_mesh()
		if netz == null or netz.get_surface_count() == 0 or not lage.is_finite():
			continue
		var l := []
		for i in netz.get_surface_count():
			var m: Material = (k as MeshInstance3D).get_active_material(i) if k is MeshInstance3D else netz.surface_get_material(i)
			if not stoffe.has(m):
				stoffe[m] = _stoff(m as BaseMaterial3D, bilder, (netz as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR != 0 if netz is ArrayMesh else false)
			l.append(stoffe[m])
		var b := lage * netz.get_aabb()
		kasten = b if teile.is_empty() else kasten.merge(b)
		teile.append({"netz": netz, "lage": lage, "stoffe": l})
	wurzel.free()
	if teile.is_empty() or kasten.get_longest_axis_size() <= 0.0 or not is_finite(kasten.get_longest_axis_size()):
		return {"fehler": "In der Datei steckt kein Netz."}
	d["teile"] = teile
	d["kasten"] = kasten
	return d


## Nur die Werte, die die Projektion braucht
static func _stoff(m: BaseMaterial3D, bilder: Dictionary, farben: bool) -> Dictionary:
	if m == null:
		return {"farbe": Color(0.8, 0.8, 0.8), "metall": 0.0, "rauheit": 0.6, "leuchten": Color.BLACK, "ecken": farben, "art": "dicht", "beidseitig": true}
	var s := {"farbe": m.albedo_color, "metall": m.metallic, "rauheit": m.roughness, "leuchten": Color.BLACK, "ecken": farben and m.vertex_color_use_as_albedo, "beidseitig": m.cull_mode == BaseMaterial3D.CULL_DISABLED,
		"art": "glas" if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS else "loch" if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else "dicht",
		"uv": Vector4(m.uv1_scale.x, m.uv1_scale.y, m.uv1_offset.x, m.uv1_offset.y)}
	if m.emission_enabled:
		s["leuchten"] = m.emission * minf(m.emission_energy_multiplier, 8.0)
		s["leuchtbild"] = _bild(m.emission_texture, bilder, true)
	s["bild"] = _bild(m.albedo_texture, bilder, true)
	s["rauhbild"] = _bild(m.roughness_texture if m.roughness_texture else m.metallic_texture, bilder, false)
	if m.normal_enabled:
		s["normalbild"] = _bild(m.normal_texture, bilder, false)
		s["normalkraft"] = clampf(m.normal_scale, 0.0, 4.0)
	return s


## Texturen auf eine für die Brille passende Größe bringen und Mipmaps rechnen: sonst flimmert es
static func _bild(t: Texture2D, bilder: Dictionary, _farbig: bool) -> Texture2D:
	if t == null:
		return null
	if bilder.has(t):
		return bilder[t]
	var b := t.get_image()
	if b == null or b.is_empty():
		bilder[t] = null
		return null
	b = b.duplicate()
	if b.is_compressed() and b.decompress() != OK:
		bilder[t] = null
		return null
	if b.get_format() not in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8, Image.FORMAT_L8]:
		b.convert(Image.FORMAT_RGBA8)
	var g := maxi(b.get_width(), b.get_height())
	if g > TEXTUR:
		b.clear_mipmaps()
		b.resize(maxi(1, b.get_width() * TEXTUR / g), maxi(1, b.get_height() * TEXTUR / g), Image.INTERPOLATE_TRILINEAR)
	b.generate_mipmaps()
	bilder[t] = ImageTexture.create_from_image(b)
	return bilder[t]


static func masse(k: AABB) -> String:
	var z := func(x: float) -> String: return ("%.2f" % x if x < 10.0 else "%.1f" % x).replace(".", ",")
	return "%s × %s × %s m" % [z.call(k.size.x), z.call(k.size.z), z.call(k.size.y)]


static func zahl(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ".")
		i -= 3
	return s
