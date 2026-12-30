extends AppBasis
## Holt den Stream des vorinstallierten Steam auf den Monitor.

var _seite: Control
var _bild: Betrachter
var _status: Label
var _erklaerung: Label
var _start: Button
var _suche: Timer
var _warten := false
var _mond: Control                 ## Karte für Moonlight
var _mond_text: Label
var _mond_pc: LineEdit
var _mond_knopf: Button
var _link_text: Label
var _link_knopf: Button
var _mond_koppeln: Button
var _mond_laeuft := false


func bauen() -> void:
	_seite = Control.new()
	_seite.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_seite)
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(PRESET_FULL_RECT)
	_seite.add_child(mitte)
	var v := UI.spalte(22)
	v.custom_minimum_size.x = 980
	mitte.add_child(v)
	var i := UI.bildflaeche(load("res://icons/steamlink.svg"))
	i.custom_minimum_size = Vector2(130, 130)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.add_child(i)
	_status = UI.text("", 50, 720)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status)
	_erklaerung = UI.text("", 29, 420, UI.LEISE)
	_erklaerung.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_erklaerung.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_erklaerung)
	var z := UI.zeile(20)
	z.alignment = BoxContainer.ALIGNMENT_CENTER
	_start = UI.knopf("Steam öffnen", _steam, true, 32)
	z.add_child(_start)
	z.add_child(UI.knopf("Anderes Fenster wählen", func() -> void: os.oeffnen("fenster"), false, 32))
	v.add_child(z)
	v.add_child(_mondkarte())
	_bild = Betrachter.new(os)
	_bild.visible = false
	add_child(_bild)
	_suche = Timer.new()
	_suche.wait_time = 1.5
	_suche.timeout.connect(_suchen)
	add_child(_suche)
	os.fenster.getrennt.connect(func(grund: String) -> void:
		if _bild.visible:
			_bild.visible = false
			_seite.visible = true
			_warten = true
			if os.offen == self:
				os.leiste_zeigen(true)
				_text("Nicht verbunden", grund + "\nTippe auf „Verbinden“, um den Stream wieder zu holen.")
				_start.text = "Verbinden")


## Der eigene Weg zum PC: Moonlight ist ein normales Fenster und läuft neben jeder VR-App weiter
func _mondkarte() -> Control:
	var k := UI.karte(30, UI.KARTE, 34)
	var v := UI.spalte(14)
	k.add_child(v)
	v.add_child(UI.text("PC-Stream, der im Büro weiterläuft", 34, 700))
	var s := UI.zeile(14)
	v.add_child(s)
	_link_text = UI.text("", 25, 430, UI.LEISE)
	_link_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_link_text.size_flags_horizontal = SIZE_EXPAND_FILL
	s.add_child(_link_text)
	_link_knopf = UI.knopf("", _link_los, true, 28)
	_link_knopf.size_flags_vertical = SIZE_SHRINK_CENTER
	s.add_child(_link_knopf)
	v.add_child(UI.trenner())
	_mond_text = UI.text("", 25, 430, UI.LEISE)
	_mond_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_mond_text)
	var z := UI.zeile(14)
	v.add_child(z)
	_mond_pc = LineEdit.new()
	_mond_pc.placeholder_text = "Name oder IP deines PCs"
	_mond_pc.text = Einst.hole("moonlight_pc")
	_mond_pc.size_flags_horizontal = SIZE_EXPAND_FILL
	_mond_pc.text_changed.connect(func(t: String) -> void: Einst.setze("moonlight_pc", t.strip_edges()))
	z.add_child(_mond_pc)
	_mond_knopf = UI.knopf("", _mond_los, true, 28)
	z.add_child(_mond_knopf)
	_mond_koppeln = UI.knopf("Koppeln", func() -> void: _mond_start(""), false, 28)
	z.add_child(_mond_koppeln)
	var y := UI.zeile(14)
	y.add_child(UI.dehnen(UI.text("Beim Start von Frame Office verbinden", 27, 480)))
	y.add_child(UI.schalter(Einst.hole("moonlight_start"), func(w: bool) -> void: Einst.setze("moonlight_start", w)))
	v.add_child(y)
	_mond = k
	return k


static func moonlight(neu := false) -> Dictionary:
	for e in Programme.liste(neu):
		if "moonlight" in String(e.befehl).to_lower():
			return e
	return {}


