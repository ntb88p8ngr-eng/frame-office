class_name Gefaess
extends Ding
## Glas, Tasse oder Flasche mit Inhalt: Pegel, Ausgießen, Trinken, Eis, Untersetzer und nasse Ränder.

const MASSE := {   # Innenmaß: Radius, unten, oben, Mund (Höhe, Radius), Liter, offen
	"tumbler": [0.0375, 0.0145, 0.092, 0.094, 0.040, 0.30, true], "tasse": [0.0345, 0.009, 0.090, 0.092, 0.037, 0.30, true],
	"flasche_a": [0.0350, 0.012, 0.150, 0.256, 0.004, 0.70, false], "flasche_b": [0.0315, 0.012, 0.185, 0.291, 0.004, 0.70, false], "flasche_c": [0.0295, 0.012, 0.190, 0.296, 0.004, 0.70, false],
}
const STOFFE := {
	"whisky": {"farbe": Color(0.72, 0.30, 0.03, 0.72), "name": "Whisky"}, "kraeuter": {"farbe": Color(0.30, 0.48, 0.08, 0.62), "name": "Kräuter"},
	"wasser": {"farbe": Color(0.72, 0.86, 0.95, 0.22), "name": "Wasser"}, "kaffee": {"farbe": Color(0.16, 0.065, 0.022, 0.96), "name": "Kaffee"}, "limo": {"farbe": Color(0.90, 0.55, 0.05, 0.60), "name": "Limo"},
}
static var gefaesse: Array[Gefaess] = []
static var _strahlen: Array[Strahl] = []

var menge := 0.0
var liter := 0.3
var stoff := {"farbe": Color(1, 1, 1, 0.3), "name": ""}
var mund_y := 0.09
var mund_r := 0.04
var offen := true
var heiss := 0.0
var eis: Array[MeshInstance3D] = []
var getrunken := 0.0
var _m: Array
var _saft: MeshInstance3D
var _strahl: Strahl
var _gluck: AudioStreamPlayer3D
var _voll_heim := 0.0
var _stoff_heim := {}
var _schwapp := Vector2.ZERO
var _schwapp_v := Vector2.ZERO
var _alt := Vector3.ZERO
var _alt_v := Vector3.ZERO
var _schluck := 0.0
var _stand := {}
var _untersetzer: Ding
var _dampf := 0.0
var _giesst := false


func _init(art_ := "tumbler", raum_ := "chef", farbe_ := Color.WHITE, inhalt := "", fuell := 0.0) -> void:
	super(art_, raum_, farbe_)
	_m = MASSE[art_]
	liter = _m[5]
	mund_y = _m[3]
	mund_r = _m[4]
	offen = _m[6]
	if inhalt:
		stoff = STOFFE[inhalt].duplicate()
		menge = liter * fuell
		if inhalt == "kaffee":
			heiss = 60.0
	_voll_heim = menge
	_stoff_heim = stoff
	_saft = Lager.bild("fluessig_" + art_, raum_, bild)
	_saft.set_instance_shader_parameter("farbe", stoff.farbe)
	_saft.visible = menge > 0.001


func _enter_tree() -> void:
	super()
	if self not in gefaesse:
		gefaesse.append(self)


func _notification(was: int) -> void:
	if was == NOTIFICATION_PREDELETE:
		gefaesse.erase(self)


func _ready() -> void:
	super()
	_pegel(0.0)
	set_process(heiss > 0)


## Pegelebene: durch die Mitte des Innenraums, je nach Neigung und Füllung nach oben oder unten verschoben
func _ebene(t: Transform3D) -> float:
	var h: float = _m[2] - _m[1]
	var c := absf(t.basis.y.normalized().y)
	var ext := h * c + 2.0 * float(_m[0]) * sqrt(maxf(1.0 - c * c, 0.0))
	return (t * Vector3(0, (_m[1] + _m[2]) / 2, 0)).y + (menge / liter - 0.5) * ext


func _rand(t: Transform3D) -> Vector3:
	var a := t.basis.y.normalized()
	var e := Vector3.DOWN + a * a.y
	return t * Vector3(0, mund_y, 0) + (e.normalized() * mund_r if e.length() > 0.02 else Vector3.ZERO)


func fuellen(l: float, s: Dictionary) -> void:
	var neu := minf(menge + l, liter * (0.97 if offen else 1.0))
	if neu <= menge:
		if l > 0.0002 and offen:           # läuft über
			Flecken.liste.nass(2, global_position + Vector3(0, 0.002, 0), 0.05, 40)
		return
	var k := (neu - menge) / neu
	var alt: Color = stoff.farbe if menge > 0.001 else s.farbe
	stoff = {"farbe": alt.lerp(s.farbe, k), "name": s.name if k > 0.5 else stoff.name}
	menge = neu
	if s.name == "Kaffee":
		heiss = 60.0
	_saft.set_instance_shader_parameter("farbe", stoff.farbe)
	_schwapp_v += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 0.25
	set_process(true)


