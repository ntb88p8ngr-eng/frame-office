class_name Kinosaal
extends Node3D
## Der Saal: Vorhang, Licht und der Schein der Leinwand. Tritt man ein, geht der Vorhang auf. Beginnt ein Film, wird es dunkel.

const AUF := 3.4                         ## Sekunden für den Vorhang
const DUNKEL := Vector2(0.0, 0.10)       ## Lampen und Lichtlinien, während der Film läuft
const PAUSE := Vector2(0.22, 0.55)

var schirm: Schirm
var offen := 0.0
var _haupt: Node3D
var _stoffe: Array[ShaderMaterial] = []
var _tempo := 0.0
var _licht := Vector2(-1, -1)
var _war := Vector2(-1, -1)
var _zu := false


func _init(haupt: Node3D, schirm_: Schirm) -> void:
	_haupt = haupt
	schirm = schirm_


func _ready() -> void:
	var t: Transform3D = _haupt.welt.lage("vorhang")
	var p := PlaneMesh.new()
	p.size = Vector2.ONE
	p.subdivide_width = 200
	p.subdivide_depth = 7
	for s: float in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		m.mesh = p
		m.transform = t
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-4.6, -4.6, -0.3), Vector3(9.2, 4.8, 0.6))
		var st := ShaderMaterial.new()
		st.shader = load("res://shader/vorhang.gdshader")
		st.set_shader_parameter("seite", s)
		m.material_override = st
		_stoffe.append(st)
		add_child(m)
	_haupt.welt.licht_geaendert.connect(func(r: String) -> void:
		if r == "kino":
			_stoff_licht())
	_stoff_licht()
	_haupt.welt.schein("kino", Vector3.ZERO)


func _stoff_licht() -> void:
	for st in _stoffe:
		st.set_shader_parameter("schalter", _haupt.welt.schalter("kino"))


## So hell, wie es der Chef am Schalter eingestellt hat
static func _gewuenscht() -> Vector2:
	var w: Array = (Einst.hole("licht_raeume") as Dictionary).get("kino", [1.0, 1.0])
	return Vector2(w[0], w[1])


func drin() -> bool:
	return Welt.raum_bei(_haupt.spieler.kamera.global_position) == "kino"


func _process(dt: float) -> void:
	if not _haupt.welt.zeigt("kino"):
		if not _zu:                               # niemand sieht es: für den nächsten Besuch zuziehen
			_zu = true
			_setzen(0.0, 0.0)
		return
	_zu = false
	var f := Kino.film
	# Vorhang
	var soll := 1.0 if drin() or f.offen() and f.stelle() > 0.0 else offen
	if offen != soll:
		var rest := soll - offen
		_tempo = move_toward(_tempo, signf(rest) * minf(1.35 / AUF, absf(rest) * 1.6 + 0.02), dt * 0.7)
		_setzen(clampf(offen + _tempo * dt, 0.0, 1.0), _tempo * AUF)
		if absf(soll - offen) < 0.002:
			_setzen(soll, 0.0)
			_tempo = 0.0
	# Saallicht
	var w := _gewuenscht()
	if Einst.hole("kino_licht") and drin():
		if f.zustand == "laeuft":
			w = Vector2(minf(w.x, DUNKEL.x), minf(w.y, DUNKEL.y))
		elif f.zustand == "pause" and f.stelle() > 0.3:
			w = Vector2(minf(w.x, PAUSE.x), minf(w.y, PAUSE.y))
	if _licht.x < 0.0:
		_licht = w
	_licht = _licht.move_toward(w, dt * 0.55)
	if _licht.distance_to(_war) > 0.004 or _licht == w and _war != w:
		_war = _licht
		_haupt.welt.licht("kino", _licht.x, _licht.y, false)
	# Schein der Leinwand: ein ganz weißes Bild ergibt das gebackene Licht
	var c := f.farbe if f.offen() else Color(0.012, 0.012, 0.016)
	var s: Vector3 = Vector3(c.r, c.g, c.b) * offen * Einst.hole("helligkeit")
	_haupt.welt.schein("kino", s)
	for st in _stoffe:
		st.set_shader_parameter("schein", s)


func _setzen(o: float, schwung: float) -> void:
	offen = o
	for st in _stoffe:
		st.set_shader_parameter("offen", smoothstep(0.0, 1.0, o))
		st.set_shader_parameter("schwung", schwung)
