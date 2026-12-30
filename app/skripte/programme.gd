extends Node
## Installierte Linux-Programme finden und starten. Autoload "Programme".

signal schweben_gewuenscht(fenster: Dictionary, programm: Dictionary)
signal gestartet(programm: Dictionary, fenster: Dictionary)

## Größe der unsichtbaren Bildschirme, in denen die Programme laufen
const GROESSEN := {1080: Vector2i(1920, 1080), 900: Vector2i(1600, 900), 720: Vector2i(1280, 720)}

var _liste: Array[Dictionary] = []
var _bilder := {}


func _datenordner() -> PackedStringArray:
	var heim := OS.get_environment("HOME")
	var o := PackedStringArray([heim.path_join(".local/share"), heim.path_join(".local/share/flatpak/exports/share"), "/var/lib/flatpak/exports/share"])
	var x := OS.get_environment("XDG_DATA_DIRS")
	for p in (x if x else "/usr/local/share:/usr/share").split(":", false):
		if p not in o:
			o.append(p)
	return o


## Alte Verknüpfungen bleiben auf Linux erhalten, in Chef-OS gibt es den Web-Player.
const SPOTIFY_LINUX := ["dev.diegovsky.Riff.desktop", "com.spotify.Client.desktop", "spotify.desktop", "spotify_spotify.desktop"]


## Alle Programme mit Namen, Befehl und Symbol, alphabetisch
func liste(neu := false) -> Array[Dictionary]:
	if _liste and not neu:
		return _liste
	_liste = []
	var gesehen := {}
	for o in _datenordner():
		var p := o.path_join("applications")
		for f in DirAccess.get_files_at(p) if DirAccess.dir_exists_absolute(p) else PackedStringArray():
			if not f.ends_with(".desktop") or gesehen.has(f) or f in SPOTIFY_LINUX:
				continue
			gesehen[f] = true
			var e := lesen(FileAccess.get_file_as_string(p.path_join(f)))
			if e and e.name != "Frame Office":
				e["id"] = f
				_liste.append(e)
	_liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return _liste


## Liest einen Starter (.desktop). Leeres Ergebnis, wenn er nicht angezeigt werden soll.
static func lesen(t: String) -> Dictionary:
	var w := {}
	var drin := false
	for z in t.split("\n"):
		z = z.strip_edges()
		if z.begins_with("["):
			drin = z == "[Desktop Entry]"
		elif drin and "=" in z and not z.begins_with("#"):
			var i := z.find("=")
			w[z.left(i).strip_edges()] = z.substr(i + 1).strip_edges()
	if w.get("Type", "Application") != "Application" or w.get("NoDisplay") == "true" or w.get("Hidden") == "true" or not w.get("Exec"):
		return {}
	var sprache := OS.get_locale_language()
	# Platzhalter wie %U entfernen, %% bleibt ein Prozentzeichen
	var befehl := RegEx.create_from_string("\\s*%[a-zA-Z]").sub(String(w.Exec).replace("%%", "\u0001"), "", true).replace("\u0001", "%")
	befehl = RegEx.create_from_string("\\s@@u?(?=\\s|$)").sub(befehl, "", true)
	return {"name": w.get("Name[%s]" % sprache, w.get("Name", "Programm")), "befehl": befehl.strip_edges(), "symbol": w.get("Icon", ""),
		"text": w.get("Comment[%s]" % sprache, w.get("Comment", "")), "terminal": w.get("Terminal") == "true", "art": w.get("Categories", "")}


