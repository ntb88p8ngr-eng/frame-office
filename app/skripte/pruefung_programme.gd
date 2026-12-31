extends RefCounted
## Selbsttest für offene Programme: Laser als Maus, Fernbedienung, Gamepad, immer ein Weg zurück, Bildraten.
## Ein echtes Fenster (xev) schreibt mit, was ankommt.

var p: Node
var h: Node3D
var log_ := ""


func lauf(wer: Node) -> void:
	p = wer
	h = p._haupt
	await _seiten()
	if not Fenster.verfuegbar() or OS.execute("which", ["xev"]) != 0:
		print("  –       Laser in Programmen übersprungen (Helfer oder xev fehlt)")
		return
	var os: ChefOS = h.os_
	var sp: Spieler = h.spieler
	var st: Steuerung = h.steuerung
	log_ = ProjectSettings.globalize_path("user://xev.txt")
	var pid := OS.create_process("sh", ["-c", "exec stdbuf -oL xev -geometry 960x540 -name Mitschrift > '%s'" % log_])
	var e := {}
	for i in 40:
		await p._warte(0.25)
		for f in await Fenster.liste():
			if f.titel == "Mitschrift" or f.titel == "Event Tester":
				e = f
		if e:
			break
	p._soll("Programme: Testfenster ist da", not e.is_empty())
	if e.is_empty():
		return
	sp.setzen("chef")
	os.oeffnen("fenster", e)
	await p._warte_auf(func() -> bool: return os.fenster.textur.get_width() == 960)
	await p._warte(0.6)
	p._soll("Programme: das angesehene Fenster bekommt die volle Bildrate", os.fenster.zu_sehen() and Fenster.rate(os.fenster) >= 45, Fenster.rate(os.fenster))
	var rechts := sp._hand(&"right_hand")
	var links := sp._hand(&"left_hand")
	var haende := sp._haende
	sp._haende = [links, rechts] as Array[Dictionary]

	# Laser: bewegen, klicken, rollen
	await _zeigen(rechts, Vector2(0.25, 0.5), 0.0)
	await _zeigen(rechts, Vector2(0.75, 0.6), 0.0)
	var m := _letzte("MotionNotify")
	p._soll("Programme: der Laser bewegt die Maus", m.distance_to(Vector2(720, 324)) < 12.0, m)
	await _klicken(rechts, Vector2(0.5, 0.5))
	m = _letzte("ButtonPress")
	p._soll("Programme: der Abzug klickt an der richtigen Stelle", m.distance_to(Vector2(480, 270)) < 6.0 and _zahl("ButtonRelease") == _zahl("ButtonPress"), m)
	var n := _zahl("ButtonPress")
	for i in 12:
		sp.fuehren(rechts, _von(), _nach(Vector2(0.5, 0.5)), 0.0, 1.0, 0.03)
		await p.get_tree().process_frame
	await p._warte(0.2)
	p._soll("Programme: der Stick rollt", _zahl("ButtonPress") > n, _zahl("ButtonPress"))
	n = _zahl("ButtonPress")
	for i in 12:
		sp.fuehren(rechts, _von(), _nach(Vector2(0.5, 0.5)), 0.0, 0.2, 0.03, 1.0)
		await p.get_tree().process_frame
	await p._warte(0.2)
	p._soll("Programme: der Stick rollt auch zur Seite", _zahl("ButtonPress") > n and "button 7" in _text().substr(_text().rfind("ButtonPress event")), _zahl("ButtonPress"))

	# Die andere Hand ruht auf demselben Bildschirm oder schläft ein: der Laser geht weiter
	await _zeigen(links, Vector2(0.1, 0.9), 0.0)
	for i in 30:
		sp.fuehren(links, _von(), _nach(Vector2(0.1, 0.9)), 0.0, 0.0, 0.016)
		sp.fuehren(rechts, _von(), _nach(Vector2(0.3 + i * 0.01, 0.3)), 0.0, 0.0, 0.016)
		await p.get_tree().process_frame
	await p._warte(0.2)
	m = _letzte("MotionNotify")
	p._soll("Programme: es führt die Hand, die sich bewegt", m.distance_to(Vector2(566, 162)) < 60.0, m)
	sp.fuehren(links, _von(), _nach(Vector2(0.1, 0.9)), 1.0, 0.0, 0.016)
	sp._zeiger_weg(links)
	await _zeigen(rechts, Vector2(0.8, 0.8), 0.0)
	m = _letzte("MotionNotify")
	p._soll("Programme: eine eingeschlafene Hand hält nichts fest", not links.gedrueckt and m.distance_to(Vector2(768, 432)) < 30.0 and _zahl("ButtonRelease") == _zahl("ButtonPress"), m)

	# Fernbedienung: Pfeile kommen an, der Laser bleibt, B lange halten gibt alles zurück
	st.set_process(false)
	st.waehlen(os.fenster, "fern")
	var w := Steuerung.AUS.duplicate()
	st.auswerten(w, 0.02)
	w.rs = Vector2(1, 0)
	st.auswerten(w, 0.02)
	w.rs = Vector2.ZERO
	st.auswerten(w, 0.02)
	await p._warte(0.3)
	p._soll("Programme: die Leiste bleibt schmal", (os.offen._bild as Betrachter)._leiste.size.y < 190.0, (os.offen._bild as Betrachter)._leiste.size)
	await _klicken(rechts, Vector2(0.5, 0.4))
	await p._warte(0.2)
	p._soll("Programme: Fernbedienung schickt Pfeile, der Laser klickt weiter", "keysym 0xff53" in _text() and _letzte("ButtonPress").distance_to(Vector2(480, 216)) < 6.0 and sp.tasten_belegt, ["keysym 0xff53" in _text(), _letzte("ButtonPress"), sp.tasten_belegt])
	st.set_process(true)
	os.nach_hause()
	await p._warte(0.6)
	p._soll("Programme: auf der Startseite gehören die Controller wieder mir", not sp.tasten_belegt and not sp.stick_belegt[0] and st.art == "fern" and Fenster.rate(os.fenster) <= 5)
	os.oeffnen("fenster")
	await p._warte(0.6)
	p._soll("Programme: zurück im Programm hat es sie wieder", sp.tasten_belegt and st.wirkt)
	st.set_process(false)
	st.auswerten(Steuerung.AUS, 0.02)
	w.b = true
	for i in 60:
		if st.art:
			st.auswerten(w, 0.02)
	p._soll("Programme: B lange halten führt hinaus", st.art == "" and not sp.tasten_belegt and not sp.griffe_belegt and os.offen == null, os.offen)
	os.oeffnen("fenster")
	await p._warte(0.6)

	# Gamepad: Fehlt es hier, bleibt die Auswahl nicht hängen
	st._pad_fehlt = true
	var folge := []
	for i in 3:
		st.weiter(os.fenster)
		folge.append(st.art)
	p._soll("Programme: ohne Gamepad geht es reihum weiter", folge == ["medien", "fern", ""], folge)
	st._pad_fehlt = false
	st.nehmen(null, "")
	# ... und hat ein Spiel den Abzug, bedient der Laser trotzdem die Leiste
	st.quelle = os.fenster
	st.art = "pad"
	st._uebernehmen(true)
	n = _zahl("ButtonPress")
	var bild: Betrachter = os.offen._bild
	await p._warte(3.6)                          # die Leiste ist längst ausgeblendet
	await _klicken(rechts, Vector2(0.5, 0.6))
	p._soll("Programme: im Gamepad-Modus gehört der Abzug dem Spiel", _zahl("ButtonPress") == n and not bild._leiste.visible and st.haelt_abzug(h.monitor))
	await _zeigen(rechts, Vector2(0.5, 0.04), 0.0)
	await p._warte(0.4)
	var knopf: Button = bild._arten[""]
	var ort := knopf.get_global_rect().get_center() / os.size
	await _klicken(rechts, ort)
	p._soll("Programme: über der Leiste klickt er immer", bild._leiste.visible and st.art == "" and not sp.griffe_belegt, st.art)
	st.quelle = os.fenster
	st.art = "pad"
	st._uebernehmen(true)
	await _zeigen(rechts, Vector2(0.5, 0.04), 0.0)
	await p._warte(0.4)
	var heim: Button = bild._leiste.get_child(0).get_child(0).get_child(-1)
	await _klicken(rechts, heim.get_global_rect().get_center() / os.size)
	await p._warte(0.4)
	st.set_process(true)
	await p._warte(0.2)
	p._soll("Programme: und der Knopf zur Startseite auch", os.offen == null and not sp.tasten_belegt and not sp.griffe_belegt)
	st.nehmen(null, "")
	sp._haende = haende
	(rechts.ziel as Node).queue_free()
	(links.ziel as Node).queue_free()
	os.fenster.trennen("")
	OS.kill(pid)
	Einst.setze("steuerung_je_programm", {})
	await _medien(h, os)


