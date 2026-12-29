class_name Dashboard
extends MitTastatur
## Wandschirm eines Raums, 1920x1080: frei belegbares Raster aus Widgets. Wird je Raum gespeichert.

const SPALTEN := 12
const ZEILEN := 6
const RAND := 26.0
const KOPF := 78.0
const ABSTAND := 16.0
const NAMEN := {"team_west": "Team West", "team_ost": "Team Ost", "leiter": "Büroleitung", "gym": "Fitnessraum", "archiv": "Archiv", "treff": "Treffpunkt", "kantine": "Kantine", "wc": "WC", "chef": "Chefbüro", "atelier": "Animationsstudio"}
const VORGABE := {
	"team": [["bilder", 0, 0, 7, 4], ["aufgaben", 7, 0, 5, 3], ["fragen", 7, 3, 5, 3], ["verlauf", 0, 4, 5, 2], ["kosten", 5, 4, 2, 2]],
	"leiter": [["ziel", 0, 0, 6, 3], ["team", 6, 0, 6, 4], ["fragen", 0, 3, 6, 3], ["kosten", 6, 4, 2, 2], ["verlauf", 8, 4, 4, 2]],
	"gym": [["uhr", 0, 0, 4, 3], ["wetter", 4, 0, 4, 3], ["ziel", 8, 0, 4, 3], ["bilder", 0, 3, 6, 3], ["aufgaben", 6, 3, 6, 3]],
	"archiv": [["bilder", 0, 0, 8, 4], ["ziel", 8, 0, 4, 4], ["verlauf", 0, 4, 8, 2], ["kosten", 8, 4, 4, 2]],
	"treff": [["bilder", 0, 0, 8, 4], ["uhr", 8, 0, 4, 1], ["wetter", 8, 1, 4, 2], ["fragen", 8, 3, 4, 3], ["verlauf", 0, 4, 8, 2]],
	"kantine": [["bilder", 0, 0, 7, 3], ["fragen", 0, 3, 7, 3], ["uhr", 7, 0, 5, 2], ["wetter", 7, 2, 5, 2], ["aufgaben", 7, 4, 5, 2]],
	"wc": [["uhr", 0, 0, 6, 3], ["wetter", 6, 0, 6, 3], ["fragen", 0, 3, 6, 3], ["ziel", 6, 3, 6, 3]],
	"chef": [["ziel", 0, 0, 6, 3], ["fragen", 6, 0, 6, 3], ["bilder", 0, 3, 5, 3], ["team", 5, 3, 5, 3], ["kosten", 10, 3, 2, 3]],
}

var raum := "chef"
var plan: Array = []               ## {"art", "x", "y", "b", "h"}
var anpassen := false
var _raster: Control
var _decke: Control
var _kopf: HBoxContainer
var _leiste: PanelContainer
var _widgets: Array[TafelWidget] = []
var _wahl := -1
var _griff := Vector2(-1, -1)
var _faellig: Timer


func _init(raum_ := "chef") -> void:
	raum = raum_


func aufbauen() -> void:
	_kopf = UI.zeile(14)
	_kopf.position = Vector2(RAND + 8, 14)
	_kopf.size = Vector2(1920 - 2 * RAND - 16, 54)
	flaeche.add_child(_kopf)
	_raster = Control.new()
	_raster.position = Vector2(RAND, KOPF)
	_raster.size = Vector2(1920 - 2 * RAND, 1080 - KOPF - RAND)
	_raster.mouse_filter = MOUSE_FILTER_IGNORE
	flaeche.add_child(_raster)
	_faellig = Timer.new()
	_faellig.one_shot = true
	_faellig.wait_time = 0.8
	_faellig.timeout.connect(_auffrischen)
	add_child(_faellig)
	var bald := func(_a: Variant = null, _b: Variant = null) -> void:
		if _faellig.is_stopped():
			_faellig.start()
	for s in [Team.eingestellt, Team.entlassen, Team.geaendert, Team.frage_gestellt, Team.frage_beantwortet]:
		s.connect(bald)
	Team.ziel_geaendert.connect(bald)
	Team.projekt_geaendert.connect(bald)
	Team.bild_neu.connect(func(_m: Mitarbeiter, p: String) -> void:
		for w in _widgets:
			if w.art == "bilder":
				w.springe_zu(p)
		zeichnen.emit())
	Einst.geaendert.connect(func(n: String) -> void:
		if n == "tafeln" and not anpassen:
			_laden()
		elif n == "wetter_ort":
			bald.call())
	_kopfzeile()
	_laden()


static func vorgabe(r: String) -> Array:
	var l: Array = VORGABE.get("team" if r in Mitarbeiter.TEAMRAEUME else r, VORGABE.chef)
	return l.map(func(w: Array) -> Dictionary: return {"art": w[0], "x": w[1], "y": w[2], "b": w[3], "h": w[4]})