## Eigene Zeichen für Web- und Android-Apps: Symbolname "kachel:Zeichen:Farbe"
const ZEICHEN := {
	"spiel": "M84 96 H172 Q204 96 210 138 L216 172 Q216 192 198 190 Q188 188 178 170 H78 Q68 188 58 190 Q40 192 40 172 L46 138 Q52 96 84 96 Z M92 118 V148 M77 133 H107 M160 124 V126 M178 142 V144",
	"video": "M48 72 H208 V184 H48 Z M112 102 L152 128 L112 154 Z", "musik": "M104 176 V78 L184 62 V160 M104 176 A22 18 0 1 1 103 170 M184 160 A22 18 0 1 1 183 154",
	"chat": "M56 68 H200 V164 H120 L84 198 V164 H56 Z M92 104 H164 M92 130 H140", "welt": "M128 48 A80 80 0 1 1 127 48 M50 128 H206 M128 48 Q176 128 128 208 Q80 128 128 48",
	"wolke": "M84 184 Q50 184 50 154 Q50 126 80 124 Q88 86 128 86 Q166 86 174 124 Q206 126 206 156 Q206 184 174 184 Z", "buch": "M128 78 Q92 56 48 66 V184 Q92 176 128 196 Q164 176 208 184 V66 Q164 56 128 78 V196",
	"bild": "M48 64 H208 V192 H48 Z M56 184 L104 128 L136 160 L160 138 L200 180 M164 96 A8 8 0 1 1 163 96", "mikro": "M128 48 Q156 48 156 76 V120 Q156 148 128 148 Q100 148 100 120 V76 Q100 48 128 48 Z M70 118 Q70 178 128 178 Q186 178 186 118 M128 178 V208",
	"karte": "M48 76 L100 56 L156 76 L208 56 V180 L156 200 L100 180 L48 200 Z M100 56 V180 M156 76 V200"}


static func _kachel(symbol: String) -> Image:
	var z: String = ZEICHEN.get(symbol.get_slice(":", 1), ZEICHEN.welt)
	var f := Color.html(symbol.get_slice(":", 2)) if Color.html_is_valid(symbol.get_slice(":", 2)) else Color(0.29, 0.36, 0.85)
	var b := Image.new()
	b.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='256' height='256' viewBox='0 0 256 256'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#%s'/><stop offset='1' stop-color='#%s'/></linearGradient></defs><rect width='256' height='256' rx='58' fill='url(#g)'/><path d='%s' fill='none' stroke='#ffffff' stroke-width='15' stroke-linecap='round' stroke-linejoin='round'/></svg>" % [f.lightened(0.18).to_html(false), f.darkened(0.28).to_html(false), z])
	return b


func bild(symbol: String) -> Texture2D:
	if _bilder.has(symbol):
		return _bilder[symbol]
	var t: Texture2D = null
	if symbol.begins_with("kachel:"):
		var k := _kachel(symbol)
		if not k.is_empty():
			k.generate_mipmaps()
			t = ImageTexture.create_from_image(k)
	var p := _bildpfad(symbol) if t == null else ""
	if p:
		var b := Image.new()
		var ok: Error
		if p.ends_with(".svg"):
			ok = b.load_svg_from_buffer(FileAccess.get_file_as_bytes(p), 1.0)
			if ok == OK and b.get_width() > 0 and b.get_width() < 160:
				ok = b.load_svg_from_buffer(FileAccess.get_file_as_bytes(p), 192.0 / b.get_width())
		else:
			ok = b.load(p)
		if ok == OK and not b.is_empty():
			if b.get_width() > 256:
				b.resize(256, 256 * b.get_height() / b.get_width(), Image.INTERPOLATE_LANCZOS)
			b.generate_mipmaps()
			t = ImageTexture.create_from_image(b)
	if t == null:
		t = load("res://icons/fenster.svg")
	_bilder[symbol] = t
	return t


func _bildpfad(symbol: String) -> String:
	if symbol.is_absolute_path():
		return symbol if FileAccess.file_exists(symbol) and symbol.get_extension().to_lower() in ["png", "svg"] else ""
	if symbol.is_empty():
		return ""
	for o in _datenordner():
		for g in ["scalable", "512x512", "256x256", "192x192", "128x128", "96x96", "64x64", "48x48"]:
			for e in ["svg", "png"]:
				var p := "%s/icons/hicolor/%s/apps/%s.%s" % [o, g, symbol, e]
				if FileAccess.file_exists(p):
					return p
	for p in ["/usr/share/icons/breeze/apps/48/%s.svg" % symbol, "/usr/share/pixmaps/%s.png" % symbol, "/usr/share/pixmaps/%s.svg" % symbol]:
		if FileAccess.file_exists(p):
			return p
	return ""


static func _q(t: String) -> String:
	return "'" + t.replace("'", "'\\''") + "'"


## Protokoll des letzten Starts, damit sich Fehler finden lassen
static func protokoll() -> String:
	return ProjectSettings.globalize_path("user://programmstart.log")