## Videoseite in einem echten Chrome: hinein, Vollbild, zurück und hinaus, ohne dass man irgendwo hängen bleibt
func _medien(h: Node3D, os: ChefOS) -> void:
	if OS.execute("which", ["google-chrome"]) != 0 or OS.get_environment("CI"):      # beim Bauen ist die Zeit knapp und der Browser ein anderer
		print("  –       Videoseiten übersprungen (kein Chrome oder beim Bauen)")
		return
	var ordner := ProjectSettings.globalize_path("res://werkzeuge/probesender")
	var server := OS.create_process("python3", ["-m", "http.server", "18491", "--bind", "127.0.0.1", "--directory", ordner])
	var profil := ProjectSettings.globalize_path("user://chrome-probe")
	var st: Steuerung = h.steuerung
	var prog := {"id": "web:zdf", "name": "ZDF Mediathek", "web": "https://www.zdf.de", "befehl": "", "symbol": ""}
	p._soll("Medien: Videoseiten starten mit der Medien-Steuerung", Steuerung.vorgabe(prog) == "medien" and Steuerung.vorgabe({"id": "web:xbox-cloud", "web": "https://www.xbox.com/play"}) == "pad" and Steuerung.vorgabe({"id": "web:discord", "web": "https://discord.com/app"}) == "")
	await p._warte(1.0)
	var chrome := OS.create_process("google-chrome", ["--app=http://127.0.0.1:18491/", "--user-data-dir=" + profil, "--ozone-platform=x11", "--window-size=1280,720", "--window-position=0,0", "--no-first-run", "--no-default-browser-check"])
	var f := {}
	for i in 100:
		await p._warte(0.6)
		for x in await Fenster.liste():
			if String(x.titel).begins_with("Probe"):
				f = x
		if f:
			break
	p._soll("Medien: Chrome ist da", not f.is_empty(), [await Fenster.liste(true), OS.is_process_running(chrome), OS.is_process_running(server)])
	if f:
		var titel := func() -> String:
			for x in await Fenster.liste():
				if x.id == f.id:
					return x.titel
			return ""
		var bis := func(was: String) -> bool:
			for i in 20:
				if was in await titel.call():
					return true
				await p._warte(0.25)
			return false
		os.oeffnen("fenster", f)
		st.wie_immer(os.fenster, prog)
		await p._warte(1.5)
		st.set_process(false)
		p._soll("Medien: Controller gehören der Seite", st.art == "medien")
		var w := Steuerung.AUS.duplicate()
		var tippe := func(k: String, bilder := 3) -> void:
			st.auswerten(Steuerung.AUS, 0.02)
			w = Steuerung.AUS.duplicate()
			w[k] = true
			for i in bilder:
				if st.art:
					st.auswerten(w, 0.02)
			if st.art:
				st.auswerten(Steuerung.AUS, 0.02)
		var bild: Betrachter = os.offen._bild
		var hin := func(x: float, y: float) -> void:              # Klick auf eine Stelle der Seite, dort wo sie in einem Fenster von 1280 x 720 liegt
			var m := os.fenster.fenstermass
			var k := minf(bild.size.x / m.x, bild.size.y / m.y)
			var pt := (bild.size - m * k) / 2 + Vector2(x, y) * k
			h.monitor.zeigen(pt)
			h.monitor.druecken(true, pt)
			await p._warte(0.1)
			h.monitor.druecken(false, pt)
		var schieben := func(r: Vector2) -> void:                 # rechter Stick, eine knappe Sekunde lang
			w = Steuerung.AUS.duplicate()
			w.rs = r
			for i in 40:
				st.auswerten(w, 0.02)
				await p.get_tree().process_frame
			st.auswerten(Steuerung.AUS, 0.02)
			await p._warte(0.8)
		h.monitor.zeigen(bild.size / 2)
		await p._warte(0.2)
		await schieben.call(Vector2(0, -1))
		p._soll("Medien: rechter Stick rollt die Seite nach unten", await bis.call("Rollen runter"), await titel.call())
		await schieben.call(Vector2(0, 1))
		await schieben.call(Vector2(1, 0))
		p._soll("Medien: rechter Stick rollt die Seite nach rechts", await bis.call("Rollen rechts"), await titel.call())
		await schieben.call(Vector2(-1, 0))
		p._soll("Medien: und wieder nach links an den Anfang", await bis.call("Start"), await titel.call())
		await hin.call(200, 250)
		p._soll("Medien: Laser öffnet den Film", await bis.call("Film"), await titel.call())
		await tippe.call("a")
		p._soll("Medien: A hält an", await bis.call("Taste") or not st._mpris.is_empty(), await titel.call())
		st.auswerten(Steuerung.AUS, 0.02)
		bild._ecke_noch = 0.0
		bild._sagt_noch = 0.0
		var direkt := false
		for i in 80:
			await p._warte(0.1)
			direkt = direkt or h.monitor._direkt == os.fenster.textur
		p._soll("Medien: das Video geht ohne Umweg auf den Bildschirm", direkt)
		var gezeichnet: int = h.monitor.ansicht.render_target_update_mode
		bild._regung(Vector2(300, 700))
		await p._warte(0.3)
		p._soll("Medien: mit Knöpfen im Bild zeichnet wieder das Chef-OS", h.monitor._direkt == null, gezeichnet)
		await tippe.call("x")
		p._soll("Medien: X macht Vollbild, und die App weiß es", await bis.call("voll") and os.fenster.vollbild, [await titel.call(), os.fenster.vollbild])
		await tippe.call("b")
		p._soll("Medien: B verlässt das Vollbild", await bis.call("normal") and not os.fenster.vollbild, [await titel.call(), os.fenster.vollbild])
		await hin.call(640, 400)
		p._soll("Medien: Vollbild durch Antippen des Videos", await bis.call("voll"), await titel.call())
		await tippe.call("b")
		p._soll("Medien: auch daraus führt B hinaus", await bis.call("normal"), await titel.call())
		await tippe.call("b")
		p._soll("Medien: noch einmal B geht eine Seite zurück", await bis.call("Start"), await titel.call())
		await p._warte(1.5)
		await tippe.call("b")
		await p._warte(1.6)
		p._soll("Medien: am Anfang sagt die App, wie man hinauskommt", "raus" in st.meldung and "Weiter zurück" in st.meldung, st.meldung)
		bild._regung(Vector2(900, 500))
		await p._warte(0.4)
		p._soll("Medien: der Knopf hinaus ist zu sehen", bild._ecke.visible and bild._ecke.get_child(1).visible)
		var raus: Button = bild._ecke.get_child(0)
		h.monitor.zeigen(raus.get_global_rect().get_center())
		h.monitor.druecken(true, raus.get_global_rect().get_center())
		h.monitor.druecken(false, raus.get_global_rect().get_center())
		await p._warte(0.5)
		p._soll("Medien: und führt zur Startseite", os.offen == null and st.art == "")
		st.set_process(true)
	os.fenster.trennen("")
	OS.create_process("pkill", ["-f", "user-data-dir=" + profil])
	OS.kill(server)
	Einst.setze("steuerung_je_programm", {})
	await p._warte(0.5)


