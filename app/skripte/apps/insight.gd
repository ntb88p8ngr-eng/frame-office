extends AppBasis
## Zahlen aus dem Büro als Schaubilder: Ausgaben, Projekte, Leute, Tokens, Aufträge, Fragen, Commits, Dateien und wer gerade arbeitet.
## Jeder Monitor merkt sich seine Ansicht (Einst-Schlüssel "insight"). Ohne Eingabe wird daraus eine reine Anzeige.
## Neu gezeichnet wird nur, wenn sich Zahlen ändern.

const ZIELE := [["ausgaben", "Ausgaben"], ["projekte", "Projekte"], ["arbeiter", "Leute"], ["tokens", "Tokens"], ["auftraege", "Aufträge"], ["fragen", "Fragen"], ["commits", "Commits"], ["dateien", "Dateien"], ["zeitleiste", "Zeitleiste"]]
const RUHE := 15000                ## ms ohne Eingabe bis zur reinen Anzeige
const ARTEN := {"balken": "Balken", "linie": "Linien", "flaeche": "Fläche", "ring": "Ring", "rang": "Rangliste", "gruppen": "Balken"}
const GRUPPEN := {"gesamt": "Gesamt", "agent": "je Person", "projekt": "je Projekt"}
## Voreinstellung einzelner Monitore, solange dort nichts eingestellt wurde
const VORGABE := {"statistik12": {"ausgaben": {"gruppe": "projekt", "zeitraum": "12w"}}}
const SPANNEN := {"2h": ["2 Stunden", 7200], "8h": ["8 Stunden", 28800], "24h": ["24 Stunden", 86400], "7T": ["7 Tage", 604800]}
## Was sich je Ansicht einstellen lässt; der erste Wert ist die Vorgabe
const WAHL := {
	"ausgaben": {"art": ["balken", "linie", "flaeche", "ring", "rang"], "zeitraum": ["14t", "30t", "12w", "12m"], "gruppe": ["agent", "projekt", "gesamt"]},
	"tokens": {"art": ["balken", "linie", "flaeche", "ring", "rang"], "zeitraum": ["14t", "30t", "12w", "12m"], "gruppe": ["agent", "projekt", "gesamt"]},
	"arbeiter": {"art": ["gruppen", "linie"], "zeitraum": ["12m"]},
	"auftraege": {"art": ["balken", "linie", "ring"], "zeitraum": ["14t", "30t", "12w", "12m"]},
	"fragen": {"art": ["balken", "linie"], "zeitraum": ["14t", "30t", "12w", "12m"]},
	"commits": {"art": ["balken", "rang", "ring", "linie"], "zeitraum": ["14t", "30t", "12w", "12m"]},
	"dateien": {"art": ["gruppen", "linie", "balken"], "zeitraum": ["14t", "30t", "12w", "12m"]},
	"zeitleiste": {"zeitraum": ["2h", "8h", "24h", "7T"]},
	"projekte": {},
}

var _ansicht := "ausgaben"
var _bedienung := false
var _letzte := 0
var _beispiel: Verlauf
var _rand: MarginContainer
var _inhalt: VBoxContainer
var _bild: Diagramm
var _abdruck := ""
var _faellig := false
var _wache: Timer


func bauen() -> void:
	rate = 0.0
	_rand = MarginContainer.new()
	_rand.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_rand)
	_wache = Timer.new()
	_wache.wait_time = 1.0
	_wache.timeout.connect(func() -> void:
		if _bedienung and Time.get_ticks_msec() - _letzte > RUHE:
			_bedienen(false)
		elif _faellig and WidgetBasis.gesehen(self):
			_neu())
	add_child(_wache)
	# Im Statistikraum stehen bis zu den ersten echten Zahlen gekennzeichnete Beispiele
	if os.kennung.begins_with("statistik") and not Chronik.v.hat_daten():
		_beispiel = Verlauf.beispiel()
		Chronik.geaendert.connect(func() -> void:
			if _beispiel and Chronik.v.hat_daten():
				_beispiel = null
				_neu())
	Chronik.geaendert.connect(_neu)
	Team.projekt_geaendert.connect(_neu)
	Team.ziel_geaendert.connect(_neu)
	Einst.geaendert.connect(func(n: String) -> void:
		if n in ["budget_ziel", "start_apps"]:
			_neu())
	var t := Timer.new()                       # Uhrzeit in der Zeitleiste und der Tageswechsel
	t.wait_time = 60.0
	t.autostart = true
	t.timeout.connect(func() -> void:
		_commits_holen()
		_neu())
	add_child(t)


