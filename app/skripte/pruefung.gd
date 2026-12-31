extends Node
## Selbsttest: bedient den Chef-PC wie ein Mensch über Zeiger und Tasten.
## Start: godot --path app -- --flach --test

var _fehler := 0
var _haupt: Node3D
var _os: ChefOS


func _ready() -> void:
	_haupt = get_parent()
	_os = _haupt.os_
	_lauf.call_deferred()


func _soll(was: String, gut: bool, zusatz: Variant = "") -> void:
	print("  %s  %s %s" % ["ok    " if gut else "FEHLER", was, "" if gut else str(zusatz)])
	if not gut:
		_fehler += 1


func _warte(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Klick über den echten Weg: Strahl von der Kamera auf die Bildfläche
func _klick(k: Control) -> void:
	# Liegt ein Symbol auf einer anderen Seite der Startseite, erst dorthin blättern
	if _os.offen == null and _os._start and _os._start.band.is_ancestor_of(k):
		var s := floori((k.global_position.x - _os._start.band.global_position.x) / _os._start.seiten_feld.size.x)
		if s != _os._start.seite:
			_os._start.blaettern(s)
			while _os._start.wischer.in_bewegung():
				await get_tree().process_frame
	var px: Vector2 = k.get_global_rect().get_center()
	var m: Schirm = _haupt.monitor
	var p := Vector3((px.x / 1920 - 0.5) * m.mass.x, (0.5 - px.y / 1080) * m.mass.y, 0)
	var ziel := m.global_transform * p
	var von: Vector3 = _haupt.spieler.kamera.global_position
	var t := m.treffer(von, (ziel - von).normalized())
	if t.is_empty():
		_soll("Strahl trifft den Monitor", false, px)
		return
	m.zeigen(t.pixel)
	m.druecken(true, t.pixel)
	await get_tree().process_frame
	m.druecken(false, t.pixel)
	await get_tree().process_frame


## Klick auf einen beliebigen Schirm, Strahl von schräg oben
func _klick_auf(s: Schirm, k: Control) -> void:
	var px := k.get_global_rect().get_center() / Vector2(s.masse if s.masse.x > 0 else s.ansicht.size)
	var q: Transform3D = s._quad.global_transform
	var ziel := q * Vector3((px.x - 0.5) * s.mass.x, (0.5 - px.y) * s.mass.y, 0)
	var von := ziel + q.basis.z.normalized() * 0.5
	var t := s.treffer(von, (ziel - von).normalized())
	_soll("Strahl trifft", not t.is_empty())
	s.zeigen(t.pixel)
	s.druecken(true, t.pixel)
	await get_tree().process_frame
	s.druecken(false, t.pixel)
	await get_tree().process_frame


## Prüft: nichts überschneidet sich, alles steht über dem Tisch und schaut zum Platz
func _anordnung(l: Array[Transform3D], zoll: float) -> String:
	var b := zoll * 0.0254 * 0.8716
	var h := b * 9 / 16
	for i in l.size():
		for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1)]:
			if (l[i] * Vector3(e.x * b / 2, e.y * h / 2, 0)).y < 0.03:
				return "zu tief"
		var zum_auge := (Studio.AUGE - l[i].origin).normalized()
		if l[i].basis.z.dot(zum_auge) < 0.85:
			return "schaut weg: %.2f" % l[i].basis.z.dot(zum_auge)
		for k in range(i + 1, l.size()):
			# Eckpunkte des einen dürfen nicht im anderen liegen
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
				var p := l[k].affine_inverse() * (l[i] * Vector3(e.x * b / 2, e.y * h / 2, 0))
				if absf(p.x) < b / 2 - 0.002 and absf(p.y) < h / 2 - 0.002 and absf(p.z) < 0.02:
					return "überschneidet sich: %d und %d" % [i, k]
			# Nachbarn dürfen sich auch aus Sicht des Platzes nicht verdecken
			for e: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]:
				var t := l[k].affine_inverse()
				var o := t * Studio.AUGE
				var d := t * (l[i] * Vector3(e.x * b / 2 * 0.995, e.y * h / 2 * 0.98, 0)) - o
				if absf(d.z) > 0.001:
					var q := o + d * (-o.z / d.z)
					if -o.z / d.z > 0 and absf(q.x) < b / 2 * 0.985 and absf(q.y) < h / 2 * 0.97:
						return "verdeckt: %d und %d" % [i, k]
	return ""


func _knopf(wurzel: Node, text: String) -> Button:
	for b: Button in wurzel.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _tippen(t: String) -> void:
	for c in t:
		var b := _knopf(_os._tastatur, c if c != " " else "Leerzeichen")
		if b == null:
			_soll("Taste „%s“" % c, false)
			return
		await _klick(b)
		await get_tree().process_frame


