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
	_mond_text.text = "SteamVR lässt nur eine VR-App gleichzeitig zu. Deshalb endet der Steam-Link-Stream, sobald eine andere VR-App startet. " + \
		("Moonlight läuft daneben als Fenster weiter. Auf dem PC brauchst du dafür Sunshine. Einmal „Koppeln“, dann „Verbinden“." if da else
		"Mit Moonlight (kostenlos, von Flathub) läuft dein PC stattdessen hier auf dem Monitor. Auf dem PC brauchst du dafür Sunshine.")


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
	var f: Dictionary = await Programme.starten(e)
	_mond_laeuft = false
	if f.is_empty():
		_mond_text.text = "Moonlight zeigt kein Fenster. " + Programme.fehler.right(400)
		return
	os.fenster.verbinden(f)
	if os.offen == self:
		_zeigen()
	else:
		os.oeffnen("steamlink")
	_mond_stand()


func _text(a: String, b: String) -> void:
	_status.text = a
	_erklaerung.text = b


func gezeigt(ziel: Variant = null) -> void:
	if os.fenster.laeuft():
		_zeigen()
		return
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


func _suchen() -> void:
	if _warten or os.fenster.laeuft():
		return
	for e in await Fenster.liste():
		if Fenster.ist_stream(e) and os.offen == self and not os.fenster.laeuft():
			os.fenster.verbinden(e)
			if os.fenster.laeuft():
				_zeigen()
			return
	if os.offen == self and not _warten and not os.fenster.laeuft():
		_text("Kein Stream gefunden", "Läuft ein Stream-Fenster in einem anderen Tab, holt es der Chef-PC von selbst hierher.")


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
