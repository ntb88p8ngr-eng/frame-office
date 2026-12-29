extends AppBasis
## Beobachtungsliste und Bestand für Aktien, ETFs und Krypto. Kein Handel. Kurse kommen vom Autoload "Boerse".

var _summe: HBoxContainer
var _liste: VBoxContainer
var _rechts: VBoxContainer
var _hinweis: Label
var _wahl := ""                        ## Schlüssel des gezeigten Werts, "+" für die Suche
var _spanne := "1T"
var _lauf := 0
var _abdruck := ""
var _frage := ""


func bauen() -> void:
	var v := rahmen("Finanzen", [])
	var kopf: HBoxContainer = v.get_child(0)
	_summe = UI.zeile(44)
	kopf.add_child(_summe)
	var h := paar(32)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	var l := UI.spalte(14)
	l.custom_minimum_size = Vector2(830, 640 if os.hochkant else 0)
	h.add_child(l)
	_liste = UI.spalte(10)
	l.add_child(UI.rolle(_liste))
	var plus := UI.knopf("Wert hinzufügen", func() -> void: _waehle("+"), false, 27)
	plus.custom_minimum_size.y = 72
	l.add_child(plus)
	var k := UI.karte(32, UI.KARTE, 36)
	k.size_flags_horizontal = SIZE_EXPAND_FILL
	k.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_child(k)
	_rechts = UI.spalte(14)
	k.add_child(_rechts)
	_hinweis = UI.text("", 22, 440, UI.LEISE)
	_hinweis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_hinweis)
	Boerse.geaendert.connect(func() -> void:
		if is_visible_in_tree():
			_zeigen())
	var t := Timer.new()
	t.wait_time = 60
	t.autostart = true
	t.timeout.connect(func() -> void:
		if is_visible_in_tree():
			Boerse.auffrischen())
	add_child(t)


func gezeigt(_ziel: Variant = null) -> void:
	if _wahl == "" and Boerse.liste():
		_wahl = Boerse.schluessel(Boerse.liste()[0])
	_abdruck = ""
	_zeigen()
	_detail()
	Boerse.auffrischen()


func _finden(s: String) -> Dictionary:
	for w: Dictionary in Boerse.liste():
		if Boerse.schluessel(w) == s:
			return w
	return {}


func _zeigen() -> void:
	var l := Boerse.liste()
	var su := Boerse.summe()
	var stand := "Kurse verzögert, keine Anlageberatung. Quellen: Yahoo Finance (inoffiziell), CoinGecko, EZB über Frankfurter."
	if Boerse.laedt:
		stand = "Lade Kurse …  " + stand
	elif Boerse.geholt > 0:
		var d := Time.get_datetime_dict_from_unix_time(int(Boerse.geholt) + int(Time.get_time_zone_from_system().bias) * 60)
		stand = "Stand %d.%d., %02d:%02d Uhr.  %s" % [d.day, d.month, d.hour, d.minute, stand]
	_hinweis.text = (Boerse.fehler + "  " if Boerse.fehler else "") + stand
	_hinweis.add_theme_color_override("font_color", Color(1, 0.75, 0.6) if Boerse.fehler else UI.LEISE)
	var a := var_to_str([l, su, _wahl, Boerse.geholt, Boerse.kurse.size()])
	if a == _abdruck:
		return
	_abdruck = a
	UI.leeren(_summe)
	if su.posten:
		_eckwert("Gesamtwert" + (" (unvollständig)" if su.unvollstaendig else ""), Boerse.preis(su.wert), UI.TEXT)
		_eckwert("Heute", "%s  (%s)" % [Boerse.mit_vorzeichen(su.heute), Boerse.prozent(su.heute_prozent)], Boerse.farbe(su.heute_prozent))
		if not is_nan(su.gewinn_prozent):
			_eckwert("Seit Kauf", "%s  (%s)" % [Boerse.mit_vorzeichen(su.gewinn), Boerse.prozent(su.gewinn_prozent)], Boerse.farbe(su.gewinn_prozent))
	UI.leeren(_liste)
	if l.is_empty():
		_liste.add_child(leerhinweis("Noch keine Werte", "Tippe unten auf „Wert hinzufügen“."))
	for w: Dictionary in l:
		_liste.add_child(_reihe(w))
	if _wahl != "+" and _finden(_wahl).is_empty():
		_wahl = Boerse.schluessel(l[0]) if l else "+"
		_detail()
	elif _wahl != "+" and not (get_viewport().gui_get_focus_owner() is LineEdit):
		_kopf_neu()