func _laden() -> void:
	var g: Variant = (Einst.hole("tafeln") as Dictionary).get(raum)
	plan = []
	for w: Variant in g if g is Array else vorgabe(raum):
		if w is Dictionary and TafelWidget.ARTEN.has(w.get("art", "")) and _frei(Rect2i(int(w.x), int(w.y), int(w.b), int(w.h)), -1):
			plan.append({"art": w.art, "x": int(w.x), "y": int(w.y), "b": int(w.b), "h": int(w.h)})
	_bauen()


func _sichern() -> void:
	var t: Dictionary = (Einst.hole("tafeln") as Dictionary).duplicate()
	t[raum] = plan.duplicate(true)
	Einst.setze("tafeln", t)


func _feld() -> Vector2:
	return Vector2((_raster.size.x + ABSTAND) / SPALTEN, (_raster.size.y + ABSTAND) / ZEILEN)


func _flaeche(w: Dictionary) -> Rect2:
	var f := _feld()
	return Rect2(w.x * f.x, w.y * f.y, w.b * f.x - ABSTAND, w.h * f.y - ABSTAND)


func _bauen() -> void:
	UI.leeren(_raster)
	_widgets.clear()
	for w: Dictionary in plan:
		var t := TafelWidget.new(w.art, raum)
		var r := _flaeche(w)
		t.position = r.position
		t.custom_minimum_size = r.size
		t.size = r.size
		_raster.add_child(t)
		_widgets.append(t)
	if plan.is_empty() and not anpassen:
		var l := UI.text("Diese Tafel ist leer. Tippe auf Anpassen.", 34, 500, UI.LEISE)
		l.set_anchors_and_offsets_preset(PRESET_CENTER)
		_raster.add_child(l)
	if anpassen:
		_decke = Control.new()
		_decke.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_decke.draw.connect(_malen)
		_decke.gui_input.connect(_anfassen)
		_raster.add_child(_decke)
	bewegt()


func _auffrischen() -> void:
	for w in _widgets:
		if is_instance_valid(w):
			w.auffrischen()
	zeichnen.emit()


func _kopfzeile() -> void:
	UI.leeren(_kopf)
	_kopf.add_child(UI.text(NAMEN.get(raum, raum), 34, 700))
	var u := UI.text("", 27, 480, UI.LEISE)
	u.size_flags_horizontal = SIZE_EXPAND_FILL
	_kopf.add_child(u)
	if not anpassen:
		_kopf.add_child(UI.knopf("Anpassen", func() -> void: bearbeiten(true), false, 24))
		return
	u.text = "Feld antippen, dann an eine freie Stelle tippen oder ziehen."
	_kopf.add_child(UI.knopf("Hinzufügen", _hinzu, false, 24))
	_kopf.add_child(UI.knopf("Zurücksetzen", func() -> void:
		plan = vorgabe(raum)
		_wahl = -1
		_geaendert(), false, 24))
	_kopf.add_child(UI.knopf("Fertig", func() -> void: bearbeiten(false), true, 24))


func bearbeiten(an: bool) -> void:
	anpassen = an
	_wahl = -1
	_kopfzeile()
	_werkzeuge()
	_bauen()


func _geaendert() -> void:
	_sichern()
	_werkzeuge()
	_bauen()


# ------------------------------------------------------------------ Anpassen
func _frei(r: Rect2i, ausser: int) -> bool:
	if r.position.x < 0 or r.position.y < 0 or r.end.x > SPALTEN or r.end.y > ZEILEN or r.size.x < 1 or r.size.y < 1:
		return false
	for i in plan.size():
		if i != ausser and Rect2i(plan[i].x, plan[i].y, plan[i].b, plan[i].h).intersects(r):
			return false
	return true


## Verschiebt oder ändert ein Feld, wenn dort Platz ist. Passt es genau, tauschen zwei Felder.
func setzen(i: int, r: Rect2i) -> bool:
	var w: Dictionary = plan[i]
	var kleinste: Vector2i = TafelWidget.ARTEN[w.art].min
	if r.size.x < kleinste.x or r.size.y < kleinste.y:
		return false
	if not _frei(r, i):
		var alt := Rect2i(w.x, w.y, w.b, w.h)
		if r.size != alt.size:
			return false
		for k in plan.size():
			var o := Rect2i(plan[k].x, plan[k].y, plan[k].b, plan[k].h)
			if k != i and o.has_point(r.position) and o.size == r.size:
				_setze(k, alt)
				_setze(i, o)
				_geaendert()
				return true
		return false
	_setze(i, r)
	_geaendert()
	return true


func _setze(i: int, r: Rect2i) -> void:
	plan[i].x = r.position.x
	plan[i].y = r.position.y
	plan[i].b = r.size.x
	plan[i].h = r.size.y


func hinzufuegen(art: String) -> bool:
	var a: Dictionary = TafelWidget.ARTEN[art]
	for g: Vector2i in [Vector2i(a.b, a.h), a.min]:
		for y in ZEILEN:
			for x in SPALTEN:
				if _frei(Rect2i(Vector2i(x, y), g), -1):
					plan.append({"art": art, "x": x, "y": y, "b": g.x, "h": g.y})
					_wahl = plan.size() - 1
					_geaendert()
					return true
	return false


func entfernen(i: int) -> void:
	plan.remove_at(i)
	_wahl = -1
	_geaendert()


