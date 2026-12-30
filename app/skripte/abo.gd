extends Node
## Claude über das eigene Abo. Autoload "Abo".
## Benutzt wird das offizielle, unveränderte Claude Code. Installieren und Anmelden löst nur der Chef selbst aus; die Anmeldung läuft
## auf der Seite von Anthropic in seinem Browser. Die App liest keine Zugangsdaten, sie fragt Claude Code nur, ob es angemeldet ist.

signal geaendert

var stand := "prueft"                      ## "prueft", "fehlt", "abgemeldet", "bereit"
var plan := ""                             ## z. B. "max", falls Claude Code es sagt
var version := ""
var beschaeftigt := ""                     ## "laedt", "meldet an"
var fehler := ""
var _prueft := false
var _anmeldung := 0
var _adresse := ""
var _link := ""
var versuch := 0


func _ready() -> void:
	pruefen()


func programm() -> String:
	var p := OS.get_environment("FRAME_OFFICE_CLAUDE")
	if p:
		return p if FileAccess.file_exists(p) else ""
	var heim := OS.get_environment("HOME")
	for o: String in [heim.path_join(".local/bin")] + Array(OS.get_environment("PATH").split(":", false)) + [heim.path_join(".npm-global/bin"), "/home/linuxbrew/.linuxbrew/bin"]:
		if FileAccess.file_exists(o.path_join("claude")):
			return o.path_join("claude")
	return ""


