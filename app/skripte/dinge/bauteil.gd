class_name Bauteil
extends Ding
## Ein Teil aus dem Baukasten: einzelner Baustein, verbundenes Prop oder ein Modell aus der Galerie. Bleibt in der Luft stehen, wo man
## es loslässt, außer man schaltet die Schwerkraft ein. Eine Hand bewegt es, auch aus der Ferne, zwei Hände ändern die Größe.
##
## daten: {"teile": [Teil, …], "lage": [12 Zahlen], "fest": bool, "name": String}
## Teil:  {"f": Form, "g": [Breite, Höhe, Tiefe], "c": Farbe, "s": Stoff, "p": [x, y, z], "q": [x, y, z, w]}, Modelle: {"f": "modell", "m": Pfad, "k": Maßstab, "p", "q"}

const FORMEN := {"quader": "Würfel", "zylinder": "Zylinder", "kugel": "Kugel", "keil": "Rampe", "kegel": "Kegel", "ring": "Ring"}
const STOFFE := {"matt": ["Matt", 0.75, 0.0, 0.0], "glanz": ["Glänzend", 0.18, 0.0, 0.0], "metall": ["Metall", 0.28, 1.0, 0.0], "licht": ["Leuchtet", 0.6, 0.0, 1.0]}
const KLEIN := 0.02
const GROSS := 6.0

static var _netze := {}

var daten := {}
var mass_kasten := AABB()
var _wahl := false
var _start := Transform3D()              ## Zwei Hände: Lage und Handpunkte beim Zugreifen
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _faktor := 1.0


static func _anmelden() -> String:
	if not KATALOG.has("baustein"):
		KATALOG["baustein"] = {"m": 1.0, "f": [], "t": "holz", "g": Vector3.ZERO, "mitte": true}
	return "baustein"


func _init(d: Dictionary = {}, raum_ := "chef") -> void:
	super(_anmelden(), raum_)
	daten = d
	bauen()
	festhalten(daten.get("fest", true))


func _bild_bauen() -> void:
	bild = MeshInstance3D.new()
	add_child(bild)


# ------------------------------------------------------------------ Aufbau
static func v3(a: Variant, sonst := Vector3.ZERO) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() == 3 else sonst


static func teil_lage(t: Dictionary) -> Transform3D:
	var q: Variant = t.get("q")
	var r := Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])) if q is Array and q.size() == 4 else Quaternion.IDENTITY
	return Transform3D(Basis(r.normalized() if r.length_squared() > 0.01 else Quaternion.IDENTITY), v3(t.get("p")))


static func lage_setzen(t: Dictionary, l: Transform3D) -> void:
	var q := l.basis.get_rotation_quaternion()
	t["p"] = [l.origin.x, l.origin.y, l.origin.z]
	t["q"] = [q.x, q.y, q.z, q.w]


static func netz(form: String, g: Vector3, stoff: String) -> Mesh:
	var k := "%s/%.3f/%.3f/%.3f/%s" % [form, g.x, g.y, g.z, stoff]
	if _netze.has(k):
		return _netze[k]
	var p: PrimitiveMesh
	match form:
		"zylinder", "kegel":
			p = CylinderMesh.new()
			p.bottom_radius = g.x / 2
			p.top_radius = 0.0 if form == "kegel" else g.x / 2
			p.height = g.y
			p.radial_segments = 32
			p.rings = 1
		"kugel":
			p = SphereMesh.new()
			p.radius = g.x / 2
			p.height = g.y
			p.radial_segments = 32
			p.rings = 16
		"keil":
			p = PrismMesh.new()
			p.size = g
			p.left_to_right = 0.0
		"ring":
			p = TorusMesh.new()
			p.outer_radius = g.x / 2
			p.inner_radius = maxf(g.x / 2 - g.y, 0.002)
			p.rings = 32
			p.ring_segments = 12
		_:
			p = BoxMesh.new()
			p.size = g
	# Der Shader der Dinge liest Rauheit und Metall aus UV, Leuchten aus UV2, Farbe aus den Ecken. Die Farbe kommt je Teil als Tönung.
	var a := p.get_mesh_arrays()
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var s: Array = STOFFE.get(stoff, STOFFE.matt)
	var uv := PackedVector2Array()
	uv.resize(n)
	uv.fill(Vector2(s[1], s[2]))
	var uv2 := PackedVector2Array()
	uv2.resize(n)
	uv2.fill(Vector2(s[3], 0))
	var c := PackedColorArray()
	c.resize(n)
	c.fill(Color.WHITE)
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if _netze.size() > 400:                   # beim Ziehen am Regler entstehen viele Größen
		_netze.clear()
	_netze[k] = m
	return m


