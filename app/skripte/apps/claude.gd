extends AppBasis
## Chat mit Claude, über das eigene Abo (Claude Code auf der Brille) oder über denselben API-Key wie die Agents.
## Links alle früheren Gespräche, auch die mit ChefAI. Öffnet auf Wunsch auch claude.ai.
## Die App zeigt nur an. Das Gespräch selbst führt ClaudeSitzung, für alle Monitore gemeinsam.

const ABO_MODELLE := {"": "Standard deines Abos", "haiku": "Haiku, am schnellsten", "sonnet": "Sonnet", "opus": "Opus", "fable": "Fable"}

var _seite: Control
var _einrichten: Control
var _chat: ChatAnsicht
var _liste: VBoxContainer
var _modellknopf: Button
var _wahl: Control
var _wahlliste: VBoxContainer
var _s: ClaudeSitzung                    ## der gezeigte Chat, null beim Lesen eines Gesprächs mit ChefAI
var _g: KiGespraech:
	get: return _s.g if is_instance_valid(_s) else null
var _gelesen := ""                       ## Kennung des ChefAI-Gesprächs, das gerade zu lesen ist
var _chefai := false
var _reiter: Array[Button] = []
var _weiter: Button
var _oben: Control
var _weg_text: Label
var _zugriff: Button
var _erlauben: Button                    ## Schalter: Rückfragen ohne Nachfrage erlauben, gilt für alle Chats
var _frage: Control
var _frage_titel: Label
var _frage_text: Label
var _leer: Control


func bauen() -> void:
	add_to_group("claude_app")
	_seite = UI.zeile(0)
	_seite.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_seite)
	var links := PanelContainer.new()
	var s := UI.box(Color(1, 1, 1, 0.045), 0, 34)
	s.content_margin_top = 84
	s.content_margin_bottom = 60
	links.add_theme_stylebox_override("panel", s)
	links.custom_minimum_size.x = 480
	_seite.add_child(links)
	var v := UI.spalte(18)
	links.add_child(v)
	v.add_child(UI.text("Claude", 50, 720))
	v.add_child(UI.knopf("Neuer Chat", func() -> void:
		_neu()
		_chat._feld.grab_focus(), true, 28))
	var rz := UI.zeile(10)
	v.add_child(rz)
	for i in 2:
		var rb := UI.knopf(["Chats", "ChefAI"][i], func() -> void:
			_reiter_setzen(i == 1), false, 25)
		rb.size_flags_horizontal = SIZE_EXPAND_FILL
		_reiter.append(rb)
		rz.add_child(rb)
	_liste = UI.spalte(8)
	_liste.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(_liste)
	var ez := UI.zeile(14)
	var et := UI.text("Alles erlauben", 26, 560)
	et.size_flags_horizontal = SIZE_EXPAND_FILL
	et.size_flags_vertical = SIZE_SHRINK_CENTER
	ez.add_child(et)
	_erlauben = UI.schalter(Einst.hole("claude_alles_erlauben"), func(an: bool) -> void: Einst.setze("claude_alles_erlauben", an))
	ez.add_child(_erlauben)
	v.add_child(ez)
	Einst.geaendert.connect(_erlauben_zeigen)
	v.add_child(UI.knopf("claude.ai öffnen", _web, false, 26))
	var rand := MarginContainer.new()
	rand.size_flags_horizontal = SIZE_EXPAND_FILL
	for q: Array in [["left", 44], ["right", 56], ["top", 78], ["bottom", 62]]:
		rand.add_theme_constant_override("margin_" + q[0], q[1])
	_seite.add_child(rand)
	var r := UI.spalte(16)
	rand.add_child(r)
	_modellknopf = UI.knopf("", _waehlen, false, 26)
	_modellknopf.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var oben := UI.zeile(14)
	oben.add_child(_modellknopf)
	_zugriff = UI.knopf("", func() -> void:
		Einst.setze("claude_zugriff", not Einst.hole("claude_zugriff"))
		_stand(), false, 26)
	oben.add_child(_zugriff)
	_weg_text = UI.text("", 24, 450, UI.LEISE)
	_weg_text.size_flags_vertical = SIZE_SHRINK_CENTER
	oben.add_child(_weg_text)
	_oben = oben
	r.add_child(oben)
	_chat = ChatAnsicht.new("Frag Claude")
	_chat.abgeschickt.connect(_senden)
	_chat.gestoppt.connect(func() -> void:
		if _s:
			_s.stoppen())
	r.add_child(_chat)
	_weiter = UI.knopf("Mit ChefAI weiterführen", func() -> void:
		var h: Node = get_tree().current_scene.get("helfer")
		if h is Helfer:
			(h as Helfer).kopf.oeffnen(_gelesen)
			(h as Helfer).rufen(), true, 28)
	_weiter.visible = false
	r.add_child(_weiter)
	_wahl = _wahlfenster()
	add_child(_wahl)
	_frage = _fragefenster()
	add_child(_frage)
	_einrichten = _einrichtung()
	add_child(_einrichten)
	Ki.schluessel_geaendert.connect(func(a: String) -> void:
		if a == "anthropic":
			_stand())
	Abo.geaendert.connect(func() -> void:
		_stand())
	_auflisten()
	_neu()


