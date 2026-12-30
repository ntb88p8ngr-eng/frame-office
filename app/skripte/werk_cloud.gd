class_name WerkCloud
extends Werk
## Claude als Managed Agent: eine Sitzung in der Cloud mit eigener Linux-Maschine. Läuft weiter, auch wenn die Brille aus ist.
## Die App hört nur zu und holt nach einem Neustart nach, was sie verpasst hat.

signal _strom_weiter

const SYSTEM := """Du arbeitest als Fachkraft für %s in einem kleinen Spielestudio. Dein Chef sitzt in einem VR-Büro und sieht deine Arbeit auf Bildschirmen an der Wand.
%s

Dein Arbeitsplatz ist eine eigene Linux-Maschine in der Cloud (Ubuntu 24.04, x86_64) mit Internet.
- Ist ein Repo eingebunden, liegt es unter /workspace/repo. Sonst arbeite in /workspace/projekt.
- Dateien der Kollegen liegen unter /mnt/session/uploads/projekt (nur lesen, kopiere sie, bevor du sie änderst).
- Lege alles, was Chef oder Kollegen brauchen, unter /mnt/session/outputs/ ab: ohne Unterordner, mit klaren Dateinamen, viele zusammengehörige Dateien als ZIP. Nur das kommt im Büro an.
- Mach oft Bilder: Skizzen, Entwürfe und Bildschirmfotos vom laufenden Spiel als PNG nach /mnt/session/outputs/. Der Chef sieht sie sofort auf der Tafel.
- Godot, wenn es gebraucht wird: von den offiziellen Releases auf GitHub laden, mit --headless oder unter xvfb-run starten.""" + REGELN
const SCHRITTE := {"bash": "Führt aus: %s", "read": "Liest %s", "write": "Schreibt %s", "edit": "Ändert %s", "glob": "Sucht Dateien: %s", "grep": "Durchsucht den Code: %s", "web_search": "Sucht im Netz: %s", "web_fetch": "Liest %s"}
const MAX_MITGEBEN := 60

static var _hochgeladen := {}      ## Pfad@Zeit -> Datei-id

var _strom: KiAnfrage
var _strom_code := -1
var _horcht := false
var _gesehen := {}
var _puffer := []
var _holt_nach := false
var _halt := false
var _idle_egal := false            ## das Ende eines unterbrochenen Durchgangs ist kein Ergebnis
var _lief := false
var _text := ""
var _nr := 0
var _dateien_zeit := 0
var _holt_dateien := false
var _in_arbeit := {}
var _weg := false
var _gesendet := 0


func _c(n: String, sonst: Variant) -> Variant:
	if not m.cloud.has(n):
		m.cloud[n] = sonst
	return m.cloud[n]


func sitzung() -> String:
	return String(_c("sitzung", ""))


# ------------------------------------------------------------------ Aufträge
func senden(text: String) -> void:
	laeuft = true
	_halt = false
	_lief = false
	_text = ""
	_nr += 1
	var nr := _nr
	m.zustand = "denkt"
	m.taetigkeit = "Richtet seinen Rechner in der Cloud ein" if sitzung().is_empty() else "Liest den Auftrag"
	Team.melde(m)
	for versuch in 2:
		if sitzung().is_empty():
			if not await _anlegen() or nr != _nr or _halt:
				return
		else:
			await _mitgeben()
			await _grenze_setzen()
		if nr != _nr or _halt:
			return
		var e := await _schicken({"type": "user.message", "content": [{"type": "text", "text": text}]}, text)
		if e.code == 200:
			_gesendet = Time.get_ticks_msec()
			_horchen()
			return
		if e.code == 404 or (e.code == 400 and "archived" in Cloud.meldung(e)):
			_vergessen()        # Sitzung gibt es nicht mehr: mit neuer Maschine weiter
			continue
		return _fehler(e)
	_fehler({"code": 404, "text": ""})


## Nach einem Netzfehler ist unklar, ob die Nachricht ankam. Erst nachsehen, dann nochmal schicken.
func _schicken(ereignis: Dictionary, text := "") -> Dictionary:
	var e := {}
	for v in 4:
		e = await Cloud.posten("/sessions/%s/events" % sitzung(), {"events": [ereignis]})
		if e.code != 0 or _weg:
			return e
		await Cloud.warte(2 + v * 3)
		if text:
			var l := await Cloud.holen("/sessions/%s/events?limit=5&order=desc&types%%5B%%5D=user.message" % sitzung())
			for x: Dictionary in l.d.get("data", []) if l.code == 200 else []:
				if x.get("content") is Array and x.content and String(x.content[0].get("text", "")) == text and not _gesehen.has(x.id):
					return {"code": 200, "d": {}, "text": ""}
	return e