func gezeigt(ziel: Variant = null) -> void:
	var m := _merk()
	_ansicht = ziel if ziel is String and WAHL.has(ziel) else String(m.get("ansicht", "ausgaben"))
	if not WAHL.has(_ansicht):
		_ansicht = "ausgaben"
	_letzte = Time.get_ticks_msec()
	_bedienung = _seit_eingabe() < 3000
	os.leiste_zeigen(_bedienung)
	_wache.start()
	_abdruck = ""
	_neu()
	_commits_holen()


func verborgen() -> void:
	_wache.stop()


## Commits kommen von GitHub, alles andere schreibt die Chronik selbst mit
func _commits_holen() -> void:
	if _ansicht == "commits" and WidgetBasis.gesehen(self):
		Github.laden()


func _seit_eingabe() -> int:
	return Time.get_ticks_msec() - os._letzter_zeiger if os._letzter_zeiger > 0 else 999999


func _input(e: InputEvent) -> void:
	if is_visible_in_tree() and e is InputEventMouse:
		_letzte = Time.get_ticks_msec()
		if not _bedienung:
			_bedienen(true)


func _bedienen(an: bool) -> void:
	_bedienung = an
	os.leiste_zeigen(an)
	_abdruck = ""
	_neu()


# ------------------------------------------------------------------ Einstellungen je Monitor
func _merk() -> Dictionary:
	return (Einst.hole("insight") as Dictionary).get(os.kennung, VORGABE.get(os.kennung, {}))


func _wert(was: String) -> Variant:
	var l: Array = WAHL[_ansicht].get(was, [])
	var w: Variant = _merk().get(_ansicht, {}).get(was)
	return w if w in l else l[0] if l else null


func _setze(was: String, w: Variant) -> void:
	var alle: Dictionary = (Einst.hole("insight") as Dictionary).duplicate(true)
	var m: Dictionary = alle.get_or_add(os.kennung, VORGABE.get(os.kennung, {}).duplicate(true))
	if was == "ansicht":
		m["ansicht"] = w
	else:
		(m.get_or_add(_ansicht, {}) as Dictionary)[was] = w
	Einst.setze("insight", alle)
	_abdruck = ""
	_neu()


func _farbe() -> Color:
	return Verlauf.PALETTE[int(_merk().get(_ansicht, {}).get("farbe", 0)) % Verlauf.PALETTE.size()]


# ------------------------------------------------------------------ Aufbau
func _v() -> Verlauf:
	return _beispiel if _beispiel else Chronik.v


func _neu() -> void:
	# Schaut gerade niemand hin, wird erst gerechnet, wenn der Monitor wieder in den Blick kommt
	_faellig = not WidgetBasis.gesehen(self)
	if _faellig:
		return
	var v := _v()
	var daten := _daten(v)
	var a := var_to_str([_ansicht, _bedienung, daten, _merk().get(_ansicht, {}), ChefOS.start_app(os.kennung)])
	if a == _abdruck:
		return
	_abdruck = a
	for s: String in ["left", "right"]:
		_rand.add_theme_constant_override("margin_" + s, 72 if _bedienung else 64)
	_rand.add_theme_constant_override("margin_top", 84 if _bedienung else 48)
	_rand.add_theme_constant_override("margin_bottom", 58 if _bedienung else 48)
	UI.leeren(_rand)
	_inhalt = UI.spalte(24 if _bedienung else 34)
	_rand.add_child(_inhalt)
	_kopf(daten)
	if daten.get("leer", false):
		_leer(daten)
	elif _ansicht == "projekte":
		_projekte(daten.projekte)
	else:
		_kennzahlen(daten.zahlen)
		_schaubild(daten)
	if _bedienung:
		_steuerung()
	os._bewegt(120)


