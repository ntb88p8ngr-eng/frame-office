class_name Putzroboter
extends Node3D
## Kleiner Putzroboter: wohnt an seiner Station, fährt um die Möbel herum zu Scherben und Pfützen und saugt sie auf.
## Der leuchtende Knopf oben räumt alles auf.

signal aufraeumen

enum { SCHLAEFT, FAEHRT, SAUGT, HEIM }
const RASTER := 0.14
const RADIUS := 0.20
const TEMPO := 0.55

var zustand := SCHLAEFT
var geputzt := 0
var _station := Vector3.ZERO
var _gier0 := 0.0
var _bild: MeshInstance3D
var _buerste: MeshInstance3D
var _weg := PackedVector2Array()
var _ziel: Object
var _ziel_ort := Vector2.ZERO
var _netz: AStarGrid2D
var _bau := 0
var _pause := 0.0
var _warten := 0.0
var _ton: AudioStreamPlayer3D
var _greifer: Greifer
var _unerreichbar := {}
var _steht := 0.0


func _init(raum: String, g: Greifer) -> void:
	name = "Putzroboter"
	_greifer = g
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	_bild = Lager.bild("putzrobo", raum, self)
	_buerste = Lager.bild("putzbuerste", raum, _bild, Vector3(0.115, 0.004, 0.115))
	_ton = Klang.schleife("robo_fahrt", self, 0.35, 1.0)
	var t := Taster.neu(self, Vector3(0, 0.095, -0.02), Vector3(0.10, 0.10, 0.05), func(_h: Hand, _p: Vector3) -> void:
		Klang.spiele("robo_froh", global_position, 0.7)
		aufraeumen.emit())
	t.rotation.x = -PI / 2


func aufstellen(ort: Vector3, gier: float) -> void:
	_station = ort
	_gier0 = gier
	position = ort
	rotation.y = gier


## Nach Änderungen am Grundriss neu aufrufen
func neu_planen() -> void:
	_netz = null
	_bau = 0
	_unerreichbar.clear()


func _gitter() -> bool:
	if _netz == null:
		var f := Grundriss.flaechen[0]
		for x in Grundriss.flaechen:
			f = f.merge(x)
		_netz = AStarGrid2D.new()
		_netz.region = Rect2i(floori(f.position.x / RASTER), floori(f.position.y / RASTER), ceili(f.size.x / RASTER) + 1, ceili(f.size.y / RASTER) + 1)
		_netz.cell_size = Vector2(RASTER, RASTER)
		_netz.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_netz.update()
		_bau = 0
	var r := _netz.region
	var n := r.size.x * r.size.y
	for i in 500:                       # stückweise, damit kein Bild ausfällt
		if _bau >= n:
			return true
		@warning_ignore("integer_division")
		var z := r.position + Vector2i(_bau % r.size.x, _bau / r.size.x)
		var p := Vector2(z) * RASTER
		_netz.set_point_solid(z, not Grundriss.frei(p, RADIUS) or not Grundriss.innen(p, RADIUS * 0.8))
		_bau += 1
	return false


func _zelle(p: Vector2) -> Vector2i:
	var z := Vector2i((p / RASTER).round()).clamp(_netz.region.position, _netz.region.end - Vector2i.ONE)
	if not _netz.is_point_solid(z):
		return z
	for r in range(1, 5):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := z + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _netz.is_in_boundsv(q) and not _netz.is_point_solid(q):
					return q
	return z


func _plane(nach: Vector2) -> bool:
	var a := _zelle(Vector2(global_position.x, global_position.z))
	var b := _zelle(nach)
	if _netz.is_point_solid(a) or _netz.is_point_solid(b):
		return false
	var w := _netz.get_point_path(a, b)
	if w.is_empty():
		return false
	# Wegpunkte auslassen, wo man geradeaus fahren kann
	_weg = PackedVector2Array([w[0]])
	var i := 0
	while i < w.size() - 1:
		var j := mini(i + 24, w.size() - 1)
		while j > i + 1 and not _sicht(w[i], w[j]):
			j -= 1
		_weg.append(w[j])
		i = j
	return true


func _sicht(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.07)
	for i in n + 1:
		if not Grundriss.frei(a.lerp(b, float(i) / maxi(n, 1)), RADIUS * 0.95):
			return false
	return true


