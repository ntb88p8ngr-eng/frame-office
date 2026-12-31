class_name ChatAnsicht
extends VBoxContainer
## Gesprächsansicht mit Blasen und Eingabe. Für die Claude-App und die Agents.

signal abgeschickt(text: String)
signal gestoppt

var platzhalter := "Nachricht"
var schrift := 28
var _rolle: ScrollContainer
var _liste: VBoxContainer
var _feld: LineEdit
var _senden: Button
var _mikro: Button
var _live: RichTextLabel
var _live_text := ""
var _live_faellig := false
var _denkt: Label
var _laeuft := false
var _eingabe: Control
var _panne: HBoxContainer                ## warum das Sprechen keinen Text ergab
var _panne_text: Label
var _nochmal: Button


func _init(platzhalter_ := "Nachricht", schrift_ := 28) -> void:
	platzhalter = platzhalter_
	schrift = schrift_
	add_theme_constant_override("separation", 18)
	size_flags_vertical = SIZE_EXPAND_FILL
	size_flags_horizontal = SIZE_EXPAND_FILL


func _ready() -> void:
	_liste = UI.spalte(14)
	_rolle = UI.rolle(_liste)
	add_child(_rolle)
	_denkt = UI.text("", schrift - 4, 480, UI.LEISE)
	_denkt.visible = false
	add_child(_denkt)
	_panne = UI.zeile(14)
	_panne.visible = false
	add_child(_panne)
	_panne_text = UI.text("", schrift - 4, 480, UI.ROT.lightened(0.25))
	_panne_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panne_text.size_flags_horizontal = SIZE_EXPAND_FILL
	_panne.add_child(_panne_text)
	_nochmal = UI.knopf("Nochmal versuchen", func() -> void: Sprache.nochmal(self, _gehoert), false, schrift - 4)
	_panne.add_child(_nochmal)
	var z := UI.zeile(14)
	_eingabe = z
	add_child(z)
	_feld = LineEdit.new()
	_feld.placeholder_text = platzhalter
	_feld.size_flags_horizontal = SIZE_EXPAND_FILL
	_feld.add_theme_font_size_override("font_size", schrift + 1)
	_feld.keep_editing_on_text_submit = true
	_feld.text_submitted.connect(func(_t: String) -> void: _abschicken())
	z.add_child(_feld)
	_mikro = UI.symbol("mikro", _sprechen, schrift * 2 + 16)
	z.add_child(_mikro)
	_senden = UI.symbol("senden", func() -> void:
		if _laeuft:
			gestoppt.emit()
		else:
			_abschicken(), schrift * 2 + 16, UI.AKZENT)
	z.add_child(_senden)
	Sprache.zustand.connect(_sprachzustand)
	_sprachzustand("")


func _sprechen() -> void:
	Sprache.umschalten(self, _gehoert)


func _gehoert(t: String) -> void:
	if t:
		_feld.text = (_feld.text + " " + t).strip_edges()
		_abschicken()
		return
	_panne_text.text = Sprache.hoerfehler if Sprache.hoerfehler else "Ich habe nichts verstanden."
	_nochmal.visible = Sprache.hat_aufnahme(self)
	_panne.visible = true


func _sprachzustand(_z: String) -> void:
	if not is_instance_valid(_mikro):
		return
	_mikro.visible = Sprache.hoert()
	var meins: bool = Sprache.besitzer == self
	_mikro.modulate = Color(1, 0.45, 0.4) if meins and Sprache.nimmt_auf() else Color.WHITE
	if Sprache.text_zustand():                 # eine neue Aufnahme, egal wo, ersetzt die alte
		_panne.visible = false
	if meins and Sprache.text_zustand():
		_denkt.text = Sprache.text_zustand()
		_denkt.visible = true
	elif not _laeuft:
		_denkt.visible = false


func _abschicken() -> void:
	if _laeuft:                            # Eingabetaste oder Sprache: der Text wartet, nur der Knopf hält an
		return
	var t := _feld.text.strip_edges()
	if t.is_empty():
		return
	_feld.clear()
	_panne.visible = false
	Sprache.vergessen(self)
	abgeschickt.emit(t)


## Ohne Eingabe ist es nur zum Lesen
func eingabe(an: bool) -> void:
	_eingabe.visible = an