func _lauf() -> void:
	await _warte(1.0)
	print("Selbsttest")
	var apps := PruefungApps.new()
	apps.vorbereiten()
	for a: Dictionary in ChefOS.APPS:
		await _klick(_os._icons[a.id])
		await _warte(0.5)
		_soll("App öffnet: " + a.name, _os.offen != null and _os.offen.info.id == a.id)
		await _klick(_os._balken)
		await _warte(0.45)
		_soll("zurück zum Start", _os.offen == null and _os._start.visible)

	# Rechner
	await _klick(_os._icons.rechner)
	await _warte(0.5)
	for t in ["1", "2", "×", "3", "+", "0", ",", "5", "="]:
		await _klick(_knopf(_os.offen, t))
	_soll("Rechner: 12 × 3 + 0,5 = 36,5", _os.offen._anzeige.text == "36,5", _os.offen._anzeige.text)
	for t in ["AC", "7", "÷", "0", "="]:
		await _klick(_knopf(_os.offen, t))
	_soll("Rechner: durch null", _os.offen._anzeige.text == "Fehler", _os.offen._anzeige.text)
	_os.nach_hause()
	await _warte(0.4)

	# Notiz mit der Bildschirmtastatur
	await _klick(_os._icons.notizen)
	await _warte(0.5)
	var app: AppBasis = _os.offen
	var plus: Button = app.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.icon and "z_plus" in b.icon.resource_path)[0]
	await _klick(plus)
	await _warte(0.4)
	_soll("Tastatur erscheint", _os._tast_an)
	await _tippen("grüße")
	await _klick(_knopf(_os._tastatur, "Fertig"))
	await _tippen("aus dem büro")
	await _warte(1.2)
	var inhalt := FileAccess.get_file_as_string(app._datei)
	_soll("Notiz gespeichert", inhalt == "grüße\naus dem büro", inhalt.c_escape())
	_os.nach_hause()
	await _warte(0.4)
	_soll("Tastatur verschwindet", not _os._tast_an)

	# Licht wirkt in der Welt
	await _klick(_os._icons.licht)
	await _warte(0.5)
	_os.offen.find_children("*", "Button", true, false)[4].pressed.emit()
	_soll("Lichtszene Ozean", Color(Einst.hole("akzent")).b > 0.9)
	_os.offen.find_children("*", "Button", true, false)[0].pressed.emit()
	_os.nach_hause()
	await _warte(0.4)

	# Monitorgröße
	Einst.setze("monitor_groesse", 1.4)
	_soll("Monitor wächst über dem Tisch", _haupt.monitor.position.y > 1.45)
	Einst.setze("monitor_groesse", 1.0)

	# Steam-Stream: Ersatzfenster mit gleichem Namen
	if Fenster.verfuegbar() and OS.execute("which", ["xclock"]) == 0:
		var pid := OS.create_process("xclock", ["-geometry", "800x450", "-update", "1", "-title", "streaming_client"])
		await _klick(_os._icons.steamlink)
		for i in 40:
			await _warte(0.25)
			if _os.fenster.laeuft() and _os.fenster.bereit():
				break
		_soll("Steam Link findet den Stream", _os.fenster.laeuft() and Fenster.ist_stream(_os.fenster.eintrag))
		_soll("Bild kommt an", _os.fenster.textur.get_size() == Vector2(800, 450), _os.fenster.textur.get_size())
		OS.kill(pid)
		await _warte(1.0)
		_soll("Ende wird erkannt", not _os.fenster.laeuft())
		_soll("Speicher aufgeräumt", not Array(DirAccess.get_files_at("/dev/shm")).any(func(f: String) -> bool: return f.begins_with("frame-office-%d" % OS.get_process_id())))
	else:
		print("  –       Fensterspiegelung übersprungen (Helfer oder xclock fehlt)")

	# VR-Hand: zeigen, abziehen, berühren
	_os.nach_hause()
	await _warte(0.4)
	var hand: Dictionary = _haupt.spieler._hand(&"right_hand")
	var licht: Control = _os._icons.licht
	var pl: Vector2 = licht.get_global_rect().get_center()
	var mo: Schirm = _haupt.monitor
	var wo: Vector3 = mo.global_transform * Vector3((pl.x / 1920 - 0.5) * mo.mass.x, (0.5 - pl.y / 1080) * mo.mass.y, 0)
	var von := Vector3(-0.3, 1.1, 0.1)
	for a in [0.0, 0.9, 0.9, 0.1]:
		_haupt.spieler.fuehren(hand, von, (wo - von).normalized(), a, 0.0, 0.016)
		await get_tree().process_frame
	await _warte(0.4)
	_soll("Hand: Abzug öffnet App", _os.offen != null and _os.offen.info.id == "licht")
	_os.nach_hause()
	await _warte(0.4)
	# Hier zählt der vorgegebene Punkt, nicht die Kuppe des Handmodells: Das steht im Test woanders
	var modell: Variant = hand.get("modell")
	hand.erase("modell")
	for t in [0.10, 0.04, -0.01, -0.01, 0.05]:
		_haupt.spieler.fuehren(hand, wo + Vector3(t + 0.03, 0, 0), Vector3(-1, 0, 0), 0.0, 0.0, 0.016)
		await get_tree().process_frame
	if modell:
		hand["modell"] = modell
	hand.ziel.queue_free()                 # sonst hört sie später auf dieselben Tasten wie die Prüfhände
	hand.griff.queue_free()
	await _warte(0.4)
	_soll("Hand: Berühren öffnet App", _os.offen != null and _os.offen.info.id == "licht")
	_os.nach_hause()
	await _warte(0.4)

	# Studio-Schreibtisch
	var st: Studio = _haupt.studio
	for n in range(1, 7):
		for zoll in [24.0, 34.0, 50.0]:
			var fehler := _anordnung(Studio.anordnen(n, zoll), zoll)
			if fehler:
				_soll("Anordnung %d × %d Zoll" % [n, zoll], false, fehler)
	var stoesst := []
	for n in range(1, 7):                    # Halterung bei jeder Anzahl und Größe hinter den Monitoren
		for zoll in range(24, 51, 2):
			var b := zoll * 0.0254 * 0.8716
			var lagen := Studio.anordnen(n, zoll)
			var grund := Monitorarm.fehler(Monitorarm.planen(lagen, Studio.reihen_von(n), b), lagen, b)
			if grund:
				stoesst.append("%d × %d Zoll: %s" % [n, zoll, grund])
	_soll("Halterung stößt nirgends durch einen Monitor", stoesst.is_empty(), stoesst)
	Einst.setze("studio_anzahl", 6)
	await _warte(0.3)
	_soll("Sechs Monitore", st.paare().size() == 6 and st.schirme().all(func(x: Schirm) -> bool: return x in _haupt.spieler.schirme))
	var dritter: ChefOS = st.paare()[2][1]
	dritter.oeffnen("uhr")
	_os.oeffnen("rechner")
	_soll("Jeder Monitor hat seine App", dritter.offen.info.id == "uhr" and _os.offen.info.id == "rechner")
	_os.nach_hause()
	await _warte(1.0)
	Einst.setze("studio_zoll", 50.0)
	_soll("Größe folgt dem Regler", is_equal_approx(st.paare()[0][0]._quad.scale.x, 50 * 0.0254 * 0.8716))
	var feldknopf := func(t: String) -> Button: return _knopf(st._feld.ansicht, t)
	await _klick_auf(st._feld, feldknopf.call("−"))
	await _warte(0.2)
	_soll("Bedienfeld: ein Monitor weniger", st.paare().size() == 5, st.paare().size())
	Einst.setze("studio_anzahl", 2)
	await _warte(0.3)
	Einst.setze("hintergrund", 1)
	Einst.setze("hintergrund", 0)
	Einst.setze("studio_anzahl", 3)
	await _warte(1.0)
	_soll("Monitor kommt mit seiner App zurück", st.paare()[2][1].offen != null and st.paare()[2][1].offen.info.id == "uhr")
	await _klick_auf(st._feld, feldknopf.call("Hinsetzen"))
	await _warte(0.2)
	_soll("Platz am Studio", _haupt.spieler.kamera.global_position.distance_to(Vector3(2.25, 1.24, 1.70)) < 0.05, _haupt.spieler.kamera.global_position)
	Einst.setze("studio_zoll", 34.0)
	_haupt.spieler.setzen("chef")

	# FO_NUR=team,dinge prüft nur diese Teile
	var teile := {"claude": _claude, "abo": func() -> void: await load("res://skripte/pruefung_abo.gd").new().lauf(self, Ki.url("anthropic")), "team": func() -> void: await load("res://skripte/pruefung_team.gd").new().lauf(self),
		"etage": func() -> void: await load("res://skripte/pruefung_etage.gd").new().laufen(self), "oben": func() -> void: await load("res://skripte/pruefung_oben.gd").new().lauf(self), "menue": func() -> void: await load("res://skripte/pruefung_menue.gd").new().lauf(self), "sitze": func() -> void: await load("res://skripte/pruefung_sitze.gd").new().lauf(self), "durchsicht": func() -> void: await load("res://skripte/pruefung_durchsicht.gd").new().lauf(self), "poster": func() -> void: await load("res://skripte/pruefung_poster.gd").new().lauf(self), "programme": _programme, "aufgaben": _aufgaben, "apps": func() -> void: await apps.lauf(self),
		"testraum": func() -> void: await load("res://skripte/pruefung_testraum.gd").new().lauf(self),
		"kino": func() -> void: await load("res://skripte/pruefung_kino.gd").new().lauf(self),
		"wohnung": func() -> void: await load("res://skripte/pruefung_wohnung.gd").new().lauf(self),
		"text": func() -> void: await load("res://skripte/pruefung_text.gd").new().lauf(self),
		"steuern": func() -> void: await load("res://skripte/pruefung_programme.gd").new().lauf(self),
		"eingaben": _eingaben_neu, "teleport": _teleport, "dinge": func() -> void: await PruefungDinge.new().lauf(self, _haupt)}
	for t: String in teile:
		if not OS.get_environment("FO_NUR") or t in OS.get_environment("FO_NUR").split(","):
			await (teile[t] as Callable).call()

	# Leistungsregelung
	var l := Leistung.new(_haupt.welt, false)
	_soll("Regler: ruckelt es, wird es einfacher", l.entscheiden(1, 0.2, 0.5, 100.0) == 2)
	_soll("Regler: danach erst abwarten", range(5).all(func(_i: int) -> bool: return l.entscheiden(2, 0.0, 0.3, 110.0) == 2))
	_soll("Regler: mit Luft wieder schöner", l.entscheiden(2, 0.0, 0.3, 300.0) == 1)
	_soll("Regler: unter Volllast nicht hochschalten", range(9).all(func(_i: int) -> bool: return l.entscheiden(2, 0.0, 0.8, 900.0) == 2))
	_soll("Regler: Grenzen", l.entscheiden(4, 1.0, 2.0, 900.0) == 4)
	l.free()
	mo._aktiv_bis = 0
	await _warte(1.5)
	var vorher := mo.gezeichnet
	await _warte(2.0)
	_soll("Chef-PC ruht, wenn nichts passiert", mo.gezeichnet - vorher <= 20, mo.gezeichnet - vorher)

	# Bewegung stößt an Möbel
	var s: Spieler = _haupt.spieler
	for i in 400:
		s._gehen(Vector3(-0.05, 0, 0))
	_soll("Schreibtisch hält auf", s.kamera.global_position.x > -0.7, s.kamera.global_position)
	for i in 400:
		s._gehen(Vector3(0.05, 0, 0.02))
	_soll("Wände halten auf", Grundriss.innen(Vector2(s.kamera.global_position.x, s.kamera.global_position.z)))

	print("PRUEFUNG BESTANDEN" if _fehler == 0 else "PRUEFUNG FEHLGESCHLAGEN: %d" % _fehler)
	if _attrappe > 0:
		OS.kill(_attrappe)
	get_tree().quit(0 if _fehler == 0 else 1)