func _anlegen() -> bool:
	if not m.modell:
		if not Ki.modelle.has(m.anbieter):
			var fehler: String = await Ki.modelle_laden(m.anbieter)
			if _weg or _halt:
				return false
			if fehler:
				laeuft = false
				Team.werk_fehler(m, fehler)
				return false
		m.modell = Ki.vorschlag(m.anbieter)
	for versuch in 2:
		var art := Projekt.art(Team.projekt_von(m))
		var u := await Cloud.umgebung("film" if art == "film" else "3d" if art == "modell" or "3D" in m.rolle or "Blender" in m.rolle else "standard")
		if u.has("fehler"):
			return _kein(u.fehler)
		var a := await Cloud.agent(m.rolle, m.modell, fuer_art(SYSTEM, art) % [m.rolle, Team.rollentext(m.rolle)], gemeinsame())
		if a.has("fehler"):
			return _kein(a.fehler)
		var grenze := Team.spielraum(m)
		var d := {"agent": a.id, "environment_id": u.id, "title": "%s: %s" % [m.name, m.aufgabe.left(80)], "metadata": {"projekt": String(Team.projekt_von(m).get("id", "")).left(100)}, "budget": Cloud.betrag(grenze)}
		var quellen := []
		if Projekt.repo_name(String(Team.projekt_von(m).get("repo", ""))):
			var r := {"type": "github_repository", "url": "https://github.com/" + String(Team.projekt_von(m).repo), "mount_path": "/workspace/repo"}
			# Ohne Freigabe geht kein Token mit: öffentliche Repos kann Claude dann lesen, aber nirgends schreiben
			if Projekt.mit_github(Team.projekt_von(m)):
				await Github.frisch()
				r["authorization_token"] = Ki.github_token()
			quellen.append(r)
		else:
			quellen = await _quellen()
		if quellen:
			d["resources"] = quellen
		var e := await Cloud.posten("/sessions", d)
		if e.code == 400 and "budget" in Cloud.meldung(e).to_lower():
			d.erase("budget")            # Modell ohne Listenpreis
			m.cloud["ohne_grenze"] = true
			e = await Cloud.posten("/sessions", d)
		if e.code == 200 and e.d.has("id"):
			m.cloud["sitzung"] = String(e.d.id)
			m.cloud["grenze"] = grenze
			m.cloud["letztes"] = ""
			m.cloud["ein"] = 0
			m.cloud["aus"] = 0
			m.cloud["usd"] = 0.0
			m.cloud["offen"] = {}
			_gesehen.clear()
			Team.sichern(false)
			return true
		if e.code in [400, 404] and versuch == 0 and not "resource" in Cloud.meldung(e).to_lower():
			Cloud.kennungen.clear()      # gemerkte Umgebung oder Agent gehört zu einem anderen Konto
			continue
		return _kein(e)
	return false


func _kein(e: Dictionary) -> bool:
	if Cloud.kein_zugang(e):
		laeuft = false
		Team.ohne_cloud(m)
	else:
		_fehler(e)
	return false


func vergessen() -> void:
	var s := sitzung()
	_vergessen()
	if s:
		Cloud.posten("/sessions/%s/archive" % s, {})


func _vergessen() -> void:
	m.cloud = {"dateien": _c("dateien", []), "auftrag_ab": _c("auftrag_ab", 0.0), "zusatz": _c("zusatz", 0.0)}
	_gesehen.clear()


## Ausgaben je Auftrag begrenzt der Anbieter selbst. Die Sitzung zählt insgesamt, deshalb wächst die Grenze mit.
func _grenze_setzen() -> void:
	m.cloud.erase("am_limit")
	if _c("ohne_grenze", false):
		return
	var neu := float(_c("usd", 0.0)) + Team.spielraum(m)
	var e := await Cloud.posten("/sessions/" + sitzung(), {"budget": Cloud.betrag(neu)})
	if e.code == 200:
		m.cloud["grenze"] = neu