## Keine Seite der Einstellungen darf breiter sein als ihr Platz
func _seiten() -> void:
	var os: ChefOS = h.os_
	var breit := []
	os.oeffnen("einstellungen", "allgemein")
	await p._warte(0.8)
	for a: Array in (load("res://skripte/apps/einstellungen.gd") as GDScript).get_script_constant_map().BEREICHE:
		os.oeffnen("einstellungen", a[0])
		await p._warte(0.15)
		var r: Control = os.offen._rolle
		if r.global_position.x + r.size.x > os.size.x - 60:
			breit.append([a[0], r.global_position.x + r.size.x])
	p._soll("Einstellungen: keine Seite ragt rechts aus dem Bild", breit.is_empty(), breit)
	os.nach_hause()
	await p._warte(0.4)


func _von() -> Vector3:
	return Vector3(-0.3, 1.1, 0.1)


## Richtung zu einer Stelle des Monitors, in Anteilen
func _nach(u: Vector2) -> Vector3:
	var mo: Schirm = h.monitor
	return (mo._quad.global_transform * Vector3((u.x - 0.5) * mo.mass.x, (0.5 - u.y) * mo.mass.y, 0) - _von()).normalized()


func _zeigen(hand: Dictionary, u: Vector2, abzug: float) -> void:
	for i in 14:
		h.spieler.fuehren(hand, _von(), _nach(u), abzug, 0.0, 0.016)
		await p.get_tree().process_frame
	await p._warte(0.15)


func _klicken(hand: Dictionary, u: Vector2) -> void:
	await _zeigen(hand, u, 0.0)
	await _zeigen(hand, u, 1.0)
	await _zeigen(hand, u, 0.0)


func _text() -> String:
	return FileAccess.get_file_as_string(log_)


func _zahl(art: String) -> int:
	return _text().count(art + " event")


## Stelle des letzten Ereignisses dieser Art
func _letzte(art: String) -> Vector2:
	var t := _text()
	var i := t.rfind(art + " event")
	if i < 0:
		return Vector2.INF
	var m := RegEx.create_from_string("\\((-?\\d+),(-?\\d+)\\), root").search(t, i)
	return Vector2(int(m.get_string(1)), int(m.get_string(2))) if m else Vector2.INF
