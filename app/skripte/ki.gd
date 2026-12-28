extends Node
## KI-Anbieter und API-Keys, gemeinsam für Agents und Claude-App. Autoload "Ki".
## Die Keys liegen nur auf diesem Gerät, in einer Datei, die nur der Benutzer lesen darf.

signal schluessel_geaendert(anbieter: String)

## format: "anthropic" (Messages), "responses" (OpenAI), "chat" (Chat Completions, sprechen fast alle anderen)
const ANBIETER := {
	"anthropic": {"programm": "Claude", "firma": "Anthropic", "format": "anthropic", "url": "https://api.anthropic.com/v1", "farbe": Color(0.93, 0.52, 0.32), "wunsch": ["claude-sonnet-5-6", "claude-sonnet", "claude"]},
	"openai": {"programm": "ChatGPT", "firma": "OpenAI", "format": "responses", "url": "https://api.openai.com/v1", "farbe": Color(0.35, 0.80, 0.66), "wunsch": ["gpt-6", "gpt-5", "gpt"]},
	"gemini": {"programm": "Gemini", "firma": "Google", "format": "chat", "url": "https://generativelanguage.googleapis.com/v1beta/openai", "farbe": Color(0.40, 0.60, 1.0), "wunsch": ["gemini-3.8-flash", "gemini-3", "gemini"]},
	"xai": {"programm": "Grok", "firma": "xAI", "format": "chat", "url": "https://api.x.ai/v1", "farbe": Color(0.82, 0.84, 0.90), "wunsch": ["grok"]},
	"mistral": {"programm": "Mistral", "firma": "Mistral AI", "format": "chat", "url": "https://api.mistral.ai/v1", "farbe": Color(1.0, 0.68, 0.22), "wunsch": ["mistral-large", "mistral"]},
	"deepseek": {"programm": "DeepSeek", "firma": "DeepSeek", "format": "chat", "url": "https://api.deepseek.com/v1", "farbe": Color(0.45, 0.50, 1.0), "wunsch": ["deepseek"]},
	"openrouter": {"programm": "OpenRouter", "firma": "viele Modelle, ein Key", "format": "chat", "url": "https://openrouter.ai/api/v1", "farbe": Color(0.68, 0.55, 1.0), "wunsch": ["anthropic/claude", "openai/gpt"]},
	"eigener": {"programm": "Eigener Server", "firma": "OpenAI-kompatibel, z. B. im WLAN", "format": "chat", "url": "", "farbe": Color(0.60, 0.85, 0.45), "wunsch": [""]},
}
const API_VERSION := "2026-10-21"

var modelle := {}                 ## Anbieter -> Liste von {"id", "name"}
var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(_datei())


func _datei() -> String:
	var k := OS.get_environment("XDG_CONFIG_HOME")
	if k.is_empty():
		k = OS.get_environment("HOME").path_join(".config")
	return k.path_join("frame-office/schluessel.cfg")


func schluessel(a: String) -> String:
	return String(_cfg.get_value("schluessel", a, "")).strip_edges()


func bereit(a: String) -> bool:
	return schluessel(a) != "" if a != "eigener" else url(a) != ""


## Anbieter mit hinterlegtem Zugang
func verfuegbare() -> Array:
	return ANBIETER.keys().filter(bereit)


func setze_schluessel(a: String, s: String) -> void:
	_cfg.set_value("schluessel", a, s.strip_edges())
	_sichern()
	modelle.erase(a)
	schluessel_geaendert.emit(a)


## GitHub-Token für das Spielprojekt. Liegt in derselben geschützten Datei.
func github_token() -> String:
	return String(_cfg.get_value("github", "token", "")).strip_edges()


func setze_github_token(t: String) -> void:
	_cfg.set_value("github", "token", t.strip_edges())
	_cfg.set_value("github", "refresh", "")          # gehörte zur vorigen Anmeldung
	_cfg.set_value("github", "ablauf", "")
	_sichern()
	schluessel_geaendert.emit("github")


## Weitere Zugangsdaten (z. B. Spotify), ebenfalls nur in der geschützten Datei
func geheimnis(bereich: String, name_: String) -> String:
	return String(_cfg.get_value(bereich, name_, ""))


func setze_geheimnisse(bereich: String, werte: Dictionary) -> void:
	for n: String in werte:
		_cfg.set_value(bereich, n, String(werte[n]))
	_sichern()