static func letzte_zeilen(n := 14, wo := "") -> String:
	var z := FileAccess.get_file_as_string(wo if wo else protokoll()).strip_edges().split("\n")
	return "\n".join(z.slice(-n))


## Umgebung für fremde Programme: nichts von Steam, und immer X11. Über Wayland landet das Fenster
## sonst in einem anderen Bildschirm, den die Spiegelung nicht sieht.
const UMGEBUNG := "unset LD_PRELOAD LD_LIBRARY_PATH WAYLAND_DISPLAY GAMESCOPE_WAYLAND_DISPLAY SDL_VIDEO_DRIVER SDL_GAMECONTROLLERCONFIG STEAM_RUNTIME STEAM_RUNTIME_LIBRARY_PATH XR_RUNTIME_JSON; \
[ -n \"$SYSTEM_PATH\" ] && export PATH=\"$SYSTEM_PATH\"; \
export XDG_SESSION_TYPE=x11 GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb SDL_VIDEODRIVER=x11 CLUTTER_BACKEND=x11 MOZ_ENABLE_WAYLAND=0 ELECTRON_OZONE_PLATFORM_HINT=x11 OZONE_PLATFORM=x11; "


## Flatpak-Programme bekommen X11 ausdrücklich, sonst wählen sie Wayland
static func fuer_x11(befehl: String) -> String:
	var r := RegEx.create_from_string("^(\\S*/)?flatpak\\s+run\\s")
	var m := r.search(befehl)
	if m == null:
		return befehl
	return m.get_string() + "--nosocket=wayland --socket=x11 --env=GDK_BACKEND=x11 --env=QT_QPA_PLATFORM=xcb --env=MOZ_ENABLE_WAYLAND=0 --env=ELECTRON_OZONE_PLATFORM_HINT=x11 " + befehl.substr(m.get_end())


## Jeder Bildschirm kann gleichzeitig einen Start anfordern. Fortschritt und Abbruch gehören
## genau zu diesem Auftrag. Der Rückgabewert bleibt das Fenster für die bisherigen Aufrufer.
var fehler := ""
var _gestartet: Array[int] = []
var _starts := {}
var _sitzungen := {}
var gezeigt := {}                 ## Programmname -> DISPLAY/XID für den Taskmanager


static func kennung(e: Dictionary) -> String:
	return String(e.get("id", e.name))


func startet(name_: String) -> bool:
	for a: Dictionary in _starts.values():
		if a.name == name_:
			return true
	return false


func starten(e: Dictionary, zusatz := "", auftrag := {}) -> Dictionary:
	var id := kennung(e)
	auftrag.merge({"name": e.name, "abbruch": false, "schritt": "Suche Fenster", "fehler": ""}, true)
	if _starts.has(id):
		# Zwei Monitore dürfen dasselbe Profil nicht gleichzeitig öffnen.
		var erster: Dictionary = _starts[id]
		while not erster.has("ergebnis") and not auftrag.abbruch:
			await get_tree().process_frame
		if auftrag.abbruch:
			return {}
		if e.get("anmeldung", false) or e.get("neues_fenster"):
			auftrag.fehler = "Die Anmeldung öffnet sich bereits. Bitte danach erneut versuchen."
			return {}
		auftrag.fehler = erster.fehler
		return erster.ergebnis
	_starts[id] = auftrag
	var f := await _vorbereiten(e, zusatz, auftrag)
	_starts.erase(id)
	auftrag["ergebnis"] = f
	fehler = auftrag.fehler
	if f:
		# Keine Anmeldedaten oder URL-Parameter im Taskmanager speichern.
		var info := {"id": id, "name": e.name, "symbol": e.get("symbol", ""), "befehl": ""}
		if e.get("web"):
			info["web"] = String(e.web).get_slice("?", 0).get_slice("#", 0)
		elif e.get("id") == "youtube":
			info["befehl"] = e.befehl
			info["hoehe"] = e.get("hoehe", 720)
		if e.get("anmeldung"):
			info["anmeldung"] = true
			info["versuch"] = e.get("versuch", 0)
		if e.has("steuerung"):
			info["steuerung"] = e.steuerung
		info["art"] = art_von(e)
		f["app"] = info
		f["programm"] = e.name
		_sitzungen[id] = f
		gezeigt[e.name] = Fenster.schluessel(f)
		gestartet.emit(e, f)
	return f


