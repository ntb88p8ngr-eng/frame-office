extends Node
## Lokale Tagessummen. Keine Schlüssel, URLs, Fenstertitel, Gesprächsinhalte oder Audiodaten.
## Die Budgets des Teams bleiben bei Team.verbuchen, ohne doppelte Buchung hier.

const DATEI := "user://kosten.json"
## USD pro Million Tokens, Standardtarif. Reihenfolge jeweils Eingang, Cache, Ausgang.
## https://developers.openai.com/api/docs/pricing
## https://platform.claude.com/docs/en/about-claude/pricing
const REALTIME := {
	"gpt-realtime-2.1-mini": {"audio": [10.0, 0.30, 20.0], "text": [0.60, 0.06, 2.40], "image": [0.80, 0.08, 0.0]},
	"gpt-realtime-2.1": {"audio": [32.0, 0.40, 64.0], "text": [4.0, 0.40, 24.0], "image": [5.0, 0.50, 0.0]},
}
const OPENAI := {
	"gpt-6.3-astra": [8.0, 0.4, 40.0], "gpt-6.2-sol": [2.0, 0.1, 10.0],
	"gpt-6.1-terra": [1.0, 0.05, 5.0], "gpt-6-luna": [0.10, 0.01, 0.50],
	"gpt-5.4-mini": [0.75, 0.075, 4.50], "gpt-5.4-nano": [0.20, 0.02, 1.25],
}
const CLAUDE := {
	"claude-sonnet-5-5": [2.0, 0.10, 10.0], "claude-sonnet-5": [2.0, 0.20, 10.0],
	"claude-opus-5-5": [4.0, 0.20, 20.0], "claude-sonnet-4-6": [3.0, 0.30, 15.0],
	"claude-sonnet-4-5": [3.0, 0.30, 15.0], "claude-haiku-4-5": [1.0, 0.10, 5.0],
}
const MITSCHRIFT := 0.0045                ## gpt-transcribe, USD je Minute
var tage := {}
var _geaendert := false
var _takt := 0


func _ready() -> void:
	if FileAccess.file_exists(DATEI):
		var d: Variant = Netz.lesen(FileAccess.get_file_as_string(DATEI))
		if d is Dictionary:
			tage = d
	var uhr := Timer.new()
	uhr.wait_time = 1.0
	uhr.autostart = true
	uhr.timeout.connect(_sekunde)
	add_child(uhr)


func _tag() -> Dictionary:
	var heute := Time.get_date_string_from_system()
	if not tage.has(heute):
		tage[heute] = {"api": {}, "apps": {}}
		var alt := tage.keys()
		alt.sort()
		while alt.size() > 62:
			tage.erase(alt.pop_front())
	_geaendert = true
	return tage[heute]


func _sekunde() -> void:
	if Einst.hole("app_zeiten"):
		var sichtbar := {}
		for f in Fenster.offene():
			if f.bereit() and f.zu_sehen():
				var p: Dictionary = f.eintrag.get("app", {})
				if not p.get("anmeldung"):
					var name_ := String(p.get("name", "Andere Fenster")).left(60)
					if p.get("id") == "web:spotify-web":
						name_ = "Spotify"
					sichtbar[name_ if "://" not in name_ else "Web-App"] = true
		for c: Control in get_tree().get_nodes_in_group("claude_app"):
			if c.is_visible_in_tree():
				sichtbar["Claude"] = true
		if sichtbar:
			var apps: Dictionary = _tag().apps
			for n: String in sichtbar:
				apps[n] = int(apps.get(n, 0)) + 1
	_takt += 1
	if _geaendert and _takt % 30 == 0:
		Ablage.schreiben(DATEI, tage)
		_geaendert = false


func _exit_tree() -> void:
	Ablage.abschliessen()
	if _geaendert:
		Ablage.jetzt(DATEI, tage)


## -1 bedeutet unbekannt, ein fehlender Tarif wird nicht als kostenlose Nutzung dargestellt.
func buchen(name_: String, usd: float, tokens := 0, sek := 0.0) -> void:
	var l: Dictionary = _tag().api
	var e: Dictionary = l.get(name_, {})
	for k: String in ["anzahl", "offen", "usd", "tokens", "sek"]:
		if not e.has(k):
			e[k] = 0
	e.anzahl += 1
	e.offen += int(usd < 0.0)
	e.usd += maxf(usd, 0.0)
	e.tokens += tokens
	e.sek += sek
	l[name_] = e