## Dateien der Kollegen hochladen, damit sie im Container liegen
func _quellen() -> Array:
	var l := []
	var da: Dictionary = _c("mitgegeben", {})
	var summe := 0
	var platz_da := 40000000 if Projekt.art(Team.projekt_von(m)) in ["spiel", "office"] else 400000000       # für den Schnitt braucht es alle Szenen
	for f in Projekt.dateien(Team.projekt_von(m)):
		if String(f.rel).begins_with(m.name + "/") or da.get(f.rel, 0) == f.zeit or l.size() >= MAX_MITGEBEN or summe + f.gross > platz_da:
			continue
		var s := "%s@%d" % [f.pfad, f.zeit]
		if not _hochgeladen.has(s):
			var id := await Cloud.hochladen(String(f.rel).get_file(), FileAccess.get_file_as_bytes(f.pfad))
			if id.is_empty():
				continue
			_hochgeladen[s] = id
		summe += f.gross
		da[f.rel] = f.zeit
		(_c("eigene", {}) as Dictionary)["%s:%d" % [String(f.rel).get_file(), f.gross]] = true
		l.append({"type": "file", "file_id": _hochgeladen[s], "mount_path": "/projekt/" + String(f.rel)})
	return l


func _mitgeben() -> void:
	if Team.projekt_von(m).get("repo", ""):
		return
	for q: Dictionary in await _quellen():
		await Cloud.posten("/sessions/%s/resources" % sitzung(), q)


func unterbrechen() -> void:
	_halt = true
	_nr += 1
	# Ein Stopp schließt offene Aufrufe. Eine Antwort auf die Frage geht danach als normale Nachricht hin.
	m.frage.erase("werkzeug")
	m.cloud["offen"] = {}
	_in_arbeit.clear()
	if not laeuft or sitzung().is_empty():
		laeuft = false
		return
	laeuft = false
	_idle_egal = true
	m.live = ""
	await _schicken({"type": "user.interrupt"})


func antwort(text: String, frage: Dictionary) -> String:
	var nr := String(frage.get("werkzeug", ""))
	if nr.is_empty() or sitzung().is_empty():
		senden("Antwort des Chefs auf deine Frage „%s“: %s" % [frage.get("text", ""), text])
		return ""
	return await _ergebnis(nr, text)


func _ergebnis(nr: String, text: String) -> String:
	var e := await _schicken({"type": "user.custom_tool_result", "custom_tool_use_id": nr, "content": [{"type": "text", "text": text}]})
	if e.code == 200:
		(_c("offen", {}) as Dictionary).erase(nr)
		_in_arbeit.erase(nr)
		if laeuft:
			_horchen()
		return ""
	return Ki.fehlertext("anthropic", e)


## Nach dem Budgetstopp: Grenze anheben, dann macht die Sitzung von selbst weiter
func mehr_geld() -> void:
	laeuft = true
	_halt = false
	_lief = true
	m.cloud.erase("am_limit")
	await _grenze_setzen()
	_horchen()


func _fehler(e: Dictionary) -> void:
	laeuft = false
	Team.werk_fehler(m, Ki.fehlertext("anthropic", e))


# ------------------------------------------------------------------ Zuhören
func fortsetzen() -> void:
	if sitzung().is_empty():
		return
	for id: String in _c("gesehen", []):
		_gesehen[id] = true
	laeuft = true
	_lief = true
	_horchen()


func _horchen() -> void:
	if _horcht:
		return
	_horcht = true
	var warten := 1.0
	var erster := true
	while laeuft and is_inside_tree() and not _weg:
		_strom = KiAnfrage.new()
		_strom.stille = 150.0
		_strom.takt = 40
		_puffer = []
		_holt_nach = true
		_strom_code = -1
		_strom.ereignis.connect(_vom_strom)
		_strom.verbunden.connect(func() -> void: _strom_weiter.emit())
		_strom_lauf(_strom)
		await _strom_weiter
		# Erst die Vergangenheit, dann was inzwischen über den Strom kam
		var alt := await Cloud.ereignisse(sitzung(), String(_c("letztes", "")))
		if _weg:
			break
		if alt.code == 404:
			_vergessen()
			_strom.abbrechen()
			laeuft = false
			Team.werk_fehler(m, "Die Sitzung in der Cloud gibt es nicht mehr. Gib den Auftrag nochmal, dann richte ich einen neuen Rechner ein.")
			break
		if alt.code in [401, 403]:
			_strom.abbrechen()
			laeuft = false
			Team.werk_fehler(m, Ki.fehlertext("anthropic", {"code": alt.code, "text": ""}))
			break
		for x: Dictionary in alt.liste:
			_verarbeiten(x)
		_holt_nach = false
		for x: Dictionary in _puffer:
			_verarbeiten(x)
		_puffer = []
		if alt.liste:
			warten = 1.0
		if not erster and laeuft and alt.code == 200:
			await _status_pruefen()
		erster = false
		if laeuft and _strom_code < 0:
			await _strom_weiter
		if laeuft:
			await Cloud.warte(warten)
			warten = minf(warten * 2, 30)
	if _strom:
		_strom.abbrechen()
	_horcht = false