## Ein X11-Server kann nach einem Neustart dieselben IDs wieder vergeben.
static func gleich(f: Dictionary, alt: Dictionary) -> bool:
	if Fenster.schluessel(f) != Fenster.schluessel(alt):
		return false
	if alt.get("xpid", 0) > 0 and alt.xpid != f.get("xpid", 0):
		return false
	return f.get("klasse", "") == alt.get("klasse", "")


## Auch private Displays ohne Dateisystem-Socket bleiben in der Fensterliste erreichbar.
func offene_fenster(stand := {}) -> Array[Dictionary]:
	var alle := await Fenster.liste(true, "", stand)
	var gesehen := {}
	for f in alle:
		gesehen[f.display] = true
	for alt: Dictionary in _sitzungen.values():
		if gesehen.has(alt.display):
			continue
		gesehen[alt.display] = true
		var pruefung := {}
		alle.append_array(await Fenster.liste(true, alt.display, pruefung))
		if not pruefung.ok and alt.get("pid", 0) > 1 and OS.is_process_running(alt.pid):
			stand.ok = false
	return alle


func nach_dialog(alt: Dictionary) -> Dictionary:
	var app: Dictionary = alt.get("app", {})
	if not app or not alt.get("dialog"):
		return {}
	for i in 8:
		var kandidaten: Array[Dictionary] = []
		var l := await Fenster.liste(true, alt.display)
		if not gleich(_sitzungen.get(app.id, {}), alt):
			return {}
		for f in l:
			if f.dialog or f.menue or f.breite < 300 or f.hoehe < 160:
				continue
			if (alt.xpid > 0 and f.xpid == alt.xpid) or (alt.sid > 0 and f.sid == alt.sid):
				kandidaten.append(f)
		if kandidaten:
			var ziel := alt.merged(Fenster.hauptfenster(kandidaten), true)
			_sitzungen[app.id] = ziel
			gezeigt[app.name] = Fenster.schluessel(ziel)
			return ziel
		await get_tree().create_timer(0.20).timeout
	return {}


func zuordnen(f: Dictionary) -> Dictionary:
	for alt: Dictionary in _sitzungen.values():
		if gleich(f, alt) or (alt.display == f.display and alt.get("xpid", 0) > 0 and alt.xpid == f.get("xpid") and alt.klasse == f.klasse):
			var erg := alt.duplicate()
			erg.merge(f, true)
			return erg
	return f


func _vorbereiten(e: Dictionary, zusatz: String, a: Dictionary) -> Dictionary:
	if not Fenster.verfuegbar():
		a.fehler = "Der Fensterhelfer fehlt. Bitte Frame Office aktualisieren."
		return {}
	var webseite: bool = e.has("web")
	if webseite:
		if not (anmeldung_ok(e.web) if e.get("anmeldung") else adresse_ok(e.web)):
			a.fehler = "Die Adresse dieser Web-App ist ungültig."
			return {}
		e = web_app(e)
		if e.is_empty():
			a.fehler = "Kein geeigneter Browser gefunden. Öffne FruitBasket und installiere Google Chrome."
			return {}
	var id := kennung(e)
	var alt: Dictionary = _sitzungen.get(id, {})
	var weiter := ""
	if alt and not e.get("neu"):
		var l := await Fenster.liste(true, alt.display)
		if a.abbruch:
			return {}
		for f in l:
			if gleich(f, alt):
				var selber_login: bool = e.get("versuch", 0) > 0 and e.versuch == alt.get("app", {}).get("versuch")
				if selber_login or (not e.get("anmeldung") and not e.get("neues_fenster") and not zusatz):
					return alt.merged(f, true)
				weiter = alt.display
				break
		if not weiter:
			_sitzungen.erase(id)
			gezeigt.erase(alt.programm)
	# Die teure Prozessliste ist bei Web-Apps überflüssig. Keinen noch startenden Prozess beenden.
	if not webseite and not zusatz and not e.get("neu"):
		for gruppe in await Aufgaben.liste():
			if gruppe.art == "eigen" and gruppe.name == e.name and gruppe.fenster:
				return gruppe.fenster.merged({"aufgabe": gruppe})
	if a.abbruch:
		return {}
	var log := String(e.get("log", protokoll()))
	if webseite:
		log = ProjectSettings.globalize_path("user://start-%s.log" % id.validate_filename())
	var datei := FileAccess.open(log, FileAccess.WRITE)
	if datei:
		datei.close()
	a["log"] = log
	if weiter:
		e["browser_pid"] = alt.get("xpid", 0)
		# Neuer Login im schon laufenden Profil. Nur ein neues Fenster darf ihn übernehmen.
		return await _starten(e, zusatz, a, false, weiter)
	var nur_eigen: bool = e.get("nur_eigen", false)
	if nur_eigen or Einst.hole("programme_eigen"):
		var vorhanden: bool = (await Shell.warte(["sh", "-c", UMGEBUNG + "command -v gamescope"])).code == 0
		if vorhanden and not a.abbruch:
			var f := await _starten(e, zusatz, a, true)
			if f or a.abbruch or nur_eigen:
				return f
		elif nur_eigen:
			a.fehler = "Ohne eigenen Bildschirm mit gamescope startet der Testraum nichts."
			return {}
	if a.abbruch:
		return {}
	a.fehler = ""
	return await _starten(e, zusatz, a, false)