func _einrichtung() -> Control:
	var c := ColorRect.new()
	c.color = UI.GRUND
	c.set_anchors_preset(PRESET_FULL_RECT)
	var m := CenterContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	c.add_child(m)
	var v := UI.spalte(22)
	v.custom_minimum_size.x = 1000
	m.add_child(v)
	var i := UI.bildflaeche(load("res://icons/claude.svg"))
	i.custom_minimum_size = Vector2(150, 150)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.add_child(i)
	var t := UI.text("Mit Claude sprechen", 50, 720)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var ab := UI.knopf("Mit meinem Claude-Abo", func() -> void: os.oeffnen("einstellungen", "zugaenge"), true, 32)
	ab.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(ab)
	var u := UI.text("Das Abo läuft über Claude Code auf der Brille. Oder hinterlege einen API-Key von Anthropic, er gilt auch für die Agents und bleibt auf diesem Gerät.", 28, 430, UI.LEISE)
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	u.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(u)
	var e := LineEdit.new()
	e.secret = true
	e.placeholder_text = "API-Key"
	v.add_child(e)
	var f := UI.text("", 26, 520, UI.ROT)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f.visible = false
	v.add_child(f)
	var nehmen := func(s: String) -> void:
		if s.strip_edges().is_empty():
			return
		f.visible = true
		f.text = "Prüfe den Key …"
		f.add_theme_color_override("font_color", UI.LEISE)
		Ki.setze_schluessel("anthropic", s)
		_einrichten.visible = true
		var fehler: String = await Ki.modelle_laden("anthropic")
		e.text = ""
		if fehler:
			Ki.setze_schluessel("anthropic", "")
			f.text = fehler
			f.add_theme_color_override("font_color", UI.ROT)
		else:
			f.visible = false
			_stand()
	e.text_submitted.connect(nehmen)
	var z := UI.zeile(18)
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	z.add_child(UI.knopf("Aus Zwischenablage", func() -> void: nehmen.call(await Zwischenablage.holen()), false, 30))
	z.add_child(UI.knopf("Sichern", func() -> void: nehmen.call(e.text), true, 30))
	z.add_child(UI.knopf("claude.ai öffnen", _web, false, 30))
	v.add_child(z)
	return c


func _wahlfenster() -> Control:
	var c := ColorRect.new()
	c.color = Color(0, 0, 0, 0.6)
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.visible = false
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			c.visible = false)
	var m := CenterContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	c.add_child(m)
	var k := UI.karte(32, Color(0.12, 0.13, 0.17), 36)
	k.custom_minimum_size = Vector2(760, 640)
	m.add_child(k)
	var v := UI.spalte(16)
	k.add_child(v)
	v.add_child(UI.text("Modell", 38, 700))
	_wahlliste = UI.spalte(8)
	v.add_child(UI.rolle(_wahlliste))
	return c


