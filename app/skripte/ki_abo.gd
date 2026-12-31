class_name KiAbo
extends KiGespraech
## Ein Gespräch über das Claude-Abo: Dahinter läuft das unveränderte Claude Code auf der Brille, angemeldet vom Chef selbst.
## Die App schickt nur Text hinein und zeigt, was herauskommt. Mit der Anmeldung hat sie nichts zu tun.
## Claude Code bekommt keine eigenen Werkzeuge für Dateien oder Befehle, nur die der App. So gelten dieselben Rückfragen wie sonst.

const ORDNER := "user://abo"
const RUHE := 600.0                         ## so lange nach der letzten Antwort bleibt es für die nächste Frage offen

var sitzung := ""                           ## Kennung des Gesprächs bei Claude Code, damit es nach einem Neustart weitergeht
var aufwand := ""                           ## "low" antwortet schneller
var dienst: WerkzeugDienst
var _pid := 0
var _rohr: FileAccess
var _fehlerrohr: FileAccess
var _rest := PackedByteArray()
var _fingerabdruck := ""
var _vorher := ""                           ## früheres Gespräch, das Claude Code nicht kennt
var _text := ""
var _ruht := 0.0
var _abgebrochen := 0.0
var _meldung := ""


func _ready() -> void:
	dienst = WerkzeugDienst.new()
	dienst.liste = func() -> Array: return werkzeuge
	dienst.ausfuehren = func(n: String, a: Dictionary) -> Variant: return await ausfuehren.call(n, a)
	dienst.gerufen.connect(func(n: String, a: Dictionary) -> void: werkzeug.emit(n, a))
	add_child(dienst)


func senden(text: String) -> void:
	if laeuft:
		return
	laeuft = true
	_halt = false
	_text = ""
	_meldung = ""
	verlauf.append({"role": "user", "content": text})
	var neu := JSON.stringify([system, werkzeuge, modell, aufwand]).sha256_text()
	if _pid and (neu != _fingerabdruck or not OS.is_process_running(_pid)):
		_beenden()
	if _pid == 0:
		_fingerabdruck = neu
		if not _starten():
			_ende("Claude Code ließ sich nicht starten. Unter Einstellungen, KI-Zugänge siehst du, ob es installiert ist.")
			return
	if _vorher:
		text = "Bisher haben wir das besprochen:\n%s\n\nJetzt geht es weiter:\n%s" % [_vorher, text]
		_vorher = ""
	_rohr.store_buffer((KiAnfrage.als_json({"type": "user", "message": {"role": "user", "content": [{"type": "text", "text": text}]}}) + "\n").to_utf8_buffer())
	_rohr.flush()
	denkt.emit()


func abbrechen() -> void:
	if not laeuft or _halt:
		return
	_halt = true
	_abgebrochen = 3.0
	if _pid:
		OS.create_process("kill", ["-INT", str(_pid)])


## Ein gespeichertes Gespräch. Ohne Kennung (es lief vorher über einen API-Key) bekommt Claude den Text als Rückblick.
func fortsetzen(v: Array) -> void:
	_beenden()
	laeuft = false
	verlauf = _ganze_zahlen(v)
	_vorher = "" if sitzung else rueckblick(verlauf)


func neu() -> void:
	_beenden()
	laeuft = false                              # sonst nähme es nie wieder eine Nachricht an
	verlauf = []
	sitzung = ""
	_vorher = ""


## Nur die gesprochenen Texte, die neuesten zuerst wichtig
static func rueckblick(v: Array, grenze := 12000) -> String:
	var l := PackedStringArray()
	for m: Dictionary in v:
		if m.get("role") not in ["user", "assistant"]:
			continue
		var t := ""
		if m.content is String:
			t = m.content
		elif m.content is Array:
			for b: Dictionary in m.content:
				if b.get("type") == "text":
					t += String(b.text) + "\n"
		if t.strip_edges():
			l.append("%s: %s" % ["Chef" if m.role == "user" else "Du", t.strip_edges()])
	return "\n".join(l).right(grenze)


