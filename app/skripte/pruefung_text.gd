extends RefCounted
## Selbsttest für Einfügen, Text vom Handy, Diktat und Rechtsklick: im Chef-OS und in einem echten Programmfenster (helfer/probe.c).

var p: Node
var h: Node3D


func lauf(wer: Node) -> void:
	p = wer
	h = p._haupt
	var ta: SchwebeTastatur = h.tastatur
	var os: ChefOS = h.os_
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := LineEdit.new()
	l.position = Vector2(300, 300)
	l.size = Vector2(800, 90)
	c.add_child(l)
	os.add_child(c)
	h.spieler.aktiv = h.monitor
	l.grab_focus()
	await p._warte(0.2)

	# Einfügen und Diktat ins Feld
	l.text = "Hallo Welt"
	l.select(6, 10)
	var gemeldet := []
	l.text_changed.connect(func(t: String) -> void: gemeldet.append(t))
	p._soll("Text: Einfügen ersetzt die Auswahl", Zwischenablage.einfuegen(h.monitor, "Büro\n") and l.text == "Hallo Büro" and gemeldet == ["Hallo Büro"], l.text)
	Zwischenablage.diktat(l, "und guten Tag.")
	p._soll("Text: Diktiertes schließt mit Leerzeichen an", l.text == "Hallo Büro und guten Tag.", l.text)
	l.secret = true
	ta.auf()
	ta._sprechen() if Sprache.hoert() else null
	p._soll("Text: in Keyfelder wird nicht diktiert", Zwischenablage.geheim(l) and not Sprache.nimmt_auf())
	l.secret = false
	if not Sprache.hoert():
		ta._sprechen()
		p._soll("Text: ohne Spracherkenner erklärt die Tastatur, wie man ihn lädt", ta.seite == "sprache" and ta._tasten.any(func(k: Dictionary) -> bool: return "laden" in String(k.get("text", ""))))
		ta._zu_seite("tasten")

	# Rechtsklick auf das Feld öffnet ein Menü
	h.monitor.zeigen(Vector2(500, 340))
	h.monitor.rechts(true)
	h.monitor.rechts(false)
	await p._warte(0.2)
	var m: Array[Node] = h.monitor.ansicht.find_children("*", "TextMenue", true, false)
	p._soll("Text: Rechtsklick öffnet das Menü zum Feld", m.size() == 1 and m[0].find_children("*", "Button", true, false).size() >= 4)
	for x: Node in m:
		x.queue_free()

	await _handy(ta, l)
	if FileAccess.file_exists(_probe()) and Fenster.verfuegbar():
		await _programm(ta, os)
	else:
		print("  –       Text in Programmen übersprungen (Testfenster fehlt)")
	await _gemeinsam(h)
	await _erkenner()
	c.queue_free()
	ta.zu()


## Ein nachgestelltes Handy benutzt den Code der echten Seite
func _handy(ta: SchwebeTastatur, l: LineEdit) -> void:
	p._soll("Text: nur Adressen aus dem eigenen Netz", Empfang.privat("192.168.1.4") and Empfang.privat("172.20.0.3") and Empfang.privat("10.1.2.3") and not Empfang.privat("172.32.0.1") and not Empfang.privat("8.8.8.8") and not Empfang.privat("1.10.0.1"))
	p._soll("Text: unpassende Sendungen fallen durch", Empfang.oeffnen("AAAABBBB", "[]") == null and Empfang.oeffnen("AAAABBBB", '{"s":"00","d":"00","t":"00"}') == null)
	var skript := ProjectSettings.globalize_path("res://werkzeuge/senden_probe.mjs")
	if OS.execute("which", ["node"]) != 0 or not FileAccess.file_exists(skript):
		print("  –       Handy-Seite übersprungen (node fehlt)")
		return
	var senden := func(code: String, text: String) -> String:
		return String((await Shell.warte(["env", "NO_PROXY=127.0.0.1", "no_proxy=127.0.0.1", "node", skript, ta.empfang.adresse, code, text], true)).text).strip_edges()
	ta._wohin = Callable()
	ta.seite = "handy"
	ta.empfang.an("127.0.0.1")
	l.text = ""
	l.grab_focus()
	var a: String = await senden.call("AAAABBBB", "böse")
	p._soll("Text: falscher Code wird abgelehnt", a == "403" and l.text == "" and ta.empfang.warten(), a)
	var key := "sk-probe-ÄÖ€-" + "a1B2".repeat(30)
	a = await senden.call(ta.empfang.code, key)
	p._soll("Text: vom Handy landet er im Feld, danach ist die Seite zu", a == "200" and l.text == key and not ta.empfang.warten() and ta.seite == "tasten", [a, l.text.length()])
	var da := []
	ta._wohin = func(t: String) -> void: da.append(t)
	ta.seite = "handy"
	ta.empfang.an("127.0.0.1")
	await senden.call(ta.empfang.code, " abc \n")
	p._soll("Text: ein Key geht direkt an sein Ziel", da == ["abc"], da)
	ta.seite = "handy"
	ta.empfang.an("127.0.0.1")
	for i in Empfang.VERSUCHE:
		await senden.call("AAAABBBB", "x")
	await p._warte(0.8)
	p._soll("Text: nach fünf falschen Codes ist Schluss", not ta.empfang.warten() and ta.empfang.fehler != "")
	ta._zu_seite("tasten")