func _process(dt: float) -> void:
	_pegel(dt)
	if heiss > 0:
		heiss -= dt
		_dampf -= dt
		if _dampf <= 0 and menge > 0.02:
			_dampf = 0.22
			Dunst.aus(Dunst.DAMPF, sicht() * Vector3(randf_range(-0.012, 0.012), _m[2], randf_range(-0.012, 0.012)), Vector3(0, 0.07, 0), 0.012, 1.5, 0.10 * minf(heiss / 20.0, 1.0))
	if heiss <= 0 and not _wach and haende.is_empty() and _schwapp_v.length() < 0.02:
		set_process(false)


func _schlaf() -> void:
	super()
	if _wach:
		set_process(true)


func _pegel(dt: float) -> void:
	var t := sicht()
	_saft.visible = menge > 0.001
	if dt > 0:                       # Schwappen: träge Oberfläche
		dt = minf(dt, 0.04)
		var v := (t.origin - _alt) / dt
		var a := (v - _alt_v).limit_length(4.0)
		_alt = t.origin
		_alt_v = v
		_schwapp_v += Vector2(a.x, a.z) * -0.9 - _schwapp * 190.0 * dt - _schwapp_v * 4.5 * dt
		_schwapp = (_schwapp + _schwapp_v * dt).limit_length(0.30)
	var n := Vector3(_schwapp.x, 1, _schwapp.y).normalized()
	var y := _ebene(t)
	var p := Vector3(t.origin.x, 0, t.origin.z)
	if absf(t.basis.y.y) > 0.2:
		p = t.origin + t.basis.y * ((y - t.origin.y) / t.basis.y.y)
	_saft.set_instance_shader_parameter("spiegel", Vector4(n.x, n.y, n.z, n.dot(Vector3(p.x, y, p.z))))
	for i in eis.size():
		var h := maxf(y - 0.017, (t * Vector3(0, float(_m[1]), 0)).y + (0.0 if i < 2 else 0.018)) if t.basis.y.y > 0.3 else t.origin.y
		var o := t.affine_inverse() * Vector3(t.origin.x, h, t.origin.z)
		var w := i * 2.3 + 0.4
		var r: float = float(_m[0]) - 0.020
		eis[i].position = Vector3(cos(w) * r * 0.8 + _schwapp.x * 0.05, clampf(o.y, _m[1], mund_y - 0.02), sin(w) * r * 0.8 + _schwapp.y * 0.05)
	if dt > 0 and menge > 0.0005:
		_ausgiessen(t, y, dt)
	elif _giesst:
		_strahl_aus()


func _ausgiessen(t: Transform3D, y: float, dt: float) -> void:
	var rand := _rand(t)
	var kipp := t.basis.y.normalized().y
	var druck := y - rand.y
	if druck <= 0.0 or kipp > 0.94:
		_strahl_aus()
		return
	if eis and kipp < -0.25:
		_eis_faellt(t)
	var fluss := clampf(druck * 9.0, 0.02, 0.5) if offen else clampf(druck * 1.1, 0.03, 0.075)
	var l := minf(fluss * dt, menge)
	var mund := Lebendig.mund()
	if haende and offen and rand.distance_to(mund) < 0.095:
		l = minf(l, 0.11 * dt)
		menge -= l
		getrunken += l
		_schluck -= dt
		if _schluck <= 0:
			_schluck = 0.42
			Klang.spiele("schluck", mund, 0.7, randf_range(0.92, 1.08))
			haende[0].puls(0.25, 0.04)
			if eis:
				Klang.spiele("eis", mund, 0.25, randf_range(0.9, 1.2))
		_strahl_aus()
		if menge < 0.004:
			menge = 0
		return
	menge -= l
	if menge < 0.002:
		menge = 0
	if not is_instance_valid(_strahl):
		for s in _strahlen:
			if is_instance_valid(s) and not s.visible:
				_strahl = s
		if not is_instance_valid(_strahl):
			_strahl = Strahl.new()
			ebene.add_child(_strahl)
			_strahlen.append(_strahl)
	if not is_instance_valid(_gluck):
		_gluck = Klang.schleife("giessen", self, 0.55)
	_giesst = true
	var aus_ := t.basis.y.normalized()
	var weit := Vector3(aus_.x, minf(aus_.y, 0.0) * 0.5, aus_.z) * (0.42 if not offen else 0.30)
	_strahl.fliessen(rand, weit, 0.0022 if not offen else clampf(0.002 + fluss * 0.016, 0.002, 0.009), stoff, l, dt, self)
	Klang.dauer(_gluck, true, 1.0, 0.85 + 0.6 * (_strahl.trifft.menge / _strahl.trifft.liter if _strahl.trifft else 0.2))


