class_name Boxsack
extends Node3D
## Boxsack als Pendel. Schläge zählen, die stärkste Wucht bleibt als Rekord.

const R := 0.176
const OBEN := -1.15
const UNTEN := -2.16
const SCHWER := 1.66

var treffer := 0
var letzte := 0.0
var _w := Vector2.ZERO             ## Auslenkung in x und z
var _v := Vector2.ZERO
var _dreh := 0.0
var _dreh_v := 0.0
var _bild: MeshInstance3D
var _koerper: AnimatableBody3D
var _tafel: Label3D
var _ab := 0.0
var _greifer: Greifer
var _kette := 0.0


func _init(raum: String, g: Greifer) -> void:
	_greifer = g
	name = "Boxsack"
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	_bild = Lager.bild("boxsack", raum, self)
	_koerper = AnimatableBody3D.new()
	_koerper.sync_to_physics = false
	_koerper.collision_layer = Kollision.BEWEGT
	_koerper.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = R
	s.height = OBEN - UNTEN
	c.shape = s
	c.position.y = (OBEN + UNTEN) / 2
	_koerper.add_child(c)
	add_child(_koerper)
	_tafel = Label3D.new()
	_tafel.font = UI.schrift(700)
	_tafel.font_size = 64
	_tafel.pixel_size = 0.0011
	_tafel.outline_size = 0
	_tafel.shaded = false
	_tafel.modulate = Color(1, 0.62, 0.30)
	_tafel.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_tafel.position = Vector3(0, 0.02, 0.16)
	add_child(_tafel)
	_schreiben()
	var t := Taster.neu(self, Vector3(0, (OBEN + UNTEN) / 2, 0), Vector3(R * 1.7, 1.0, R * 1.7), Callable(), 0.0, 2.2)
	t.haptik = 0.0
	t.gedrueckt.connect(func(h: Hand, wo: Vector3) -> void:
		if h.maus or h.has_meta("finger") == false:
			schlag(global_transform * (wo + t.position), h.richtung * 4.2, h))


func _schreiben() -> void:
	_tafel.text = "Treffer %d\nRekord %d N" % [treffer, int(Einst.hole("rekord_boxsack"))]


## Schlag an einer Stelle mit Geschwindigkeit v
func schlag(wo: Vector3, v: Vector3, h: Hand = null) -> void:
	var l := global_transform.affine_inverse() * wo
	var tiefe := clampf(-l.y, 0.6, 2.2)
	var stoss := v.length()
	letzte = minf(stoss * stoss * 22.0 + stoss * 70.0, 1800)
	_v += Vector2(v.x, v.z) * 0.115 * tiefe / SCHWER
	_v = _v.limit_length(2.6)
	_dreh_v += (l.x * v.z - l.z * v.x) * 1.6
	_ab = 0.16
	treffer += 1
	if letzte > float(Einst.hole("rekord_boxsack")):
		Einst.setze("rekord_boxsack", roundf(letzte))
	_schreiben()
	Klang.spiele("sack", wo, clampf(stoss / 5.0, 0.15, 1.2), randf_range(0.92, 1.06) - clampf(stoss * 0.012, 0, 0.12))
	Hinweis.zeigen("%d N" % int(letzte), wo + Vector3(0, 0.12, 0), 0.0010, 1.0)
	if h:
		h.puls(clampf(stoss / 4.0, 0.2, 1.0), 0.05)
	if stoss > 2.5:
		Dunst.staub(wo, 2, 0.03)


func _process(dt: float) -> void:
	dt = minf(dt, 0.04)
	_ab -= dt
	for h in _greifer.haende:
		if h.maus or not h.da or h.haelt or h.lage.origin.distance_squared_to(global_position + Vector3(0, -1.65, 0)) > 1.0:
			continue
		var p := h.lage.origin
		var o := _bild.global_transform.affine_inverse() * p
		if o.y > OBEN + 0.05 or o.y < UNTEN - 0.05:
			continue
		var rad := Vector2(o.x, o.z)
		var tief := R + 0.045 - rad.length()
		if tief <= 0:
			continue
		var n := _bild.global_basis * Vector3(-rad.x, 0, -rad.y).normalized()
		var rein := h.tempo.dot(n)
		if rein > 0.9 and _ab <= 0:
			schlag(p, h.tempo, h)
		else:                               # langsam: schieben
			_v += Vector2(n.x, n.z) * tief * dt * 60.0 * 0.5
	if _w.length_squared() < 0.000002 and _v.length_squared() < 0.00001 and absf(_dreh_v) < 0.001:
		return
	_v -= _w * (9.81 / SCHWER) * dt
	_v *= 1.0 - 0.32 * dt
	_w += _v * dt
	_dreh_v -= (_dreh * 5.0 + _dreh_v * 0.9) * dt
	_dreh += _dreh_v * dt
	_kette -= dt
	if _v.length() > 0.45 and _kette <= 0:
		_kette = 1.2
		Klang.spiele("kette", global_position, 0.25 * _v.length())
	var b := Basis(Vector3.BACK, _w.x) * Basis(Vector3.RIGHT, -_w.y) * Basis(Vector3.UP, _dreh)
	_bild.basis = b
	_koerper.basis = b