func groesse(e: Dictionary) -> Vector2i:
	return GROESSEN.get(int(e.get("hoehe", Einst.hole("video_hoehe" if art_von(e) == "video" else "programm_hoehe"))), GROESSEN[1080])


## Im privaten Display gehört jedes echte Fenster zum Auftrag. Beim direkten Start
## müssen Sitzung oder eigene Browserklasse passen. Ein fremdes neues Fenster reicht nicht.
static func auswahl(l: Array[Dictionary], vorher: Dictionary, display: String, pid: int, e: Dictionary, eigen: bool, alter: int) -> Dictionary:
	var passend: Array[Dictionary] = []
	for f in l:
		if f.display != display or f.get("menue", false) or vorher.has(Fenster.schluessel(f)):
			continue
		var markiert: bool = e.get("klasse", "") != "" and String(f.klasse).to_lower() == String(e.klasse).to_lower()
		var bestehend: bool = e.get("browser_pid", 0) > 0 and f.get("xpid", 0) == e.browser_pid
		if not eigen and not markiert and not bestehend and f.get("sid", 0) != pid and f.get("xpid", 0) != pid:
			continue
		if not f.get("dialog", false) and (f.breite < 300 or f.hoehe < 160 or f.titel == "Fenster"):
			if not eigen or alter < 1800 or e.get("web"):
				continue
		passend.append(f)
	return Fenster.hauptfenster(passend)


static func _display(s: String) -> String:
	var d := s.strip_edges().get_slice(".", 0)
	return d if RegEx.create_from_string("^:[0-9]+$").search(d) else ""


