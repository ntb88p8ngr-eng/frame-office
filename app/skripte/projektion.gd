class_name Projektion
extends Node3D
## Zeigt ein geladenes Modell: auf Größe gebracht, auf dem Boden stehend, langsam drehend. Beim Wechsel baut es sich von unten nach oben auf.

const ARTEN := [["echt", "Wie gebaut"], ["ton", "Ton"], ["gitter", "Gitter"], ["holo", "Hologramm"]]
const KOPF := "shader_type spatial;\nrender_mode unshaded, shadows_disabled, fog_disabled, %s;\n#define %s\n#include \"res://shader/projektion.gdshaderinc\"\n"

static var _shader := {}

var modell := {}
var art := "echt"
var drehen := true
var tempo := 0.22                  ## rad/s
var faktor := 1.0                  ## Maßstab: Meter auf der Bühne je Meter im Modell
var farbe := Color(0.4, 0.55, 0.7) ## mittlere Farbe, linear: so leuchtet die Projektion den Raum aus
var _dreh: Node3D
var _lage: Node3D
var _stoffe: Array[ShaderMaterial] = []
var _auf := 1.0                    ## 0 bis 1: so weit ist es aufgebaut
var _hoehe := 1.0


func _init() -> void:
	_dreh = Node3D.new()
	add_child(_dreh)


func _ready() -> void:
	_werte()


## Schreibt für jede Bauart einen Shader: dicht, mit Löchern, durchsichtig, Gitter und Hologramm
static func _machart(s: Dictionary, art_: String) -> Shader:
	var modus := "cull_disabled" if s.get("beidseitig", false) or art_ in ["gitter", "holo"] else "cull_back"
	var zeichen := "DICHT"
	if art_ == "gitter":
		modus += ", wireframe"
		zeichen = "GITTER"
	elif art_ == "holo":
		modus += ", blend_add, depth_draw_always"
		zeichen = "HOLO"
	elif s.art == "glas" and art_ == "echt":
		modus += ", blend_mix, depth_draw_opaque"
		zeichen = "GLAS"
	elif s.art == "loch":
		zeichen = "LOCH"
	var k := modus + zeichen
	if not _shader.has(k):
		var sh := Shader.new()
		sh.code = KOPF % [modus, zeichen]
		_shader[k] = sh
	return _shader[k]


## platz: größte Breite und Höhe in Metern
func zeigen(m: Dictionary, platz: Vector2, aufbauen := true) -> void:
	modell = m
	if _lage:
		_lage.queue_free()
	_lage = Node3D.new()
	_dreh.add_child(_lage)
	_auf = 0.0 if aufbauen else 1.0
	if m.is_empty():
		_stoffe.clear()
		return
	for t: Dictionary in m.teile:
		var k := MeshInstance3D.new()
		k.mesh = t.netz
		k.transform = t.lage
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		k.set_meta("stoffe", t.stoffe)
		_lage.add_child(k)
	passend(platz)
	aussehen(art)
	_farbe()


## Bringt das Modell auf diese Größe und stellt es auf den Boden, Mitte über der Achse
func passend(platz: Vector2, mal := 1.0) -> void:
	if modell.is_empty():
		return
	var b: AABB = modell.kasten
	var breit := Vector2(b.size.x, b.size.z).length()
	massstab(minf(platz.x / maxf(breit, 1e-5), platz.y / maxf(b.size.y, 1e-5)) * mal)


func massstab(f: float) -> void:
	if modell.is_empty() or _lage == null:
		return
	faktor = f
	var b: AABB = modell.kasten
	var m := b.get_center()
	_lage.transform = Transform3D(Basis.from_scale(Vector3.ONE * f), Vector3(-m.x, -b.position.y, -m.z) * f)
	_hoehe = b.size.y * f
	_werte()


func aussehen(a: String) -> void:
	art = a
	_stoffe.clear()
	var fertig := {}
	for k: MeshInstance3D in _lage.get_children() if _lage else []:
		var l: Array = k.get_meta("stoffe")
		for i in l.size():
			var s: Dictionary = l[i]
			var nr := s.hash()
			if not fertig.has(nr):
				fertig[nr] = _material(s)
				_stoffe.append(fertig[nr])
			k.set_surface_override_material(i, fertig[nr])
	_werte()


func _material(s: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _machart(s, art)
	var ton := art == "ton"
	var f: Color = Color(0.62, 0.58, 0.54) if ton else s.farbe
	m.set_shader_parameter("farbe", Vector4(f.srgb_to_linear().r, f.srgb_to_linear().g, f.srgb_to_linear().b, f.a))
	m.set_shader_parameter("metall", 0.0 if ton else s.metall)
	m.set_shader_parameter("rauheit", 0.75 if ton else s.rauheit)
	m.set_shader_parameter("ecken", 1.0 if s.ecken and not ton else 0.0)
	m.set_shader_parameter("uv_mass", s.get("uv", Vector4(1, 1, 0, 0)))
	var g: Color = Color.BLACK if ton else s.leuchten
	m.set_shader_parameter("leuchten", Vector3(g.srgb_to_linear().r, g.srgb_to_linear().g, g.srgb_to_linear().b))
	for x: Array in [["bild", "farbbild"], ["rauhbild", "rauhbild"], ["leuchtbild", "leuchtbild"], ["normalbild", "normalbild"]]:
		if s.get(x[0]) and not (ton and x[0] != "normalbild"):
			m.set_shader_parameter(x[1], s[x[0]])
	m.set_shader_parameter("normalkraft", s.get("normalkraft", 1.0) if s.get("normalbild") else 0.0)
	return m


func _werte() -> void:
	for s in _stoffe:
		s.set_shader_parameter("schnitt", -1.0 if _auf >= 1.0 else _auf)
		s.set_shader_parameter("hoehe", maxf(_hoehe, 0.001))
		s.set_shader_parameter("boden", global_position.y if is_inside_tree() else 0.0)


## Mittlere Farbe des Modells, grob aus Farben und den kleinsten Mipmaps
func _farbe() -> void:
	var c := Vector3.ZERO
	var n := 0.0
	for t: Dictionary in modell.teile:
		for s: Dictionary in t.stoffe:
			var f: Color = s.farbe
			if s.get("bild"):
				var b: Image = (s.bild as Texture2D).get_image()
				if b:
					b = b.duplicate()
					b.clear_mipmaps()
					b.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
					f *= b.get_pixel(0, 0)
			f = f.srgb_to_linear()
			var g: float = (t.lage as Transform3D).basis.get_scale().length() * (t.netz as Mesh).get_aabb().size.length()
			c += Vector3(f.r, f.g, f.b) * g
			n += g
	c = c / maxf(n, 1e-6)
	farbe = Color(c.x, c.y, c.z)


func gedreht(um: float) -> void:
	_dreh.rotation.y = wrapf(_dreh.rotation.y + um, -PI, PI)


func _process(dt: float) -> void:
	if modell.is_empty() or not is_visible_in_tree():
		return
	if drehen:
		gedreht(tempo * dt)
	if _auf < 1.0:
		_auf = minf(1.0, _auf + dt / 1.5)
		_werte()


func aufbau() -> float:
	return _auf