func _kopf(d: Dictionary) -> void:
	var z := UI.zeile(24)
	z.add_child(UI.text(d.titel, 52 if _bedienung else 70, 740))
	if _beispiel:
		z.add_child(TeamUI.marke("BEISPIEL, erfundene Zahlen", UI.AKZENT, 28 if _bedienung else 36))
	var u := UI.text(d.unter, 28 if _bedienung else 38, 480, UI.LEISE)
	u.size_flags_horizontal = SIZE_EXPAND_FILL
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	z.add_child(u)
	_inhalt.add_child(z)


func _kennzahlen(l: Array) -> void:
	var z := UI.zeile(20)
	for k: Array in l:
		var p := UI.karte(22 if _bedienung else 28, UI.KARTE, 30)
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.mouse_filter = MOUSE_FILTER_IGNORE
		var v := UI.spalte(0)
		v.add_child(WidgetBasis.zeile_kurz(k[0], 24 if _bedienung else 34, 500, UI.LEISE))
		v.add_child(WidgetBasis.zeile_kurz(k[1], 42 if _bedienung else 62, 700))
		if k.size() > 2:                     # Anteil als Balken, z. B. verbrauchtes Budget
			var b := Control.new()
			b.custom_minimum_size.y = 12
			b.mouse_filter = MOUSE_FILTER_IGNORE
			b.draw.connect(func() -> void:
				b.draw_style_box(UI.box(Color(1, 1, 1, 0.13), 6), Rect2(Vector2.ZERO, b.size))
				b.draw_style_box(UI.box(UI.ROT if k[2] >= 1.0 else _farbe(), 6), Rect2(0, 0, maxf(12, b.size.x * clampf(k[2], 0, 1)), b.size.y)))
			v.add_child(b)
		p.add_child(v)
		z.add_child(p)
	_inhalt.add_child(z)


func _schaubild(d: Dictionary) -> void:
	for b: Dictionary in d.bilder:
		if b.get("name"):
			_inhalt.add_child(UI.text(b.name, 26 if _bedienung else 34, 640, UI.LEISE))
		var s := Diagramm.new(true)
		s.schriftgrad = 26 if _bedienung else 36
		s.size_flags_vertical = SIZE_EXPAND_FILL
		s.size_flags_stretch_ratio = b.get("anteil", 1.0)
		s.format = b.format
		if b.has("zeilen"):
			s.setze_zeitleiste(b.zeilen, b.von, b.bis)
		else:
			s.grenze = b.get("grenze", NAN)
			s.grenze_name = b.get("grenze_name", "")
			s.namen_immer = _wert("gruppe") in ["agent", "projekt"] or _ansicht == "commits"
			s.setze_reihen(b.modus, b.titel, b.reihen, b.lang)
		_inhalt.add_child(s)
		_bild = s


func _leer(d: Dictionary) -> void:
	var c := leerhinweis("Noch keine Daten", d.get("grund", "Sobald deine Leute arbeiten, füllt sich diese Ansicht von selbst."))
	if _bedienung:
		var b := UI.knopf("Beispiel ansehen", func() -> void:
			_beispiel = Verlauf.beispiel()
			_neu(), false, 28)
		b.custom_minimum_size.y = 76
		b.size_flags_horizontal = SIZE_SHRINK_CENTER
		c.get_child(0).add_child(b)
	else:
		for l: Label in c.find_children("*", "Label", true, false):
			l.add_theme_font_size_override("font_size", l.get_theme_font_size("font_size") + 14)
	_inhalt.add_child(c)