## Ohne die API-Schlüssel aus der Umgebung, sonst würde statt des Abos der Schlüssel benutzt
func umgebung() -> PackedStringArray:
	var u := PackedStringArray(["-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "-u", "CLAUDECODE"])
	if OS.get_environment("FRAME_OFFICE_CLAUDE_TEST").is_empty():
		u.append_array(["-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN", "-u", "ANTHROPIC_BASE_URL"])
	return u


## Sollen Claude-App und ChefAI über das Abo laufen?
func an() -> bool:
	match String(Einst.hole("claude_weg")):
		"abo": return true
		"api": return false
	return stand == "bereit"


func pruefen() -> void:
	if _prueft:
		return
	_prueft = true
	var p := programm()
	if p.is_empty():
		_setze("fehlt")
	else:
		var e := await Shell.warte(PackedStringArray(["env"]) + umgebung() + PackedStringArray(["timeout", "25", p, "auth", "status"]))
		var d: Variant = JSON.parse_string(String(e.text).substr(maxi(0, String(e.text).find("{"))))
		plan = String(d.get("subscriptionType", "")) if d is Dictionary and d.get("subscriptionType") is String else ""
		var da: bool = d is Dictionary and d.get("loggedIn", false)
		if da and version.is_empty():
			version = String((await Shell.warte(PackedStringArray(["env"]) + umgebung() + PackedStringArray(["timeout", "15", p, "--version"]))).text).get_slice(" ", 0).strip_edges()
		_setze("bereit" if da else "abgemeldet")
	_prueft = false


func _setze(s: String) -> void:
	stand = s
	geaendert.emit()


func text() -> String:
	if beschaeftigt == "laedt":
		return "Claude Code wird geladen …"
	if beschaeftigt == "meldet an":
		return "Melde dich im Browserfenster an. Danach geht es hier von selbst weiter." if _link else "Warte auf den Anmeldelink von Claude Code …"
	return {"prueft": "Prüfe …", "fehlt": "Claude Code ist noch nicht installiert.", "abgemeldet": "Installiert, aber noch nicht angemeldet.",
		"bereit": "Angemeldet%s." % (" mit Claude " + plan.capitalize() if plan else "")}[stand]


## Mit dem offiziellen Installationsskript von claude.ai, ohne sudo, nach ~/.local
func installieren() -> void:
	if beschaeftigt:
		return
	beschaeftigt = "laedt"
	fehler = ""
	geaendert.emit()
	var e := await Shell.warte(["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "bash", Programme.skript("claude-holen.sh")], true)
	beschaeftigt = ""
	if e.code != 0:
		var z := String(e.text).strip_edges().split("\n")
		fehler = "Das hat nicht geklappt. " + z[-1].left(200)
	_prueft = false
	await pruefen()


## Startet die Anmeldung von Claude Code. Es nennt die Adresse, der Browser öffnet sie, und danach meldet er sich selbst bei Claude Code zurück.
## oeffnen: (adresse) -> void
func anmelden(oeffnen: Callable) -> void:
	if beschaeftigt or programm().is_empty():
		return
	beschaeftigt = "meldet an"
	versuch += 1
	fehler = ""
	geaendert.emit()
	var o := ProjectSettings.globalize_path(KiAbo.ORDNER)
	DirAccess.make_dir_recursive_absolute(o)
	_adresse = o.path_join("anmelden-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	var prozess := OS.execute_with_pipe("env", umgebung() + PackedStringArray(["BROWSER=" + Programme.skript("adresse-merken.sh"), "FRAME_OFFICE_ADRESSE=" + _adresse, "timeout", "600", programm(), "auth", "login"]), false)
	var pid := int(prozess.get("pid", 0))
	_anmeldung = pid
	if pid <= 0:
		_anmeldung_ende("Claude Code ließ sich nicht starten.")
		return
	var bis := Time.get_ticks_msec() + 25000
	var ausgabe := {"stdio": "", "stderr": ""}
	while _anmeldung == pid and OS.is_process_running(pid):
		var a := ""
		if FileAccess.file_exists(_adresse):
			a = FileAccess.get_file_as_string(_adresse).strip_edges()
			DirAccess.remove_absolute(_adresse)
		# Manche Versionen schreiben die URL nur auf die Konsole. Nie in ein Log übernehmen.
		for kanal: String in ausgabe:
			var daten := (prozess[kanal] as FileAccess).get_buffer(16384)
			if not _link and daten.size() and not Programme.anmeldung_ok(a):
				ausgabe[kanal] = (ausgabe[kanal] + daten.get_string_from_ascii()).right(24576)
				a = anmeldelink(ausgabe[kanal])
		if not _link:
			if Programme.anmeldung_ok(a):
				_link = a
				ausgabe = {"stdio": "", "stderr": ""}
				erneut(oeffnen)
				geaendert.emit()
			elif Time.get_ticks_msec() > bis:
				OS.create_process("kill", [str(pid)])
				_anmeldung_ende("Claude Code hat keinen gültigen Anmeldelink geliefert. Prüfe Verbindung und Installation und versuch es erneut.")
				return
		await get_tree().create_timer(0.15).timeout
	if _anmeldung == pid:
		_anmeldung_ende("")


static func anmeldelink(text_: String) -> String:
	# Erst eine abgeschlossene Zeile übernehmen, nie ein abgeschnittenes OAuth-Token.
	for m in RegEx.create_from_string("https://[^\\s\\x1b]+(?=[\\s\\x1b])").search_all(text_):
		var url := m.get_string()
		var pfad := url.get_slice("?", 0)
		if Programme.anmeldung_ok(url) and ("oauth" in pfad or "authorize" in pfad) and "state=" in url:
			return url
	return ""


func link_da() -> bool:
	return _anmeldung > 0 and not _link.is_empty()


func aktive_adresse() -> String:
	return _link if link_da() else ""


func erneut(oeffnen: Callable) -> void:
	if not link_da():
		return
	if oeffnen.is_valid():
		oeffnen.call(_link)
	elif get_tree().current_scene and get_tree().current_scene.has_method("web_fenster"):
		get_tree().current_scene.web_fenster(_link)


func anmeldung_abbrechen() -> void:
	if _anmeldung > 0:
		OS.create_process("kill", [str(_anmeldung)])
		_anmeldung_ende("")


func _anmeldung_ende(f: String) -> void:
	_anmeldung = 0
	_link = ""
	beschaeftigt = ""
	fehler = f
	DirAccess.remove_absolute(_adresse)
	_prueft = false
	await pruefen()
	if fehler.is_empty() and stand != "bereit":
		fehler = "Die Anmeldung ist nicht angekommen. Versuch es nochmal oder öffne den Linux-Desktop und starte dort im Terminal: claude"
		geaendert.emit()


func abmelden() -> void:
	await Shell.warte(PackedStringArray(["env"]) + umgebung() + PackedStringArray(["timeout", "20", programm(), "auth", "logout"]), true)
	await pruefen()


func _exit_tree() -> void:
	if _anmeldung > 0:
		DirAccess.remove_absolute(_adresse)
		OS.create_process("kill", [str(_anmeldung)])