func _strahl_aus() -> void:
	if not _giesst:
		return
	_giesst = false
	if is_instance_valid(_strahl):
		_strahl.visible = false
	_strahl = null
	if is_instance_valid(_gluck):
		Klang.dauer(_gluck, false)


# ------------------------------------------------------------------ Eis
func eis_hinein() -> bool:
	if not offen or eis.size() >= 3:
		return false
	var k := Lager.bild("eiswuerfel", raum, bild)
	k.rotation = Vector3(randf() * 0.5, randf() * 3, randf() * 0.5)
	eis.append(k)
	Klang.spiele("eis", global_position, 0.7, randf_range(0.95, 1.1))
	_schwapp_v += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 1.2
	set_process(true)
	return true


func _eis_faellt(t: Transform3D) -> void:
	for k in eis:
		k.queue_free()
		var d: Ding = Lebendig.neues_ding("eiswuerfel", raum)
		d.fluechtig = true
		d.global_transform = Transform3D(Basis(), t * Vector3(0, mund_y + 0.02, 0) + Vector3(randf_range(-0.01, 0.01), 0, randf_range(-0.01, 0.01)))
		d.reset_physics_interpolation()
	eis.clear()


# ------------------------------------------------------------------ Stellen und nehmen
func im_griff_neu(h: Hand) -> void:
	super(h)
	_alt = sicht().origin
	set_process(true)
	if _stand and Time.get_ticks_msec() - int(_stand.seit) > 1500 and menge > 0.01 and offen and not _stand.unter and heiss <= 0:
		Flecken.liste.nass(1, _stand.ort, float(_m[0]) + 0.010, 75)
	_stand = {}
	_untersetzer = null


func losgelassen(h: Hand) -> void:
	super(h)
	if global_basis.y.y < 0.75 or linear_velocity.length() > 1.1:
		return
	for d in Ding.alle:
		if d.art != "untersetzer" or d.kaputt or d.haende or d.global_basis.y.y < 0.95 or not d.is_visible_in_tree():
			continue
		var w := global_position - d.global_position
		if Vector2(w.x, w.z).length() < 0.075 and w.y > -0.02 and w.y < 0.14:
			var ziel := Transform3D(Basis(Vector3.UP, global_rotation.y), d.global_position + Vector3(0, 0.0065, 0))
			freeze = true
			_untersetzer = d
			var von := global_transform
			var tw := create_tween()
			tw.tween_method(func(k: float) -> void: global_transform = von.interpolate_with(ziel, k), 0.0, 1.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func() -> void:
				freeze = false
				linear_velocity = Vector3.ZERO
				angular_velocity = Vector3.ZERO
				Klang.spiele("holz_klopf", global_position, 0.18, 1.3)
				h.puls(0.15, 0.015))
			return


func ruht() -> void:
	super()
	var unter := false
	for d in Ding.alle:
		if d.art == "untersetzer" and not d.kaputt:
			var w := global_position - d.global_position
			unter = unter or Vector2(w.x, w.z).length() < 0.04 and w.y > -0.01 and w.y < 0.03
	_stand = {"ort": global_position, "seit": Time.get_ticks_msec(), "unter": unter} if global_basis.y.y > 0.95 else {}


func zerfallen(wo: Vector3) -> void:
	_strahl_aus()
	if menge > 0.01:
		var t := Kollision.strahl(get_world_3d(), global_position + Vector3(0, 0.05, 0), global_position - Vector3(0, 2, 0))
		if t:
			Flecken.liste.nass(2, t.position, clampf(0.05 + menge * 0.25, 0.05, 0.2), 50)
		Dunst.spritzer(wo, 10, stoff.farbe, 1.3)
	if eis:
		_eis_faellt(global_transform)
	menge = 0


func erneuert() -> void:
	for k in eis:
		k.queue_free()
	eis.clear()
	menge = _voll_heim
	stoff = _stoff_heim
	_saft.set_instance_shader_parameter("farbe", stoff.farbe)
	_schwapp = Vector2.ZERO
	_schwapp_v = Vector2.ZERO
	_stand = {}
	_pegel(0.0)


## Bildschirm: Haltung am Mund [Handpunkt, Neigung]
func zum_mund(_k: Camera3D, m: float) -> Array:
	var n := lerpf(0.5, 1.95 if offen else 0.4, m) if menge > 0.001 else 0.6
	var r := Basis(Vector3.UP, _k.global_rotation.y) * Basis(Vector3.RIGHT, n)
	var g: Vector3 = info.g
	return [Lebendig.mund() - r * Vector3(0, mund_y - g.y, 0) - _k.global_basis.z * 0.03, n]