# ------------------------------------------------------------------ Bedienung, nur solange jemand zeigt
func _steuerung() -> void:
	var l := UI.zeile(10)
	for z: Array in ZIELE:
		var b := UI.knopf(z[1], func() -> void:
			_ansicht = z[0]
			_setze("ansicht", z[0]), z[0] == _ansicht, 23)
		b.custom_minimum_size.y = 68
		b.clip_text = true
		l.add_child(UI.dehnen(b))
	var o := UI.zeile(12)
	for w: Array in [["art", "Art", ARTEN], ["zeitraum", "Zeitraum", _spannen()], ["gruppe", "Gruppe", GRUPPEN]]:
		var moeglich: Array = WAHL[_ansicht].get(w[0], [])
		if moeglich.size() < 2:
			continue
		var jetzt: Variant = _wert(w[0])
		o.add_child(UI.dehnen(_umschalter("%s: %s" % [w[1], w[2][jetzt]], func() -> void:
			_setze(w[0], moeglich[(moeglich.find(jetzt) + 1) % moeglich.size()]))))
	if _ansicht in ["fragen", "dateien"] or _wert("gruppe") == "gesamt":
		var f := _umschalter("Farbe", func() -> void: _setze("farbe", (int(_merk().get(_ansicht, {}).get("farbe", 0)) + 1) % Verlauf.PALETTE.size()))
		var farbe := _farbe()
		f.draw.connect(func() -> void: f.draw_circle(Vector2(f.size.x - 36, f.size.y / 2), 13, farbe, true, -1, true))
		o.add_child(UI.dehnen(f))
	if _beispiel:
		o.add_child(UI.dehnen(_umschalter("Beispiel beenden", func() -> void:
			_beispiel = null
			_neu())))
	var schon := ChefOS.start_app(os.kennung) == ["insight", _ansicht]
	var s := _umschalter("Startet hier von selbst" if schon else "Beim Start hier öffnen", func() -> void:
		ChefOS.setze_start_app(os.kennung, "" if schon else "insight", "" if schon else _ansicht))
	if schon:
		s.add_theme_stylebox_override("normal", UI.box(Color(UI.GRUEN, 0.32), 20, 16))
	o.add_child(UI.dehnen(s))
	_inhalt.add_child(o)
	_inhalt.add_child(l)


func _spannen() -> Dictionary:
	var d := {}
	for k: String in Verlauf.ZEITRAEUME:
		d[k] = Verlauf.ZEITRAEUME[k][0]
	for k: String in SPANNEN:
		d[k] = SPANNEN[k][0]
	return d


func _umschalter(t: String, tun: Callable) -> Button:
	var b := UI.knopf(t, tun, false, 24)
	b.custom_minimum_size.y = 68
	return b