func _warte_auf(was: Callable, s := 6.0) -> bool:
	var ende := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < ende:
		if was.call():
			return true
		await get_tree().process_frame
	return false


const PORT := 18473
var _attrappe := -1


## Claude-App gegen eine nachgebaute Schnittstelle
func _claude() -> void:
	var skript := ProjectSettings.globalize_path("res://werkzeuge/ki_attrappe.py")
	if OS.execute("which", ["python3"]) != 0 or not FileAccess.file_exists(skript):
		print("  –       KI-Prüfung übersprungen")
		return
	_attrappe = OS.create_process("python3", [skript, str(PORT)])
	await _warte(1.0)
	var url := "http://127.0.0.1:%d/v1" % PORT
	Ki.setze_url("anthropic", url)
	Ki.setze_schluessel("anthropic", "falsch")
	_soll("Falscher Key wird erkannt", "nimmt den API-Key nicht an" in await Ki.modelle_laden("anthropic"))
	Ki.setze_schluessel("anthropic", "")
	await _klick(_os._icons.claude)
	await _warte(0.5)
	var app: AppBasis = _os.offen
	_soll("Claude fragt nach dem Key", app._einrichten.visible)
	Ki.setze_schluessel("anthropic", "test-key")
	_soll("Claude ist eingerichtet", await _warte_auf(func() -> bool: return not app._einrichten.visible and "Sonnet" in app._modellknopf.text), app._modellknopf.text)
	_soll("Key nur für den Benutzer lesbar", FileAccess.get_unix_permissions(Ki._datei()) == (FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER))
	var texte := func() -> String: return "\n".join(app._chat._liste.find_children("*", "RichTextLabel", true, false).map(func(r: RichTextLabel) -> String: return r.get_parsed_text()))
	app._chat._feld.text = "Moin"
	app._chat._abschicken()
	_soll("Claude antwortet", await _warte_auf(func() -> bool: return not app._g.laeuft) and "Hallo! Du hast geschrieben: Moin" in texte.call(), texte.call())
	app._chat._feld.text = "Führ einen Befehl aus"
	app._chat._abschicken()
	_soll("Befehl wartet auf Erlaubnis", await _warte_auf(func() -> bool: return app._frage.visible) and app._frage_text.text == "echo hallo-welt")
	await _klick(_knopf(app._frage, "Ablehnen"))
	_soll("Abgelehnt heißt nicht ausgeführt", await _warte_auf(func() -> bool: return not app._g.laeuft) and "abgelehnt" in texte.call() and not "Ergebnis: hallo-welt" in texte.call(), texte.call())
	app._chat._feld.text = "Nochmal den Befehl"
	app._chat._abschicken()
	await _warte_auf(func() -> bool: return app._frage.visible)
	await _klick(_knopf(app._frage, "Erlauben"))
	_soll("Erlaubt heißt ausgeführt", await _warte_auf(func() -> bool: return not app._g.laeuft) and "Ergebnis: hallo-welt" in texte.call(), texte.call())
	app._chat._feld.text = "Schau auf den Monitor"
	app._chat._abschicken()
	_soll("Claude sieht den Monitor", await _warte_auf(func() -> bool: return not app._g.laeuft) and "+Bild" in texte.call(), texte.call())
	# Mitten in der Antwort einen neuen Chat anfangen: beide bleiben für sich
	var erster: ClaudeSitzung = app._s
	var lang := "Lang " + "wort ".repeat(300)
	app._chat._feld.text = lang
	app._chat._abschicken()
	await _warte_auf(func() -> bool: return erster.live.length() > 20)
	app._neu()
	_soll("Neuer Chat geht, während der alte antwortet", app._s != erster and erster.laeuft and app._s.zeilen.is_empty() and not app._chat._laeuft)
	app._chat._feld.text = "Zweiter Chat"
	app._chat._abschicken()
	_soll("Neuer Chat bekommt seine Antwort", await _warte_auf(func() -> bool: return not app._s.laeuft) and "Zweiter Chat" in texte.call() and not "Lang wort" in texte.call(), texte.call().left(300))
	app._laden(erster.kennung)
	await _warte_auf(func() -> bool: return not app._s.laeuft, 20.0)
	var vorher: String = texte.call()
	var id: String = app._s.kennung
	app._neu()
	await _warte(0.2)
	app._laden(id)
	await _warte(0.2)
	_soll("Zurück im Chat steht alles wie vorher", texte.call() == vorher and "Lang wort" in vorher and not "Zweiter Chat" in vorher, [vorher.length(), texte.call().length()])
	# Anhalten: Das Stück bleibt stehen, auch nach dem Neuladen von der Platte, und es geht danach weiter
	app._neu()
	app._chat._feld.text = lang
	app._chat._abschicken()
	await _warte_auf(func() -> bool: return app._s.live.length() > 20)
	app._chat._senden.pressed.emit()
	_soll("Anhalten beendet die Antwort", await _warte_auf(func() -> bool: return not app._s.laeuft) and app._s.zeilen.size() == 3 and app._s.zeilen[1].art == "ki", app._s.zeilen.size())
	vorher = texte.call()
	id = app._s.kennung
	app._neu()
	_soll("Leerer Chat bleibt nach dem Anhalten leer", await _warte_auf(func() -> bool: return not ClaudeSitzung.offen.has(id)) and app._s.zeilen.is_empty())
	app._laden(id)
	_soll("Angehaltener Chat unverändert", texte.call() == vorher)
	# Zweiter Monitor zeigt denselben Chat
	var zwei: AppBasis = load("res://skripte/apps/claude.gd").new()
	zwei.os = _os
	zwei.info = app.info
	_os.add_child(zwei)
	zwei.bauen()
	zwei._laden(id)
	app._chat._feld.text = "Weiter bitte"
	app._chat._abschicken()
	_soll("Nach dem Anhalten geht es weiter", await _warte_auf(func() -> bool: return not app._s.laeuft) and app._s.zeilen[-1].art == "ki" and "Weiter bitte" in app._s.zeilen[-1].text, app._s.zeilen[-1])
	_soll("Zwei Monitore zeigen dasselbe", zwei._s == app._s and "\n".join(zwei._chat._liste.find_children("*", "RichTextLabel", true, false).map(func(r: RichTextLabel) -> String: return r.get_parsed_text())) == texte.call())
	# Rückfrage gehört zu ihrem Chat
	app._chat._feld.text = "Führ einen Befehl aus"
	app._chat._abschicken()
	await _warte_auf(func() -> bool: return app._frage.visible)
	app._neu()
	_soll("Rückfrage bleibt in ihrem Chat", not app._frage.visible and zwei._frage.visible)
	app._laden(id)
	_soll("Rückfrage ist beim Zurückkommen da", app._frage.visible)
	# Löschen, während er wartet
	ClaudeSitzung.archiv().loeschen(id)
	await _warte(0.6)
	_soll("Gelöschter Chat bleibt weg", app._s.kennung != id and zwei._s.kennung != id and not ClaudeSitzung.archiv().kennt(id) and not FileAccess.file_exists(ClaudeSitzung.ORDNER.path_join(id + ".json")))
	zwei.queue_free()
	await _warte(0.1)
	# Schalter „Alles erlauben“
	app._erlauben.button_pressed = true
	_soll("Alles erlauben ist gespeichert", Einst.hole("claude_alles_erlauben"))
	app._chat._feld.text = "Führ einen Befehl aus"
	app._chat._abschicken()
	_soll("Alles erlauben führt ohne Rückfrage aus", await _warte_auf(func() -> bool: return not app._s.laeuft) and not app._frage.visible and "Ergebnis: hallo-welt" in texte.call(), texte.call())
	Einst.setze("claude_alles_erlauben", false)
	_soll("Schalter folgt der Einstellung", not app._erlauben.button_pressed)
	app._s.immer = false
	app._chat._feld.text = "Führ einen Befehl aus"
	app._chat._abschicken()
	_soll("Ohne Schalter fragt Claude nach", await _warte_auf(func() -> bool: return not app._s.frage.is_empty()))
	app._erlauben.button_pressed = true
	_soll("Einschalten beantwortet die offene Rückfrage", await _warte_auf(func() -> bool: return not app._s.laeuft) and app._s.frage.is_empty() and not app._frage.visible)
	Einst.setze("claude_alles_erlauben", false)
	Einst.setze("claude_zugriff", false)
	app._stand()
	_soll("Zugriff abschaltbar", app._g.werkzeuge.is_empty())
	Einst.setze("claude_zugriff", true)
	app._stand()
	_os.nach_hause()
	await _warte(0.4)


