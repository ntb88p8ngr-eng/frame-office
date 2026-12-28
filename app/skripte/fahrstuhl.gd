class_name Fahrstuhl
extends Node3D
## Die Aufzüge für den Spieler: Türen öffnen, wenn man davorsteht; drinnen wählt man die Etage.
## Etage 43 steht 60 m weiter südlich. Beim Fahren schließt die Tür, man wird im selben Abstand zur Kabine versetzt, die Tür geht auf.

const WEG := 60.0
const FAHRT := 2.3

signal gefahren(etage: int)

var schirme: Array[Schirm] = []
var _haupt: Node3D
var _offen: Array[bool] = [false, false, false, false]
var _faehrt := -1
var _seit := 0.0


func _init(h: Node3D) -> void:
	_haupt = h


func _ready() -> void:
	for i in 4:
		var s := Schirm.new(Vector2i(300, 430), Vector2(0.15, 0.215))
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


static func _kabine(i: int) -> Vector3:
	return Vector3(10.15, 0, (0.72 if i % 2 == 0 else -0.72) + (WEG if i > 1 else 0.0))


func _tafel(s: Schirm, i: int) -> void:
	var p := PanelContainer.new()
	p.theme = UI.thema()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", UI.box(Color(0.07, 0.072, 0.08), 0, 20))
	s.ansicht.add_child(p)
	var v := UI.spalte(14)
	p.add_child(v)
	var hier := 42 if i < 2 else 43
	for e: Array in [[43, "Statistik\nMeditation\nGaming"], [42, "Büro"]]:
		var b := UI.knopf("%d  %s" % [e[0], (e[1] as String).replace("\n", " · ")], func() -> void:
			if e[0] != hier:
				fahren(i), e[0] == hier, 26)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 176)
		v.add_child(b)
	s.zeichnen()


func fahren(i: int) -> void:
	if _faehrt >= 0:
		return
	_faehrt = i
	var ziel := (i + 2) % 4
	_tuer(i, false)
	await get_tree().create_timer(1.0).timeout
	Klang.spiele("fahrstuhl", _kabine(i) + Vector3(0, 2.0, 0), 0.8)
	await get_tree().create_timer(FAHRT).timeout
	var sp: Spieler = _haupt.spieler
	var d := WEG if ziel > i else -WEG
	sp.verschieben(Vector3(0, 0, d))
	_haupt.lebendig.versetzt()
	gefahren.emit(43 if ziel > 1 else 42)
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
	for i in 4:
		var m := _kabine(i)
		schirme[i].visible = k.distance_to(m) < 4.0
		_tuer(i, Vector2(k.x - 9.7, k.z - m.z).length() < (1.55 if _offen[i] else 1.25))
