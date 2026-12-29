class_name Umwandeln
extends RefCounted
## Macht aus gängigen 3D-Dateien eine GLB für die Modellgalerie: STL vom 3D-Druck, OBJ, FBX, glTF, auch gepackt als ZIP mit Texturen.
## Läuft in einem eigenen Faden. Es wird nur gelesen und umgeschrieben, nichts aus den Dateien wird ausgeführt.

const ENDUNGEN := ["stl", "obj", "gltf", "fbx", "zip"]
const KEINS := "In dem ZIP steckt kein 3D-Modell."
const GROESSTE := 600000000
const TEXT := 250000000                ## größte Datei, die als Text gelesen wird
const ZU_GROSS := "Die Datei ist dafür zu groß."
const KAPUTT := "Die Datei ist beschädigt."


## Rückgabe: Fehlertext, leer heißt, die GLB liegt in ziel
static func nach_glb(pfad: String, endung: String, ziel: String) -> String:
	if Projekt._groesse(pfad) > GROESSTE:
		return KEINS if endung == "zip" else ZU_GROSS
	if endung == "zip":
		return _zip(pfad, ziel)
	return _eine(FileAccess.get_file_as_bytes(pfad), endung, ziel, func(_n: String) -> PackedByteArray: return PackedByteArray())


## holen liefert Dateien, auf die das Modell verweist
static func _eine(b: PackedByteArray, endung: String, ziel: String, holen: Callable) -> String:
	match endung:
		"stl":
			return _stl(b, ziel)
		"obj":
			return _obj(b, ziel, holen)
		"gltf":
			return _gltf(b, ziel, holen)
		"fbx":
			return _fbx(b, ziel)
	return KEINS


# ------------------------------------------------------------------ ZIP
static func _zip(pfad: String, ziel: String) -> String:
	var gross := _zip_liste(pfad)
	var modelle := []
	for n: String in gross:
		if not n.begins_with("__MACOSX/") and n.get_extension().to_lower() in ["glb", "gltf", "fbx", "obj", "stl"] and gross[n] > 0:
			modelle.append(n)
	if modelle.is_empty():
		return KEINS
	var rang := ["glb", "gltf", "obj", "fbx", "stl"]
	modelle.sort_custom(func(a: String, c: String) -> bool:
		var x := rang.find(a.get_extension().to_lower())
		var y := rang.find(c.get_extension().to_lower())
		return gross[a] > gross[c] if x == y else x < y)
	var m: String = modelle[0]
	if gross[m] > GROESSTE:
		return ZU_GROSS
	var z := ZIPReader.new()
	if z.open(pfad) != OK:
		return KAPUTT
	var b := z.read_file(m)
	var holen := func(n: String) -> PackedByteArray:
		var p := m.get_base_dir().path_join(n).simplify_path()
		if not gross.has(p):                       # Verweise stimmen oft nur im Dateinamen
			p = ""
			for x: String in gross:
				if x.get_file().to_lower() == n.replace("\\", "/").get_file().to_lower() and not x.begins_with("__MACOSX/"):
					p = x
		return z.read_file(p) if p and gross[p] <= GROESSTE else PackedByteArray()
	var fehler := ""
	if m.get_extension().to_lower() == "glb":
		fehler = "" if _schreiben(ziel, b) else "Kein Platz."
	else:
		fehler = _eine(b, m.get_extension().to_lower(), ziel, holen)
	z.close()
	return fehler


## Was in dem ZIP steckt und wie groß es ausgepackt ist, ohne etwas auszupacken
static func _zip_liste(pfad: String) -> Dictionary:
	var f := FileAccess.open(pfad, FileAccess.READ)
	var l := {}
	if f == null or f.get_length() < 22:
		return l
	var ab := maxi(0, f.get_length() - 65557)
	f.seek(ab)
	var b := f.get_buffer(f.get_length() - ab)
	var i := b.size() - 22
	while i >= 0 and b.decode_u32(i) != 0x06054b50:
		i -= 1
	if i < 0:
		return l
	var n := b.decode_u32(i + 12)
	var o := b.decode_u32(i + 16)
	if o + n > f.get_length() or n > 20000000:
		return l
	f.seek(o)
	b = f.get_buffer(n)
	i = 0
	while i + 46 <= b.size() and b.decode_u32(i) == 0x02014b50:
		var name_ := b.slice(i + 46, i + 46 + b.decode_u16(i + 28)).get_string_from_utf8()
		if not name_.ends_with("/"):
			l[name_] = b.decode_u32(i + 24)
		i += 46 + b.decode_u16(i + 28) + b.decode_u16(i + 30) + b.decode_u16(i + 32)
	return l