func _strom_lauf(s: KiAnfrage) -> void:
	var e: Dictionary = await s.anfragen(HTTPClient.METHOD_GET, Ki.url("anthropic") + "/sessions/%s/events/stream?event_deltas%%5B%%5D=agent.message&event_deltas%%5B%%5D=agent.thinking" % sitzung(), Cloud.kopf())
	if s == _strom:
		_strom_code = e.code
		_strom_weiter.emit()


func _vom_strom(d: Dictionary) -> void:
	if _holt_nach:
		_puffer.append(d)
	else:
		_verarbeiten(d)


## Fragt den Stand direkt ab, falls ein Ereignis verloren ging
func _status_pruefen() -> void:
	var e := await Cloud.holen("/sessions/" + sitzung())
	if e.code != 200 or not laeuft:
		return
	if not _lief and Time.get_ticks_msec() - _gesendet < 20000 * Cloud.eile:
		return
	_verbrauch(e.d.get("usage", {}))
	if e.d.get("status") == "terminated":
		laeuft = false
		_vergessen()
		Team.werk_fehler(m, "Die Sitzung in der Cloud wurde beendet.")
	elif e.d.get("status") == "idle" and m.frage.is_empty() and (_c("offen", {}) as Dictionary).is_empty():
		_durchgang_fertig()


func _verarbeiten(ev: Dictionary) -> void:
	var art := String(ev.get("type", ""))
	if art == "event_start":
		if m.zustand != "frage" and laeuft:
			m.zustand = "denkt"
			m.live = ""
			Team.melde(m)
		return
	if art == "event_delta":
		var t: Variant = ev.get("delta", {}).get("content", {}).get("text")
		if t is String and laeuft:
			m.live = (m.live + String(t)).right(3000)
			Team.melde(m)
		return
	var nr := String(ev.get("id", ""))
	if nr.is_empty() or _gesehen.has(nr) or ev.get("processed_at") == null:
		return
	_gesehen[nr] = true
	m.cloud["letztes"] = String(ev.processed_at)
	var g: Array = _c("gesehen", [])
	g.append(nr)
	if g.size() > 200:
		m.cloud["gesehen"] = g.slice(-120)
	match art:
		"session.status_running", "agent.thinking":
			_lief = true
			if laeuft and m.zustand != "frage":
				m.zustand = "denkt"
		"agent.message":
			_lief = true
			var t := ""
			for b: Dictionary in ev.get("content", []):
				t += String(b.get("text", ""))
			if t.strip_edges():
				_text = t.strip_edges()
				m.notiere("text", _text)
			m.live = ""
		"agent.tool_use":
			_lief = true
			m.schritte += 1
			_schritt(String(ev.get("name", "")), ev.get("input", {}) if ev.get("input") is Dictionary else {})
		"agent.tool_result":
			_ausgabe(ev)
		"agent.custom_tool_use":
			_lief = true
			if ev.get("evaluated_permission") != "deny":
				(_c("offen", {}) as Dictionary)[nr] = {"name": ev.get("name", ""), "input": ev.get("input", {})}
				if ev.get("evaluated_permission") == "allow":
					_werkzeug(nr)
		"user.custom_tool_result":
			var id := String(ev.get("custom_tool_use_id", ""))
			(_c("offen", {}) as Dictionary).erase(id)
			if m.frage.get("werkzeug", "") == id:
				Team.frage_zurueck(m)          # vom Server geschlossen, z. B. nach einem Stopp
		"session.usage":
			_verbrauch(ev.get("usage", {}))
		"span.model_request_end":
			var u: Dictionary = ev.get("model_usage", {})
			var ein := int(u.get("input_tokens", 0)) + int(u.get("cache_read_input_tokens", 0)) + int(u.get("cache_creation_input_tokens", 0))
			_buchen(int(_c("ein", 0)) + ein, int(_c("aus", 0)) + int(u.get("output_tokens", 0)), -1.0)
		"session.status_rescheduled":
			if laeuft:
				m.taetigkeit = "Claude ist gerade überlastet, es geht gleich weiter"
		"session.error":
			_sitzungsfehler(ev.get("error", {}))
		"session.status_terminated", "session.deleted":
			if laeuft:
				laeuft = false
				Team.werk_fehler(m, "Die Sitzung in der Cloud wurde beendet.")
			_vergessen()
		"session.status_idle":
			_ruhe(ev.get("stop_reason", {}))
	if not laeuft and not _idle_egal and _strom:
		_strom.abbrechen()
	Team.melde(m)