func _eckwert(n: String, t: String, f: Color) -> void:
	var v := UI.spalte(0)
	v.add_child(UI.text(n, 22, 500, UI.LEISE))
	v.add_child(UI.text(t, 31, 680, f))
	_summe.add_child(v)


func _reihe(w: Dictionary) -> Control:
	var s := Boerse.schluessel(w)
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.y = 104
	for z: Array in [["normal", 0.0], ["hover", 0.05], ["pressed", 0.1]]:
		b.add_theme_stylebox_override(z[0], UI.box(Color(UI.AKZENT, 0.26 + z[1]) if s == _wahl else Color(1, 1, 1, 0.075 + z[1]), 24))
	b.pressed.connect(_waehle.bind(s))
	var z := UI.zeile(20)
	z.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z.offset_left = 24
	z.offset_right = -24
	z.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(z)
	var v := UI.spalte(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(WidgetBasis.zeile_kurz(w.name, 29, 640))
	var st := float(w.get("stueck", 0))
	var unter: String = Boerse.ARTEN[w.art] + " · " + str(w.get("kurz", w.id))
	if st > 0:
		var p := Boerse.preis_euro(w)
		unter = "%s Stück · %s" % [_menge(st), Boerse.preis(st * p) if not is_nan(p) else "–"]
	v.add_child(WidgetBasis.zeile_kurz(unter, 23, 460, UI.LEISE))
	z.add_child(v)
	var k: Dictionary = Boerse.kurse.get(s, {})
	var d := Diagramm.new()
	d.custom_minimum_size = Vector2(140, 60)
	d.size_flags_vertical = SIZE_SHRINK_CENTER
	if k:
		d.setze(PackedFloat64Array(k.verlauf), PackedFloat64Array(), float(k.vortag))
	z.add_child(d)
	var r := UI.spalte(0)
	r.custom_minimum_size.x = 190
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.mouse_filter = MOUSE_FILTER_IGNORE
	var t := Boerse.tag(w)
	for q: Array in [[Boerse.preis(k.preis, k.waehrung) if k else "–", 28, 660, UI.TEXT], [Boerse.prozent(t), 25, 640, Boerse.farbe(t)]]:
		var x := UI.text(q[0], q[1], q[2], q[3])
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(x)
	z.add_child(r)
	return b


static func _menge(x: float) -> String:
	var t := Boerse.zahl(x, 6)
	return t.rstrip("0").trim_suffix(",")


func _waehle(s: String) -> void:
	_wahl = s
	get_viewport().gui_release_focus()
	_abdruck = ""
	_detail()
	_zeigen()


# ------------------------------------------------------------------ Rechts: ein Wert
var _kopf: VBoxContainer
var _bild: Diagramm


func _detail() -> void:
	_lauf += 1
	UI.leeren(_rechts)
	_kopf = null
	if _wahl == "+":
		_suche()
		return
	var w := _finden(_wahl)
	if w.is_empty():
		return
	_kopf = UI.spalte(0)
	_rechts.add_child(_kopf)
	_kopf_neu()
	var z := UI.zeile(10)
	for s: String in Boerse.SPANNEN:
		var b := UI.knopf(s, func() -> void:
			_spanne = s
			_detail(), s == _spanne, 26)
		b.custom_minimum_size.y = 64
		z.add_child(UI.dehnen(b))
	_rechts.add_child(z)
	_bild = Diagramm.new(true)
	_bild.size_flags_vertical = SIZE_EXPAND_FILL
	_bild.custom_minimum_size.y = 300
	_bild.spanne = _spanne
	_rechts.add_child(_bild)
	var info := UI.text("Lade Verlauf …", 26, 480, UI.LEISE)
	info.set_anchors_and_offsets_preset(PRESET_CENTER)
	info.grow_horizontal = GROW_DIRECTION_BOTH
	_bild.add_child(info)
	_bestand(w)
	var lauf := _lauf
	var v := await Boerse.verlauf(w, _spanne)
	if lauf != _lauf:
		return
	if v.is_empty():
		info.text = "Für diesen Zeitraum gibt es gerade keine Daten."
		return
	info.queue_free()
	var wae: String = v.waehrung
	_bild.format = func(x: float) -> String: return Boerse.preis(x, wae)
	_bild.setze(v.k, v.t, v.vortag)
	_kopf.set_meta("spanne", v)
	_kopf_neu()


func _kopf_neu() -> void:
	var w := _finden(_wahl)
	if _kopf == null or w.is_empty():
		return
	UI.leeren(_kopf)
	var k: Dictionary = Boerse.kurse.get(_wahl, {})
	_kopf.add_child(WidgetBasis.zeile_kurz(w.name, 36, 720))
	var euro := Boerse.preis_euro(w)
	_kopf.add_child(WidgetBasis.zeile_kurz("%s · %s%s" % [Boerse.ARTEN[w.art], w.get("kurz", w.id), " · umgerechnet " + Boerse.preis(euro) if k and k.waehrung != "EUR" and not is_nan(euro) else ""], 23, 480, UI.LEISE))
	var z := UI.zeile(22)
	z.add_child(UI.text(Boerse.preis(k.preis, k.waehrung) if k else "–", 50, 660))
	var t := Boerse.tag(w)
	z.add_child(UI.text(Boerse.prozent(t) + ("  24 Std." if w.art == "krypto" else "  heute"), 28, 640, Boerse.farbe(t)))
	if _spanne != "1T" and _kopf.has_meta("spanne"):
		var v: Dictionary = _kopf.get_meta("spanne")
		var p: float = (v.k[-1] / v.k[0] - 1.0) * 100.0
		var d := UI.text("%s in %s" % [Boerse.prozent(p), {"1W": "1 Woche", "1M": "1 Monat", "1J": "1 Jahr", "5J": "5 Jahren"}[_spanne]], 26, 600, Boerse.farbe(p))
		d.size_flags_horizontal = SIZE_EXPAND_FILL
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		d.clip_text = true
		z.add_child(d)
	_kopf.add_child(z)


static func lese_zahl(t: String) -> float:
	t = t.strip_edges().replace(" ", "").replace("€", "")
	if "," in t:
		t = t.replace(".", "").replace(",", ".")
	return t.to_float() if t.is_valid_float() else 0.0


func _bestand(w: Dictionary) -> void:
	var z := UI.zeile(14)
	_rechts.add_child(z)
	var felder: Array[LineEdit] = []
	for q: Array in [["Stück", float(w.get("stueck", 0)), 6], ["Kaufpreis je Stück in €", float(w.get("kauf", 0)), 4]]:
		var v := UI.spalte(4)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_child(UI.text(q[0], 22, 500, UI.LEISE))
		var f := LineEdit.new()
		f.text = _menge(q[1]) if q[1] > 0 else ""
		f.placeholder_text = "0"
		f.custom_minimum_size.y = 68
		felder.append(f)
		v.add_child(f)
		z.add_child(v)
	var sichern := func(_t := "") -> void:
		get_viewport().gui_release_focus()
		Boerse.bestand(w, lese_zahl(felder[0].text), lese_zahl(felder[1].text))
		_abdruck = ""
		_detail()
		_zeigen()
	for f in felder:
		f.text_submitted.connect(sichern)
	var b := UI.knopf("Sichern", sichern, true, 26)
	b.custom_minimum_size.y = 68
	b.size_flags_vertical = SIZE_SHRINK_END
	z.add_child(b)
	var weg := UI.symbol("loeschen", func() -> void: Boerse.entfernen(w), 68)
	weg.size_flags_vertical = SIZE_SHRINK_END
	z.add_child(weg)
	var st := float(w.get("stueck", 0))
	var p := Boerse.preis_euro(w)
	if st > 0 and not is_nan(p):
		var t := "Dein Bestand: %s" % Boerse.preis(st * p)
		var f := UI.TEXT
		if float(w.get("kauf", 0)) > 0:
			var g := st * (p - float(w.kauf))
			var proz := (p / float(w.kauf) - 1.0) * 100.0
			t += "   Seit Kauf: %s (%s)" % [Boerse.mit_vorzeichen(g), Boerse.prozent(proz)]
			f = Boerse.farbe(proz)
		_rechts.add_child(WidgetBasis.zeile_kurz(t, 26, 620, f))


# ------------------------------------------------------------------ Rechts: Suche
func _suche() -> void:
	_rechts.add_child(UI.text("Wert hinzufügen", 36, 720))
	var z := UI.zeile(14)
	_rechts.add_child(z)
	var f := LineEdit.new()
	f.placeholder_text = "Name, Kürzel oder ISIN"
	f.text = _frage
	f.custom_minimum_size.y = 72
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	z.add_child(f)
	var treffer := UI.spalte(10)
	var los := func(_t := "") -> void:
		_frage = f.text.strip_edges()
		get_viewport().gui_release_focus()
		_treffer(treffer)
	f.text_submitted.connect(los)
	z.add_child(UI.knopf("Suchen", los, true, 26))
	_rechts.add_child(UI.rolle(treffer))
	if _frage:
		_treffer(treffer)
	else:
		var l := UI.text("Zum Beispiel „MSCI World“, „SAP“, „Bitcoin“ oder eine ISIN.", 26, 440, UI.LEISE)
		treffer.add_child(l)


func _treffer(v: VBoxContainer) -> void:
	UI.leeren(v)
	if _frage.is_empty():
		return
	var lauf := _lauf
	v.add_child(UI.text("Suche …", 26, 480, UI.LEISE))
	var l: Variant = await Boerse.suchen(_frage)
	if lauf != _lauf or not is_instance_valid(v):
		return
	UI.leeren(v)
	if l == null or (l as Array).is_empty():
		v.add_child(UI.text("Keine Verbindung zu den Kursquellen." if l == null else "Nichts gefunden.", 27, 480, UI.LEISE))
		return
	var da := Boerse.liste().map(func(w: Dictionary) -> String: return Boerse.schluessel(w))
	for e: Dictionary in l:
		var k := UI.karte(18, UI.KARTE, 24)
		var z := UI.zeile(16)
		k.add_child(z)
		var t := UI.spalte(0)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_child(WidgetBasis.zeile_kurz(e.name, 27, 620))
		t.add_child(WidgetBasis.zeile_kurz("%s · %s · %s" % [Boerse.ARTEN[e.art], e.kurz, e.ort], 22, 440, UI.LEISE))
		z.add_child(t)
		var drin := Boerse.schluessel(e) in da
		var b := UI.knopf("Ist da" if drin else "Hinzufügen", func() -> void:
			var w := {"art": e.art, "id": e.id, "name": String(e.name).left(80)}
			if e.art == "krypto":
				w["kurz"] = e.kurz
			Boerse.hinzufuegen(w)
			_waehle(Boerse.schluessel(w)), not drin, 25)
		b.disabled = drin
		b.custom_minimum_size.y = 66
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		z.add_child(b)
		v.add_child(k)
