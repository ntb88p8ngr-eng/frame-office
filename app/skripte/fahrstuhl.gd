class_name Fahrstuhl
extends Node3D
## Die Aufzüge für den Spieler: Türen öffnen, wenn man davorsteht; drinnen wählt man die Etage.
## Die Etagen stehen je 60 m weiter südlich nebeneinander. Beim Fahren schließt die Tür, man wird im selben Abstand zur Kabine
## versetzt, die Tür geht auf. Kabine 0 und 1 gehören zu Etage 42, 2 und 3 zu 43, 4 und 5 zu 44, 6 und 7 zur Tiefgarage (hier Etage 45).

const WEG := 60.0
const ETAGEN := [[44, "Animationsstudio · Kino · Modellgalerie"], [43, "Statistik · Meditation · Gaming · Testraum"], [42, "Büro"], [45, "Tiefgarage"]]      ## oben zuerst, wie auf der Tafel
const FAHRT := 2.3

signal gefahren(etage: int)

var schirme: Array[Schirm] = []
var _haupt: Node3D
var _offen: Array[bool] = [false, false, false, false, false, false, false, false]
var _faehrt := -1
var _seit := 0.0


func _init(h: Node3D) -> void:
	_haupt = h


func _ready() -> void:
	for i in 8:
		var s := Schirm.new(Vector2i(300, 540), Vector2(0.15, 0.27))
		s.nimmt_tasten = false
		# an der Seitenwand der Kabine, auf Handhöhe
		var m := _kabine(i)
		s.position = Vector3(9.98, 1.22, m.z + 0.572)
		s.rotation.y = PI
		add_child(s)
		s.rate = func() -> float: return 0.0001
		s.kamera = func() -> Camera3D: return _haupt.spieler.kamera
		_tafel(s, i)
		schirme.append(s)


@warning_ignore("integer_division")
static func _kabine(i: int) -> Vector3:
	return Vector3(10.15, 0, (0.72 if i % 2 == 0 else -0.72) + WEG * (i / 2))


func _tafel(s: Schirm, i: int) -> void:
	var p := PanelContainer.new()
	p.theme = UI.thema()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", UI.box(Color(0.07, 0.072, 0.08), 0, 20))
	s.ansicht.add_child(p)
	var v := UI.spalte(14)
	p.add_child(v)
	@warning_ignore("integer_division")
	var hier := 42 + i / 2
	for e: Array in ETAGEN:
		var b := UI.knopf("%s  %s" % ["U1" if e[0] == 45 else str(e[0]), e[1]], func() -> void:
			if e[0] != hier:
				fahren(i, e[0]), e[0] == hier, 24)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 116)
		v.add_child(b)
	s.zeichnen()


func fahren(i: int, etage: int) -> void:
	if _faehrt >= 0:
		return
	_faehrt = i
	var ziel := (etage - 42) * 2 + i % 2
	_tuer(i, false)
	await get_tree().create_timer(1.0).timeout
	Klang.spiele("fahrstuhl", _kabine(i) + Vector3(0, 2.0, 0), 0.8)
	await get_tree().create_timer(FAHRT).timeout
	var sp: Spieler = _haupt.spieler
	sp.verschieben(Vector3(0, 0, _kabine(ziel).z - _kabine(i).z))
	_haupt.lebendig.versetzt()
	gefahren.emit(etage)
	await get_tree().create_timer(0.5).timeout
	_faehrt = -1
	_tuer(ziel, true)


func _tuer(i: int, an: bool) -> void:
	if _offen[i] == an:
		return
	_offen[i] = an
	_haupt.welt.aufzug(i, an, "spieler")
	Klang.spiele("fahrstuhl_tuer", _kabine(i) + Vector3(-0.8, 1.2, 0), 0.7)


func _process(dt: float) -> void:
	_seit += dt
	if _seit < 0.2 or _faehrt >= 0:
		return
	_seit = 0
	var k: Vector3 = _haupt.spieler.kamera.global_position
	for i in 8:
		var m := _kabine(i)
		schirme[i].visible = k.distance_to(m) < 4.0
		_tuer(i, Vector2(k.x - 9.7, k.z - m.z).length() < (1.55 if _offen[i] else 1.25))