# ------------------------------------------------------------------ glTF mit Beilagen
static func _gltf(b: PackedByteArray, ziel: String, holen: Callable) -> String:
	var d: Variant = JSON.parse_string(b.get_string_from_utf8())
	if not d is Dictionary:
		return KAPUTT
	var bin := PackedByteArray()
	var ab := []                              # wo jeder Puffer im gemeinsamen beginnt
	for x: Variant in d.get("buffers", []) if d.get("buffers") is Array else []:
		var i := _beilage(String(x.get("uri", "")) if x is Dictionary else "", holen)
		if i.is_empty():
			return _fehlt(x)
		ab.append(bin.size())
		bin.append_array(i)
		bin.resize((bin.size() + 3) / 4 * 4)
	var sichten: Array = d.get("bufferViews", []) if d.get("bufferViews") is Array else []
	for s: Variant in sichten:
		if not s is Dictionary or int(s.get("buffer", 0)) >= ab.size():
			return KAPUTT
		s["byteOffset"] = int(s.get("byteOffset", 0)) + int(ab[int(s.get("buffer", 0))])
		s["buffer"] = 0
	for x: Variant in d.get("images", []) if d.get("images") is Array else []:
		if x is Dictionary and x.has("uri"):
			var i := _beilage(x.uri, holen)
			var art := Projekt.bildart(i)
			if art.is_empty():
				return _fehlt(x)
			x.erase("uri")
			x["mimeType"] = "image/" + ("jpeg" if art == "jpg" else art)
			x["bufferView"] = sichten.size()
			sichten.append({"buffer": 0, "byteOffset": bin.size(), "byteLength": i.size()})
			bin.append_array(i)
			bin.resize((bin.size() + 3) / 4 * 4)
	d["bufferViews"] = sichten
	return _glb(d, bin, ziel)


static func _fehlt(x: Variant) -> String:
	var u := String(x.get("uri", "")) if x is Dictionary else ""
	return KAPUTT if u.is_empty() or u.begins_with("data:") else "Es verweist auf „%s“, das fehlt. Schick es als GLB oder alles zusammen als ZIP." % u.uri_decode().get_file()


static func _beilage(uri: String, holen: Callable) -> PackedByteArray:
	if uri.begins_with("data:"):
		return Marshalls.base64_to_raw(uri.get_slice(",", 1)) if ";base64," in uri.left(200) else PackedByteArray()
	return holen.call(uri.uri_decode()) if uri else PackedByteArray()


static func _glb(d: Dictionary, bin: PackedByteArray, ziel: String) -> String:
	bin.resize((bin.size() + 3) / 4 * 4)
	d["buffers"] = [{"byteLength": bin.size()}]
	var j := JSON.stringify(d, "", false, true).to_utf8_buffer()
	while j.size() % 4:
		j.append(32)
	var k := PackedByteArray()
	k.resize(20)
	k.encode_u32(0, 0x46546c67)
	k.encode_u32(4, 2)
	k.encode_u32(8, 28 + j.size() + bin.size())
	k.encode_u32(12, j.size())
	k.encode_u32(16, 0x4e4f534a)
	var m := PackedByteArray()
	m.resize(8)
	m.encode_u32(0, bin.size())
	m.encode_u32(4, 0x004e4942)
	return "" if _schreiben(ziel, k + j + m, bin) else "Kein Platz."