func _starten(e: Dictionary, zusatz: String, a: Dictionary, eigen: bool, weiter := "") -> Dictionary:
	var webseite: bool = e.has("web")
	var kurz: bool = webseite or e.get("id") == "youtube"
	var display := "" if eigen else _display(weiter if weiter else OS.get_environment("DISPLAY"))
	var vorher := {}
	a.schritt = "Eigene Umgebung" if eigen else "Öffne Fenster"
	if not eigen:
		if display.is_empty():
			a.fehler = "Kein erreichbarer X11-Bildschirm. Prüfe gamescope und starte die App erneut."
			return {}
		var vorhanden: Array[Dictionary] = []
		for f in await Fenster.liste(true, display):
			if not weiter and webseite and e.get("klasse") and String(f.klasse).to_lower() == String(e.klasse).to_lower() and not f.menue:
				if not e.get("anmeldung") and not e.get("neues_fenster"):
					vorhanden.append(f)
			vorher[Fenster.schluessel(f)] = true
		if vorhanden:
			return Fenster.hauptfenster(vorhanden)
	if a.abbruch:
		return {}
	var befehl: String = fuer_x11(e.befehl) + ((" " + _q(zusatz)) if zusatz else "")
	if e.get("terminal", false):
		befehl = "for t in konsole xterm; do command -v $t >/dev/null && exec $t -e sh -c %s; done" % _q(befehl)
	var kern := "cd \"$HOME\"; " + UMGEBUNG + "export FRAME_OFFICE_PROGRAMM=%s; " % _q(String(e.name).replace("\n", " "))
	var ort := ProjectSettings.globalize_path("user://start-%d-%d.display" % [OS.get_process_id(), Time.get_ticks_usec()])
	if eigen:
		var g := groesse(e)
		# Das Kind meldet sein DISPLAY, bevor es den Browser startet. Ein fehlgeschlagener
		# Browser lässt gamescope sofort enden. Nur echte, abkoppelnde Launcher brauchen Zeit.
		var innen := UMGEBUNG + "umask 077; printf '%s\\n' \"$DISPLAY\" > " + _q(ort) + "; "
		if kurz:
			innen += befehl
		else:
			innen += "a=$(date +%%s); %s; rc=$?; [ \"$rc\" = 0 ] && [ $(($(date +%%s)-a)) -lt 8 ] && sleep 3600; exit \"$rc\"" % befehl
		kern += "exec gamescope --backend headless -W %d -H %d -w %d -h %d -- sh -c %s" % [g.x, g.y, g.x, g.y, _q(innen)]
	else:
		kern += "export DISPLAY=%s; " % _q(display) + befehl
	var log := _q(a.log)
	var aus := "/dev/null" if webseite or zusatz else log
	var pid := OS.create_process("/bin/sh", ["-c", "umask 077; echo %s >>%s; { %s; } >>%s 2>&1" % [_q("== " + a.schritt), log, kern, aus]])
	if pid <= 0:
		a.fehler = "Das Programm ließ sich nicht starten."
		return {}
	_gestartet.append(pid)
	var beginn := Time.get_ticks_msec()
	var frist := maxi(12000 if kurz else 40000 if eigen else 25000, int(e.get("frist", 0)) * 1000)
	var grund := "Kein passendes Fenster erschienen."
	var bestes := {}
	while not a.abbruch:
		var ms := Time.get_ticks_msec() - beginn
		if eigen and not display and FileAccess.file_exists(ort):
			display = _display(FileAccess.get_file_as_string(ort))
		if eigen and display and display == _display(OS.get_environment("DISPLAY")):
			grund = "gamescope hat keinen eigenen Bildschirm bereitgestellt."
			break
		if display:
			a.schritt = "Warte auf " + String(e.name)
			var l := await Fenster.liste(true, display)
			bestes = auswahl(l, vorher, display, pid, e, eigen, ms)
			if bestes or a.abbruch:
				break
		if not OS.is_process_running(pid) and (eigen or ms >= (3000 if weiter else 900)):
			grund = "Der Startprozess wurde beendet, bevor ein Fenster erschien."
			break
		if ms >= frist or kurz and not display and ms >= 4000:
			if not display:
				grund = "gamescope hat keinen Bildschirm gemeldet."
			break
		await get_tree().create_timer(0.10 if ms < 1500 else 0.30).timeout
	if eigen:
		DirAccess.remove_absolute(ort)
	if webseite:
		var datei := FileAccess.open(a.log, FileAccess.READ_WRITE)
		if datei:
			datei.seek_end()
			datei.store_line("%d ms · %s" % [Time.get_ticks_msec() - beginn, "Abbruch" if a.abbruch else "Fenster gefunden" if bestes else grund])
			datei.close()
	if bestes and not a.abbruch:
		bestes["pid"] = pid if weiter.is_empty() else _sitzungen.get(kennung(e), {}).get("pid", 0)
		return bestes
	if not a.abbruch:
		if not kurz:
			await _diagnose(pid, a.log)
		a.fehler = grund if webseite else grund + "\n" + letzte_zeilen(14, a.log)
	var laeuft := OS.is_process_running(pid)
	gruppe_beenden(pid)
	_gestartet.erase(pid)
	if laeuft and eigen and webseite and not a.abbruch:
		# Das Profil erst nach dem Ende des vorherigen Prozesses wieder öffnen.
		for i in 32:
			if not OS.is_process_running(pid) or a.abbruch:
				break
			await get_tree().create_timer(0.1).timeout
	return {}