func summe(praefix: String) -> Dictionary:
	var s := {"usd": 0.0, "offen": 0, "api": {}, "apps": {}}
	for datum: String in tage:
		if not datum.begins_with(praefix):
			continue
		var d: Dictionary = tage[datum]
		for n: String in d.apps:
			s.apps[n] = int(s.apps.get(n, 0)) + int(d.apps[n])
		for n: String in d.api:
			var e: Dictionary = s.api.get(n, {})
			for k: String in d.api[n]:
				e[k] = e.get(k, 0) + d.api[n][k]
			s.api[n] = e
			s.usd += d.api[n].usd
			s.offen += int(d.api[n].offen)
	return s


func betrag(usd: float) -> String:
	if usd < 0:
		return "Preis offen"
	if usd > 0 and usd < 0.00005:
		return "< 0,0001 USD"
	return ("%.4f USD" % usd).replace(".", ",")


func _preis(p: Array, ein: int, cache: int, aus: int) -> float:
	var treffer := clampi(cache, 0, ein)
	return ((ein - treffer) * p[0] + treffer * p[1] + aus * p[2]) / 1e6


## Ausschließlich response.done auswerten. Zu den Eingabetokens gehören auch frühere Runden.
func realtime(modell: String, u: Dictionary) -> void:
	var name_ := "ChefAI · " + modell
	var ein: Dictionary = u.input_token_details if u.get("input_token_details") is Dictionary else {}
	var aus: Dictionary = u.output_token_details if u.get("output_token_details") is Dictionary else {}
	var cache: Dictionary = ein.cached_tokens_details if ein.get("cached_tokens_details") is Dictionary else {}
	if not REALTIME.has(modell) or not ein or not aus:
		buchen(name_, -1, int(u.get("total_tokens", 0)))
		return
	if int(ein.get("cached_tokens", 0)) > 0 and not cache:
		buchen(name_ + " · Cache-Anteile fehlen", -1, int(u.get("total_tokens", 0)))
		return
	var wort := 0.0
	var menge := 0
	for art: String in ["audio", "text", "image"]:
		var k := art + "_tokens"
		var i := int(ein.get(k, 0))
		var o := int(aus.get(k, 0))
		var preis := _preis(REALTIME[modell][art], i, int(cache.get(k, 0)), o)
		if art == "audio":
			if i + o:
				buchen(name_ + " · Ton", preis, i + o)
		else:
			wort += preis
			menge += i + o
	if menge:
		buchen(name_ + " · Kontext und Text", wort, menge)
	var rest := int(u.get("total_tokens", 0)) - menge - int(ein.get("audio_tokens", 0)) - int(aus.get("audio_tokens", 0))
	if rest > 0:
		buchen(name_ + " · Details fehlen", -1, maxi(rest, 0))


func transkript(modell: String, sek: float, u: Dictionary) -> void:
	var dauer := float(u.get("seconds", sek))
	var usd := -1.0
	if modell in ["gpt-transcribe", "whisper-1"] and dauer > 0:
		usd = dauer * (MITSCHRIFT if modell == "gpt-transcribe" else 0.006) / 60.0
	elif modell in ["gpt-4o-transcribe", "gpt-4o-mini-transcribe"] and u.get("input_token_details") is Dictionary:
		var e: Dictionary = u.input_token_details
		usd = (int(e.get("audio_tokens", 0)) * 6.0 + int(e.get("text_tokens", 0)) * 2.5 + int(u.get("output_tokens", 0)) * 10.0) / 1e6
		if "mini" in modell:
			usd *= 0.5
	buchen("Mitschrift · " + modell, usd, int(u.get("total_tokens", 0)), dauer)


func gespraech(quelle: String, a: String, m: String, u: Dictionary, ein: int, aus: int) -> void:
	if not quelle:
		return
	var usd := -1.0
	if a == "openai" and OPENAI.has(m) and u.has("input_tokens"):
		var cache := int(u.input_tokens_details.get("cached_tokens", 0)) if u.get("input_tokens_details") is Dictionary else 0
		usd = _preis(OPENAI[m], ein, cache, aus)
		if m.begins_with("gpt-6") and ein > 272000:
			usd = _preis(OPENAI[m], ein, cache, 0) * 2.0 + _preis(OPENAI[m], 0, 0, aus) * 1.5
	elif a == "anthropic" and CLAUDE.has(m) and u.has("input_tokens"):
		var p: Array = CLAUDE[m]
		usd = _preis(p, ein, int(u.get("cache_read_input_tokens", 0)), aus)
		usd += float(u.get("cache_creation_input_tokens", 0)) * 0.25 * p[0] / 1e6
	buchen(quelle + " · " + m, usd, ein + aus)


func minutenpreis(m: String) -> String:
	var p: Array = REALTIME.get(m, REALTIME["gpt-realtime-2.1-mini"]).audio
	return "Pro Minute ca. %s für deine Stimme, %s für die Antwort und %s für die Mitschrift. Text und Kontext extra." % [betrag(p[0] * 600 / 1e6), betrag(p[2] * 1200 / 1e6), betrag(MITSCHRIFT)]
