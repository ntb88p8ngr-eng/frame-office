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
			if Fenster.laeuft() and Fenster.textur.get_width() > 0:
				break
		_soll("Steam Link findet den Stream", Fenster.laeuft() and Fenster.ist_stream(Fenster.eintrag))
		_soll("Bild kommt an", Fenster.textur.get_size() == Vector2(800, 450), Fenster.textur.get_size())
		OS.kill(pid)
		await _warte(1.0)
		_soll("Ende wird erkannt", not Fenster.laeuft())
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
	for t in [0.10, 0.04, -0.01, -0.01, 0.05]:
		_haupt.spieler.fuehren(hand, wo + Vector3(t + 0.03, 0, 0), Vector3(-1, 0, 0), 0.0, 0.0, 0.016)
		await get_tree().process_frame
	await _warte(0.4)
	_soll("Hand: Berühren öffnet App", _os.offen != null and _os.offen.info.id == "licht")
	_os.nach_hause()
	await _warte(0.4)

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
	_soll("Wände halten auf", Spieler.RAUM.has_point(Vector2(s.kamera.global_position.x, s.kamera.global_position.z)))

	print("PRUEFUNG BESTANDEN" if _fehler == 0 else "PRUEFUNG FEHLGESCHLAGEN: %d" % _fehler)
	get_tree().quit(0 if _fehler == 0 else 1)