func _hinzu() -> void:
	var v := TeamUI.fenster(flaeche, 860)
	v.add_child(UI.text("Was soll auf die Tafel?", 38, 700))
	var meldung := TeamUI.absatz("", 26, 520, UI.ROT.lightened(0.25))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	for art: String in TafelWidget.ARTEN:
		var b := UI.knopf(TafelWidget.ARTEN[art].name, func() -> void:
			if hinzufuegen(art):
				v.get_meta("fenster").queue_free()
			else:
				meldung.text = "Dafür ist kein Platz. Mach erst ein anderes Feld kleiner oder nimm eins weg.", false, 28)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(b)
	v.add_child(g)
	v.add_child(meldung)
	bewegt()


func _werkzeuge() -> void:
	if _leiste:
		_leiste.queue_free()
		_leiste = null
	if not anpassen or _wahl < 0 or _wahl >= plan.size():
		return
	var w: Dictionary = plan[_wahl]
	_leiste = PanelContainer.new()
	_leiste.add_theme_stylebox_override("panel", UI.box(Color(0.10, 0.11, 0.145, 0.98), 30, 16, Color(1, 1, 1, 0.16)))
	flaeche.add_child(_leiste)
	var z := UI.zeile(10)
	_leiste.add_child(z)
	z.add_child(UI.text(TafelWidget.ARTEN[w.art].name + "  ", 25, 640))
	var r := Rect2i(w.x, w.y, w.b, w.h)
	for k: Array in [["◀", Rect2i(r.position + Vector2i(-1, 0), r.size)], ["▲", Rect2i(r.position + Vector2i(0, -1), r.size)], ["▼", Rect2i(r.position + Vector2i(0, 1), r.size)], ["▶", Rect2i(r.position + Vector2i(1, 0), r.size)],
			["Breiter", Rect2i(r.position, r.size + Vector2i(1, 0))], ["Schmaler", Rect2i(r.position, r.size - Vector2i(1, 0))], ["Höher", Rect2i(r.position, r.size + Vector2i(0, 1))], ["Flacher", Rect2i(r.position, r.size - Vector2i(0, 1))]]:
		var b := UI.knopf(k[0], func() -> void: setzen(_wahl, k[1]), false, 24)
		var kleinste: Vector2i = TafelWidget.ARTEN[w.art].min
		b.disabled = not _frei(k[1], _wahl) or k[1].size.x < kleinste.x or k[1].size.y < kleinste.y
		z.add_child(b)
	z.add_child(UI.knopf("Entfernen", func() -> void: entfernen(_wahl), false, 24))
	# Leiste unten, außer das Feld liegt dort
	_leiste.reset_size()
	var unten := _flaeche(w).get_center().y < _raster.size.y * 0.55
	_leiste.position = Vector2((1920 - _leiste.get_combined_minimum_size().x) / 2, 1080 - 112 if unten else KOPF + 14)


func _malen() -> void:
	var f := _feld()
	for x in SPALTEN:
		for y in ZEILEN:
			_decke.draw_style_box(UI.box(Color(1, 1, 1, 0.0), 14, 0, Color(1, 1, 1, 0.09)), Rect2(x * f.x, y * f.y, f.x - ABSTAND, f.y - ABSTAND))
	for i in plan.size():
		_decke.draw_style_box(UI.box(Color(UI.AKZENT, 0.10 if i == _wahl else 0.0), 30, 0, Color(UI.AKZENT, 1.0) if i == _wahl else Color(1, 1, 1, 0.35)), _flaeche(plan[i]))


func _anfassen(e: InputEvent) -> void:
	if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT:
		return
	var f := _feld()
	var zelle := Vector2i((e.position / f).floor()).clamp(Vector2i.ZERO, Vector2i(SPALTEN - 1, ZEILEN - 1))
	var unter := -1
	for i in plan.size():
		if Rect2i(plan[i].x, plan[i].y, plan[i].b, plan[i].h).has_point(zelle):
			unter = i
	if e.pressed:
		_griff = e.position
		if unter >= 0:
			_wahl = unter
			_werkzeuge()
			_decke.queue_redraw()
			bewegt()
		elif _wahl >= 0:             # freie Stelle: gewähltes Feld dorthin
			var w: Dictionary = plan[_wahl]
			for v: Vector2i in [Vector2i.ZERO, Vector2i(w.b - 1, 0), Vector2i(0, w.h - 1), Vector2i(w.b - 1, w.h - 1)]:
				if setzen(_wahl, Rect2i(zelle - v, Vector2i(w.b, w.h))):
					break
			_griff = Vector2(-1, -1)
	elif _griff.x >= 0 and _wahl >= 0:
		var weg := Vector2i(((e.position - _griff) / f).round())
		_griff = Vector2(-1, -1)
		if weg != Vector2i.ZERO:
			var w: Dictionary = plan[_wahl]
			var ziel := (Vector2i(w.x, w.y) + weg).clamp(Vector2i.ZERO, Vector2i(SPALTEN - w.b, ZEILEN - w.h))
			setzen(_wahl, Rect2i(ziel, Vector2i(w.b, w.h)))