# ------------------------------------------------------------------ Daten je Ansicht
## {"titel", "unter", "zahlen": [[Name, Wert, Anteil?]], "bilder": […]} oder {"leer": true}
func _daten(v: Verlauf) -> Dictionary:
	var d := {"titel": "", "unter": "", "zahlen": [], "bilder": []}
	for z: Array in ZIELE:
		if z[0] == _ansicht:
			d.titel = {"ausgaben": "Ausgaben", "arbeiter": "Leute im Büro", "dateien": "Bilder und Dateien", "zeitleiste": "Wer arbeitet gerade"}.get(_ansicht, z[1])
	if _ansicht == "projekte":
		d["projekte"] = _projektliste()
		d.unter = "%d insgesamt" % d.projekte.size() if d.projekte.size() > 1 else ""
		d["leer"] = d.projekte.is_empty()
		d["grund"] = "Gib deinem Büro ein Ziel, dann erscheint hier das erste Projekt."
		return d
	var zr: String = _wert("zeitraum")
	var leute: Array = v.leute.values().filter(func(l: Dictionary) -> bool: return int(l.bis) == 0)
	if _ansicht == "zeitleiste":
		var bis := v.zeit()
		bis = bis - bis % 60 + 60
		var von: int = bis - SPANNEN[zr][1]
		var zeilen := v.zeilen(von, bis)
		d.unter = "Letzte " + SPANNEN[zr][0]
		d["leer"] = zeilen.is_empty()
		d["grund"] = "In dieser Zeit hat niemand gearbeitet." if v.hat_daten() else "Sobald deine Leute arbeiten, siehst du hier, wer wann woran saß."
		var gesamt := 0
		for z in zeilen:
			gesamt += int(z.dauer)
			z["unter"] = ("arbeitet · " if z.laeuft else "") + TeamUI.dauer(int(z.dauer / 60.0) * 60 if z.dauer >= 60 else z.dauer)
		d.zahlen = [["Arbeiten gerade", str(zeilen.filter(func(z: Dictionary) -> bool: return z.laeuft).size())], ["Im Büro", str(leute.size())], ["Arbeitszeit zusammen", TeamUI.dauer(int(gesamt / 60.0) * 60)]]
		d.bilder = [{"zeilen": zeilen.slice(0, 9), "von": float(von), "bis": float(bis), "format": _ganz}]
		return d
	var ab := v.abschnitte(zr)
	var titel := PackedStringArray(ab.map(func(a: Dictionary) -> String: return a.titel))
	var lang := PackedStringArray(ab.map(func(a: Dictionary) -> String: return a.lang))
	d.unter = Verlauf.ZEITRAEUME[zr][0]
	var reihen: Array[Dictionary] = []
	var format := _ganz
	var modus: String = _wert("art")
	var bild := {"titel": titel, "lang": lang}
	match _ansicht:
		"ausgaben", "tokens":
			var was := "usd" if _ansicht == "ausgaben" else "tokens"
			format = _geld if was == "usd" else _kurz
			reihen = v.verbrauch(was, zr, _wert("gruppe"))
			d.unter += " · " + String(GRUPPEN[_wert("gruppe")])
			var heute: Dictionary = v.tage.get(Verlauf.datum(v.zeit()), Verlauf.leer())
			var monat: float = v.verbrauch(was, "12m", "gesamt")[0].werte[-1]
			d.zahlen = [["Heute", format.call(float(heute[was]))], ["Dieser Monat", format.call(monat)]]
			if was == "usd":
				var g := Team.budget_ziel()
				if Team.ziel and Team.ziel_stand != "fertig" and not _beispiel:
					d.zahlen.append(["Ziel, Budget %s" % _geld(g), _geld(Team.ziel_kosten), Team.ziel_kosten / maxf(g, 0.01)])
				else:
					d.zahlen.append(["Budget je Ziel", _geld(g)])
				if _wert("gruppe") != "agent" and modus == "balken" and zr != "14t":
					bild["grenze"] = g
					bild["grenze_name"] = "Budget je Ziel: " + _geld(g)
				if _summe(reihen) <= 0.0 and v.hat_daten():
					d["grund"] = "Bisher hat kein Anbieter Preise gemeldet. Den Verbrauch siehst du unter Tokens."
			else:
				d.zahlen.append(["Im Zeitraum", _kurz(_summe(reihen))])
		"arbeiter":
			reihen = v.belegschaft()
			reihen[0]["ohne_summe"] = true
			reihen[1]["ohne_summe"] = true
			d.zahlen = [["Jetzt im Büro", str(leute.size())], ["Diesen Monat neu", _ganz(reihen[0].werte[-1])], ["Bisher insgesamt", str(v.leute.size())]]
		"auftraege":
			reihen = v.zaehlen(zr, [["Fertig", Verlauf.PALETTE[2], func(t: Dictionary) -> float: return float(t.auftraege[1])], ["Gescheitert", Verlauf.PALETTE[1], func(t: Dictionary) -> float: return float(t.auftraege[2])], ["Abgebrochen", Verlauf.REST, func(t: Dictionary) -> float: return float(t.auftraege[3])]])
			var fertig := _summe([reihen[0]] as Array[Dictionary])
			var alle := _summe(reihen)
			var offen := 0 if _beispiel else Team.leute.filter(func(m: Mitarbeiter) -> bool: return m.beschaeftigt() or m.zustand == "pause").size()
			d.zahlen = [["Fertig", _ganz(fertig)], ["Gerade offen", str(offen)], ["Davon geklappt", "%d %%" % roundi(fertig / alle * 100) if alle > 0 else "–"]]
			reihen = reihen.filter(func(r: Dictionary) -> bool: return r.name == "Fertig" or _summe([r] as Array[Dictionary]) > 0)
		"fragen":
			reihen = v.zaehlen(zr, [["Gestellte Fragen", _farbe(), func(t: Dictionary) -> float: return float(t.fragen)]])
			var w := v.antwortzeit(zr)
			var s := v.zaehlen(zr, [["", Color.WHITE, func(t: Dictionary) -> float: return float(t.antwort[0])], ["", Color.WHITE, func(t: Dictionary) -> float: return float(t.antwort[1])]])
			var n := _summe([s[1]] as Array[Dictionary])
			d.zahlen = [["Gestellt", _ganz(_summe(reihen))], ["Antwort im Schnitt", TeamUI.dauer(roundi(_summe([s[0]] as Array[Dictionary]) / n)) if n > 0 else "–"], ["Gerade offen", str(0 if _beispiel else Team.fragende().size())]]
			bild["name"] = "Fragen"
			if n > 0:
				var zeit: Array[Dictionary] = [{"name": "Antwortzeit", "farbe": _farbe(), "werte": w}]
				d.bilder.append({"name": "Mittlere Antwortzeit in Minuten", "modus": "linie", "titel": titel, "lang": lang, "reihen": zeit, "format": func(x: float) -> String: return Boerse.zahl(x, 1 if x < 10 else 0)})
		"commits":
			reihen = v.commits(zr)
			d.unter += " · je Person"
			d.zahlen = [["Im Zeitraum", _ganz(_summe(reihen))], ["Am fleißigsten", reihen[0].name if reihen else "–"], ["Heute", _ganz(v.commits("14t").reduce(func(s: float, r: Dictionary) -> float: return s + r.werte[-1], 0.0))]]
			d["grund"] = "Commits zählt Insight, sobald du in der App GitHub ein Repo freigegeben hast und deine Leute dort arbeiten."
		"dateien":
			reihen = v.zaehlen(zr, [["Bilder", _farbe(), func(t: Dictionary) -> float: return float(t.bilder)], ["Dateien", Verlauf.PALETTE[(Verlauf.PALETTE.find(_farbe()) + 2) % 6], func(t: Dictionary) -> float: return float(t.dateien)]])
			d.zahlen = [["Bilder", _ganz(_summe([reihen[0]] as Array[Dictionary]))], ["Dateien", _ganz(_summe([reihen[1]] as Array[Dictionary]))]]
	if modus in ["ring", "rang"]:
		reihen = reihen.filter(func(r: Dictionary) -> bool: return _summe([r] as Array[Dictionary]) > 0)
	if reihen.size() == 1 and _wert("gruppe") == "gesamt":
		reihen[0].farbe = _farbe()
	bild.merge({"modus": modus, "reihen": reihen, "format": format})
	d.bilder.push_front(bild)
	d["leer"] = _summe(reihen) <= 0.0
	return d