func _mond_stand(neu := false) -> void:
	var da := not moonlight(neu).is_empty()
	_mond_knopf.text = "Verbinden" if da else "Moonlight installieren"
	_mond_pc.visible = da
	_mond_koppeln.visible = da
	_mond_text.text = "Moonlight: Auf dem PC brauchst du dafür Sunshine. Einmal „Koppeln“, dann „Verbinden“." if da else \
		"Oder Moonlight (kostenlos, von Flathub). Auf dem PC brauchst du dafür Sunshine."
	var link := FileAccess.file_exists(_link_pfad())
	_link_knopf.text = "Steam Link starten" if link else "Steam Link holen"
	_link_text.text = "SteamVR lässt nur eine VR-App gleichzeitig zu, darum endet dein Stream beim Start. Steam Link als eigenes Fenster läuft hier im Büro weiter." + \
		("" if link else " Geholt wird Valves ARM64-Fassung, direkt von Valve und mit geprüfter Signatur. Ob sie auf der Brille läuft, ist noch nicht erprobt.")


static func _link_pfad() -> String:
	return OS.get_environment("HOME").path_join(".local/share/SteamLink/steamlink.sh")


static func _skript(name_: String) -> String:
	var p := OS.get_executable_path().get_base_dir().path_join(name_)
	return p if FileAccess.file_exists(p) else ProjectSettings.globalize_path("res://").path_join("../starter/" + name_).simplify_path()


## Steam Link als normales Programm: läuft in seiner eigenen Umgebung und erscheint auf dem Monitor
func _link_los() -> void:
	if _mond_laeuft:
		return
	_mond_laeuft = true
	if not FileAccess.file_exists(_link_pfad()):
		_link_text.text = "Lade Steam Link von Valve …"
		var aus := []
		var code := [1]
		var id := WorkerThreadPool.add_task(func() -> void:
			code[0] = OS.execute("sh", ["-c", "unset LD_PRELOAD LD_LIBRARY_PATH; bash " + Programme._q(_skript("steamlink-holen.sh"))], aus, true))
		while not WorkerThreadPool.is_task_completed(id):
			await get_tree().create_timer(0.5).timeout
		WorkerThreadPool.wait_for_task_completion(id)
		if code[0] != 0:
			_mond_laeuft = false
			_link_text.text = "Das hat nicht geklappt: " + "".join(aus).strip_edges().right(300)
			return
	_link_text.text = "Steam Link startet …"
	var auftrag := {}
	var f: Dictionary = await Programme.starten({"name": "Steam Link", "befehl": "bash " + Programme._q(_skript("steamlink-start.sh")) + " --size 1600x900", "symbol": "", "terminal": false}, "", auftrag)
	_mond_laeuft = false
	if f.is_empty():
		var log_ := FileAccess.get_file_as_string(Programme.protokoll())
		var offen := fehlende(log_)
		if offen:
			_link_text.text = "Steam Link ist für Debian gebaut, der Brille fehlen dafür %d Bibliotheken: %s" % [offen.size(), ", ".join(offen).left(200)]
			os.hinweis("Steam Link", "Es fehlen Bibliotheken. Ich kann sie aus Debian in den Ordner von Steam Link laden, geprüft mit Debians Signatur. Am System ändert das nichts.", "Holen und starten", _teile_holen, 30)
			return
		_link_text.text = "Steam Link zeigt kein Fenster. " + String(auftrag.fehler).right(400)
		os.hinweis("Steam Link", "Der Start hat nicht geklappt. Mit dem Bericht lässt sich der Grund finden.", "Bericht kopieren", func() -> void:
			Zwischenablage.setzen(FileAccess.get_file_as_string(Programme.protokoll()).right(6000)), 20)
		return
	_verbinden(f)


## Welche Bibliotheken der letzte Start vermisst hat, aus dem Protokoll von steamlink-start.sh
static func fehlende(text: String) -> PackedStringArray:
	var m := RegEx.create_from_string("Der Brille fehlen Bibliotheken für Steam Link: ([^\\n]+)").search_all(text)
	return m[-1].get_string(1).strip_edges().split(" ", false) if m else PackedStringArray()


func _teile_holen() -> void:
	if _mond_laeuft:
		return
	_mond_laeuft = true
	_link_text.text = "Lade die fehlenden Bibliotheken aus Debian. Das dauert eine Minute …"
	var aus := []
	var code := [1]
	var id := WorkerThreadPool.add_task(func() -> void:
		code[0] = OS.execute("sh", ["-c", "unset LD_PRELOAD LD_LIBRARY_PATH; bash " + Programme._q(_skript("steamlink-teile.sh"))], aus, true))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().create_timer(0.5).timeout
	WorkerThreadPool.wait_for_task_completion(id)
	_mond_laeuft = false
	if code[0] != 0:
		_link_text.text = "Das hat nicht geklappt: " + "".join(aus).strip_edges().right(300)
		return
	_link_los()


