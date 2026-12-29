class_name Modellwahl
extends HBoxContainer
## Alle 3D-Modelle zum Aussuchen, daneben das gewählte mit Angaben und Rückmeldung. Für die Tafel in der Galerie und die App Modelle.

const FARBEN := {"fertig": Color("34c759"), "zwischen": Color("ffb340"), "datei": Color(1, 1, 1, 0.45), "eigen": Color("5ac8fa"), "haus": Color("c58bff")}

var vor_ort := false                     ## Tafel in der Galerie: ein Tipp stellt das Modell gleich auf die Bühne
var wo: Control                          ## Fläche für Fenster darüber
var _e := {}
var _selbst := false                     ## hat der Chef ausgesucht? Sonst steht hier immer das Neueste
var _gitter: GridContainer
var _rechts: VBoxContainer
var _stand := ""
var _stand_rechts := ""


func _init(vor_ort_ := false, wo_: Control = null) -> void:
	vor_ort = vor_ort_
	wo = wo_


func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 40)
	_gitter = GridContainer.new()
	_gitter.columns = 3
	_gitter.add_theme_constant_override("h_separation", 22)
	_gitter.add_theme_constant_override("v_separation", 22)
	var r := UI.rolle(_gitter)
	r.size_flags_stretch_ratio = 1.55
	add_child(r)
	_rechts = UI.spalte(16)
	add_child(UI.rolle(_rechts))
	Galerie.geaendert.connect(func() -> void:
		if Schirm.zeigt(self):
			zeigen())
	Galerie.bild_da.connect(func(_p: String) -> void:
		if Schirm.zeigt(self):
			_stand = ""
			_stand_rechts = ""
			zeigen())
	visibility_changed.connect(func() -> void:
		if Schirm.zeigt(self):
			zeigen())
	if Galerie.haupt:
		Galerie.haupt.welt.sicht_geaendert.connect(func(_s: Dictionary) -> void:
			if Schirm.zeigt(self):
				zeigen())
	if Schirm.zeigt(self):
		zeigen()


func waehlen(e: Dictionary) -> void:
	_e = e
	_selbst = true
	if vor_ort:
		Galerie.zeigen(e)
	zeigen()


func zeigen() -> void:
	var l := Galerie.modelle().slice(0, 90)
	if vor_ort and Galerie.gewaehlt:
		_e = Galerie.gewaehlt
	elif not _selbst or not FileAccess.file_exists(String(_e.get("pfad", ""))):
		_e = l[0] if l else {}
	var s := JSON.stringify([l, _e.get("pfad", "")])
	if s != _stand:
		_stand = s
		UI.leeren(_gitter)
		for e in l:
			_gitter.add_child(_kachel(e))
	_rechts_zeigen()
	TeamUI.neu_zeichnen(self)
	var sch := get_viewport().get_parent() as Schirm
	if sch:
		sch.wecken(400)


func _kachel(e: Dictionary) -> Button:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 300
	var an: bool = e.pfad == _e.get("pfad", "")
	for z: Array in [["normal", 0.16 if an else 0.06], ["hover", 0.2], ["pressed", 0.26]]:
		b.add_theme_stylebox_override(z[0], UI.box(Color(1, 1, 1, z[1]), 26, 0, UI.AKZENT if an else Color(0, 0, 0, 0)))
	b.pressed.connect(func() -> void: waehlen(e))
	var v := UI.spalte(2)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(v)
	var i := UI.bildflaeche(Galerie.bild(e))
	i.size_flags_vertical = SIZE_EXPAND_FILL
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.add_child(i)
	var t := UI.text(e.titel, 27, 660)
	var z := UI.zeile(8)
	z.mouse_filter = MOUSE_FILTER_IGNORE
	var punkt := Control.new()
	punkt.custom_minimum_size = Vector2(14, 14)
	punkt.size_flags_vertical = SIZE_SHRINK_CENTER
	punkt.mouse_filter = MOUSE_FILTER_IGNORE
	punkt.draw.connect(func() -> void: punkt.draw_circle(Vector2(7, 7), 6, FARBEN.get(e.stand, Color.WHITE), true, -1, true))
	z.add_child(punkt)
	var u := UI.text(Galerie.standname(e) if e.projekt.is_empty() else String(e.projektname), 21, 440, UI.LEISE)
	z.add_child(UI.dehnen(u))
	for x: Label in [t, u]:
		x.clip_text = true
		x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		x.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(t)
	v.add_child(z)
	return b