func leeren() -> void:
	UI.leeren(_liste)
	_live = null
	_live_text = ""


func laeuft(an: bool, meldung := "Denkt nach …") -> void:
	_laeuft = an
	_senden.icon = load("res://icons/z_%s.svg" % ("stopp" if an else "senden"))
	_denkt.text = meldung
	_denkt.visible = an


func zustand(t: String) -> void:
	if _laeuft:
		_denkt.text = t


## art: "ich", "ki", "schritt", "fehler"
func blase(art: String, text: String) -> RichTextLabel:
	_live = null
	_live_text = ""
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = false
	r.mouse_filter = MOUSE_FILTER_PASS
	r.add_theme_font_override("normal_font", UI.schrift(450))
	r.add_theme_font_override("bold_font", UI.schrift(700))
	r.add_theme_font_size_override("normal_font_size", schrift if art in ["ich", "ki"] else schrift - 5)
	r.add_theme_font_size_override("bold_font_size", schrift)
	r.add_theme_constant_override("line_separation", 5)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	r.text = _bb(text)
	if art == "schritt" or art == "fehler":
		r.add_theme_color_override("default_color", UI.LEISE if art == "schritt" else UI.ROT.lightened(0.25))
		_liste.add_child(r)
	else:
		var z := UI.zeile(0)
		var luft := Control.new()
		luft.size_flags_horizontal = SIZE_EXPAND_FILL
		luft.size_flags_stretch_ratio = 0.22
		var k := UI.karte(int(schrift * 0.8), Color(UI.AKZENT, 0.92) if art == "ich" else UI.KARTE_HELL, 28)
		k.size_flags_horizontal = SIZE_EXPAND_FILL
		k.mouse_filter = MOUSE_FILTER_PASS
		k.add_child(r)
		if art == "ich":
			r.add_theme_color_override("default_color", Color(0.10, 0.045, 0.0))
			z.add_child(luft)
			z.add_child(k)
		else:
			z.add_child(k)
			z.add_child(luft)
		_liste.add_child(z)
	_nach_unten()
	return r


## Laufende Antwort: Text kommt stückweise. Neu gesetzt wird höchstens zehnmal je Sekunde.
func stueck(t: String) -> void:
	if _live == null:
		_live = blase("ki", "")
	_live_text += t
	_live_faellig = true
	if not has_meta("takt"):
		var u := Timer.new()
		u.wait_time = 0.1
		u.autostart = true
		u.timeout.connect(_auffrischen)
		add_child(u)
		set_meta("takt", u)


func _auffrischen() -> void:
	if _live_faellig and is_instance_valid(_live):
		_live_faellig = false
		_live.text = _bb(_live_text)
		_nach_unten()


func abschliessen() -> void:
	_auffrischen()
	_live = null
	_live_text = ""


func _nach_unten() -> void:
	var b := _rolle.get_v_scroll_bar()
	if b.value > b.max_value - b.page - 260 or _live == null:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(_rolle):
			_rolle.scroll_vertical = int(b.max_value)


## Einfaches Markdown nach BBCode
static func _bb(t: String) -> String:
	var aus := PackedStringArray()
	var code := false
	for z in t.replace("[", "[lb]").split("\n"):
		if z.strip_edges().begins_with("```"):
			code = not code
			aus.append("[color=#ffb98a]" if code else "[/color]")
			continue
		if not code:
			var s := z.strip_edges()
			if s.begins_with("#"):
				z = "[b]%s[/b]" % s.lstrip("# ")
			elif s.begins_with("- ") or s.begins_with("* "):
				z = "•  " + s.substr(2)
			z = _paare(z, "**", "[b]", "[/b]")
			z = _paare(z, "`", "[color=#ffb98a]", "[/color]")
		aus.append(z)
	if code:
		aus.append("[/color]")
	return "\n".join(aus)


static func _paare(z: String, zeichen: String, auf: String, zu: String) -> String:
	var t := z.split(zeichen)
	if t.size() < 3:
		return z
	var aus := t[0]
	for i in range(1, t.size()):
		var offen := i % 2 == 1
		if offen and i == t.size() - 1:
			aus += zeichen + t[i]
		else:
			aus += (auf if offen else zu) + t[i]
	return aus