func _probe() -> String:
	return Fenster.helfer().get_base_dir().path_join("probe")


## Echtes Programm: Rechtsklick mit Menü im Bild, kopierter Text, Tippen
func _programm(ta: SchwebeTastatur, os: ChefOS) -> void:
	var datei := ProjectSettings.globalize_path("user://probe.txt")
	var pid := OS.create_process("sh", ["-c", "exec '%s' ProbeText 'kopiert im Programm' > '%s'" % [_probe(), datei]])
	var e := {}
	for i in 40:
		await p._warte(0.25)
		for f in await Fenster.liste():
			if f.titel == "ProbeText":
				e = f
		if e:
			break
	var t := await Zwischenablage.holen()
	p._soll("Text: findet, was in einem Programm kopiert wurde", t == "kopiert im Programm", t)
	os.oeffnen("fenster", e)
	await p._warte_auf(func() -> bool: return os.fenster.textur.get_width() == 960)
	await p._warte(0.5)
	var mo: Schirm = h.monitor
	mo.zeigen(Vector2(960, 600))
	mo.rechts(true)
	mo.rechts(false)
	await p._warte(1.0)
	var b := os.fenster.textur.get_image()
	var im := b.get_pixel(560, 360)            # BGR: Orange kommt als Blau an
	p._soll("Text: das Menü zum Rechtsklick ist im Bild", "KLICK 3 480 300" in FileAccess.get_file_as_string(datei) and im.b > 0.9 and im.r < 0.1, [im, FileAccess.get_file_as_string(datei)])
	mo.zeigen(Vector2(1000, 640))
	mo.druecken(true, Vector2(1000, 640))
	mo.druecken(false, Vector2(1000, 640))
	await p._warte(0.8)
	im = os.fenster.textur.get_image().get_pixel(560, 360)
	p._soll("Text: es lässt sich anklicken und geht wieder zu", "MENUE 20 20" in FileAccess.get_file_as_string(datei) and im.r > 0.5, [im, FileAccess.get_file_as_string(datei)])
	ta._einfuegen()
	await p._warte(2.0)
	var getippt := ""
	for z in FileAccess.get_file_as_string(datei).split("\n"):
		if z.begins_with("TASTE ") and z.get_slice_count(" ") > 2:
			getippt += z.substr(z.find(" ", 6) + 1)
	p._soll("Text: Einfügen tippt ihn ins Programm", getippt == "kopiert im Programm", getippt)
	os.nach_hause()
	os.fenster.trennen("")
	OS.kill(pid)
	await p._warte(0.4)