func _rechts_zeigen() -> void:
	var g := Galerie
	var hier: bool = g.gewaehlt.get("pfad", "") == _e.get("pfad", "-")
	var s := JSON.stringify([_e, hier, g.laedt, g.meldung if hier else "", Team.ziel_stand])
	if s == _stand_rechts:
		return
	_stand_rechts = s
	UI.leeren(_rechts)
	if _e.is_empty():
		_rechts.add_child(UI.text("Noch keine 3D-Modelle", 40, 720))
		_rechts.add_child(_satz("Setz ein Ziel und wähle „3D-Modelle“. Eigene Dateien (GLB) kannst du in den Ordner FrameOffice/Modelle legen."))
		_rechts.add_child(_knopf_neu())
		return
	if not vor_ort:
		var k := UI.karte(8, Color(0, 0, 0, 0.4), 26)
		var i := UI.bildflaeche(g.bild(_e))
		i.custom_minimum_size.y = 330
		i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		k.add_child(i)
		_rechts.add_child(k)
	var t := UI.text(_e.titel, 46, 760)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rechts.add_child(t)
	_rechts.add_child(_satz("  ·  ".join([g.standname(_e), String(_e.projektname), String(_e.wer)].filter(func(x: String) -> bool: return x != ""))))
	var a := g.angaben(_e)
	if a.has("fehler"):
		_rechts.add_child(_satz(a.fehler, Color(1, 0.72, 0.55)))
	else:
		var zeilen := ["%s Dreiecke  ·  %s MB" % [Modell.zahl(a.dreiecke), ("%.1f" % (_e.gross / 1e6)).replace(".", ",")], "%d Materialien  ·  %d Texturen" % [a.stoffe, a.bilder]]
		if a.has("kasten"):
			zeilen.push_front(Modell.masse(a.kasten))
		_rechts.add_child(_satz("\n".join(zeilen)))
		if hier and g.meldung:
			_rechts.add_child(_satz(g.meldung, Color(1, 0.78, 0.5)))
		if not vor_ort:
			var b := UI.knopf("In der Galerie ansehen", func() -> void: g.vor_ort(_e), true, 31)
			b.size_flags_horizontal = SIZE_SHRINK_BEGIN
			_rechts.add_child(b)
	if String(_e.projekt).is_empty():
		_rechts.add_child(_knopf_neu())
		return
	_rechts.add_child(UI.trenner())
	_rechts.add_child(UI.text("Rückmeldung ans Büro", 30, 680))
	var antwort := _satz("")
	antwort.visible = false
	var eingabe: Array[TextEingabe] = []
	var e := _e
	eingabe.append(TextEingabe.new("Was soll anders werden? Zum Beispiel: Kopf etwas größer, Farben wärmer", 27, func(x: String) -> void:
		if not vor_ort:
			g.gewaehlt = e
		var f := g.zurueckmelden(x)
		antwort.text = f if f else "Ist bei der Büroleitung."
		antwort.visible = true
		if not f:
			eingabe[0].feld.text = "", "Senden" if Team.ziel_stand == "laeuft" else "Als Ziel senden", "", 150))
	_rechts.add_child(eingabe[0])
	_rechts.add_child(antwort)
	_rechts.add_child(UI.trenner())
	var film := UI.knopf("Daraus einen Film machen", func() -> void:
		Team.projekt_waehlen(e.projekt)
		ZielEingabe.oeffnen(wo if wo else self as Control, 1200, 31, Callable(), "film", true), false, 27)
	film.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_rechts.add_child(film)


func _knopf_neu() -> Button:
	var b := UI.knopf("Neue Modelle bauen lassen", func() -> void: ZielEingabe.oeffnen(wo if wo else self as Control, 1200, 31, Callable(), "modell"), true, 29)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	return b


func _satz(t: String, f := UI.LEISE) -> Label:
	var l := UI.text(t, 26, 440, f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 300
	return l