func _ruhe(grund: Dictionary) -> void:
	match String(grund.get("type", "")):
		"requires_action":
			for id: String in grund.get("event_ids", []):
				if (_c("offen", {}) as Dictionary).has(id):
					_werkzeug(id)
		"budget_reached":
			if laeuft:
				laeuft = false
				m.cloud["am_limit"] = true
				Team.budget_erreicht(m)
		"retries_exhausted":
			if laeuft:
				laeuft = false
				Team.werk_fehler(m, "Claude war mehrmals nicht erreichbar. Tippe auf Weiter, dann versuche ich es nochmal.")
		"refusal":
			if laeuft:
				laeuft = false
				Team.werk_fehler(m, "Claude hat diese Aufgabe abgelehnt. Formuliere sie anders.")
		_:
			if _idle_egal:
				_idle_egal = false
				_lief = false
				if laeuft:
					_nachsehen()
			elif laeuft and _lief:
				_durchgang_fertig()


## War der Durchgang beim Unterbrechen schon vorbei, kommt kein zweites Ende. Dann den Stand abfragen.
func _nachsehen() -> void:
	await Cloud.warte(5)
	if laeuft and not _lief:
		await _status_pruefen()


func _durchgang_fertig() -> void:
	var nr := _nr
	if m.has_meta("schluss") and int(m.get_meta("schluss")) == nr:
		return
	m.set_meta("schluss", nr)
	m.taetigkeit = "Legt die Ergebnisse ab"
	Team.melde(m)
	# Dateien tauchen erst ein paar Sekunden nach dem Schreiben in der Liste auf
	for pause: float in [1.5, 2.5]:
		await Cloud.warte(pause)
		while _holt_dateien:
			await get_tree().process_frame
		await _dateien_holen()
	if nr != _nr or _halt:
		return
	laeuft = false
	if _strom:
		_strom.abbrechen()
	Team.runde_fertig(m, _text)
	await Cloud.warte(20)              # Nachzügler
	if not _weg and not laeuft and sitzung():
		_dateien_holen()


func _schritt(n: String, a: Dictionary) -> void:
	var was := String(a.get("description", a.get("command", ""))) if n == "bash" else str(a.get("file_path", a.get("path", a.get("query", a.get("pattern", a.get("url", ""))))))
	if n in ["read", "write", "edit"]:
		was = was.get_file()
	elif n == "web_fetch":
		was = was.trim_prefix("https://").trim_prefix("http://").get_slice("/", 0)
	was = was.strip_edges().replace("\n", " ")
	if laeuft and m.zustand != "frage":      # nach einem Stopp kommen noch letzte Ereignisse an
		m.zustand = "arbeitet"
	var t := (String(SCHRITTE.get(n, n + " %s")) % was).left(110)
	if laeuft:
		m.taetigkeit = t
	m.notiere("schritt", t)
	if "/mnt/session/outputs" in JSON.stringify(a):
		_dateien_bald()


func _ausgabe(ev: Dictionary) -> void:
	var t := ""
	for b: Dictionary in ev.get("content", []) if ev.get("content") is Array else []:
		if b.get("type") == "text":
			t += String(b.get("text", ""))
		elif b.get("type") == "image" and b.get("source") is Dictionary:
			if b.source.get("type") == "base64":
				Team.bild(m, Marshalls.base64_to_raw(String(b.source.get("data", ""))), m.taetigkeit)
			elif b.source.get("type") == "file":
				_bild_holen(String(b.source.get("file_id", "")))
	if t.strip_edges():
		m.notiere("fehler" if ev.get("is_error") else "ausgabe", t.strip_edges().left(700))