static func _summe(l: Array[Dictionary]) -> float:
	var s := 0.0
	for r in l:
		for w: float in r.werte:
			s += 0.0 if is_nan(w) else w
	return s


static func _ganz(x: float) -> String:
	return Boerse.zahl(x, 0)


static func _geld(x: float) -> String:
	return TeamUI.geld(x)


static func _kurz(x: float) -> String:
	return TeamUI.zahl(roundi(x))


# ------------------------------------------------------------------ Projekte
func _projektliste() -> Array:
	var l := []
	if _beispiel:
		for i in 3:
			var id: String = _beispiel.projekte.keys()[2 - i]
			l.append({"name": _beispiel.projekte[id], "stand": "läuft" if i == 0 else "fertig", "anteil": 0.62 if i == 0 else 1.0, "leute": [Color("ff8a4c"), Color("4fb3ff"), Color("ffcf4d"), Color("c58bff")].slice(0, 4 - i), "verbrauch": ["41,20 $", "63,75 $", "58,10 $"][i], "zeit": ["seit 14. September", "Juni bis September", "März bis Juni"][i], "plan": "5 von 8 Schritten" if i == 0 else "8 von 8 Schritten"})
		return l
	for p in Projekt.alle():
		var jetzt: bool = p.id == Team.projekt.get("id", "")
		var q: Dictionary = Team.projekt if jetzt else p
		var plan: Array = Team.plan if jetzt else q.get("plan", [])
		var fertig := plan.filter(func(s: Variant) -> bool: return s is Dictionary and s.get("stand") == "fertig").size()
		var farben := Team.leute.map(func(m: Mitarbeiter) -> Color: return m.farbe) if jetzt else (q.get("leute", []) as Array).map(func(x: Dictionary) -> Color: return Color.html(str(x.get("farbe", "8c909b"))))
		var abgeschlossen: bool = q.get("stand") == "fertig"
		l.append({"name": str(q.get("name", p.id)), "stand": "läuft" if jetzt and not abgeschlossen else "fertig" if abgeschlossen else "ruht", "anteil": Team.ziel_fortschritt() if jetzt and plan else float(fertig) / plan.size() if plan else (1.0 if abgeschlossen else 0.0), "leute": farben.slice(0, 9),
			"verbrauch": TeamUI.geld(q.get("kosten", 0.0)) if float(q.get("kosten", 0.0)) > 0 else TeamUI.zahl(int(q.get("tokens", 0))) + " Tokens", "zeit": "seit " + TeamUI.datum(int(q.get("beginn", 0))) if not abgeschlossen else "bis " + TeamUI.datum(int(q.get("ende", 0))), "plan": "%d von %d Schritten" % [fertig, plan.size()] if plan else "noch kein Plan"})
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.stand == "läuft" and b.stand != "läuft")
	return l.slice(0, 40)


