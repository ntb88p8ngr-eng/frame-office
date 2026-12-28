extends RefCounted
## Selbsttest für Claude über das Abo: das echte Claude Code, aber gegen die nachgebaute Schnittstelle und mit eigenem, leerem Ordner.
## Läuft nur, wo Claude Code installiert ist. Dazu der Verlauf von ChefAI, der überall geprüft wird.

var p: Node
var url := ""


func _bis(was: Callable, s := 30.0) -> bool:
	return await p._warte_auf(was, s)


func lauf(pruefung: Node, url_: String) -> void:
	p = pruefung
	url = url_.trim_suffix("/v1")
	await _verlauf()
	var programm := Abo.programm()
	if programm.is_empty():
		print("  –       Claude über das Abo übersprungen (Claude Code nicht installiert)")
		return
	OS.set_environment("FRAME_OFFICE_CLAUDE_TEST", "1")
	OS.set_environment("ANTHROPIC_BASE_URL", url)
	OS.set_environment("ANTHROPIC_API_KEY", "test-key")
	OS.set_environment("DISABLE_AUTOUPDATER", "1")
	OS.set_environment("CLAUDE_CONFIG_DIR", ProjectSettings.globalize_path("user://abo-probe"))
	OS.set_environment("CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC", "1")
	await _dienst()
	await _gespraech()
	Einst.setze("claude_weg", "auto")
	for n in ["FRAME_OFFICE_CLAUDE_TEST", "ANTHROPIC_BASE_URL", "ANTHROPIC_API_KEY", "CLAUDE_CONFIG_DIR"]:
		OS.unset_environment(n)


## Gespräche mit ChefAI bleiben, lassen sich suchen, weiterführen und löschen
func _verlauf() -> void:
	Einst.setze("claude_weg", "api")
	var h: Helfer = p._haupt.helfer
	var k: HelferKopf = h.kopf
	k.vergessen()
	var vorher := k.archiv.liste().size()
	for t: String in ["Wie spät ist es in Tokio?", "Danke dir"]:
		h.inhalt.sagen(t)
		await _bis(func() -> bool: return not k.laeuft())
	var erstes := k.kennung
	p._soll("Gespräch mit ChefAI wird gesichert", k.archiv.liste().size() == vorher + 1 and k.archiv.liste()[0].titel == "Wie spät ist es in Tokio?" and int(k.archiv.liste()[0].zahl) == 4, k.archiv.liste().slice(0, 1))
	k.vergessen()
	p._soll("Neu fängt leer an, das alte bleibt", k.zeilen.is_empty() and k.archiv.liste().size() == vorher + 1)
	h.inhalt.sagen("Mach das Fenster auf")
	await _bis(func() -> bool: return not k.laeuft())
	var fund: Array = await k.archiv.suchen("tokio")
	p._soll("Suche findet ein altes Gespräch", fund.size() == 1 and fund[0].id == erstes, fund)
	h.inhalt.verlauf(true)
	await p._warte(0.4)
	var knopf: Array = h.inhalt._liste.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return "Tokio" in b.text)
	p._soll("Verlauf zeigt es zum Antippen", knopf.size() == 1)
	if knopf:
		knopf[0].pressed.emit()
		await p._warte(0.3)
	p._soll("Antippen führt es weiter", k.kennung == erstes and k.zeilen.size() == 4 and h.inhalt._liste == null, [k.kennung, k.zeilen.size()])
	h.inhalt.sagen("Und in Sydney?")
	await _bis(func() -> bool: return not k.laeuft())
	p._soll("Weitergeführtes Gespräch antwortet und wächst", k.zeilen.size() == 6 and k.zeilen[-1].art == "ki" and k.g.verlauf.size() == 6, k.zeilen.slice(-2))
	p._soll("ChefAI kann selbst nachsehen", "Fenster" in String(await k._ausfuehren("fruehere_gespraeche", {"suche": "fenster"})))
	var id: String = k.archiv.liste().filter(func(e: Dictionary) -> bool: return e.titel.begins_with("Mach das"))[0].id
	k.archiv.loeschen(id)
	Ablage.abschliessen()
	p._soll("Löschen entfernt die Datei", not FileAccess.file_exists(HelferKopf.ORDNER.path_join(id + ".json")) and k.archiv.liste().size() == vorher + 1)
	k.vergessen()


## Die Werkzeuge der App sind nur mit dem Schlüssel der Sitzung erreichbar
func _dienst() -> void:
	var d := WerkzeugDienst.new()
	p.add_child(d)
	d.liste = func() -> Array: return [{"name": "probe", "text": "Test", "felder": {"type": "object"}}]
	d.ausfuehren = func(_n: String, _a: Dictionary) -> String: return "gut"
	d.an()
	var codes := []
	for kopf: PackedStringArray in [PackedStringArray(), PackedStringArray(["Authorization: Bearer falsch"]), PackedStringArray(["Authorization: Bearer " + d.schluessel])]:
		var h := HTTPRequest.new()
		p.add_child(h)
		h.request("http://127.0.0.1:%d/mcp" % d.port, kopf + PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify({"jsonrpc": "2.0", "id": 1, "method": "tools/list"}))
		var e: Array = await h.request_completed
		codes.append(e[1])
		h.queue_free()
	p._soll("Werkzeugdienst verlangt den Schlüssel", codes == [401, 401, 200], codes)
	d.queue_free()