## Schreibt ins Protokoll, was die Brille gerade zeigt: hilft, wenn ein Fenster nicht auftaucht
func _diagnose(pid: int, wo: String) -> void:
	var e := await Shell.warte(["sh", "-c", "timeout 6 %s uebersicht; for p in $(ps -o pid= -s %d | head -14); do printf '%%s ' \"$(cat /proc/$p/comm 2>/dev/null)\"; tr '\\0' '\\n' </proc/$p/environ 2>/dev/null | grep -E '^(DISPLAY|WAYLAND_DISPLAY)=' | tr '\\n' ' '; echo; done" % [_q(Fenster.helfer()), pid]], true)
	var f := FileAccess.open(wo, FileAccess.READ_WRITE)
	if f:
		f.seek_end()
		f.store_string("\n-- Lage nach dem Warten --\n" + e.text)


func beenden(f: Dictionary) -> void:
	if f.has("aufgabe"):
		Aufgaben.beenden(f.aufgabe)
	elif f.get("pid", 0) > 0:
		gruppe_beenden(f.pid)


## Beendet ein gestartetes Programm mit allem, was dazugehört. Erst höflich, dann mit Nachdruck.
static func gruppe_beenden(pid: int) -> void:
	if pid > 1 and OS.is_process_running(pid):
		OS.create_process("sh", ["-c", "pkill -TERM -s %d; kill -TERM -%d 2>/dev/null; sleep 3; pkill -KILL -s %d; kill -KILL -%d 2>/dev/null; true" % [pid, pid, pid, pid]])


## Alles beenden, was dieses Frame Office gestartet hat (beim Schließen der App)
func alle_beenden() -> void:
	for a: Dictionary in _starts.values():
		a.abbruch = true
	for pid in _gestartet:
		gruppe_beenden(pid)
	_gestartet.clear()


## Was für ein Programm ist das? "video", "musik", "spiel", "text" (Chat, Karten, Büro) oder "" (unbekannt)
const VIDEOPROGRAMME := ["org.videolan.VLC", "io.freetubeapp.FreeTube", "org.jellyfin", "io.mpv.Mpv", "io.github.celluloid_player", "com.github.rafostar.Clapper", "tv.kodi", "tv.plex", "org.gnome.Totem", "org.kde.haruna", "rocks.shy.VacuumTube"]
const MUSIKSEITEN := ["spotify-web", "youtube-music", "soundcloud"]
const TEXTSEITEN := ["discord", "whatsapp", "karten", "github-konto", "chatgpt", "claude", "claude-konto"]


static func art_von(p: Dictionary) -> String:
	if p.has("art") and p.art in ["video", "musik", "text", "spiel"]:
		return p.art
	if String(p.get("id", "")).begins_with("test:"):
		return "spiel"
	if p.get("web"):
		var id := String(p.get("id", "")).trim_prefix("web:")
		if id in MUSIKSEITEN:
			return "musik"
		if id in TEXTSEITEN:
			return "text"
		var e: Dictionary = Obstladen.finden(id)
		return {"medien": "video", "spiele": "spiel", "netz": "text", "buero": "text"}.get(e.get("kategorie", ""), "")
	return "video" if VIDEOPROGRAMME.any(func(x: String) -> bool: return x in String(p.get("befehl", ""))) or p.get("id", "") == "youtube" else ""


const WEB_BROWSER := ["com.google.Chrome.desktop", "google-chrome.desktop", "google-chrome-stable.desktop", "org.chromium.Chromium.desktop", "chromium.desktop", "chromium-browser.desktop", "com.brave.Browser.desktop", "brave-browser.desktop"]


## Nur https und nur Zeichen, die in Adressen gehören
static func adresse_ok(a: String) -> bool:
	return a.length() < 400 and RegEx.create_from_string("^https://[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)+(:[0-9]{1,5})?(/[A-Za-z0-9._~/%?=&+#-]*)?$").search(a) != null


## Kontoadressen sind länger als die kurzen, öffentlichen URLs im FruitBasket-Katalog.
static func anmeldung_ok(a: String) -> bool:
	return a.length() <= 8192 and RegEx.create_from_string("^https://(claude\\.ai|claude\\.com|platform\\.claude\\.com)/[A-Za-z0-9._~/%?=&+#,:;@!()*-]+$").search(a) != null