## Kleines, schnelles Modell für kurze Antworten, sonst das übliche
func schnelles(a: String) -> String:
	for w in ["haiku", "flash-lite", "flash", "mini", "nano", "small", "fast", "lite"]:
		for m: Dictionary in modelle.get(a, []):
			if w in String(m.id).to_lower():
				return m.id
	return vorschlag(a)


func url(a: String) -> String:
	return String(_cfg.get_value("adresse", a, ANBIETER[a].url)).trim_suffix("/")


func setze_url(a: String, u: String) -> void:
	_cfg.set_value("adresse", a, u.strip_edges())
	_sichern()
	modelle.erase(a)
	schluessel_geaendert.emit(a)


func _sichern() -> void:
	var p := _datei()
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	if not FileAccess.file_exists(p):
		FileAccess.open(p, FileAccess.WRITE).close()
	# erst Rechte einschränken, dann schreiben
	FileAccess.set_unix_permissions(p, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	_cfg.save(p)


func kopf(a: String) -> PackedStringArray:
	var k := PackedStringArray(["Content-Type: application/json", "User-Agent: frame-office"])
	if ANBIETER[a].format == "anthropic":
		k.append("x-api-key: " + schluessel(a))
		k.append("anthropic-version: " + API_VERSION)
	elif schluessel(a):
		k.append("Authorization: Bearer " + schluessel(a))
	return k


## Prüft den Key und holt die Modellliste. Ergebnis: Fehlertext oder "".
func modelle_laden(a: String) -> String:
	if not bereit(a):
		return "Für %s fehlt der API-Key." % ANBIETER[a].programm
	var f := KiAnfrage.new()
	var e: Dictionary = await f.holen(url(a) + "/models" + ("?limit=1000" if a == "anthropic" else ""), kopf(a))
	if e.code != 200:
		return fehlertext(a, e)
	var d: Variant = JSON.parse_string(e.text)
	var l := []
	if d is Dictionary and d.get("data") is Array:
		for m: Dictionary in d.data:
			var id := String(m.get("id", "")).trim_prefix("models/")
			if id and _taugt(id):
				l.append({"id": id, "name": m.get("display_name", m.get("name", id))})
	if l.is_empty():
		return "%s hat keine Modelle gemeldet." % ANBIETER[a].programm
	modelle[a] = l
	return ""


## Modelle, mit denen man nicht chatten kann, ausblenden
static func _taugt(id: String) -> bool:
	for w in ["embedding", "tts", "whisper", "transcribe", "image", "dall-e", "moderation", "realtime", "audio", "sora", "imagen", "veo", "aqa", "ocr", "babbage", "davinci", "instruct", "live", "computer-use"]:
		if w in id.to_lower():
			return false
	return true


## Sinnvolle Vorauswahl aus der geladenen Liste
func vorschlag(a: String) -> String:
	var l: Array = modelle.get(a, [])
	for w: String in ANBIETER[a].wunsch:
		for m: Dictionary in l:
			if String(m.id).begins_with(w):
				return m.id
	return l[0].id if l else ANBIETER[a].wunsch[0]


func modellname(a: String, id: String) -> String:
	for m: Dictionary in modelle.get(a, []):
		if m.id == id:
			return m.name
	return id


## Meldungen der Anbieter in klare Sätze übersetzen
func fehlertext(a: String, e: Dictionary) -> String:
	var p: String = ANBIETER[a].programm
	var genau := ""
	var d: Variant = JSON.parse_string(e.text) if String(e.text).begins_with("{") or String(e.text).begins_with("[") else null
	if d is Array and d:
		d = d[0]
	if d is Dictionary and d.has("error"):
		genau = String(d.error.get("message", "")) if d.error is Dictionary else str(d.error)
	match int(e.code):
		0:
			return "Keine Verbindung zu %s. Prüfe das WLAN." % p
		401, 403:
			return "%s nimmt den API-Key nicht an." % p
		402:
			return "Das Guthaben bei %s ist leer." % p
		404:
			return "%s kennt dieses Modell oder diese Adresse nicht." % p
		413:
			return "Das Gespräch ist zu lang geworden. Fang ein neues an."
		429:
			return "%s bremst gerade: zu viele Anfragen oder Guthaben aufgebraucht. Versuch es gleich nochmal." % p
		500, 502, 503, 504, 529:
			return "%s ist gerade überlastet. Versuch es gleich nochmal." % p
	if "credit balance" in genau.to_lower():
		return "Das Guthaben bei %s ist leer." % p
	return "%s meldet einen Fehler (%d). %s" % [p, e.code, genau.left(200)]
