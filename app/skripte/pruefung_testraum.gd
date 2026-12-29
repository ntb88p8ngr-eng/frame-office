extends RefCounted
## Selbsttest für den Testraum: Archive, Erkennen, Server für Web-Spiele, Container und der ganze Weg über den Startknopf.

var p: Node
var o := ""


func lauf(wer: Node) -> void:
	p = wer
	o = ProjectSettings.globalize_path("user://testraum-probe")
	Testraum._weg(o)
	DirAccess.make_dir_recursive_absolute(o)
	_archive()
	_erkennen()
	await _server()
	await _github()
	await _raum()


func _schreib(v: String, inhalt: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(v.get_base_dir())
	var f := FileAccess.open(v, FileAccess.WRITE)
	f.store_buffer(inhalt if inhalt is PackedByteArray else String(inhalt).to_utf8_buffer())
	f.close()


func _zip(v: String, dateien: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(v.get_base_dir())
	var z := ZIPPacker.new()
	z.open(v)
	for n: String in dateien:
		z.start_file(n)
		z.write_file(dateien[n] if dateien[n] is PackedByteArray else String(dateien[n]).to_utf8_buffer())
		z.close_file()
	z.close()


func _archive() -> void:
	var z := o.path_join("a.zip")
	_zip(z, {"spiel/index.html": "<p>hallo</p>", "spiel/js/a.js": "x", "spiel/../../boese.txt": "raus", "spiel/node_modules/b.js": "weg", "spiel/.git/config": "weg"})
	p._soll("Testraum: Größe aus dem Inhaltsverzeichnis", Testraum.ausgepackt(z) == 12 + 1 + 4 + 3 + 3, Testraum.ausgepackt(z))
	var e: String = Testraum.auspacken(z, o.path_join("aus"))
	p._soll("Testraum: Archiv ausgepackt, nichts führt hinaus", not e and FileAccess.file_exists(o.path_join("aus/index.html")) and FileAccess.file_exists(o.path_join("aus/js/a.js")) and not FileAccess.file_exists(o.path_join("boese.txt")) and not DirAccess.dir_exists_absolute(o.path_join("aus/node_modules")) and not DirAccess.dir_exists_absolute(o.path_join("aus/.git")), e)
	_schreib(o.path_join("kaputt.zip"), "kein Archiv, nur Text, aber lang genug")
	p._soll("Testraum: beschädigtes Archiv wird abgelehnt", Testraum.auspacken(o.path_join("kaputt.zip"), o.path_join("k")) != "")
	p._soll("Testraum: gelöscht wird nur im eigenen Ordner", Testraum.kennung_ok("mein-spiel") and not Testraum.kennung_ok("../x") and not Testraum.kennung_ok(""))
	Testraum.leeren(o)
	p._soll("Testraum: fremde Ordner bleiben stehen", DirAccess.dir_exists_absolute(o))


func _elf(maschine: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(6000)
	for i in 4:
		b[i] = [0x7f, 0x45, 0x4c, 0x46][i]
	b.encode_u16(16, 3)
	b.encode_u16(18, maschine)
	return b


func _erkennen() -> void:
	var w := o.path_join("e1")
	_schreib(w.path_join("index.html"), "<script type=\"module\" src=\"/src/main.ts\"></script>")
	_schreib(w.path_join("dist/index.html"), "<script src=\"https://cdn.beispiel.de/three.min.js\"></script>")
	var l: Array = Testraum.startarten(w)
	p._soll("Testraum: die gebaute Fassung geht vor dem Quelltext", l.size() == 2 and l[0].start == "dist" and l[0].geht and not l[1].geht, l)
	p._soll("Testraum: fehlende Bibliotheken fallen auf", l[0].hinweis.contains("cdn.beispiel.de"), l[0].hinweis)
	w = o.path_join("e2")
	_schreib(w.path_join("spiel/project.godot"), "config_version=5")
	_schreib(w.path_join("bau/spiel.x86_64"), _elf(62))
	_schreib(w.path_join("bau/spiel.arm64"), _elf(183))
	_schreib(w.path_join("bau/lib.so"), _elf(183))
	l = Testraum.startarten(w)
	var hier := Engine.get_architecture_name()
	p._soll("Testraum: Godot-Projekt und Programme erkannt", l.size() == 3 and l[0].art == "godot" and l[0].start == "spiel" and l[1].geht and hier in l[1].start and not l[2].geht, l)
	_schreib(o.path_join("e3/text.txt"), "nichts")
	p._soll("Testraum: ohne Spiel nichts zu starten", Testraum.startarten(o.path_join("e3")).is_empty())
	var z: Dictionary = Testraum.zeile("[12:13:1229/03.1:ERROR:CONSOLE:7] \"Uncaught TypeError: x\", source: http://127.0.0.1:5/js/a.js (7)")
	p._soll("Testraum: Fehler aus dem Browser lesbar", z.get("art") == "fehler" and z.text == "a.js:7  Uncaught TypeError: x", z)
	p._soll("Testraum: Rauschen fällt weg", Testraum.zeile("[12:13:1229/03.1:ERROR:gcm.cc(3)] x").is_empty() and Testraum.zeile("ALSA lib conf.c: x").is_empty())


func _server() -> void:
	var w := o.path_join("aus")
	p._soll("Testraum: Server liefert nur eigene Dateien", Spielserver.datei(w, "/") == w.path_join("index.html") and Spielserver.datei(w, "/js/a.js?v=1") == w.path_join("js/a.js") and Spielserver.datei(w, "/../a.zip") == "" and Spielserver.datei(w, "/%2e%2e/a.zip") == "" and Spielserver.datei(w, "/js") == "")
	var s := Spielserver.new()
	s.starten(w)
	var u := "http://127.0.0.1:%d" % s.port
	var a := await KiAnfrage.new().holen(u + "/", [])
	p._soll("Testraum: Seite kommt an und darf nichts Fremdes laden", a.code == 200 and a.text == "<p>hallo</p>" and "default-src 'self'" in String(a.kopf.get("content-security-policy", "")), [a.code, a.text])
	a = await KiAnfrage.new().holen(u + "/index.html", ["Range: bytes=3-7"])
	p._soll("Testraum: Teile einer Datei", a.code == 206 and a.text == "hallo", [a.code, a.text])
	a = await KiAnfrage.new().holen(u + "/", ["Host: boese.beispiel"])
	p._soll("Testraum: fremder Rechnername bekommt nichts", a.code == 403, a.code)
	s.stoppen()


func _github() -> void:
	if OS.execute("which", ["python3"]) != 0:
		return
	var z := o.path_join("repo.zip")
	_zip(z, {"chef-spiel-0123456789abcdef/web/index.html": "<p>repo</p>", "chef-spiel-0123456789abcdef/liesmich.md": "x"})
	var pid := OS.create_process("python3", [ProjectSettings.globalize_path("res://werkzeuge/zip_attrappe.py"), "18512", z])
	var vorher := Projekt.github
	Projekt.github = "http://127.0.0.1:18512"
	await p._warte(0.8)
	var ziel := o.path_join("laden.zip")
	var r: Array = await Testraum._github("chef/spiel", "main", ziel)
	p._soll("Testraum: Archiv von GitHub, Token bleibt bei GitHub", r[0] == "" and r[1] == "0123456" and FileAccess.get_sha256(ziel) == FileAccess.get_sha256(z), r)
	r = await Testraum._github("chef/spiel", "../x", ziel)
	p._soll("Testraum: krumme Zweignamen abgelehnt", r[0] != "", r)
	Projekt.github = vorher
	OS.kill(pid)


## Der ganze Weg: Projekt mit ZIP, laden, Startknopf im Raum, Container, Fenster, Stopp
func _raum() -> void:
	var h: Node3D = p._haupt
	var q := Projekt.neu("Testraum Probe")
	var e := {"kennung": q.id, "name": q.name, "projekt": q, "repo": ""}
	var probe := ProjectSettings.globalize_path("res://").path_join("../helfer/build/probe").simplify_path()
	var z := Projekt.ordner(q, "dateien").path_join("Mira/spiel.zip")
	_zip(z, {"spiel/index.html": "<body style='background:#184'><h1>Probespiel</h1><script>console.log('laeuft');fetch('https://example.com/').catch(()=>console.error('gesperrt'));</script>",
		"spiel/probe": FileAccess.get_file_as_bytes(probe) if FileAccess.file_exists(probe) else _elf(3)})
	var l: Array = Testraum.fassungen(e)
	p._soll("Testraum: gelieferte Fassung steht in der Liste", l.size() == 1 and l[0].name == "spiel.zip" and l[0].wer == "Mira", l)
	var f: String = await Testraum.laden(e, l[0])
	p._soll("Testraum: geladen und bereit", f == "" and Testraum.zustand == "bereit" and Testraum.gewaehlt.kennung == q.id and Testraum.start().art == "web", [f, Testraum.zustand])
	h.spieler.setzen("test")
	await p._warte_auf(func() -> bool: return h.find_children("*", "Testpult", true, false).size() > 0)
	var pult: Testpult = h.find_children("*", "Testpult", true, false)[0]
	p._soll("Testraum: Raum mit Schirmen, Pult und Ampel", pult.os.offen != null and pult.os.offen.info.id == "testraum" and Grundriss.zimmer(Vector2(h.spieler.kamera.global_position.x, h.spieler.kamera.global_position.z)) == "test", pult.os.kennung)
	pult.os.oeffnen("testraum", q.id)
	await p._warte(0.5)
	p._soll("Testraum: App zeigt Spiel und Startknopf", pult.os.offen.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Starten" and b.is_visible_in_tree()))
	if not Fenster.verfuegbar() or OS.execute("which", ["Xvfb", "bwrap"]) != 0 or OS.execute("bwrap", ["--unshare-all", "--ro-bind", "/", "/", "true"]) != 0 or not FileAccess.file_exists(probe):
		print("  –       Testraum: Container übersprungen (bubblewrap, Xvfb oder Testfenster fehlt)")
	else:
		var pfad := OS.get_environment("PATH")
		OS.set_environment("PATH", ProjectSettings.globalize_path("res://werkzeuge/attrappe_test") + ":" + pfad)
		for i in (Testraum.gewaehlt.arten as Array).size():
			if Testraum.gewaehlt.arten[i].art == "linux":
				Testraum.art_waehlen(i)
		p._soll("Testraum: Startart gewechselt", Testraum.start().art == "linux", Testraum.gewaehlt.arten)
		pult.druecken()
		await p._warte_auf(func() -> bool: return Testraum.zustand in ["laeuft", "fehler"], 60)
		await p._warte(0.6)
		p._soll("Testraum: Startknopf startet im Container, Ampel grün", Testraum.zustand == "laeuft" and pult.os.offen.info.id == "fenster" and pult._lampen[2].get_shader_parameter("an") == 1.0, [Testraum.zustand, Testraum.meldung, Programme.fehler])
		var pid := int(Testraum.fenster.get("pid", 0))
		pult.druecken()
		await p._warte_auf(func() -> bool: return Testraum.zustand == "bereit", 12)
		await p._warte(0.5)
		p._soll("Testraum: noch einmal drücken beendet es ganz", Testraum.zustand == "bereit" and not OS.is_process_running(pid) and pult.os.offen == null, [Testraum.zustand, OS.is_process_running(pid)])
		if OS.execute("which", ["google-chrome"]) == 0 and Programme.browser({}, "x").is_empty():
			_schreib(OS.get_environment("HOME").path_join(".local/share/applications/google-chrome.desktop"), "[Desktop Entry]\nType=Application\nName=Chrome\nExec=google-chrome %U\nCategories=WebBrowser;\n")
			Programme.liste(true)
		if Programme.browser({}, "x") and not OS.get_environment("CI"):
			Testraum.art_waehlen(0)
			Testraum.starten(pult.os)
			await p._warte_auf(func() -> bool: return Testraum.zustand in ["laeuft", "fehler"], 60)
			await p._warte_auf(func() -> bool: return Testraum.fehlerzahl() > 0, 15)
			var t := "\n".join(Testraum.zeilen().map(func(x: Dictionary) -> String: return x.text))
			p._soll("Testraum: Web-Spiel läuft im Browser, das Netz ist gesperrt", Testraum.zustand == "laeuft" and "laeuft" in t and "gesperrt" in t and "Content Security Policy" in t, [Testraum.zustand, Testraum.meldung, t.right(600)])
			await Testraum.stoppen()
			pult.os.nach_hause()
		else:
			print("  –       Testraum: Web-Spiel übersprungen (kein Chrome oder beim Bauen)")
		OS.set_environment("PATH", pfad)
	await Testraum.entfernen(q.id)
	p._soll("Testraum: gelöscht, das Projekt bleibt", Testraum.zustand == "leer" and Testraum.geladen(q.id).is_empty() and FileAccess.file_exists(z))
	Testraum._weg(o)
	h.spieler.setzen("chef")