func web_app(e: Dictionary) -> Dictionary:
	var profil := RegEx.create_from_string("[^a-z0-9-]").sub(String(e.id).trim_prefix("web:").to_lower(), "", true)
	if not profil:
		return {}
	var b := browser(e, profil)
	var w := e.duplicate()
	w["klasse"] = "FrameOffice-" + profil
	if b:
		w["befehl"] = "%s --class=%s --disable-background-mode --app=%s" % [b.befehl, _q(w.klasse), _q(e.web)]
		return w
	# Firefox bekommt ebenfalls ein eigenes Profil. Kein Aufruf über xdg-open,
	# der nur einen neuen Tab in einem unbeteiligten Browser öffnen könnte.
	for p in liste():
		if p.id in ["org.mozilla.firefox.desktop", "firefox.desktop", "firefox-esr.desktop"]:
			var basis := ".var/app/org.mozilla.firefox/data" if "flatpak" in p.befehl else ".local/share"
			var ordner := OS.get_environment("HOME").path_join(basis + "/frame-office/firefox-" + profil)
			if DirAccess.make_dir_recursive_absolute(ordner) != OK:
				return {}
			w["befehl"] = "%s --no-remote --profile %s --class %s --new-window %s" % [p.befehl, _q(ordner), _q(w.klasse), _q(e.web)]
			return w
	return {}


## Chrome oder Chromium mit eigenem Profil und in der Größe des Programms: {"befehl"}. Leer, wenn keiner da ist.
func browser(e: Dictionary, profil: String) -> Dictionary:
	for id: String in WEB_BROWSER:
		for p in liste():
			if p.id == id:
				var heim := OS.get_environment("HOME")
				var befehl := String(p.befehl)
				var o := heim.path_join(".var/app/%s/data" % id.trim_suffix(".desktop")) if "flatpak" in befehl else heim.path_join(".local/share")
				if e.get("nur_eigen"):           # ein Spiel der Agents: der Browser sieht dabei keine eigenen Ordner
					befehl = RegEx.create_from_string("^((?:\\S*/)?flatpak\\s+run\\s)").sub(befehl, "$1--nofilesystem=host --nofilesystem=home --nofilesystem=xdg-download --nofilesystem=xdg-documents --nofilesystem=xdg-pictures ")
				return {"befehl": "%s --user-data-dir=%s --ozone-platform=x11 --window-size=%d,%d --window-position=0,0 --no-first-run --no-default-browser-check --disable-backgrounding-occluded-windows --disable-renderer-backgrounding --disable-background-timer-throttling" % [befehl, _q(o.path_join("frame-office/" + profil)), groesse(e).x, groesse(e).y]}
	return {}


# ------------------------------------------------------------------ Startseite
func auf_startseite() -> Array:
	return (Einst.hole("programme") as Array).filter(func(e: Dictionary) -> bool: return e.get("id", "") not in SPOTIFY_LINUX)


## Der Linux-Desktop als Programm
func desktop() -> Dictionary:
	return {"id": "desktop", "name": "Desktop", "befehl": "bash %s %d %d" % [_q(skript("desktop-start.sh")), groesse({}).x, groesse({}).y], "symbol": "", "terminal": false, "frist": 60}


## Mitgeliefertes Skript, neben dem Programm oder beim Entwickeln im Quellordner
static func skript(name_: String) -> String:
	var p := OS.get_executable_path().get_base_dir().path_join(name_)
	return p if FileAccess.file_exists(p) else ProjectSettings.globalize_path("res://").path_join("../starter/" + name_).simplify_path()


func hinzufuegen(e: Dictionary) -> void:
	var l: Array = auf_startseite().duplicate(true)
	if not l.any(func(x: Dictionary) -> bool: return x.id == e.id):
		var n := {"id": e.id, "name": e.name, "befehl": e.befehl, "symbol": e.symbol, "terminal": e.terminal}
		if e.get("web"):
			n["web"] = e.web
		l.append(n)
		Einst.setze("programme", l)


func entfernen(id: String) -> void:
	Einst.setze("programme", auf_startseite().filter(func(x: Dictionary) -> bool: return x.id != id))
