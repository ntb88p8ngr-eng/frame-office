extends AppBasis
## Kino: alle Filme aus dem Animationsstudio und eigene Videos. Hier ansehen, auf die Leinwand bringen oder dem Büro sagen, was anders werden soll.

const ZIELE := [["programm", "Programm"]]
const YOUTUBE := preload("res://skripte/apps/youtube.gd")
const DIENSTE := [["ard", "ARD Mediathek"], ["netflix", "Netflix"], ["youtube", "YouTube"]]

var _uebersicht: Control
var _einzeln: Control
var _bild: TextureRect
var _angaben: VBoxContainer
var _film: FilmFlaeche
var _e := {}
var _feld: LineEdit


func bauen() -> void:
	rate = 3.0
	_uebersicht = Control.new()
	_uebersicht.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_uebersicht)
	var v := rahmen("Kino", [handyknopf(), UI.knopf("Neuer Film", func() -> void: ZielEingabe.oeffnen(self, 1200, 31, Callable(), "film"), true, 27)])
	var r := v.get_parent()
	remove_child(r)
	_uebersicht.add_child(r)
	v.add_child(_dienste())
	var p := Kinoprogramm.new(3, 29)
	p.gewaehlt.connect(_oeffnen)
	v.add_child(p)
	v.add_child(_satz("Eigene Videos schickst du vom Handy oder legst sie in den Ordner FrameOffice/Filme (MP4, WebM, OGV)."))
	_einzeln = Control.new()
	_einzeln.set_anchors_preset(PRESET_FULL_RECT)
	_einzeln.visible = false
	add_child(_einzeln)
	_film = FilmFlaeche.new()
	_film.visible = false
	_film.hinaus.connect(func() -> void:
		Kino.film.pause()
		_film.visible = false)
	add_child(_film)
	Kino.bild_da.connect(func(pfad: String) -> void:
		if _e and _e.pfad == pfad and is_instance_valid(_bild):
			_bild.texture = Kino.bild(_e))


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String and ziel and ziel != "programm":
		var e := Kino.eintrag(ziel)
		if e:
			_oeffnen(e)
			return
	if ziel is String and ziel == "programm":
		_zur_uebersicht()


func verborgen() -> void:
	if _film.visible:
		Kino.film.pause()
		_film.visible = false


## Mediatheken und Streaming: ein Druck öffnet sie gleich hier im Chef-OS.
func _dienste() -> HBoxContainer:
	var z := UI.zeile(20)
	for d: Array in DIENSTE:
		var b := UI.knopf(d[1], _dienst.bind(d[0]), false, 30)
		b.name = "Dienst_" + d[0]
		b.icon = load("res://icons/youtube.svg") if d[0] == "youtube" else Programme.bild(Obstladen.symbol(Obstladen.finden(d[0])))
		b.add_theme_constant_override("icon_max_width", 56)
		b.add_theme_constant_override("h_separation", 16)
		b.custom_minimum_size.y = 92
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		z.add_child(b)
	return z


## Eintrag für os.programm(). Leer, wenn es hier nichts zu starten gibt.
static func dienst(id: String) -> Dictionary:
	if id == "youtube":
		return YOUTUBE.eintrag() if Programme.liste().any(func(p: Dictionary) -> bool: return YOUTUBE.ID in String(p.befehl)) else {}
	var e := Obstladen.finden(id)
	return Obstladen.starter(e) if e else {}


func _dienst(id: String) -> void:
	var p := dienst(id)
	if p:
		os.programm(p, false)
	elif id == "youtube":
		os.oeffnen("youtube")                 # dort lässt sich VacuumTube installieren
	else:
		os.oeffnen("fruitbasket")


func _zur_uebersicht() -> void:
	_e = {}
	_einzeln.visible = false
	_uebersicht.visible = true


func _oeffnen(e: Dictionary) -> void:
	_e = e
	_uebersicht.visible = false
	_einzeln.visible = true
	UI.leeren(_einzeln)
	var r := MarginContainer.new()
	r.set_anchors_preset(PRESET_FULL_RECT)
	for s: Array in [["left", 72], ["right", 72], ["top", 84], ["bottom", 56]]:
		r.add_theme_constant_override("margin_" + s[0], s[1])
	_einzeln.add_child(r)
	var h := UI.zeile(44)
	r.add_child(h)
	var links := UI.spalte(22)
	links.size_flags_horizontal = SIZE_EXPAND_FILL
	links.size_flags_stretch_ratio = 1.6
	h.add_child(links)
	var k := UI.karte(10, Color(0, 0, 0, 0.55), 26)
	k.size_flags_vertical = SIZE_EXPAND_FILL
	links.add_child(k)
	_bild = UI.bildflaeche(Kino.bild(e))
	_bild.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	k.add_child(_bild)
	var z := UI.zeile(16)
	links.add_child(z)
	z.add_child(UI.knopf("Im Kino ansehen", func() -> void: Kino.im_saal(e), true, 33))
	z.add_child(UI.knopf("Hier ansehen", func() -> void:
		_film.visible = true
		Kino.zeigen(e), false, 33))
	var rechts := UI.spalte(18)
	rechts.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(UI.rolle(rechts))
	var b := UI.knopf("Alle Filme", _zur_uebersicht, false, 26)
	b.size_flags_horizontal = SIZE_SHRINK_END
	rechts.add_child(b)
	var t := UI.text(e.titel, 48, 760)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rechts.add_child(t)
	_angaben = UI.spalte(6)
	rechts.add_child(_angaben)
	_angaben.add_child(_satz("  ·  ".join([Kino.standname(e), String(e.projektname), String(e.wer)].filter(func(x: String) -> bool: return x != ""))))
	var i := await Film.angaben(e.pfad)
	if _e != e or not is_instance_valid(_angaben):
		return
	_angaben.add_child(_satz("%s Minuten  ·  %d x %d  ·  %s  ·  %.1f MB" % [UI.zeit(i.dauer), i.mass.x, i.mass.y, "mit Ton" if i.ton else "ohne Ton", e.gross / 1e6] if i else "Diese Datei lässt sich nicht abspielen."))
	if String(e.projekt).is_empty():
		return
	var kr := UI.karte(26)
	var v := UI.spalte(14)
	kr.add_child(v)
	rechts.add_child(kr)
	v.add_child(UI.text("Rückmeldung ans Büro", 31, 680))
	_feld = LineEdit.new()
	_feld.placeholder_text = "Was soll anders werden?"
	v.add_child(_feld)
	var antwort := _satz("Hältst du den Film an, geht die Stelle mit.")
	var feld := _feld
	var los := func() -> void:
		if Kino.gewaehlt.get("pfad", "") != e.pfad:
			Kino.gewaehlt = e
		var f := Kino.zurueckmelden(feld.text)
		antwort.text = f if f else "Ist bei der Büroleitung."
		if not f:
			feld.text = ""
	_feld.text_submitted.connect(func(_t: String) -> void: los.call())
	var s := UI.knopf("Senden" if Team.ziel_stand == "laeuft" else "Als Ziel senden", los, true, 27)
	s.size_flags_horizontal = SIZE_SHRINK_END
	v.add_child(s)
	v.add_child(antwort)


func _satz(t: String) -> Label:
	var l := UI.text(t, 26, 440, UI.LEISE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 300
	return l
