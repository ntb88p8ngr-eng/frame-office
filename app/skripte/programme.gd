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


## Startet ein Programm und wartet auf sein Fenster. Leer, wenn keines erscheint.
## In einer eigenen unsichtbaren Sitzung bekommt es Eingaben, ohne SteamOS zu stören.
func starten(e: Dictionary, zusatz := "") -> Dictionary:
	if eigene_umgebung():
		var f := await _starten(e, zusatz, true)
		if f:
			return f
	return await _starten(e, zusatz, false)


func _starten(e: Dictionary, zusatz: String, eigen: bool) -> Dictionary:
	var vorher := {}
	for f in await Fenster.liste():
		vorher[f.display + f.id] = true
	var befehl: String = e.befehl + ((" " + _q(zusatz)) if zusatz else "")
	if e.get("terminal", false):
		befehl = "sh -c 'for t in konsole xterm; do command -v $t >/dev/null && exec $t -e \"$0\"; done' " + _q(befehl)
	var vor := "cd \"$HOME\"; unset LD_PRELOAD; "
	if eigen:
		vor += "exec gamescope --backend headless -W %d -H %d -w %d -h %d -- " % [GROESSE.x, GROESSE.y, GROESSE.x, GROESSE.y]
	else:
		vor += "exec "
	var pid := OS.create_process("/bin/sh", ["-c", vor + befehl])
	if pid <= 0:
		return {}
	var ende := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < ende:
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
			return {}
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
