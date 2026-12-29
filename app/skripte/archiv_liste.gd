class_name ArchivListe
extends HBoxContainer
## Alle Projekte mit Bildern, Dateien und Ergebnis. Für den Archiv-PC und die Überwachung.

signal vorfuehren(projekt_id: String)
signal erklaeren(projekt_id: String)

var gewaehlt := {}
var _s: int
var _wo: Control
var _liste: VBoxContainer
var _rechts: VBoxContainer
var _alt := ""


## wo: Fläche für große Ansichten
func _init(schrift: int, wo: Control) -> void:
	_s = schrift
	_wo = wo
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", int(schrift * 0.9))


func _ready() -> void:
	_liste = UI.spalte(8)
	var r := UI.rolle(_liste)
	r.size_flags_horizontal = SIZE_FILL
	r.custom_minimum_size.x = _s * 14.5
	add_child(r)
	_rechts = UI.spalte(int(_s * 0.6))
	var k := UI.karte(int(_s * 0.9), UI.KARTE, 28)
	k.size_flags_horizontal = SIZE_EXPAND_FILL
	k.add_child(_rechts)
	add_child(k)
	Team.projekt_geaendert.connect(auffrischen)
	Team.bild_neu.connect(func(_m: Mitarbeiter, _p: String) -> void: auffrischen())
	auffrischen()


func auffrischen() -> void:
	var l := Projekt.alle()
	if gewaehlt and not l.any(func(p: Dictionary) -> bool: return p.id == gewaehlt.id):
		gewaehlt = {}
	for p in l:
		if (gewaehlt.is_empty() or p.id == gewaehlt.id):
			gewaehlt = p
			break
	var s := JSON.stringify([l.map(func(p: Dictionary) -> Array: return [p.id, p.name, p.get("stand")]), gewaehlt, Projekt.bilder(gewaehlt).size() if gewaehlt else 0])
	if s == _alt:
		return
	_alt = s
	UI.leeren(_liste)
	for p in l:
		var b := UI.knopf(p.name, func() -> void:
			gewaehlt = p
			auffrischen(), false, _s)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.y = _s * 2.9
		if p.id == gewaehlt.id:
			var a := UI.box(Color(UI.AKZENT, 0.32), 20, 14)
			a.content_margin_left = 28
			b.add_theme_stylebox_override("normal", a)
		_liste.add_child(b)
	_detail()