func _programme() -> void:
	if not Fenster.verfuegbar() or OS.execute("which", ["xclock"]) != 0:
		return
	var o := OS.get_environment("HOME").path_join(".local/share/applications")
	DirAccess.make_dir_recursive_absolute(o)
	var f := FileAccess.open(o.path_join("probe-uhr.desktop"), FileAccess.WRITE)
	f.store_string("[Desktop Entry]\nType=Application\nName=Probe-Uhr\nExec=xclock -geometry 640x360 -title ProbeUhr %U\nIcon=\n")
	f.close()
	var p: Dictionary = {}
	for e in Programme.liste(true):
		if e.name == "Probe-Uhr":
			p = e
	_soll("Linux-Programm gefunden", p.get("befehl", "") == "xclock -geometry 640x360 -title ProbeUhr", p)
	if p.is_empty():
		return
	for i in 6:
		Programme.hinzufuegen({"id": "x%d" % i, "name": "Programm %d" % i, "befehl": "true", "symbol": "", "terminal": false})
	Programme.hinzufuegen(p)
	await _warte(0.2)
	_soll("Startseite bekommt eine zweite Seite", _os._start.seitenzahl == 2, _os._start.seitenzahl)
	_os._start.blaettern(1)
	await _warte(0.5)
	await _klick(_os._icons["linux:probe-uhr.desktop"])
	_soll("Programm läuft auf dem Monitor", await _warte_auf(func() -> bool: return _os.offen != null and _os.fenster.laeuft() and _os.fenster.textur.get_width() == 640, 12.0))
	var e: Dictionary = _os.fenster.eintrag.duplicate()
	_os.fenster.trennen("")
	_os.nach_hause()
	await _warte(0.4)
	_haupt.schweben(e, p)
	var s: SchwebeSchirm = _haupt.schwebende[0]
	_soll("Programm schwebt im Raum", await _warte_auf(func() -> bool: return s.quelle.textur.get_width() == 640))
	for w: float in [0.0, 0.5, 0.85]:
		s.woelbung = w
		s.formen()
		for u: Vector2 in [Vector2(0.1, 0.2), Vector2(0.5, 0.5), Vector2(0.93, 0.8)]:
			var ziel := s._quad.global_transform * s._punkt(u.x - 0.5, (0.5 - u.y) * s.mass.y)
			var von: Vector3 = _haupt.spieler.kamera.global_position
			var t := s.treffer(von, (ziel - von).normalized())
			_soll("Wölbung %.2f: Strahl trifft %s" % [w, u], t and (t.pixel as Vector2).distance_to(u) < 0.01, t)
			var b := s.finger(ziel + s._quad.global_basis.z * 0.0)
			_soll("Wölbung %.2f: Finger" % w, b and (b.pixel as Vector2).distance_to(u) < 0.01 and absf(b.tiefe) < 0.002, b)
	await _klick_auf(s.leiste, _knopf(s.leiste.ansicht, "+"))
	_soll("Schwebefenster wächst", s.breite > 1.5, s.breite)
	await _klick_auf(s.leiste, _knopf(s.leiste.ansicht, "Schließen"))
	await _warte(0.3)
	_soll("Schwebefenster geschlossen", _haupt.schwebende.is_empty())
	OS.kill(int(e.get("pid", 0))) if int(e.get("pid", 0)) > 0 else null
	for a: Dictionary in Programme.auf_startseite().duplicate():
		Programme.entfernen(a.id)


