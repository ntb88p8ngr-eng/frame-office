class_name Wundertrommel
extends Node3D
## Eine Wundertrommel aus Knete: zwölf Figuren im Kreis, jede einen Augenblick weiter in ihrer Bewegung. Dreht sich die Scheibe
## schrittweise, zwölf Mal in der Sekunde um genau einen Platz, dann hüpft jede Figur auf der Stelle. So funktioniert Trickfilm.
## Antippen hält sie an: Dann sieht man, dass sich nichts bewegt.

const BILDER := 12
const TAKT := 12.0
const RADIUS := 0.205

var laeuft := true
var _scheibe: Node3D
var _zeit := 0.0
var _platz := 0
var _tempo := 1.0
var _stoffe: Array[ShaderMaterial] = []
var _welt: Welt


func _init(welt: Welt) -> void:
	_welt = welt


func _ready() -> void:
	transform = _welt.lage("wundertrommel")
	_scheibe = Node3D.new()
	add_child(_scheibe)
	var teile := []                                # [Mitte, Halbachsen, Farbe]
	for i in BILDER:
		var w := TAU * i / BILDER
		var t := float(i) / BILDER                  # Zeitpunkt in der Bewegung
		var hoehe := 0.075 * 4.0 * t * (1.0 - t)
		var druck := 1.0 - 0.34 * exp(-pow((t if t < 0.5 else 1.0 - t) * 9.0, 2.0)) + 0.16 * sin(PI * t) * absf(cos(PI * t))
		var breit := 1.0 / sqrt(druck)
		var b := Basis(Vector3.UP, w)
		var fuss := b * Vector3(0, 0, RADIUS) + Vector3(0, 0.006 + hoehe, 0)
		var f := Color(0.24, 0.62, 0.66)
		var hin := func(o: Vector3) -> Vector3: return fuss + b * Vector3(o.x * breit, o.y * druck, o.z * breit)
		teile.append([hin.call(Vector3(0, 0.030, 0)), Vector3(0.026 * breit, 0.030 * druck, 0.024 * breit), f, b])
		teile.append([hin.call(Vector3(0, 0.060, 0)), Vector3(0.019 * breit, 0.021 * druck, 0.018 * breit), f, b])
		for s: float in [-1.0, 1.0]:
			teile.append([hin.call(Vector3(s * 0.0085, 0.066, 0.0155)), Vector3.ONE * 0.0066, Color(0.93, 0.92, 0.88), b])
			teile.append([hin.call(Vector3(s * 0.0085, 0.066, 0.0205)), Vector3.ONE * 0.0033, Color(0.05, 0.05, 0.06), b])
			var arm := 0.6 + 1.5 * sin(PI * t)
			teile.append([hin.call(Vector3(s * (0.026 + 0.006 * cos(arm)), 0.038 + 0.016 * sin(arm - 0.6), 0.004)), Vector3(0.0075, 0.0125, 0.0075), f, b * Basis(Vector3.BACK, s * (0.9 + arm * 0.8))])
			teile.append([hin.call(Vector3(s * 0.013, 0.003, 0.006)), Vector3(0.010, 0.0055, 0.014), f.darkened(0.3), b])
		var kipp := 0.35 * cos(TAU * t)
		teile.append([hin.call(Vector3(kipp * 0.012, 0.089, 0)), Vector3(0.0018, 0.010, 0.0018), f.darkened(0.2), b * Basis(Vector3.BACK, -kipp)])
		teile.append([hin.call(Vector3(kipp * 0.026, 0.102, 0)), Vector3.ONE * 0.0062, Color(0.97, 0.72, 0.25), b])
		# Der Schatten wird kleiner, wenn die Figur hochspringt
		teile.append([b * Vector3(0, 0, RADIUS) + Vector3(0, 0.0052, 0), Vector3(0.028, 0.0006, 0.024) * (1.0 - hoehe * 6.0), Color(0.16, 0.10, 0.07), b])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var k := SphereMesh.new()
	k.radius = 1.0
	k.height = 2.0
	k.radial_segments = 14
	k.rings = 8
	mm.mesh = k
	mm.instance_count = teile.size()
	for i in teile.size():
		mm.set_instance_transform(i, Transform3D((teile[i][3] as Basis) * Basis.from_scale(teile[i][1]), teile[i][0]))
		mm.set_instance_color(i, teile[i][2])
	var figuren := MultiMeshInstance3D.new()
	figuren.multimesh = mm
	figuren.material_override = _stoff()
	_scheibe.add_child(figuren)
	_scheibe.add_child(_ring(0.272, 0.010, Color(0.80, 0.56, 0.34), 0.0))
	_scheibe.add_child(_ring(0.060, 0.030, Color(0.95, 0.72, 0.30), 0.005))
	for g in _scheibe.get_children():
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var schrift := Label3D.new()
	schrift.font = UI.schrift(700)
	schrift.font_size = 40
	schrift.pixel_size = 0.0004
	schrift.text = "TIPP MICH AN"
	schrift.shaded = false
	schrift.modulate = Color(0.8, 0.68, 0.5)
	schrift.position = Vector3(0, -0.045, 0.314)
	add_child(schrift)
	Taster.neu(self, Vector3(0, 0.06, 0.05), Vector3(0.56, 0.20, 0.42), antippen)
	_welt.licht_geaendert.connect(func(r: String) -> void:
		if r == "atelier":
			_licht())
	_licht()


func _stoff() -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://shader/trommel.gdshader")
	_stoffe.append(s)
	return s


func _licht() -> void:
	for s in _stoffe:
		s.set_shader_parameter("schalter", _welt.schalter("atelier"))


func _ring(r: float, h: float, f: Color, y: float) -> MeshInstance3D:
	var z := CylinderMesh.new()
	z.top_radius = r
	z.bottom_radius = r
	z.height = h
	z.radial_segments = 48
	var a := z.surface_get_arrays(0)
	var c := PackedColorArray()
	c.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	c.fill(f)
	a[Mesh.ARRAY_COLOR] = c
	var n := ArrayMesh.new()
	n.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := MeshInstance3D.new()
	m.mesh = n
	m.position.y = y
	m.material_override = _stoff()
	return m


func antippen(h: Hand = null, _wo := Vector3.ZERO) -> void:
	laeuft = not laeuft
	if h:
		h.puls(0.6, 0.04)
	Klang.spiele("dumpf", global_position, 0.4, 1.3)


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_tempo = move_toward(_tempo, 1.0 if laeuft else 0.0, dt * 0.9)
	_zeit += dt * TAKT * _tempo
	if _zeit < 1.0:
		return
	_zeit = fmod(_zeit, 1.0)
	_platz = (_platz + 1) % BILDER
	_scheibe.rotation.y = -TAU * _platz / BILDER        # die nächste Figur steht genau, wo eben die vorige war