## Baut Aussehen und Kollision aus den Daten neu auf
func bauen() -> void:
	for k in bild.get_children():
		bild.remove_child(k)
		k.queue_free()
	for k in get_children():
		if k is CollisionShape3D:
			remove_child(k)
			k.queue_free()
	var kasten_ := AABB()
	var erst := true
	var inhalt := 0.0
	for t: Dictionary in daten.get("teile", []):
		var l := teil_lage(t)
		var g := v3(t.get("g"), Vector3.ONE * 0.2)
		var form := CollisionShape3D.new()
		form.transform = l
		if t.f == "modell":
			var m: Dictionary = Baukasten.modell(t.m)
			if m.is_empty():
				form.free()
				continue
			g = (m.kasten as AABB).size * float(t.k)
			var p := Projektion.new()
			p.drehen = false
			p.set_process(false)
			bild.add_child(p)
			p.zeigen(m, Vector2.ONE, false)
			p.massstab(float(t.k))
			p.transform = l * Transform3D(Basis(), Vector3(0, -g.y / 2, 0))
		else:
			var k := MeshInstance3D.new()
			k.mesh = netz(t.f, g, t.get("s", "matt"))
			k.transform = l
			k.set_meta("baustein", true)
			bild.add_child(k)
			Lager.beleuchten(k, raum)
			var f := Color.from_string(str(t.get("c", "")), Color.WHITE).srgb_to_linear()
			k.set_instance_shader_parameter("toenung", Vector4(f.r, f.g, f.b, 1.0))
			if t.f == "ring":
				g.z = g.x
			elif t.f != "quader":
				if t.f != "keil":
					g.z = g.x
				form.shape = (k.mesh as ArrayMesh).create_convex_shape(true, false)
		if form.shape == null:
			var b := BoxShape3D.new()
			b.size = g.max(Vector3.ONE * 0.004)
			form.shape = b
		add_child(form)
		var a := l * AABB(-g / 2, g)
		kasten_ = a if erst else kasten_.merge(a)
		erst = false
		inhalt += g.x * g.y * g.z
	mass_kasten = kasten_
	mass = clampf(inhalt * 250.0, 0.1, 20.0)
	_gr = Vector2(maxf(kasten_.size.x, 0.02), maxf(kasten_.size.z, 0.02)) * 0.62
	if _wahl:
		hervorheben(0.0)


func faerben(_k: GeometryInstance3D) -> void:
	pass


func kasten() -> AABB:
	return mass_kasten


func leer() -> bool:
	return bild.get_child_count() == 0


## Ein einzelner Baustein lässt sich in Breite, Höhe und Tiefe ändern, alles andere nur im Ganzen
func einzeln() -> bool:
	var l: Array = daten.get("teile", [])
	return l.size() == 1 and l[0].f != "modell"


func skalieren(f: float) -> void:
	var lang := mass_kasten.get_longest_axis_size()
	if lang <= 0.0:
		return
	f = clampf(f, KLEIN / lang, GROSS / lang)
	for t: Dictionary in daten.teile:
		var p := v3(t.get("p")) * f
		t["p"] = [p.x, p.y, p.z]
		if t.f == "modell":
			t["k"] = float(t.k) * f
		else:
			var g := v3(t.g) * f
			t["g"] = [maxf(g.x, 0.005), maxf(g.y, 0.005), maxf(g.z, 0.005)]
	bauen()


## Fest: bleibt stehen, wo man es loslässt. Sonst fällt es und lässt sich werfen.
func festhalten(an: bool) -> void:
	daten["fest"] = an
	_still(an)


func _still(an: bool) -> void:
	freeze = an
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF if an else PHYSICS_INTERPOLATION_MODE_ON
	if is_inside_tree():
		reset_physics_interpolation()
	if not an:
		sleeping = false
	set_physics_process(not an)


func als_daten() -> Dictionary:
	var d := daten.duplicate(true)
	var t := global_transform
	d["lage"] = [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]
	return d