## Eine Zwischenablage für alle: Chef-OS, jedes Programm, auch später gestartete, und gestreamte PCs über Tastenstellen
func _gemeinsam(h: Node3D) -> void:
	p._soll("Text: Tastenstellen für einen deutschen PC", Fensterspiegel._nach_stellen("z") == "c 29 1\nc 29 0" and Fensterspiegel._nach_stellen("Y") == "c 50 1\nc 52 1\nc 52 0\nc 50 0" and Fensterspiegel._nach_stellen("@") == "c 108 1\nc 24 1\nc 24 0\nc 108 0" and Fensterspiegel._nach_stellen("é") == "c 21 1\nc 21 0\nc 26 1\nc 26 0" and Fensterspiegel._nach_stellen("ü") == "c 34 1\nc 34 0", [Fensterspiegel._nach_stellen("z"), Fensterspiegel._nach_stellen("é")])
	var alles := "abcxyzäöüßABCXYZÄÖÜ0123456789!\"§$%&/()=?*+'#-_.:,;<>|{[]}\\~@€^´` \n"
	p._soll("Text: jedes übliche Zeichen hat eine Taste", Array(alles.split("")).all(func(c: String) -> bool: return not Tastenlayout.weg("de", c).is_empty()), Array(alles.split("")).filter(func(c: String) -> bool: return Tastenlayout.weg("de", c).is_empty()))
	if OS.execute("which", ["Xvfb"]) != 0 or not Fenster.verfuegbar():
		return
	var server := OS.create_process("Xvfb", [":57", "-screen", "0", "320x240x24"])
	await p._warte(1.0)
	var os: ChefOS = h.os_
	os.oeffnen("einstellungen", "allgemein")
	await p._warte(0.6)
	var label: Label
	for l: Label in os.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text == "Einstellungen":
			label = l
	var wo := label.get_global_rect().position + Vector2(20, label.size.y / 2) if label else Vector2(900, 400)
	h.monitor.zeigen(wo)
	h.monitor.rechts(true)
	h.monitor.rechts(false)
	await p._warte(0.3)
	var m: Array = h.monitor.ansicht.find_children("*", "TextMenue", true, false).filter(func(x: Node) -> bool: return not x.is_queued_for_deletion())
	p._soll("Text: Rechtsklick auf eine Beschriftung bietet Kopieren an", m.size() == 1 and m[0]._nur_text == "Einstellungen", [label, wo, m.map(func(x: Node) -> String: return x._nur_text), TextMenue.text_unter(h.monitor.ansicht, wo), h.monitor.ansicht.gui_get_hovered_control()])
	if m:
		(p._knopf(m[0], "Kopieren") as Button).pressed.emit()
	await p._warte(2.5)
	var lies := func(d: String) -> String:
		return String((await Shell.warte(["timeout", "5", Fenster.helfer(), "ablage", d])).text).get_slice("\n", 1)
	p._soll("Text: Kopiertes aus dem Chef-OS liegt auch in einem anderen Programm", "Einstellungen" in await lies.call(":57"), await lies.call(":57"))
	var spaeter := OS.create_process("Xvfb", [":58", "-screen", "0", "320x240x24"])
	await p._warte(4.0)
	p._soll("Text: und in einem, das erst danach startet", "Einstellungen" in await lies.call(":58"), await lies.call(":58"))
	OS.kill(server)
	OS.kill(spaeter)
	os.nach_hause()
	await p._warte(0.4)


## Spracherkenner: nur, wenn er auf diesem Rechner liegt (FRAME_OFFICE_SPRACHE)
func _erkenner() -> void:
	var probe := OS.get_environment("FO_SPRECHPROBE")
	if not Sprache.offline() or not FileAccess.file_exists(probe):
		print("  –       Spracherkenner übersprungen (nicht geladen)")
		return
	# ein leises Mikrofon mit Rauschen: vor dem Erkennen wird die Lautstärke angepasst
	var roh := FileAccess.get_file_as_bytes(probe)
	var schritt := roh.decode_u32(24) / 16000.0
	var werte := PackedFloat32Array()
	for i in int((roh.size() - 44) / 2 / schritt):
		werte.append(roh.decode_s16(44 + int(i * schritt) * 2) / 32768.0 * 0.004 + randf_range(-0.00005, 0.00005))
	var leise := PackedFloat32Array()
	leise.resize(8000)
	var mi := Mikrofon.new()
	mi.fuettern(leise + werte + leise)
	var aus := Mikrofon.auswerten(mi.stufen)
	p._soll("Text: Sprache wird auch leise gefunden", aus.gesprochen > 1.0 and aus.erst > 15, aus)
	var t := await Sprache.hoeren(Mikrofon.wav(mi.proben, mi.stufen, aus))
	p._soll("Text: der Spracherkenner versteht die Aufnahme", "Wetter in München" in t, [t, Sprache.hoerfehler])
	p._soll("Text: die Aufnahme bleibt nirgends liegen", not Array(DirAccess.get_files_at("/dev/shm")).any(func(f: String) -> bool: return f.begins_with("frame-office-sprache")))
