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


## Alle Programme mit Namen, Befehl und Symbol, alphabetisch
func liste(neu := false) -> Array[Dictionary]:
	if _liste and not neu:
		return _liste
	_liste = []
	var gesehen := {}
	for o in _datenordner():
		var p := o.path_join("applications")
		for f in DirAccess.get_files_at(p) if DirAccess.dir_exists_absolute(p) else PackedStringArray():
			if not f.ends_with(".desktop") or gesehen.has(f):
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


func eigene_umgebung() -> bool:
	return Einst.hole("programme_eigen") and OS.execute("sh", ["-c", "command -v gamescope"]) == 0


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


## Startet ein Programm und wartet auf sein Fenster. Leer, wenn keines erscheint; der Grund steht dann in "fehler".
## In einer eigenen unsichtbaren Sitzung bekommt es Eingaben, ohne SteamOS zu stören. Klappt das nicht, startet es normal.
var fehler := ""
var schritt := ""                 ## was gerade passiert, für die Anzeige
var _abgebrochen := false
var _gestartet: Array[int] = []
var gezeigt := {}                 ## Name -> Bildschirm und Fenster, damit der Taskmanager sie wiedererkennt


func abbrechen() -> void:
	_abgebrochen = true


func starten(e: Dictionary, zusatz := "") -> Dictionary:
	fehler = ""
	_abgebrochen = false
	if e.get("web"):
		if not adresse_ok(e.web):
			fehler = "Die Adresse dieser Web-App ist nicht in Ordnung."
			return {}
		var b := web_app(e)
		if b.is_empty():
			var w := await web(e.web)
			if w.is_empty() and not fehler:
				fehler = "Dafür fehlt ein Browser. In FruitBasket gibt es Google Chrome."
			return w
		e = b
	var log := String(e.get("log", protokoll()))
	var f := FileAccess.open(log, FileAccess.WRITE)
	if f:
		f.close()
	if not zusatz and not e.get("neu"):
		var schon := await _laeuft_schon(e)
		if schon:
			return schon
	# Der Testraum startet nur in einem eigenen Bildschirm, nie auf dem von SteamOS
	var nur_eigen: bool = e.get("nur_eigen", false)
	if nur_eigen and OS.execute("sh", ["-c", "command -v gamescope"]) != 0:
		fehler = "Hier fehlt gamescope. Ohne eigenen Bildschirm startet der Testraum nichts."
		return {}
	if nur_eigen or eigene_umgebung():
		schritt = "Eigene Umgebung"
		var a := await _starten(e, zusatz, true)
		if a:
			gestartet.emit(e, a)
		if a or _abgebrochen:
			return a
		if nur_eigen:
			fehler = letzte_zeilen(14, log)
			return {}
	schritt = "Direkter Start"
	var b := await _starten(e, zusatz, false)
	if b:
		gestartet.emit(e, b)
	elif not _abgebrochen:
		fehler = letzte_zeilen()
	return b


## Viele Programme laufen nur einmal: Ein zweiter Start reicht an das erste weiter und zeigt hier nichts.
## Hat das erste ein Fenster, nehmen wir es. Hängt es unsichtbar im Hintergrund, muss es vorher weg.
func _laeuft_schon(e: Dictionary) -> Dictionary:
	var weg := false
	for a in await Aufgaben.liste():
		if a.art == "flatpak" or not (String(a.name).to_lower() == String(e.name).to_lower() or (a.flatpak and not e.get("web") and String(a.flatpak) in String(e.befehl))):
			continue
		if a.fenster:
			var f: Dictionary = a.fenster.duplicate()
			f["aufgabe"] = a
			f["programm"] = e.name
			return f
		schritt = "Räume den alten Start weg"
		Aufgaben.beenden(a)
		weg = true
	if weg:
		await get_tree().create_timer(3.6).timeout
	return {}


## Bildgröße eines Programms: seine eigene oder die aus den Einstellungen
func groesse(e: Dictionary) -> Vector2i:
	return GROESSEN.get(int(e.get("hoehe", Einst.hole("video_hoehe" if art_von(e) == "video" else "programm_hoehe"))), GROESSEN[1080])