## Schwebende Tastatur, Weitergabe der Controller, ruhiger Zeiger, Handmenü
func _eingaben_neu() -> void:
	var h: Node3D = get_tree().current_scene
	var ta: SchwebeTastatur = h.tastatur
	var e := MitschriftSchirm.new()
	add_child(e)
	ta.ziel = func() -> Schirm: return e
	Einst.setze("tastatur_layout", "de")
	ta.seite = "tasten"
	ta.auf()
	ta._bauen()
	var tippe := func(name_: String) -> void:
		for i in ta._tasten.size():
			var t: Dictionary = ta._tasten[i].t
			if t and (t.normal == name_ or t.name == name_):
				ta.druecken(true, ta._tasten[i].r.get_center())
				ta.druecken(false, ta._tasten[i].r.get_center())
				return
	for k in ["Umschalt", "h", "a", "´", "e", "Alt Gr", "q", "ß", "Rück", "Strg", "c", "Enter"]:
		tippe.call(k)
	_soll("Schwebende Tastatur schreibt", e.text == "Haé@ß" and e.codes.has(KEY_BACKSPACE) and e.codes.has(KEY_ENTER), [e.text, e.codes])
	_soll("Strg kommt an", e.codes.has(KEY_CTRL) and not e.text.contains("c"))
	# Beide Hände gleichzeitig: zwei Tasten bleiben getrennt
	var a := ta._tasten.filter(func(x: Dictionary) -> bool: return x.t and x.t.normal in ["f", "j"])
	ta.druecken(true, a[0].r.get_center())
	ta.druecken(true, a[1].r.get_center())
	ta.druecken(false, a[0].r.get_center())
	_soll("Zwei Finger, zwei Tasten", ta._unten.size() == 1 and e.text.ends_with("fj"), e.text)
	ta.druecken(false, a[1].r.get_center())
	var layouts := []
	for id: String in Tastenlayout.NAMEN:
		Einst.setze("tastatur_layout", id)
		layouts.append(ta._tasten.filter(func(x: Dictionary) -> bool: return x.t and not x.t.name).map(func(x: Dictionary) -> String: return x.t.normal).slice(12, 18))
	_soll("Belegungen unterscheiden sich", layouts.size() == 5 and layouts[0] != layouts[1] and layouts[1] != layouts[3], layouts)
	Einst.setze("tastatur_layout", "de")
	ta.ziel = func() -> Schirm: return h.monitor
	ta.zu()
	e.queue_free()
	# Fernbedienung
	var st := Steuerung.new(h.spieler)
	add_child(st)
	st.set_process(false)
	var q := MitschriftQuelle.new()
	add_child(q)
	st.nehmen(q, "fern")
	var w := {"ls": Vector2.ZERO, "rs": Vector2(0, 0.9), "lt": 0.0, "rt": 0.0, "lg": 0.0, "rg": 0.0, "a": false, "b": false, "x": false, "y": false, "lk": false, "rk": false, "menue": false}
	st.auswerten(w, 0.02)
	w.rs = Vector2.ZERO
	st.auswerten(w, 0.02)
	w.a = true
	st.auswerten(w, 0.02)
	w.a = false
	st.auswerten(w, 0.02)
	_soll("Fernbedienung: hoch und Enter", q.tasten == [KEY_UP, KEY_ENTER], q.tasten)
	_soll("Controller gehört dem Programm", h.spieler.tasten_belegt)
	w.lg = 1.0
	w.rg = 1.0
	for i in 30:
		st.auswerten(w, 0.02)
	_soll("Beide Greiftasten geben ihn zurück", st.art == "" and not h.spieler.tasten_belegt)
	Steuerung.jetzt = h.steuerung
	st.queue_free()
	q.queue_free()
	# Zeiger: Beim Drücken kippt die Hand, der Klick bleibt trotzdem am Ziel
	var hand := {"spur": [], "halt": null, "halt_seit": 0}
	var s: Schirm = h.monitor
	for i in 12:
		h.spieler._ruhig(hand, s, Vector2(500, 500), 0.0, false)
		await get_tree().create_timer(0.012).timeout
	var p := Vector2.ZERO
	for i in 6:
		p = h.spieler._ruhig(hand, s, Vector2(500 + i * 4, 500 + i * 3), 0.2 + i * 0.12, i > 3)
		await get_tree().create_timer(0.012).timeout
	_soll("Klick bleibt am Ziel", p.distance_to(Vector2(500, 500)) < 2.0, p)
	for i in 10:
		p = h.spieler._ruhig(hand, s, Vector2(560 + i * 20, 520), 0.9, true)
	_soll("Weites Ziehen folgt der Hand", p.x > 600, p)
	# Handmenü und schwebendes OS
	var m: HandMenue = h.spieler.menue_tafel
	m.umschalten(null)
	for r in ["schnell", "orte", "fenster", "raum"]:
		m._zeigen(r)
		await get_tree().process_frame
	_soll("Handmenü hat alle Seiten", m.visible and m._inhalt.get_child_count() > 3)
	m.umschalten(null)
	var f: SchwebeSchirm = h.os_fenster("rechner")
	await _warte(0.5)
	_soll("Schwebendes Chef-OS mit App", (f.inhalt as ChefOS).offen != null and f in h.schwebende)
	f.beenden()
	await _warte(0.2)
	var bild := Image.create_empty(400, 300, false, Image.FORMAT_RGB8)
	bild.save_png("user://probe.png")
	h.bild_aufhaengen(ProjectSettings.globalize_path("user://probe.png"))
	_soll("Bild hängt und wird gemerkt", h.schwebende.size() == 1 and (Einst.hole("bilder") as Array).size() == 1)
	h.schwebende[0].beenden()
	_soll("Bild wieder weg", (Einst.hole("bilder") as Array).is_empty())
	# Startpunkt
	Einst.setze("startpunkt", "kantine")
	h.spieler.zum_start()
	_soll("Startpunkt wählbar", Grundriss.zimmer(Vector2(h.spieler.kamera.global_position.x, h.spieler.kamera.global_position.z)) == "kantine", h.spieler.kamera.global_position)
	Einst.setze("startpunkt", "chef")
	h.spieler.zum_start()