func _mond_los() -> void:
	if _mond_laeuft:
		return
	if moonlight().is_empty():
		_mond_installieren()
	elif String(Einst.hole("moonlight_pc")).is_empty():
		os.hinweis("Moonlight", "Trag zuerst den Namen oder die IP-Adresse deines PCs ein.")
	else:
		_mond_start(Einst.hole("moonlight_pc"))


func _mond_installieren() -> void:
	_mond_laeuft = true
	_mond_text.text = "Lade Moonlight von Flathub. Das dauert ein paar Minuten …"
	var aus := []
	var code := [1]
	var id := WorkerThreadPool.add_task(func() -> void:
		code[0] = OS.execute("sh", ["-c", "unset LD_PRELOAD LD_LIBRARY_PATH; flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo && flatpak install --user --noninteractive -y flathub com.moonlight_stream.Moonlight"], aus, true))
	while not WorkerThreadPool.is_task_completed(id):
		await get_tree().create_timer(0.5).timeout
	WorkerThreadPool.wait_for_task_completion(id)
	_mond_laeuft = false
	_mond_stand(true)
	if code[0] != 0:
		_mond_text.text = "Das hat nicht geklappt: " + "".join(aus).strip_edges().right(300)


## Ohne PC öffnet sich Moonlight selbst, zum Koppeln und Auswählen
func _mond_start(pc: String) -> void:
	var e := moonlight()
	if e.is_empty() or _mond_laeuft:
		return
	_mond_laeuft = true
	_mond_text.text = "Moonlight startet …"
	e = e.duplicate()
	if pc:
		e.befehl += " stream %s Desktop --resolution 1920x1080 --fps 60 --display-mode borderless" % Programme._q(pc)
	var auftrag := {}
	var f: Dictionary = await Programme.starten(e, "", auftrag)
	_mond_laeuft = false
	if f.is_empty():
		_mond_text.text = "Moonlight zeigt kein Fenster. " + String(auftrag.fehler).right(400)
		return
	_verbinden(f)
	_mond_stand()


func _text(a: String, b: String) -> void:
	_status.text = a
	_erklaerung.text = b


func gezeigt(ziel: Variant = null) -> void:
	if os.fenster.laeuft():
		if Fenster.ist_stream(os.fenster.eintrag):
			_zeigen()
			return
		# Der Bildschirm gehört allen Apps. Nur die Spiegelung lösen, die App läuft weiter.
		os.fenster.trennen("")
	_mond_stand()
	if ziel is String and ziel == "moonlight":
		_mond_los()
	if not Fenster.verfuegbar():
		_text("Fensterhelfer fehlt", "Installiere Frame Office neu, dann ist er wieder da.")
		return
	_bild.visible = false
	_seite.visible = true
	_warten = false
	_start.text = "Steam öffnen"
	_text("Suche deinen Stream …", "Läuft der PC-Stream schon in einem anderen Tab, erscheint er hier von selbst.")
	_suche.start()
	_suchen()


func verborgen() -> void:
	_suche.stop()
	_bild.hide()


func _suchen() -> void:
	if _warten or _mond_laeuft or os.fenster.laeuft():
		return
	var fenster := await Fenster.liste()
	if os.offen != self or _warten or _mond_laeuft or os.fenster.laeuft():
		return
	for f in fenster:
		var e := Programme.zuordnen(f)
		if Fenster.ist_stream(e):
			_verbinden(e)
			return
	_text("Kein Stream gefunden", "Läuft ein Stream-Fenster in einem anderen Tab, holt es der Chef-PC von selbst hierher.")


func _verbinden(f: Dictionary) -> void:
	# Ein langsamer Start darf die zwischenzeitlich geöffnete App nicht verdrängen.
	if os.offen != self:
		return
	os.fenster.verbinden(f)
	if os.fenster.laeuft():
		_zeigen()


func _zeigen() -> void:
	_suche.stop()
	_seite.visible = false
	_bild.zeigen()


func _steam() -> void:
	if _warten:
		gezeigt()
		return
	var pid := OS.create_process("steam", ["steam://open/games"])
	if pid <= 0:
		_text("Steam nicht gefunden", "Auf diesem Gerät ist kein Steam installiert. Auf der Steam Frame ist es schon dabei.")
	else:
		_text("Steam geht auf …", "Wähle deinen PC und starte den Stream. Danach komm hierher zurück.")
