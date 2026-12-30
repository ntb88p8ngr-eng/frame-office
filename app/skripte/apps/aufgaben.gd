extends AppBasis
## Taskmanager: zeigt laufende Programme, auch unsichtbare, und beendet sie.

var _liste: VBoxContainer
var _alle := false
var _laedt := false
var _nochmal := false
var _uhr: Timer
var _kopf: Label
var _sicher := ""


func bauen() -> void:
	var v := rahmen("Taskmanager", [UI.knopf("Fenster", func() -> void: os.oeffnen("fenster", "liste"), false, 27), UI.knopf("Unsichtbare beenden", _aufraeumen, true, 27), UI.symbol("neu", _laden)])
	_kopf = UI.text("", 27, 430, UI.LEISE)
	v.add_child(_kopf)
	_liste = UI.spalte(12)
	v.add_child(UI.rolle(_liste))
	var z := UI.zeile(16)
	z.add_child(UI.dehnen(UI.text("Alle Prozesse zeigen, auch die von SteamOS", 27, 480)))
	z.add_child(UI.schalter(false, func(w: bool) -> void:
		_alle = w
		_laden()))
	v.add_child(z)
	_uhr = Timer.new()
	_uhr.wait_time = 3.0
	_uhr.timeout.connect(_laden)
	add_child(_uhr)


func gezeigt(_ziel: Variant = null) -> void:
	_uhr.start()
	_laden()


func verborgen() -> void:
	_uhr.stop()


static func _dauer(s: int) -> String:
	return "%d s" % s if s < 60 else "%d min" % (s / 60) if s < 3600 else "%d h %d min" % [s / 3600, s % 3600 / 60]


func _laden() -> void:
	if _laedt:
		_nochmal = true
		return
	_laedt = true
	_nochmal = false
	var l := await Aufgaben.liste(_alle)
	_laedt = false
	if not is_inside_tree() or os.offen != self:
		return
	if _nochmal:
		_laden.call_deferred()
	UI.leeren(_liste)
	var ohne := l.filter(func(a: Dictionary) -> bool: return a.art in ["eigen", "rest"] and not a.fenster).size()
	_kopf.text = "Nichts läuft im Hintergrund." if l.is_empty() else "%d Programme, davon %d ohne Fenster" % [l.size(), ohne]
	if l and not l[0].geprueft:
		_kopf.text = "Fensterliste unvollständig. Automatisches Aufräumen ist gesperrt."
	for a in l:
		var k := UI.karte(20, UI.KARTE, 26)
		var z := UI.zeile(18)
		k.add_child(z)
		var v := UI.spalte(2)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		var t := UI.text(a.name, 31, 650)
		t.clip_text = true
		v.add_child(t)
		var u := "läuft seit %s  ·  %d MB  ·  %d %% CPU  ·  %s" % [_dauer(a.seit), roundi(a.mb), roundi(a.cpu),
			"%d Fenster" % a.anzahl if a.fenster else "startet …" if Programme.startet(a.name) else "ungeprüft" if not a.geprueft else {"eigen": "ohne Fenster", "rest": "übrig von früher, ohne Fenster", "flatpak": "Flatpak", "sonst": "%d Prozesse" % a.pids.size()}[a.art]]
		v.add_child(UI.text(u, 24, 430, UI.ROT.lightened(0.2) if a.art in ["eigen", "rest"] and not a.fenster else UI.LEISE))
		z.add_child(v)
		var knoepfe := []
		if a.fenster:
			knoepfe.append(UI.knopf("Anzeigen", func() -> void: os.anzeigen(a.fenster), false, 27))
		if a.system:
			var s := UI.text("System", 24, 480, UI.LEISE)
			s.size_flags_vertical = SIZE_SHRINK_CENTER
			knoepfe.append(s)
		else:
			var name_: String = a.name
			var gefragt: bool = _sicher == name_ or a.art != "sonst"
			knoepfe.append(UI.knopf("Beenden" if gefragt else "Beenden …", func() -> void:
				if a.art == "sonst" and _sicher != name_:
					_sicher = name_              # fremde Prozesse erst nach zweitem Tippen
					_laden()
					return
				_sicher = ""
				Aufgaben.beenden(a)
				await get_tree().create_timer(0.7).timeout
				_laden(), true, 27))
		for b: Control in knoepfe:
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			z.add_child(b)
		_liste.add_child(k)
	if l.is_empty():
		_liste.add_child(leerhinweis("Alles aufgeräumt", "Programme, die du im Büro startest, erscheinen hier. Auch solche, deren Fenster nicht auftaucht."))


func _aufraeumen() -> void:
	for a in await Aufgaben.liste():
		if Aufgaben.aufraeumbar(a):
			Aufgaben.beenden(a)
	await get_tree().create_timer(0.8).timeout
	_laden()