class MitschriftSchirm:
	extends Schirm
	var text := ""
	var codes := []

	func taste(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed:
			if e.unicode:
				text += char(e.unicode)
			else:
				codes.append(e.keycode)


class MitschriftQuelle:
	extends Fensterspiegel
	var tasten := []

	func _init() -> void:
		set_process(false)

	func _ready() -> void:
		set_process(false)

	func laeuft() -> bool:
		return true

	func taste(e: InputEventKey) -> void:
		if e.pressed:
			tasten.append(e.keycode)


class MitschriftRohr:
	extends Fensterspiegel
	var befehle := []

	func _init() -> void:
		set_process(false)

	func _senden(z: String) -> void:
		befehle.append(z)


## Was gedrückt wurde, muss genau so wieder losgelassen werden, sonst kommt jeder Kleinbuchstabe nur einmal an
func _tasten_ins_programm() -> void:
	var q := MitschriftRohr.new()
	var druck := func(code: Key, z: String, um := false, strg := false) -> void:
		var t := {"keycode": code, "physisch": code}
		for an in [true, false]:
			q.taste(Tastenlayout.ereignis(t, an, z, um, strg))
	for i in 2:
		druck.call(KEY_A, "a")
	_soll("Programm: Kleinbuchstaben werden losgelassen", q.befehle == ["k 97 1", "k 97 0", "k 97 1", "k 97 0"], q.befehle)
	q.befehle.clear()
	druck.call(KEY_A, "A", true)
	druck.call(KEY_1, "!", true)
	druck.call("Ü".unicode_at(0) as Key, "ü")
	_soll("Programm: Großbuchstaben, Zeichen und Umlaute", q.befehle == ["k 65 1", "k 65 0", "k 33 1", "k 33 0", "k 252 1", "k 252 0"], q.befehle)
	q.befehle.clear()
	druck.call(KEY_C, "", false, true)
	druck.call(KEY_C, "", true, true)
	_soll("Programm: Strg+C ohne Umschalt", q.befehle == ["k 99 1", "k 99 0", "k 67 1", "k 67 0"], q.befehle)
	q.befehle.clear()
	q.eintrag = {"klasse": "Steam", "titel": "streaming_client"}
	druck.call(KEY_A, "a")
	_soll("Stream: Tasten werden losgelassen", q.befehle == ["c 38 1", "c 38 0"], q.befehle)
	q.eintrag = {}
	q.free()


## Taskmanager: Zuordnung an einer nachgestellten Prozessliste
func _chefos() -> void:
	var zeilen := Fenster.auswerten(":7\t0x1\t1280\t720\tFrameOffice-twitch\tTwitch\t80\t70\t0x0\t0\t0\n" +
		":8\t0x1\t1920\t1080\tChrome\tFremd\t11\t10\t0x0\t0\t0\n" +
		":7\t0x2\t380\t210\tFrameOffice-twitch\tDialog\t80\t70\t0x1\t1\t0\n" +
		":7\t0x3\t2500\t1600\tChrome\tMenü\t80\t70\t0x1\t0\t1\n")
	var start := {"web": "https://www.twitch.tv", "klasse": "FrameOffice-twitch"}
	_soll("Fenster nach Sitzung statt Größe", Programme.auswahl(zeilen, {}, ":7", 70, start, false, 0) == zeilen[0])
	_soll("Nur neue Fenster desselben Profils", Programme.auswahl(zeilen, {":7/0x1": true}, ":7", 70, start, false, 0) == zeilen[2])
	_soll("Keine Eingaben an einen fremden Browser", not Programme.auswahl(zeilen, {}, ":8", 70, start, false, 0))
	_soll("Wiederverwendete XID mit anderer PID", not Programme.gleich(zeilen[0], zeilen[0].merged({"xpid": 99}, true)))
	var f := zeilen[0].merged({"app": start})
	_soll("Steam Link übernimmt keine Web-App", not Fenster.ist_stream(f.merged({"titel": "Steam Link"}, true)))
	_soll("Steam Link überspringt Browserprofile", not Fenster.ist_stream(zeilen[0].merged({"titel": "Moonlight"}, true)))
	_soll("Steam-Stream und Moonlight werden erkannt", Fenster.ist_stream({"klasse": "Steam", "titel": "streaming_client"}) and Fenster.ist_stream({"klasse": "com.moonlight_stream.Moonlight", "titel": "Desktop"}))
	_soll("Kein fremder Musikspieler", Steuerung._passend(f, [{"id": "org.mpris.MediaPlayer2.chromium.instance11"}]).is_empty())
	_soll("Passender Musikspieler", not Steuerung._passend(f, [{"id": "org.mpris.MediaPlayer2.chromium.instance80"}]).is_empty())
	var link := "https://claude.ai/oauth/authorize?code_challenge=" + "a".repeat(900) + "&state=probe"
	_soll("Nur vollständige Anmeldelinks", Abo.anmeldelink(link).is_empty() and Abo.anmeldelink("Login " + link + "\n") == link)
	_soll("Fremde Anmeldeseiten ablehnen", not Programme.anmeldung_ok(link.replace("claude.ai", "claude.ai.example.org")))
	var app: AppBasis = load("res://skripte/apps/chatgpt.gd").new()
	_soll("ChatGPT im eigenen Profil", app.vorgabe().id == "web:chatgpt" and app.vorgabe().web == "https://chatgpt.com/")
	app.free()
	_soll("Eigene App als Projekt", Team.art_raten("Bitte Chef-OS erweitern") == "office" and Team.art_raten("Frame Office verbessern") == "office" and Projekt.art({"art": "office"}) == "office")
	_soll("Office-Kontext statt Spielvorgaben", Werk.REGEL_OFFICE in Werk.fuer_art(WerkCloud.SYSTEM, "office") and Werk.REGEL_SPIEL not in Werk.fuer_art(WerkSchleife.SYSTEM, "office"))
	var rest := {"art": "eigen", "system": false, "name": "Browser", "fenster": {}, "seit": 80, "geprueft": false}
	_soll("Unvollständige Fensterliste schützt laufende Apps", not Aufgaben.aufraeumbar(rest))
	_soll("Startphase geschützt", not Aufgaben.aufraeumbar(rest.merged({"geprueft": true, "seit": 2}, true)))


func _aufgaben() -> void:
	_tasten_ins_programm()
	_chefos()
	var roh := "1000\n==\n" + "\n".join(["10 1 1000 900 0.5 9000 steam steam -tenfoot", "20 1 1000 60 2.0 50000 gamescope gamescope --backend headless -W 1 -- sh -c flatpak run org.example.Malen",
		"21 20 1000 60 3.0 90000 malen /app/bin/malen", "30 1 1000 50 1.0 40000 gamescope gamescope --backend headless -- xclock", "31 30 1000 50 1.0 20000 xclock xclock", "40 1 1000 50 1.0 20000 bwrap bwrap --args", "41 40 1000 50 9.0 70000 radio radio", "50 1 0 5 0 10 root root"]) + \
		"\n==\n30\tUhr\tD::5\t\n31\tUhr\tD::9\t\n==\n40 41 org.example.Radio\n"
	var f: Array[Dictionary] = [{"display": ":9", "id": "0x1", "titel": "xclock", "breite": 640, "hoehe": 360}]
	var l := Aufgaben.auswerten(roh, f, 99, false)
	_soll("Taskmanager: drei Programme", l.map(func(x: Dictionary) -> String: return "%s/%s/%d" % [x.name, x.art, x.pids.size()]) == ["Uhr/eigen/2", "Malen/rest/2", "Radio/flatpak/2"], l)
	_soll("Taskmanager: Fenster gefunden", not l[0].fenster.is_empty() and l[1].fenster.is_empty())
	l = Aufgaben.auswerten(roh, f, 99, true)
	_soll("Taskmanager: Steam ist geschützt", l.any(func(x: Dictionary) -> bool: return x.name == "steam" and x.system))
	var e := await Shell.warte(["sh", "-c", "x=5; printf '%s|' \"$x  \\\\\" $(echo a b) `echo c`; exit 3"])
	_soll("Befehle kommen unverändert an", e.text == "5  \\|a|b|c|" and e.code == 3, e)
	# Echt: ein Programm ohne Fenster starten und beenden
	var pid := OS.create_process("sh", ["-c", "export FRAME_OFFICE_PROGRAMM=Probe; sleep 300 & sleep 300"])
	await _warte(1.2)
	l = await Aufgaben.liste()
	var da := l.filter(func(x: Dictionary) -> bool: return x.name == "Probe")
	_soll("Taskmanager: findet ein unsichtbares Programm", da.size() == 1 and da[0].art == "eigen" and not da[0].fenster, l)
	if da:
		Aufgaben.beenden(da[0])
		_soll("Taskmanager: beendet es ganz", await _warte_auf(func() -> bool: return OS.execute("sh", ["-c", "pgrep -r R,S,D -s %d" % pid]) != 0, 6.0))


func _teleport() -> void:
	var s: Spieler = _haupt.spieler
	var b := Grundriss.bahn(Vector3(-3.6, 1.2, -1.6), Vector3(0.3, 0.1, 1.0).normalized())
	_soll("Teleport findet freien Boden", b.ziel != null and Grundriss.frei(Vector2(b.ziel.x, b.ziel.z)), b.ziel)
	b = Grundriss.bahn(Vector3(-4.2, 1.2, 0.0), Vector3(-1, 0.3, 0))
	_soll("Teleport geht nicht durch Wände", b.ziel == null, b.ziel)
	s.springen(Vector3(-3.6, 0, 0.5), 0.0)
	_soll("Versetzt", s.kamera.global_position.distance_to(Vector3(-3.6, 1.68, 0.5)) < 0.05, s.kamera.global_position)
	s.menue_tafel.umschalten(null)
	s.menue_tafel._zeigen("orte")
	await _warte(0.2)
	await _klick_auf(s.menue_tafel, _knopf(s.menue_tafel.ansicht, "Studio-Tisch"))
	await _warte(0.2)
	_soll("Reisemenü", s.kamera.global_position.distance_to(Vector3(2.25, 1.24, 1.70)) < 0.05 and not s.menue_tafel.visible, s.kamera.global_position)
	s.auf_hoehe(1.45)
	_soll("Augenhöhe einstellbar", absf(s.augenhoehe() - 1.45) < 0.01, s.augenhoehe())
	Einst.setze("kopfhoehe", 0.0)
	_soll("Flatpak startet mit X11", "--nosocket=wayland" in Programme.fuer_x11("/usr/bin/flatpak run --branch=stable org.example.App"))
	s.setzen("chef")