## Nächste erreichbare Scherbe auf dem Boden
func _naechste() -> Object:
	var best: Object = null
	var d := 14.0
	for s in Scherben.haufen.liegende():
		if s.global_position.y > 0.22 or s.alter < 2.5 or s.linear_velocity.length() > 0.2 or _unerreichbar.has(s):
			continue
		var a := Vector2(s.global_position.x - global_position.x, s.global_position.z - global_position.z).length()
		if a < d:
			d = a
			best = s
	return best


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_pause -= dt
	if zustand == SCHLAEFT:
		if _pause <= 0:
			_pause = 0.7
			if is_instance_valid(Scherben.haufen):
				_ziel = _naechste()
				if _ziel and _gitter():
					_los()
				elif _ziel:
					_pause = 0.0
		return
	_buerste.rotation.y += dt * 14
	if zustand == SAUGT:
		if _pause <= 0:
			_weiter()
		return
	if zustand == FAEHRT and (not is_instance_valid(_ziel) or not _ziel.get("da")):
		_weiter()
		return
	_fahren(dt)


func _los() -> void:
	if _losfahren():
		Klang.spiele("robo_los", global_position, 0.6)
		Klang.dauer(_ton, true)


func _losfahren() -> bool:
	_ziel_ort = Vector2(_ziel.global_position.x, _ziel.global_position.z)
	if not _plane(_ziel_ort) or _weg[-1].distance_to(_ziel_ort) > 0.75:
		_unerreichbar[_ziel] = true       # liegt unter Möbeln: verschwindet später von selbst
		return false
	zustand = FAEHRT
	return true


func _weiter() -> void:
	for i in 6:
		_ziel = _naechste()
		if _ziel == null:
			break
		if _losfahren():
			return
	_unerreichbar.clear()
	zustand = HEIM
	_ziel = null
	if not _plane(Vector2(_station.x, _station.z)):
		_daheim()


func _daheim() -> void:
	zustand = SCHLAEFT
	Klang.dauer(_ton, false)
	Klang.spiele("robo_froh", global_position, 0.5)
	create_tween().tween_property(self, "position", _station, 0.4)
	create_tween().tween_property(self, "rotation:y", _gier0 + roundf((rotation.y - _gier0) / TAU) * TAU, 0.4)


func _fahren(dt: float) -> void:
	var ort := Vector2(global_position.x, global_position.z)
	var k := _greifer.spieler.kamera.global_position
	var voraus := Vector2(sin(rotation.y), cos(rotation.y))
	var zu := Vector2(k.x, k.z) - ort
	if zu.length() < 0.55 and zu.normalized().dot(voraus) > 0.4:      # jemand steht im Weg
		_warten += dt
		if _warten < 2.5:
			return
	else:
		_warten = 0
	_saugen(ort)
	if _weg.is_empty():
		if zustand == HEIM:
			_daheim()
		else:
			zustand = SAUGT
			_pause = 0.4
			_unerreichbar[_ziel] = true
		return
	var hin := _weg[0] - ort
	if hin.length() < 0.05:
		_weg.remove_at(0)
		return
	var soll := atan2(hin.x, hin.y)
	var ab := angle_difference(rotation.y, soll)
	rotation.y = rotate_toward(rotation.y, soll, 3.6 * dt)
	if absf(ab) < 0.5:
		var s := minf(TEMPO * (1.0 - absf(ab)) * dt, hin.length())
		position += Vector3(hin.x, 0, hin.y).normalized() * s
	_bild.rotation.z = lerpf(_bild.rotation.z, clampf(-ab, -0.4, 0.4) * 0.12, dt * 6)


func _saugen(ort: Vector2) -> void:
	var etwas := false
	for s in Scherben.haufen.liegende():
		var p := Vector2(s.global_position.x, s.global_position.z)
		if s.global_position.y < 0.2 and p.distance_to(ort) < 0.42 and not s.has_meta("weg"):
			etwas = true
			geputzt += 1
			s.set_meta("weg", true)
			s.freeze = true
			var tw := s.create_tween()
			tw.tween_property(s, "global_position", global_position + Vector3(0, 0.05, 0), 0.22 + p.distance_to(ort) * 0.5)
			tw.parallel().tween_property(s.bild, "scale", Vector3.ONE * 0.05, 0.3).set_delay(0.08)
			tw.tween_callback(func() -> void:
				s.remove_meta("weg")
				Scherben.haufen.weg(s))
	if etwas:
		Klang.spiele("robo_saug", global_position, 0.6, randf_range(0.9, 1.15))
		_bild.scale = Vector3(1.06, 0.92, 1.06)
		create_tween().tween_property(_bild, "scale", Vector3.ONE, 0.25)
	Flecken.liste.aufwischen(Vector3(ort.x, 0, ort.y), 0.25)
