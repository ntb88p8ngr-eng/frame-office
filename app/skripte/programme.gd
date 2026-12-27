extends Node
## Installierte Linux-Programme finden und starten. Autoload "Programme".

signal schweben_gewuenscht(fenster: Dictionary, programm: Dictionary)

const GROESSE := Vector2i(1600, 900)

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


func bild(symbol: String) -> Texture2D:
	if _bilder.has(symbol):
		return _bilder[symbol]
	var t: Texture2D = null
	var p := _bildpfad(symbol)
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


static func letzte_zeilen(n := 14) -> String:
	var z := FileAccess.get_file_as_string(protokoll()).strip_edges().split("\n")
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


func abbrechen() -> void:
	_abgebrochen = true


func starten(e: Dictionary, zusatz := "") -> Dictionary:
	fehler = ""
	_abgebrochen = false
	var f := FileAccess.open(protokoll(), FileAccess.WRITE)
	if f:
		f.close()
	if eigene_umgebung():
		schritt = "Eigene Umgebung"
		var a := await _starten(e, zusatz, true)
		if a or _abgebrochen:
			return a
	schritt = "Direkter Start"
	var b := await _starten(e, zusatz, false)
	if b.is_empty() and not _abgebrochen:
		fehler = letzte_zeilen()
	return b


func _starten(e: Dictionary, zusatz: String, eigen: bool) -> Dictionary:
	var vorher := {}
	for f in await Fenster.liste():
		vorher[f.display + f.id] = true
	var befehl: String = fuer_x11(e.befehl) + ((" " + _q(zusatz)) if zusatz else "")
	if e.get("terminal", false):
		befehl = "for t in konsole xterm; do command -v $t >/dev/null && exec $t -e sh -c %s; done" % _q(befehl)
	var log := _q(protokoll())
	var kern := "cd \"$HOME\"; " + UMGEBUNG
	if eigen:
		# Manche Starter geben sofort zurück, ihr Fenster kommt später: die Umgebung bleibt dann noch offen
		kern += "exec gamescope --backend headless -W %d -H %d -w %d -h %d -- sh -c %s" % [GROESSE.x, GROESSE.y, GROESSE.x, GROESSE.y,
			_q("a=$(date +%%s); %s; [ $(($(date +%%s)-a)) -lt 8 ] && sleep 3600" % befehl)]
	else:
		kern += befehl
	var pid := OS.create_process("/bin/sh", ["-c", "{ echo '== %s: %s'; %s; } >>%s 2>&1" % ["eigene Umgebung" if eigen else "direkt", befehl.replace("'", ""), kern, log]])
	if pid <= 0:
		return {}
	var beginn := Time.get_ticks_msec()
	var frist := 40000 if eigen else 25000
	while Time.get_ticks_msec() - beginn < frist and not _abgebrochen:
		await get_tree().create_timer(0.5).timeout
		var bestes := {}
		for f in await Fenster.liste():
			if not vorher.has(f.display + f.id) and (bestes.is_empty() or f.breite * f.hoehe > bestes.breite * bestes.hoehe):
				bestes = f
		if bestes:
			bestes["pid"] = pid
			bestes["programm"] = e.name
			return bestes
		if eigen and not OS.is_process_running(pid):
			return {}                        # gamescope wollte nicht
	if eigen or _abgebrochen:
		OS.execute("pkill", ["-TERM", "-P", str(pid)])
		OS.kill(pid)
	return {}


func beenden(f: Dictionary) -> void:
	if f.get("pid", 0) > 0 and OS.is_process_running(f.pid):
		OS.create_process("kill", ["-TERM", str(f.pid)])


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


func hinzufuegen(e: Dictionary) -> void:
	var l: Array = auf_startseite().duplicate(true)
	if not l.any(func(x: Dictionary) -> bool: return x.id == e.id):
		l.append({"id": e.id, "name": e.name, "befehl": e.befehl, "symbol": e.symbol, "terminal": e.terminal})
		Einst.setze("programme", l)


func entfernen(id: String) -> void:
	Einst.setze("programme", auf_startseite().filter(func(x: Dictionary) -> bool: return x.id != id))