func _gespraech() -> void:
	await _bis(func() -> bool: return not Abo._prueft)
	await Abo.pruefen()
	p._soll("Claude Code ist erreichbar", Abo.stand == "bereit", [Abo.stand, Abo.programm()])
	Einst.setze("claude_weg", "abo")
	var h: Helfer = p._haupt.helfer
	var k: HelferKopf = h.kopf
	h.inhalt.sagen("Guten Morgen")
	p._soll("ChefAI antwortet über Claude Code", await _bis(func() -> bool: return not k.laeuft(), 60.0) and k.zeilen.size() == 2 and "Guten Morgen" in String(k.zeilen[-1].text), k.zeilen)
	var sitzung: String = k._abo.sitzung
	p._soll("Eigene Werkzeuge von Claude Code sind aus", sitzung != "" and not (await _werkzeuge()).any(func(n: String) -> bool: return n in ["Bash", "Read", "Write", "Edit", "WebFetch", "Agent", "Task"]), await _werkzeuge())
	h.inhalt.sagen("Mach raumlicht an")
	await _bis(func() -> bool: return not k.laeuft(), 60.0)
	p._soll("Werkzeuge der App laufen über Claude Code", k.zeilen.any(func(z: Dictionary) -> bool: return z.art == "schritt" and "Licht" in z.text) and k.zeilen[-1].art == "ki", k.zeilen.slice(2))
	h.inhalt.sagen("geheimbefehl bitte")
	p._soll("Rückfragen gelten auch hier", await _bis(func() -> bool: return not k.offen.is_empty(), 60.0), k.zeilen.slice(-2))
	k.entscheiden(false)
	await _bis(func() -> bool: return not k.laeuft(), 60.0)
	p._soll("Abgelehnt heißt nicht ausgeführt", not DirAccess.dir_exists_absolute("/tmp/frame-office-probe-nie") and "abgelehnt" in JSON.stringify(k.zeilen[-1]), k.zeilen[-1])
	# Prozess weg: das Gespräch geht mit derselben Kennung weiter
	k._abo._beenden()
	h.inhalt.sagen("Noch da?")
	await _bis(func() -> bool: return not k.laeuft(), 60.0)
	p._soll("Nach einem Neustart geht das Gespräch weiter", k._abo.sitzung == sitzung and "Noch da?" in String(k.zeilen[-1].text), [k.zeilen[-1], k._abo.sitzung, sitzung])
	# Wechsel auf den API-Key mitten im Gespräch
	Einst.setze("claude_weg", "api")
	h.inhalt.sagen("Und jetzt per Key?")
	await _bis(func() -> bool: return not k.laeuft(), 30.0)
	p._soll("Wechsel zum API-Key nimmt das Gespräch mit", "per Key" in String(k.zeilen[-1].text) and k.g.verlauf.size() > 6, [k.zeilen[-1], k.g.verlauf.size()])
	Einst.setze("claude_weg", "abo")
	h.inhalt.sagen("Und wieder zurück?")
	await _bis(func() -> bool: return not k.laeuft(), 60.0)
	p._soll("Und zurück zum Abo, mit Rückblick auf das Gespräch", k.g == k._abo and k.zeilen[-1].art == "ki" and k._abo.sitzung not in ["", sitzung], k.zeilen[-1])
	h.inhalt.sagen("Abbruch gleich")
	await p._warte(0.2)
	k.abbrechen()
	p._soll("Abbrechen klappt", await _bis(func() -> bool: return not k.laeuft(), 6.0) and k.zeilen[-1].art in ["fehler", "ki"], k.zeilen[-1])
	k.vergessen()
	p._soll("Keine Zugangsdatei bleibt liegen", Array(DirAccess.get_files_at(KiAbo.ORDNER)).filter(func(f: String) -> bool: return f.begins_with("werkzeuge-")).is_empty(), DirAccess.get_files_at(KiAbo.ORDNER))


## Welche Werkzeuge schickte Claude Code zuletzt mit?
func _werkzeuge() -> Array:
	var h := HTTPRequest.new()
	p.add_child(h)
	h.request(url + "/gesehen")
	var e: Array = await h.request_completed
	h.queue_free()
	var l: Array = JSON.parse_string((e[3] as PackedByteArray).get_string_from_utf8())
	for i in range(l.size() - 1, -1, -1):
		if String(l[i].pfad).begins_with("/v1/messages?"):
			return (l[i].inhalt.get("tools", []) as Array).map(func(t: Dictionary) -> String: return t.get("name", ""))
	return []