func _detail() -> void:
	UI.leeren(_rechts)
	var p := gewaehlt
	if p.is_empty():
		var t := TeamUI.absatz("Noch keine Projekte. Sobald das Büro an etwas arbeitet, erscheint es hier.", _s + 2, 440, UI.LEISE)
		t.size_flags_vertical = SIZE_EXPAND_FILL
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_rechts.add_child(t)
		return
	var laeuft: bool = p.id == Team.projekt.get("id", "") and p.get("stand") != "fertig"
	var o := UI.zeile(14)
	o.add_child(TeamUI.einzeiler(p.name, _s + 10, 720))
	o.add_child(TeamUI.marke("Läuft" if laeuft else "Fertig" if p.get("stand") == "fertig" else "Ruht", TeamUI.ZUSTANDSFARBEN.arbeitet if laeuft else UI.GRUEN if p.get("stand") == "fertig" else Color(0.7, 0.72, 0.8), _s - 5))
	_rechts.add_child(o)
	var z := TeamUI.datum(int(p.get("beginn", 0)))
	if float(p.get("kosten", 0)) > 0:
		z += "  ·  " + TeamUI.geld(p.kosten)
	if int(p.get("tokens", 0)) > 0:
		z += "  ·  %s Tokens" % TeamUI.zahl(int(p.tokens))
	_rechts.add_child(TeamUI.einzeiler(z, _s - 3, 480, UI.LEISE))
	var in_ := UI.spalte(int(_s * 0.6))
	_rechts.add_child(UI.rolle(in_))
	if p.get("ziel", ""):
		in_.add_child(TeamUI.absatz(p.ziel, _s, 560, UI.TEXT, 3))
	if p.get("zusammenfassung", ""):
		in_.add_child(TeamUI.absatz(p.zusammenfassung, _s - 1, 440, Color(1, 1, 1, 0.82)))
	var b := Projekt.bilder(p)
	b.reverse()
	if b:
		var g := HFlowContainer.new()
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 12)
		in_.add_child(g)
		for pfad in b.slice(0, 18):
			var k := Button.new()
			k.focus_mode = FOCUS_NONE
			k.custom_minimum_size = Vector2(_s * 7.4, _s * 4.6)
			k.add_theme_stylebox_override("normal", UI.box(Color(0, 0, 0, 0.35), 16, 6))
			var bi := BildFeld.new(360)
			bi.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
			bi.zeige(pfad)
			k.add_child(bi)
			k.pressed.connect(func() -> void: _gross(pfad))
			g.add_child(k)
	var d := Projekt.dateien(p, 200)
	if d:
		in_.add_child(TeamUI.ueberschrift("Dateien (%d)" % d.size(), _s - 3))
		for f in d.slice(0, 60):
			var k := UI.knopf(String(f.rel), func() -> void: _datei(p, f.rel), false, _s - 4)
			k.alignment = HORIZONTAL_ALIGNMENT_LEFT
			k.clip_text = true
			in_.add_child(k)
	for m: Dictionary in p.get("leute", []):
		if m.get("ergebnis", ""):
			in_.add_child(TeamUI.ueberschrift("%s, %s" % [m.name, m.rolle], _s - 3))
			in_.add_child(TeamUI.absatz(String(m.ergebnis).left(900), _s - 3, 440, Color(1, 1, 1, 0.78)))
	var u := UI.zeile(12)
	_rechts.add_child(u)
	u.add_child(UI.knopf("Vorführen", func() -> void: vorfuehren.emit(p.id), true, _s - 1))
	u.add_child(UI.knopf("Erklären lassen", func() -> void: erklaeren.emit(p.id), false, _s - 1))
	if p.id != Team.projekt.get("id", ""):
		u.add_child(UI.knopf("Weiter daran arbeiten", func() -> void:
			Team.projekt_waehlen(p.id), false, _s - 1))


func _gross(pfad: String) -> void:
	var v := TeamUI.fenster(_wo, _wo.size.x * 0.86)
	var b := BildFeld.new(1600)
	b.custom_minimum_size = Vector2(0, _wo.size.y * 0.72)
	b.zeige(pfad)
	v.add_child(b)
	var z := UI.zeile(14)
	z.add_child(TeamUI.einzeiler(pfad.get_file(), _s - 3, 450, UI.LEISE))
	z.add_child(UI.knopf("Schließen", func() -> void: v.get_meta("fenster").queue_free(), true, _s))
	v.add_child(z)


func _datei(p: Dictionary, rel: String) -> void:
	var pfad := Projekt.sicher(Projekt.ordner(p, "dateien"), rel)
	if Film.ist_film(rel):
		Kino.im_saal(Kino.eintrag(pfad))
		return
	if Modell.ist_modell(rel):
		Galerie.vor_ort(Galerie.eintrag(pfad))
		return
	var v := TeamUI.fenster(_wo, _wo.size.x * 0.86)
	v.add_child(TeamUI.einzeiler(rel, _s + 2, 680))
	var t := RichTextLabel.new()
	t.custom_minimum_size.y = _wo.size.y * 0.64
	t.add_theme_font_size_override("normal_font_size", _s - 3)
	t.add_theme_constant_override("line_separation", 5)
	t.text = Projekt.lesen(p, rel).left(20000)
	v.add_child(t)
	v.add_child(UI.knopf("Schließen", func() -> void: v.get_meta("fenster").queue_free(), true, _s))