static func _schreiben(ziel: String, a: PackedByteArray, b := PackedByteArray()) -> bool:
	var f := FileAccess.open(ziel, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(a)
	f.store_buffer(b)
	return f.get_error() == OK


## Baut eine GLB aus losen Dreiecken. teile: [{"ort", "normal", "uv", "farbe", "metall", "rauh", "bild": Bytes}], je drei Ecken ein Dreieck
static func _aus_dreiecken(teile: Array, knoten: Dictionary, ziel: String) -> String:
	var d := {"asset": {"version": "2.0", "generator": "Frame Office"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [knoten.merged({"mesh": 0})], "meshes": [{"primitives": []}],
		"accessors": [], "bufferViews": [], "materials": []}
	var bin := PackedByteArray()
	var bilder := {}
	var sicht := func(b: PackedByteArray) -> int:
		d.bufferViews.append({"buffer": 0, "byteOffset": bin.size(), "byteLength": b.size()})
		bin.append_array(b)
		bin.resize((bin.size() + 3) / 4 * 4)
		return d.bufferViews.size() - 1
	for t: Dictionary in teile:
		var ort: PackedFloat32Array = t.ort
		if ort.size() < 9:
			continue
		var klein := [INF, INF, INF]
		var gross := [-INF, -INF, -INF]
		for i in ort.size():
			var w := ort[i]
			if not is_finite(w):
				return KAPUTT
			if w < klein[i % 3]:
				klein[i % 3] = w
			if w > gross[i % 3]:
				gross[i % 3] = w
		var n := ort.size() / 3
		var p := {"attributes": {"POSITION": d.accessors.size()}, "material": d.materials.size()}
		d.accessors.append({"bufferView": sicht.call(ort.to_byte_array()), "componentType": 5126, "count": n, "type": "VEC3", "min": klein, "max": gross})
		p.attributes["NORMAL"] = d.accessors.size()
		d.accessors.append({"bufferView": sicht.call((t.normal as PackedFloat32Array).to_byte_array()), "componentType": 5126, "count": n, "type": "VEC3"})
		var f: Color = t.get("farbe", Color(0.72, 0.73, 0.76))
		f = Color(f.srgb_to_linear(), f.a)
		var pbr := {"baseColorFactor": [f.r, f.g, f.b, f.a], "metallicFactor": t.get("metall", 0.0), "roughnessFactor": t.get("rauh", 0.55)}
		var bild: PackedByteArray = t.get("bild", PackedByteArray())
		var art := Projekt.bildart(bild)
		if art and (t.get("uv", PackedFloat32Array()) as PackedFloat32Array).size() == n * 2:
			p.attributes["TEXCOORD_0"] = d.accessors.size()
			d.accessors.append({"bufferView": sicht.call((t.uv as PackedFloat32Array).to_byte_array()), "componentType": 5126, "count": n, "type": "VEC2"})
			var h := hash(bild)
			if not bilder.has(h):
				bilder[h] = bilder.size()
				d.get_or_add("images", []).append({"bufferView": sicht.call(bild), "mimeType": "image/" + ("jpeg" if art == "jpg" else art)})
				d.get_or_add("textures", []).append({"source": bilder[h]})
			pbr["baseColorTexture"] = {"index": bilder[h]}
			pbr["baseColorFactor"] = [1, 1, 1, f.a]
		var s := {"pbrMetallicRoughness": pbr, "doubleSided": true}
		if f.a < 0.99:
			s["alphaMode"] = "BLEND"
		d.materials.append(s)
		d.meshes[0].primitives.append(p)
	return _glb(d, bin, ziel) if d.meshes[0].primitives else "In der Datei steckt kein Netz."


# ------------------------------------------------------------------ STL
static func _stl(b: PackedByteArray, ziel: String) -> String:
	var ort := PackedFloat32Array()
	var normal := PackedFloat32Array()
	var n := b.decode_u32(80) if b.size() >= 84 else 0
	if n > 0 and b.size() >= 84 + 50 * n:
		if n > Modell.MAX_ECKEN / 3:
			return "Mit %.1f Millionen Dreiecken ist es zu fein. Höchstens eine Million." % (n / 1e6)
		for i in n:
			var o := 84 + i * 50
			var t := b.slice(o + 12, o + 48).to_float32_array()
			ort.append_array(t)
			_normale(normal, Vector3(t[0], t[1], t[2]), Vector3(t[3], t[4], t[5]), Vector3(t[6], t[7], t[8]))
	elif b.slice(0, 5).get_string_from_ascii().to_lower() == "solid" and b.size() < TEXT:
		var e: Array[Vector3] = []
		for z in b.get_string_from_ascii().split("\n", false):
			z = z.strip_edges()
			if not z.begins_with("vertex"):
				continue
			var w := z.substr(6).replace("\t", " ").split_floats(" ", false)
			if w.size() < 3:
				return KAPUTT
			e.append(Vector3(w[0], w[1], w[2]))
			if e.size() == 3:
				for v in e:
					ort.append_array([v.x, v.y, v.z])
				_normale(normal, e[0], e[1], e[2])
				e.clear()
				if ort.size() > Modell.MAX_ECKEN * 3:
					return ZU_GROSS
	else:
		return KAPUTT
	# STL kennt keine Einheit; üblich sind Millimeter, und oben ist Z
	return _aus_dreiecken([{"ort": ort, "normal": normal}], {"rotation": [-0.70710678, 0, 0, 0.70710678], "scale": [0.001, 0.001, 0.001]}, ziel)


static func _normale(wohin: PackedFloat32Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n == Vector3.ZERO:
		n = Vector3.UP
	for i in 3:
		wohin.append(n.x)
		wohin.append(n.y)
		wohin.append(n.z)


# ------------------------------------------------------------------ OBJ
static func _obj(b: PackedByteArray, ziel: String, holen: Callable) -> String:
	if b.size() > TEXT:
		return ZU_GROSS
	var v: PackedVector3Array = []
	var vt: PackedVector2Array = []
	var vn: PackedVector3Array = []
	var stoffe := {}
	var teile := {}
	var t := {}
	var ecken := 0
	for z in b.get_string_from_utf8().split("\n", false):
		var w := z.strip_edges().replace("\t", " ").split(" ", false)
		if w.size() < 2:
			continue
		match w[0]:
			"v":
				v.append(Vector3(float(w[1]), float(w[2]), float(w[3])) if w.size() > 3 else Vector3.ZERO)
			"vt":
				vt.append(Vector2(float(w[1]), 1.0 - float(w[2]) if w.size() > 2 else 0.0))
			"vn":
				vn.append(Vector3(float(w[1]), float(w[2]), float(w[3])).normalized() if w.size() > 3 else Vector3.UP)
			"mtllib":
				stoffe.merge(_mtl(holen.call(" ".join(w.slice(1))), holen))
			"usemtl":
				t = _gruppe(teile, " ".join(w.slice(1)), stoffe)
			"f":
				if t.is_empty():
					t = _gruppe(teile, "", stoffe)
				var e := []
				for x in w.slice(1):
					var i := x.split("/")
					var a := _stelle(i[0], v.size())
					if a < 0:
						return KAPUTT
					e.append([v[a], _stelle(i[1], vt.size()) if i.size() > 1 and i[1] else -1, _stelle(i[2], vn.size()) if i.size() > 2 and i[2] else -1])
				for k in range(1, e.size() - 1):
					var d := [e[0], e[k], e[k + 1]]
					var flach: Vector3 = (d[1][0] - d[0][0]).cross(d[2][0] - d[0][0]).normalized()
					for x: Array in d:
						var o: Vector3 = x[0]
						var n: Vector3 = vn[x[2]] if x[2] >= 0 else flach
						if n == Vector3.ZERO:
							n = Vector3.UP
						var u: Vector2 = vt[x[1]] if x[1] >= 0 else Vector2.ZERO
						t.ort.append_array([o.x, o.y, o.z])
						t.normal.append_array([n.x, n.y, n.z])
						t.uv.append_array([u.x, u.y])
					ecken += 3
				if ecken > Modell.MAX_ECKEN:
					return ZU_GROSS
	return _aus_dreiecken(teile.values(), {}, ziel)


static func _stelle(t: String, zahl: int) -> int:
	var i := int(t)
	i = zahl + i if i < 0 else i - 1
	return i if i >= 0 and i < zahl else -1


static func _gruppe(teile: Dictionary, name_: String, stoffe: Dictionary) -> Dictionary:
	if not teile.has(name_):
		teile[name_] = {"ort": PackedFloat32Array(), "normal": PackedFloat32Array(), "uv": PackedFloat32Array()}
		(teile[name_] as Dictionary).merge(stoffe.get(name_, {}))
	return teile[name_]


static func _mtl(b: PackedByteArray, holen: Callable) -> Dictionary:
	var l := {}
	var s := {}
	for z in b.get_string_from_utf8().split("\n", false):
		var w := z.strip_edges().replace("\t", " ").split(" ", false)
		if w.size() < 2:
			continue
		match w[0]:
			"newmtl":
				s = {"farbe": Color(0.8, 0.8, 0.8)}
				l[" ".join(w.slice(1))] = s
			"Kd":
				if w.size() > 3:
					s["farbe"] = Color(float(w[1]), float(w[2]), float(w[3]), (s.get("farbe", Color.WHITE) as Color).a)
			"d":
				s["farbe"] = Color(s.get("farbe", Color.WHITE), clampf(float(w[1]), 0.05, 1.0))
			"Pr":
				s["rauh"] = clampf(float(w[1]), 0.0, 1.0)
			"Pm":
				s["metall"] = clampf(float(w[1]), 0.0, 1.0)
			"map_Kd":
				var b2: PackedByteArray = holen.call(" ".join(w.slice(1)))
				if b2.is_empty():                  # davor können Optionen stehen
					b2 = holen.call(w[-1])
				s["bild"] = b2
	return l


# ------------------------------------------------------------------ FBX
static func _fbx(b: PackedByteArray, ziel: String) -> String:
	if not ClassDB.class_exists("FBXDocument"):
		return "FBX kann diese Fassung nicht lesen."
	var doc: GLTFDocument = ClassDB.instantiate("FBXDocument")
	var st: GLTFState = ClassDB.instantiate("FBXState")
	st.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	st.create_animations = false
	if doc.append_from_buffer(b, "", st) != OK:
		return KAPUTT
	var k := GLTFDocument.new().generate_buffer(st)      # derselbe Zustand, als GLB geschrieben
	return KAPUTT if k.is_empty() else "" if _schreiben(ziel, k) else "Kein Platz."