func gezeigt(ziel: Variant = null) -> void:
	if Abo.stand != "bereit":
		Abo.pruefen()
	if ziel is Dictionary and ziel.get("chat"):
		_reiter_setzen(false)
		_laden(ziel.chat)
	_stand()


func _stand() -> void:
	_einrichten.visible = not Ki.bereit("anthropic") and not Abo.an()
	_zugriff.text = "Zugriff auf die Brille: an" if Einst.hole("claude_zugriff") else "Zugriff auf die Brille: aus"
	_modell_zeigen()
	if Ki.bereit("anthropic") and not Ki.modelle.has("anthropic"):
		await Ki.modelle_laden("anthropic")
		_modell_zeigen()


## Auf allen Monitoren steht der Schalter gleich
func _erlauben_zeigen(name_: String) -> void:
	var an: bool = Einst.hole("claude_alles_erlauben")
	if name_ != "claude_alles_erlauben" or _erlauben.button_pressed == an:
		return
	_erlauben.set_pressed_no_signal(an)
	_erlauben.set_meta("x", 1.0 if an else 0.0)
	_erlauben.queue_redraw()


func _modell_zeigen() -> void:
	if not is_instance_valid(_s):
		return
	_s.bereiten()
	var abo := _g is KiAbo
	_weg_text.text = "Über dein Abo" if abo else "Über den API-Key"
	_modellknopf.text = (ABO_MODELLE.get(_g.modell, _g.modell) if abo else Ki.modellname("anthropic", _g.modell)) + "  ▾"


func _fragefenster() -> Control:
	var c := ColorRect.new()
	c.color = Color(0, 0, 0, 0.68)
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.visible = false
	var m := CenterContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	c.add_child(m)
	var k := UI.karte(40, Color(0.12, 0.13, 0.17), 40)
	k.custom_minimum_size.x = 1160
	m.add_child(k)
	var v := UI.spalte(20)
	k.add_child(v)
	v.add_child(UI.text("Claude möchte", 27, 560, UI.LEISE))
	_frage_titel = UI.text("", 38, 700)
	_frage_titel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_frage_titel)
	var b := UI.karte(24, Color(0, 0, 0, 0.4), 22)
	_frage_text = UI.text("", 26, 450, Color(1.0, 0.80, 0.62))
	_frage_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_frage_text.max_lines_visible = 14
	b.add_child(_frage_text)
	v.add_child(b)
	var z := UI.zeile(16)
	z.alignment = BoxContainer.ALIGNMENT_END
	z.add_child(UI.knopf("In diesem Chat immer", func() -> void: _s.entscheiden(true, true), false, 28))
	z.add_child(UI.knopf("Ablehnen", func() -> void: _s.entscheiden(false), false, 28))
	z.add_child(UI.knopf("Erlauben", func() -> void: _s.entscheiden(true), true, 28))
	v.add_child(z)
	return c


func _waehlen() -> void:
	if _s == null or _s.laeuft:              # mitten in der Antwort bleibt das Modell
		return
	UI.leeren(_wahlliste)
	var abo := _g is KiAbo
	var l: Array = ABO_MODELLE.keys().map(func(k: String) -> Dictionary: return {"id": k, "name": ABO_MODELLE[k]}) if abo else Ki.modelle.get("anthropic", [{"id": _g.modell, "name": _g.modell}])
	for m: Dictionary in l:
		_wahlliste.add_child(UI.knopf(m.name, func() -> void:
			Einst.setze("claude_abo_modell" if abo else "claude_modell", m.id)
			_wahl.visible = false
			_stand(), m.id == _g.modell, 28))
	_wahl.visible = true


func _senden(t: String) -> void:
	if _s == null or not _s.senden(t, os):
		_chat._feld.text = t                 # nichts verschlucken


# ------------------------------------------------------------------ Chats
func _neu() -> void:
	_reiter_setzen(false)
	if _s and _s.zeilen.is_empty():          # ein leerer Chat genügt
		_aufbauen()
		return
	_zeigen(ClaudeSitzung.neu())


func _laden(id: String) -> void:
	if _chefai:
		_lesen(id)
		return
	var s := ClaudeSitzung.holen(id)
	if s:
		_zeigen(s)