# ------------------------------------------------------------------ Hände
func nehmen(h: Hand) -> void:
	if haende.size() >= 2 or h in haende:
		return
	fliegt_zu = null
	if haende.is_empty():
		Baukasten.jetzt.merken()
	_still(true)
	set_physics_process(false)
	h.haelt = self
	haende.append(h)
	griffe.append(Transform3D())
	_griff_merken(haende.size() - 1)
	if haende.size() == 2:
		_start = global_transform
		_a = _punkt(0)
		_b = _punkt(1)
		_faktor = 1.0
	h.puls(0.3, 0.03)
	Klang.spiele("greifen", global_position, 0.35)
	Baukasten.jetzt.waehlen(self)
	genommen.emit(h)


## Behält die Lage, die das Teil gerade zur Hand hat, auch auf Abstand
func _griff_merken(i: int) -> void:
	griffe[i] = haende[i].lage.affine_inverse() * global_transform
	_griff_t = 1.0
	var m: HandModell = haende[i].quelle.get("modell")
	if m:
		m.greift(self, griffe[i])


func _punkt(i: int) -> Vector3:
	return haende[i].lage.origin


func griffpunkt(p: Vector3) -> Vector3:
	return global_transform * (global_transform.affine_inverse() * p).clamp(mass_kasten.position, mass_kasten.end)


func ziel_lage() -> Transform3D:
	return haende[0].lage * griffe[0] if haende else global_transform


func folgen(_dt: float) -> void:
	pass


func im_griff(h: Hand, _dt: float) -> void:
	if haende.is_empty() or h != haende[0]:
		return
	if haende.size() == 2:
		var alt := _b - _a
		var neu := _punkt(1) - _punkt(0)
		if alt.length() < 0.03 or neu.length() < 0.03:
			return
		var lang := maxf(mass_kasten.get_longest_axis_size(), 0.001)
		_faktor = clampf(neu.length() / alt.length(), KLEIN / lang, GROSS / lang)
		var dreh := Basis(Quaternion(alt.normalized(), neu.normalized()))
		global_transform = Transform3D(dreh * _start.basis, (_punkt(0) + _punkt(1)) / 2 + dreh * (_start.origin - (_a + _b) / 2) * _faktor)
		bild.scale = Vector3.ONE * _faktor
		return
	global_transform = Baukasten.jetzt.einrasten(ziel_lage().orthonormalized(), mass_kasten)
	if Engine.get_process_frames() % 40 == 0:
		_einordnen()


func loslassen(h: Hand, wurf := true) -> void:
	var i := haende.find(h)
	if i < 0:
		return
	if haende.size() == 2:
		bild.scale = Vector3.ONE
		skalieren(_faktor)
		_faktor = 1.0
	haende.remove_at(i)
	griffe.remove_at(i)
	if h.haelt == self:
		h.haelt = null
	if haende:
		_griff_merken(0)
		return
	global_transform = Baukasten.jetzt.einrasten(global_transform.orthonormalized(), mass_kasten)
	heim = global_transform
	_einordnen()
	_still(daten.get("fest", true))
	if not freeze and wurf:
		linear_velocity = h.tempo.limit_length(10.0)
		angular_velocity = h.dreh.limit_length(15.0)
		_vor = linear_velocity
	elif freeze:
		h.puls(0.2, 0.015)
		_schatten.call_deferred()
	Baukasten.jetzt.sichern()


## Abzug beim Halten: lässt an dieser Stelle eine Kopie stehen
func benutzen(_h: Hand, an: bool) -> void:
	if an and haende.size() == 1:
		Baukasten.jetzt.stempeln(self)


func ruht() -> void:
	heim = global_transform
	if Baukasten.jetzt:
		Baukasten.jetzt.sichern()


# ------------------------------------------------------------------ Raum
func _einordnen() -> void:
	var r := Lager.raum_von(global_position)
	if r and r != raum:
		umziehen(r)


func umziehen(r: String) -> void:
	raum = r
	for k in bild.get_children():
		if k.has_meta("baustein"):            # Modelle bringen ihr eigenes Licht mit
			Lager.beleuchten(k, r)


func zurueck() -> void:
	for h: Hand in haende.duplicate():
		loslassen(h, false)
	var t := heim
	t.origin.y = maxf(t.origin.y, 0.3)
	hinstellen(t)
	festhalten(true)


func woanders() -> bool:
	return false