func _projekte(l: Array) -> void:
	var v := UI.spalte(16)
	var gross := not _bedienung
	for p: Dictionary in l.slice(0, 5 if gross else 40):
		var k := UI.karte(24 if gross else 20, UI.KARTE, 30)
		k.mouse_filter = MOUSE_FILTER_PASS
		var z := UI.zeile(28)
		k.add_child(z)
		var t := UI.spalte(8)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		z.add_child(t)
		var o := UI.zeile(18)
		o.add_child(UI.text(p.name, 46 if gross else 32, 700))
		o.add_child(TeamUI.marke(p.stand, {"läuft": UI.GRUEN, "fertig": Color(0.45, 0.66, 1), "ruht": Verlauf.REST}[p.stand], 30 if gross else 22))
		var punkte := Control.new()
		var d := 15.0 if gross else 11.0
		punkte.custom_minimum_size = Vector2(p.leute.size() * d * 2.5, d * 2)
		punkte.size_flags_vertical = SIZE_SHRINK_CENTER
		punkte.mouse_filter = MOUSE_FILTER_IGNORE
		punkte.draw.connect(func() -> void:
			for i in p.leute.size():
				punkte.draw_circle(Vector2(d + i * d * 2.5, d), d, p.leute[i], true, -1, true))
		o.add_child(punkte)
		t.add_child(o)
		var b := Control.new()
		b.custom_minimum_size.y = 18 if gross else 14
		b.mouse_filter = MOUSE_FILTER_IGNORE
		b.draw.connect(func() -> void:
			b.draw_style_box(UI.box(Color(1, 1, 1, 0.13), 9), Rect2(Vector2.ZERO, b.size))
			if p.anteil > 0:
				b.draw_style_box(UI.box(Verlauf.PALETTE[2] if p.stand == "läuft" else Verlauf.REST, 9), Rect2(0, 0, maxf(18, b.size.x * p.anteil), b.size.y)))
		t.add_child(b)
		t.add_child(WidgetBasis.zeile_kurz("%s · %s" % [p.plan, p.zeit], 32 if gross else 24, 460, UI.LEISE))
		var w := UI.text(p.verbrauch, 44 if gross else 32, 680)
		w.custom_minimum_size.x = 300
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		z.add_child(w)
		v.add_child(k)
	_inhalt.add_child(UI.rolle(v))