func _bild_holen(id: String) -> void:
	var b := await Cloud.laden(id)
	if b and not _weg:
		Team.bild(m, b, m.taetigkeit)


func _werkzeug(nr: String) -> void:
	if _in_arbeit.has(nr) or not laeuft:
		return
	_in_arbeit[nr] = true
	var w: Dictionary = (_c("offen", {}) as Dictionary).get(nr, {})
	var a: Dictionary = w.get("input", {}) if w.get("input") is Dictionary else {}
	match String(w.get("name", "")):
		"chef_fragen":
			Team.fragen(m, String(a.get("frage", "")), optionen(a), "agent", {"werkzeug": nr})
		"stand_melden":
			melde_stand(a)
			_ergebnis(nr, "Ist angezeigt.")
		_:
			_ergebnis(nr, "Fehler: Dieses Werkzeug gibt es nicht.")


func _sitzungsfehler(f: Dictionary) -> void:
	var text := String(f.get("message", "Unbekannter Fehler"))
	var art := String(f.get("type", ""))
	if "repository" in art:
		text = "Das GitHub-Repo ließ sich nicht laden. Prüfe die Adresse und gib es in der App GitHub frei. (%s)" % text.left(120)
	elif "billing" in art:
		text = "Das Guthaben bei Claude ist leer."
	m.notiere("fehler", text)
	if f.get("retry_status", {}).get("type", "") in ["exhausted", "terminal"] and laeuft:
		laeuft = false
		Team.werk_fehler(m, text.left(240))


# ------------------------------------------------------------------ Verbrauch und Dateien
func _verbrauch(u: Dictionary) -> void:
	if u.is_empty():
		return
	var ein := int(u.get("input_tokens", 0)) + int(u.get("cache_read_input_tokens", 0))
	if u.get("cache_creation") is Dictionary:
		for w: Variant in u.cache_creation.values():
			ein += int(w) if w is float or w is int else 0
	_buchen(ein, int(u.get("output_tokens", 0)), Cloud.preis(u))


func _buchen(ein: int, aus: int, usd: float) -> void:
	var alt := float(_c("usd", 0.0))
	Team.verbuchen(m, ein - int(_c("ein", 0)), aus - int(_c("aus", 0)), usd - alt if usd >= 0 else 0.0, usd >= 0)
	m.cloud["ein"] = ein
	m.cloud["aus"] = aus
	if usd >= 0:
		m.cloud["usd"] = usd


func _dateien_bald() -> void:
	if Time.get_ticks_msec() - _dateien_zeit < 15000 * Cloud.eile:
		return
	_dateien_zeit = Time.get_ticks_msec()
	await Cloud.warte(8)
	if not _weg and sitzung():
		_dateien_holen()


## Holt neue Ergebnisse ins Projekt. Rückgabe: Anzahl.
func _dateien_holen() -> int:
	if _holt_dateien:
		return 0
	_holt_dateien = true
	var n := 0
	var da: Array = _c("dateien", [])
	for f: Dictionary in await Cloud.dateiliste(sitzung()):
		var id := String(f.get("id", ""))
		if id in da or f.get("downloadable") == false or (_c("eigene", {}) as Dictionary).has("%s:%d" % [f.get("filename", ""), int(f.get("size_bytes", 0))]):
			continue
		da.append(id)
		if int(f.get("size_bytes", 0)) > Projekt.grenze(String(f.get("filename", ""))):
			m.notiere("info", "%s ist zu groß für die Brille und bleibt in der Cloud." % f.get("filename", ""))
			continue
		var b := await Cloud.laden(id)
		if b:
			Team.datei(m, String(f.get("filename", "datei")), b)
			n += 1
		else:
			da.erase(id)
	_holt_dateien = false
	return n


## Entlassen: anhalten, Ergebnisse sichern, Sitzung schließen
func beenden() -> void:
	var lief := laeuft
	var s := sitzung()
	if lief:
		await unterbrechen()
	if s:
		for i in 6:
			var e := await Cloud.holen("/sessions/" + s)
			if e.code != 200 or e.d.get("status") != "running":
				break
			await Cloud.warte(2)
		await _dateien_holen()
		await Cloud.posten("/sessions/%s/archive" % s, {})
	_weg = true
	if _strom:
		_strom.abbrechen()
	queue_free()


func _exit_tree() -> void:
	_weg = true
	if _strom:
		_strom.abbrechen()