func _starten(e: Dictionary, zusatz: String, eigen: bool) -> Dictionary:
	var vorher := {}
	for f in await Fenster.liste(true):
		vorher[f.display + f.id] = true
		vorher[f.display] = true
	var befehl: String = fuer_x11(e.befehl) + ((" " + _q(zusatz)) if zusatz else "")
	if e.get("terminal", false):
		befehl = "for t in konsole xterm; do command -v $t >/dev/null && exec $t -e sh -c %s; done" % _q(befehl)
	var log := _q(e.get("log", protokoll()))
	var kern := "cd \"$HOME\"; " + UMGEBUNG + "export FRAME_OFFICE_PROGRAMM=%s; " % _q(String(e.name).replace("\n", " "))
	if eigen:
		var g := groesse(e)
		# Manche Starter geben sofort zurück, ihr Fenster kommt später: die Umgebung bleibt dann noch offen
		kern += "exec gamescope --backend headless -W %d -H %d -w %d -h %d -- sh -c %s" % [g.x, g.y, g.x, g.y,
			_q("a=$(date +%%s); %s; [ $(($(date +%%s)-a)) -lt 8 ] && sleep 3600" % befehl)]
	else:
		kern += befehl
	var pid := OS.create_process("/bin/sh", ["-c", "{ echo '== %s: %s'; %s; } >>%s 2>&1" % ["eigene Umgebung" if eigen else "direkt", befehl.replace("'", ""), kern, log]])
	if pid <= 0:
		return {}
	_gestartet.append(pid)
	var beginn := Time.get_ticks_msec()
	var frist := maxi(40000 if eigen else 25000, int(e.get("frist", 0)) * 1000)
	while Time.get_ticks_msec() - beginn < frist and not _abgebrochen:
		await get_tree().create_timer(0.5).timeout
		var bestes := {}
		# In einem neuen Bildschirm gehört jedes Fenster zum Programm, auch ein kleines oder namenloses
		for f in await Fenster.liste(true):
			var gross: bool = f.breite >= 300 and f.hoehe >= 200 and f.titel != "Fenster"
			if (gross or (not vorher.has(f.display) and Time.get_ticks_msec() - beginn > 6000)) and not vorher.has(f.display + f.id) and (bestes.is_empty() or f.breite * f.hoehe > bestes.breite * bestes.hoehe):
				bestes = f
		if bestes:
			bestes["pid"] = pid
			bestes["programm"] = e.name
			gezeigt[e.name] = bestes.display + bestes.id
			return bestes
		if eigen and not OS.is_process_running(pid):
			return {}                        # gamescope wollte nicht
	# Ohne Fenster bleibt nichts im Hintergrund hängen
	await _diagnose(pid, e.get("log", protokoll()))
	gruppe_beenden(pid)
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
	if pid > 1:
		OS.create_process("sh", ["-c", "pkill -TERM -s %d; kill -TERM -%d 2>/dev/null; sleep 3; pkill -KILL -s %d; kill -KILL -%d 2>/dev/null; true" % [pid, pid, pid, pid]])


## Alles beenden, was dieses Frame Office gestartet hat (beim Schließen der App)
func alle_beenden() -> void:
	for pid in _gestartet:
		gruppe_beenden(pid)
	_gestartet.clear()


## Was für ein Programm ist das? "video", "musik", "spiel", "text" (Chat, Karten, Büro) oder "" (unbekannt)
const VIDEOPROGRAMME := ["org.videolan.VLC", "io.freetubeapp.FreeTube", "org.jellyfin", "io.mpv.Mpv", "io.github.celluloid_player", "com.github.rafostar.Clapper", "tv.kodi", "tv.plex", "org.gnome.Totem", "org.kde.haruna", "rocks.shy.VacuumTube"]
const MUSIKSEITEN := ["spotify-web", "youtube-music", "soundcloud"]
const TEXTSEITEN := ["discord", "whatsapp", "karten", "github-konto", "spotify-konto"]


static func art_von(p: Dictionary) -> String:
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


const WEB_BROWSER := ["com.google.Chrome.desktop", "google-chrome.desktop", "org.chromium.Chromium.desktop", "chromium.desktop"]


## Nur https und nur Zeichen, die in Adressen gehören
static func adresse_ok(a: String) -> bool:
	return a.length() < 400 and RegEx.create_from_string("^https://[A-Za-z0-9-]+(\\.[A-Za-z0-9-]+)+(:[0-9]{1,5})?(/[A-Za-z0-9._~/%?=&+#-]*)?$").search(a) != null


## Web-App als eigenes Fenster in Chrome oder Chromium, jede mit eigenem Profil. Leer, wenn keiner da ist.
func web_app(e: Dictionary) -> Dictionary:
	var b := browser(e, RegEx.create_from_string("[^a-z0-9-]").sub(String(e.id).trim_prefix("web:").to_lower(), "", true))
	if b.is_empty():
		return {}
	var w := e.duplicate()
	w["befehl"] = "%s --app=%s" % [b.befehl, _q(e.web)]
	return w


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


## Öffnet eine Adresse im Standardbrowser und liefert dessen Fenster
func web(adresse: String) -> Dictionary:
	var aus := []
	OS.execute("sh", ["-c", "xdg-settings get default-web-browser 2>/dev/null"], aus)
	var id := "".join(aus).strip_edges()
	var b := {}
	for e in liste():
		if e.id == id or (b.is_empty() and "WebBrowser" in e.art):
			b = e
			if e.id == id:
				break
	if b.is_empty():
		return {}
	var f := await starten(b, adresse)
	if f:
		return f
	# Läuft der Browser schon, öffnet er nur einen Tab in seinem alten Fenster
	for w in await Fenster.liste():
		var s := (String(w.klasse) + " " + String(w.titel)).to_lower()
		if ["firefox", "chrom", "brave", "falkon", "vivaldi", "zen", "librewolf"].any(func(n: String) -> bool: return n in s):
			return w
	return {}


# ------------------------------------------------------------------ Startseite
func auf_startseite() -> Array:
	return Einst.hole("programme")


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