# ------------------------------------------------------------------ Claude Code
func _starten() -> bool:
	var programm := Abo.programm()
	if programm.is_empty() or not dienst.an():
		return false
	var o := ProjectSettings.globalize_path(ORDNER)
	DirAccess.make_dir_recursive_absolute(o)
	var plan := o.path_join("werkzeuge-%d-%d.json" % [OS.get_process_id(), get_instance_id()])
	var f := FileAccess.open(plan, FileAccess.WRITE)
	if f == null:
		return false
	FileAccess.set_unix_permissions(plan, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	f.store_string(JSON.stringify({"mcpServers": {"buero": {"type": "http", "url": "http://127.0.0.1:%d/mcp" % dienst.port, "headers": {"Authorization": "Bearer " + dienst.schluessel}, "alwaysLoad": true}}}))
	f.close()
	var a := Abo.umgebung() + PackedStringArray(["-C", o, "ENABLE_TOOL_SEARCH=false", programm, "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages",
		"--system-prompt", system if system else "Du bist Claude.", "--tools", "WebSearch", "--allowedTools", "mcp__buero", "WebSearch", "--mcp-config", plan, "--strict-mcp-config", "--setting-sources", "", "--disable-slash-commands", "--permission-mode", "dontAsk"])
	if modell:
		a.append_array(["--model", modell])
	if aufwand:
		a.append_array(["--effort", aufwand])
	if sitzung:
		a.append_array(["--resume", sitzung])
	var e := OS.execute_with_pipe("env", a, false)
	if e.is_empty():
		return false
	_pid = e.pid
	_rohr = e.stdio
	_fehlerrohr = e.stderr
	_rest.clear()
	set_meta("plan", plan)
	return true


func _beenden() -> void:
	if _rohr:
		_rohr.close()                              # ohne Eingabe beendet es sich selbst
		_rohr = null
	_fehlerrohr = null
	if _pid:
		OS.create_process("kill", [str(_pid)])
		_pid = 0
	if has_meta("plan"):
		DirAccess.remove_absolute(get_meta("plan"))
		remove_meta("plan")


func _exit_tree() -> void:
	_beenden()


func _process(dt: float) -> void:
	if _pid == 0:
		return
	for i in 20:
		var b := _rohr.get_buffer(65536)
		if b.is_empty():
			break
		_rest.append_array(b)
		if b.size() < 65536:
			break
	var von := 0
	while _pid:
		var bis := _rest.find(10, von)
		if bis < 0:
			break
		var d: Variant = JSON.parse_string(_rest.slice(von, bis).get_string_from_utf8())
		von = bis + 1
		if d is Dictionary:
			_zeile(d)
	_rest = _rest.slice(von)
	if _pid == 0:
		return
	if laeuft:
		_ruht = 0.0
		if _halt:
			_abgebrochen -= dt
			if _abgebrochen <= 0.0:
				_beenden()
				_ende("Abgebrochen.")
				return
		if not OS.is_process_running(_pid):
			var grund := _fehlerrohr.get_buffer(4000).get_string_from_utf8().strip_edges().split("\n")[-1].left(200) if _fehlerrohr else ""
			_beenden()
			if "No conversation found" in grund and sitzung:        # Claude Code hat das Gespräch nicht mehr: mit Rückblick neu
				sitzung = ""
				_vorher = rueckblick(verlauf.slice(0, -1))
				var t: String = verlauf.pop_back().content
				laeuft = false
				senden(t)
				return
			Abo.pruefen()
			_ende("Abgebrochen." if _halt else "Claude Code hat sich beendet. %s" % grund)
	else:
		_ruht += dt
		if _ruht > RUHE or not OS.is_process_running(_pid):
			_beenden()


func _zeile(d: Dictionary) -> void:
	if d.get("session_id"):
		sitzung = d.session_id
	match String(d.get("type", "")):
		"stream_event":
			var e: Dictionary = d.event
			if d.get("parent_tool_use_id") == null and e.get("type") == "content_block_delta" and e.delta.get("type") == "text_delta" and laeuft:
				text_stueck.emit(e.delta.text)
			elif e.get("type") == "content_block_start" and e.content_block.get("type") == "text" and _text:
				text_stueck.emit("\n\n")
		"assistant":
			for b: Dictionary in d.message.get("content", []):
				if b.get("type") == "text":
					_text = String(b.text) if _text.is_empty() else _text + "\n\n" + String(b.text)
				elif b.get("type") == "tool_use" and not String(b.name).begins_with("mcp__"):
					werkzeug.emit("cloud:web_search" if b.name == "WebSearch" else String(b.name), b.get("input", {}))
		"system":
			if d.get("subtype") == "api_retry":
				_meldung = String(d.get("error", ""))
		"result":
			var u: Dictionary = d.get("usage", {}) if d.get("usage") is Dictionary else {}
			tokens_ein += int(u.get("input_tokens", 0))
			tokens_aus += int(u.get("output_tokens", 0))
			if not laeuft:
				return
			if kostenstelle:
				# Der Abo-Preis gehört zu den Monatspreisen, nicht zu den API-Gebühren.
				Kosten.buchen(kostenstelle + " · Claude-Abo", 0.0, int(u.get("input_tokens", 0)) + int(u.get("output_tokens", 0)))
			if _halt:
				_ende("Abgebrochen.")
			elif d.get("is_error", false) or String(d.get("subtype", "success")) != "success":
				_ende(_verstaendlich(String(d.get("result", "")), String(d.get("subtype", ""))))
			else:
				_ende("")


func _verstaendlich(t: String, art: String) -> String:
	var k := t.to_lower()
	if "limit" in k and ("reset" in k or "usage" in k or "session" in k):
		return "Das Limit deines Claude-Abos ist erreicht. %s" % t.left(160)
	if "/login" in k or "log in" in k or "authentication" in k or "oauth" in k or "invalid api key" in k:
		Abo.pruefen()
		return "Claude Code ist nicht mehr angemeldet. Unter Einstellungen, KI-Zugänge kannst du dich neu anmelden."
	if art == "error_max_turns":
		return "Pause: Das waren viele Schritte. Schreib „weiter“, wenn es weitergehen soll."
	return "Claude meldet einen Fehler. %s" % t.left(220)


func _ende(meldung: String) -> void:
	laeuft = false
	if _text:
		verlauf.append({"role": "assistant", "content": [{"type": "text", "text": _text}]})
	if meldung:
		fehler.emit(meldung)
	else:
		fertig.emit(_text)