func _zeigen(s: ClaudeSitzung) -> void:
	if s != _s:
		_loesen()
		_s = s
		s.betrachter.append(self)
		s.stueck_da.connect(_chat.stueck)
		s.zeile_da.connect(_zeile)
		s.stand_da.connect(_laufstand)
		s.geloescht.connect(_neu_danach)
		_chat._feld.text = s.entwurf
	_gelesen = ""
	_aufbauen()
	_stand()
	ClaudeSitzung.archiv().geaendert.emit()


## Der Chat läuft ohne dieses Fenster weiter
func _loesen() -> void:
	if not is_instance_valid(_s):
		_s = null
		return
	var s := _s
	_s = null
	s.entwurf = _chat._feld.text
	s.stueck_da.disconnect(_chat.stueck)
	s.zeile_da.disconnect(_zeile)
	s.stand_da.disconnect(_laufstand)
	s.geloescht.disconnect(_neu_danach)
	s.betrachter.erase(self)
	s.vielleicht_weg()


func _notification(was: int) -> void:
	if was == NOTIFICATION_PREDELETE and is_instance_valid(_s):
		_s.betrachter.erase(self)
		_s.vielleicht_weg()


func _neu_danach() -> void:
	_loesen()
	_chat._feld.text = ""
	_neu()


## Gespräch mit ChefAI, nur zum Lesen
func _lesen(id: String) -> void:
	var d := Gespraeche.von(HelferKopf.ORDNER).laden(id)
	if d.is_empty():
		return
	_loesen()
	_gelesen = id
	_aufbauen(d.zeilen)
	Gespraeche.von(HelferKopf.ORDNER).geaendert.emit()


## Baut die Ansicht vollständig aus der Sitzung auf, auch mitten in einer Antwort
func _aufbauen(zeilen: Array = _s.zeilen if _s else []) -> void:
	_nur_lesen(_s == null)
	_chat.leeren()
	_leer = null
	for z: Dictionary in zeilen:
		_chat.blase(z.art, z.text)
	if _s and _s.live:
		_chat.stueck(_s.live)
	elif zeilen.is_empty():
		_leer = UI.text("Neuer Chat. Was kann ich für dich tun?", 32, 560, UI.LEISE)
		_chat._liste.add_child(_leer)
	_laufstand()


func _zeile(z: Dictionary, gestreamt: bool) -> void:
	if is_instance_valid(_leer):
		_leer.queue_free()
		_leer = null
	_chat.abschliessen()
	if not gestreamt:
		_chat.blase(z.art, z.text)


func _laufstand() -> void:
	var an := _s != null and _s.laeuft
	_chat.laeuft(an)
	rate = 12.0 if an else 5.0
	var f: Dictionary = _s.frage if _s else {}
	_frage.visible = not f.is_empty()
	if f:
		_frage_titel.text = f.titel
		_frage_text.text = f.text


func _reiter_setzen(chefai: bool) -> void:
	if _chefai != chefai:
		_chefai = chefai
		_auflisten()


## Links stehen entweder die Chats mit Claude oder die Gespräche mit ChefAI
func _auflisten() -> void:
	UI.leeren(_liste)
	var a := Gespraeche.von(HelferKopf.ORDNER) if _chefai else ClaudeSitzung.archiv()
	_liste.add_child(a.ansicht(_laden, func() -> String: return _s.kennung if _s else _gelesen, 25))
	_reiter[0].add_theme_color_override("font_color", UI.LEISE if _chefai else UI.TEXT)
	_reiter[1].add_theme_color_override("font_color", UI.TEXT if _chefai else UI.LEISE)


## Gespräche mit ChefAI liest man hier nur, weiter geht es bei ihm
func _nur_lesen(an: bool) -> void:
	_chat.eingabe(not an)
	_weiter.visible = an
	_oben.visible = not an


func _web() -> void:
	os.webapp({"id": "web:claude", "name": "Claude", "web": "https://claude.ai/new", "symbol": "kachel:chat:c25a34"})
