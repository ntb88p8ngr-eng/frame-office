extends Node
## Test nur auf Loopback. Die Gegenstelle erhält ausschließlich Testdaten.

class Buero extends Node3D:
	var os_: ChefOS
	var spieler := {}


class MikroProbe extends Mikrofon:
	var stumm := false

	func start(_quelle: String, _vorne: Node) -> void:
		pass

	func lesen(_vorne: Node) -> bool:
		if not proben:
			var p := PackedFloat32Array()
			p.resize(24000)
			if not stumm:
				for i in range(3200, 9600):
					p[i] = 0.125 if i % 16 < 8 else -0.125
			fuettern(p)
		return true


class FensterProbe extends Fensterspiegel:
	func bereit() -> bool:
		return true

	func zu_sehen() -> bool:
		return visible_test

	var visible_test := true


class Lokal extends OpenAIDirekt:
	var port := 0
	var stumm := false

	func _anschluss(peer: WebSocketPeer) -> Error:
		return peer.connect_to_url("ws://127.0.0.1:%d" % port)

	func _aufnehmen() -> void:
		var mikro := MikroProbe.new()
		mikro.stumm = stumm
		Sprache.direkt_hoeren(get_parent(), _block, _gesprochen, mikro)


var fehler := 0
var tcp := TCPServer.new()
var peer: WebSocketPeer
var pakete := []
var k: HelferKopf
var fehlertexte := []
var antworten := []
var gestartete := 0
var nr := 0
var b := Buero.new()


func pruefe(gut: bool, was: String) -> void:
	print("PASS " if gut else "FAIL ", was)
	if not gut:
		fehler += 1


func _prozess() -> void:
	if tcp.is_connection_available():
		peer = WebSocketPeer.new()
		peer.inbound_buffer_size = 512000
		peer.outbound_buffer_size = 512000
		peer.accept_stream(tcp.take_connection())
	if peer:
		peer.poll()
		while peer.get_available_packet_count():
			pakete.append(JSON.parse_string(peer.get_packet().get_string_from_utf8()))


func bis(test: Callable) -> bool:
	var ende := Time.get_ticks_msec() + 1800
	while Time.get_ticks_msec() < ende:
		_prozess()
		if test.call():
			return true
		await get_tree().process_frame
	return false


func sende(d: Dictionary) -> void:
	peer.send_text(JSON.stringify(d))


func hole(typ: String) -> Dictionary:
	if await bis(func() -> bool: return pakete.any(func(q: Dictionary) -> bool: return q.type == typ)):
		for d: Dictionary in pakete:
			if d.type == typ:
				pakete.erase(d)
				return d
	pruefe(false, "Paket fehlt " + typ + " " + str(fehlertexte))
	return {}


func verbinden(mit_ton: bool) -> bool:
	if not await bis(func() -> bool: return peer != null and peer.get_ready_state() == WebSocketPeer.STATE_OPEN):
		pruefe(false, "WebSocket-Verbindung")
		return false
	sende({"type": "session.created"})
	var d := await hole("session.update")
	if not d:
		return false
	pruefe(d.session.audio.input.turn_detection == null and d.session.audio.input.format.rate == 24000 and d.session.audio.output.voice == "marin", "PCM24, lokales Satzende, Stimme")
	pruefe(d.session.output_modalities == (["audio"] if mit_ton else ["text"]), "Gewählte Modalität")
	pruefe(d.session.tools.size() > 10 and d.session.tools[0].type == "function", "ChefOS-Werkzeuge konfiguriert")
	sende({"type": "session.updated"})
	return true


func beginn() -> void:
	await hole("response.create")
	nr += 1
	sende({"type": "response.created", "response": {"id": str(nr)}})


func ende(aufrufe := []) -> void:
	var u := {"total_tokens": 400, "input_token_details": {"audio_tokens": 100, "text_tokens": 200,
		"cached_tokens": 110, "cached_tokens_details": {"audio_tokens": 50, "text_tokens": 60}},
		"output_token_details": {"audio_tokens": 80, "text_tokens": 20}}
	sende({"type": "response.done", "response": {"id": str(nr), "status": "completed", "usage": u, "output": aufrufe}})


func taste(wo: Node, t: String) -> bool:
	for kind: Button in wo.find_children("*", "Button", true, false):
		if kind.text == t:
			kind.pressed.emit()
			return true
	return false


func tarif_angezeigt(wo: Node, preis: String) -> bool:
	for l: Label in wo.find_children("*", "Label", true, false):
		if preis in l.text:
			return true
	return false


func lauf() -> void:
	if not OS.has_feature("editor") or Ki.schluessel("openai") or Kosten.tage:
		pruefe(false, "Bitte ausschließlich über voice_pruefen.sh starten")
		return
	pruefe(tcp.listen(0, "127.0.0.1") == OK, "Lokaler Testserver")
	var codex := Obstladen.finden("codex")
	pruefe(not codex.is_empty() and Obstladen.starter(codex).web == "https://chatgpt.com/codex/", "Codex im Katalog")
	if codex:
		Obstladen.auftrag(codex)
		pruefe(Obstladen.ist_da(codex), "Optionale Codex-Web-App hinzufügen")
		Obstladen.auftrag(codex, "entfernen")
		pruefe(not Obstladen.ist_da(codex), "Codex-Web-App entfernen")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	add_child(viewport)
	var os := ChefOS.new()
	os.schlicht = true
	viewport.add_child(os)
	add_child(b)
	b.os_ = os
	var kamera := Camera3D.new()
	b.add_child(kamera)
	b.spieler.kamera = kamera
	k = HelferKopf.new(b)
	var live := Lokal.new()
	live.port = tcp.get_local_port()
	k.direkt = live
	b.add_child(k)
	k.fehler.connect(func(t: String) -> void: fehlertexte.append(t))
	k.antwort.connect(func(t: String) -> void: antworten.append(t))
	Sprache.ort = func(_wer: Object) -> Node3D: return b
	Sprache.spricht.connect(func(_wer: Object, an: bool) -> void:
		if an:
			gestartete += 1)
	var blase := HelferTafel.new(k)
	var tafel := SubViewport.new()
	tafel.size = Vector2i(820, 620)
	add_child(tafel)
	tafel.add_child(blase)
	Einst.setze("helfer_anbieter", "abo")
	os.oeffnen("einstellungen", "helfer")
	await get_tree().process_frame
	pruefe(not Einst.hole("helfer_direkt") and not Einst.hole("direkt_weiter"), "Direktmodus und Weiterhören sind freiwillig")
	pruefe(taste(os.offen, "OpenAI direkt"), "OpenAI direkt in Einstellungen")
	await get_tree().process_frame
	pruefe(taste(os.offen, "Standard") and Einst.hole("direkt_modell") == "gpt-realtime-2.1", "Standardmodell wählbar")
	pruefe(tarif_angezeigt(os.offen._inhalt, "0,0768 USD für die Antwort"), "Preis der Standardstimme aktualisiert")
	pruefe(taste(os.offen, "Mini · schnell") and Einst.hole("direkt_modell") == "gpt-realtime-2.1-mini", "Schnelles Modell wählbar")
	pruefe(tarif_angezeigt(os.offen._inhalt, "0,0240 USD für die Antwort"), "Preis der Mini-Stimme aktualisiert")
	pruefe(os.offen._inhalt.size.x <= os.offen._rolle.size.x, "Direktmodus passt auf den Monitor")
	pruefe(Einst.hole("helfer_direkt") and not HelferKopf.mit_abo(), "OpenAI ersetzt Claude-Abo für ChefAI")
	k.direkt_start()
	pruefe(not k.laeuft() and "OpenAI-Key" in fehlertexte.back() and not Sprache.nimmt_auf(), "Ohne Key keine Aufnahme")
	Ki._cfg.set_value("schluessel", "openai", "lokaler-test")
	pruefe(HelferKopf.anbieter() == "openai", "OpenAI ist einziger Gesprächsanbieter")
	k.vergessen()
	k.direkt_start()
	pruefe(Sprache.nimmt_auf() and Sprache.besitzer == k, "Zentrales Mikrofon für ChefAI reserviert")
	Sprache.diktieren(self, func(_s: String) -> void: pass)
	pruefe(Sprache.nimmt_auf() and Sprache.besitzer == k, "Diktat übernimmt die laufende Aufnahme nicht")
	if not await verbinden(true):
		return
	var paket := await hole("input_audio_buffer.append")
	if not paket:
		return
	var ton := Marshalls.base64_to_raw(paket.audio)
	pruefe(ton.size() == 72000 and ton.decode_s16(9600) > 0 and not Sprache.nimmt_auf(), "Sprechpause und PCM16 mono bei 24 kHz")
	pruefe(DirektTon.pcm(PackedFloat32Array([0.125, -1.5])).decode_s16(0) == 4095, "Abtastwert richtig skaliert")
	await hole("input_audio_buffer.commit")
	sende({"type": "input_audio_buffer.committed", "item_id": "eins"})
	await beginn()
	sende({"type": "response.output_audio_transcript.delta", "response_id": "alt", "delta": "Fremde Antwort"})
	sende({"type": "response.output_audio_transcript.delta", "response_id": "1", "delta": "Hallo!"})
	sende({"type": "response.output_audio.delta", "response_id": "1", "delta": Marshalls.raw_to_base64(ton.slice(0, 9600))})
	pruefe(await bis(func() -> bool: return gestartete == 1), "3D-Ton vor Antwortende")
	ende()
	pruefe(await bis(func() -> bool: return not k.laeuft()), "Wiedergabe endet und gibt Kanal frei")
	pruefe(antworten == ["Hallo!"] and not Sprache._direkt, "Genau eine Antwort ohne Vorlesen")
	sende({"type": "conversation.item.input_audio_transcription.completed", "item_id": "eins", "transcript": "Guten Tag", "usage": {"seconds": 0.2}})
	pruefe(await bis(func() -> bool: return k.zeilen[0].text == "Guten Tag"), "Verspätete Mitschrift landet an der richtigen Stelle")
	var id := k.kennung
	pruefe(k.archiv.laden(id).zeilen[0].text == "Guten Tag", "Verlauf enthält Text")
	var tage := Kosten.summe(Time.get_date_string_from_system())
	pruefe(is_equal_approx(tage.usd, (50 * 10 + 50 * 0.3 + 140 * 0.6 + 60 * 0.06 + 80 * 20 + 20 * 2.4) / 1e6 + 0.2 * 0.0045 / 60), "Kosten mit getrenntem Cache und Mitschrift")
	pruefe(not "Guten Tag" in JSON.stringify(Kosten.tage), "Kosten ohne Gesprächsinhalte")
	Einst.setze("helfer_ohne_nachfrage", true)
	blase.sagen("Datei lesen")
	await hole("conversation.item.create")
	await beginn()
	ende([{"type": "function_call", "name": "datei_lesen", "arguments": '{"pfad":"~/probe.txt"}', "call_id": "a"}])
	pruefe(await bis(func() -> bool: return not k.offen.is_empty()), "Dateizugriff erfordert Bestätigung")
	k.entscheiden(false)
	var ergebnis := await hole("conversation.item.create")
	if not ergebnis:
		return
	pruefe(ergebnis.item.type == "function_call_output" and "abgelehnt" in ergebnis.item.output, "Ablehnung an Realtime übermittelt")
	await beginn()
	ende([{"type": "function_call", "name": "selbst", "arguments": '{"aktion":"ungültig"}', "call_id": "b"}])
	var ungueltig := await hole("conversation.item.create")
	if not ungueltig:
		return
	pruefe("Fehler" in ungueltig.item.output, "Ungültige Werkzeugparameter abgefangen")
	await beginn()
	Einst.setze("direkt_ton", false)
	pruefe(not k.laeuft() and not live._ws and not Sprache._direkt, "Stumm beendet aktiven Auftrag")
	pruefe(live.verlauf.size() == 2 and live.verlauf[0].content == "Guten Tag", "Abgebrochene Büroaktion bleibt aus dem Kontext")
	peer = null
	k.vergessen()
	k.senden("Nur schreiben")
	if not await verbinden(false):
		return
	await hole("conversation.item.create")
	await beginn()
	sende({"type": "response.output_text.delta", "response_id": str(nr), "delta": "Klar."})
	ende()
	pruefe(await bis(func() -> bool: return not k.laeuft()) and gestartete == 1 and antworten.back() == "Klar.", "Nur Text bleibt auf OpenAI")
	k.senden("Abbruch")
	await beginn()
	peer.close()
	pruefe(await bis(func() -> bool: return not k.laeuft()) and not Sprache._direkt, "Netzabbruch gibt Kanal frei")
	pruefe(live.verlauf.size() == 2 and live.verlauf[-1].content == "Klar.", "Nach Netzabbruch nur abgeschlossene Runden übertragen")
	pruefe(Kosten.summe(Time.get_date_string_from_system()).offen == 2, "Beide abgebrochenen Antworten haben offene Kosten")
	k.oeffnen(id)
	pruefe(k.g == live and k.zeilen[0].text == "Guten Tag", "Wiederaufnahme aus lokalem Verlauf")
	pruefe(live.verlauf.size() == 2 and live.verlauf[-1].content == "Hallo!", "Auch im Archiv kein abgebrochener Auftrag")
	live.stumm = true
	k.direkt_start()
	Sprache.direkt_fertig(k)
	pruefe(not k.laeuft() and not Sprache._direkt and not Sprache.nimmt_auf(), "Stille wird verworfen")
	k.direkt_start()
	k.abbrechen()
	pruefe(not k.laeuft() and not Sprache._direkt and not Sprache.nimmt_auf(), "Stopp schließt die Aufnahme")
	k.direkt_start()
	Strom.flug = true
	live._process(0.0)
	pruefe(not k.laeuft() and not live._ws and not Sprache._direkt and "Flugmodus" in fehlertexte.back(), "Flugmodus beendet die Verbindung")
	Strom.flug = false
	k.direkt_start()
	live._frist = 0
	live._process(0.0)
	pruefe(not k.laeuft() and not live._ws and not Sprache._direkt and "Zeitlimit" in fehlertexte.back(), "Zeitlimit gibt das Mikrofon frei")
	pruefe(live._gueltig("licht", {"linien": 1.2}) and not live._gueltig("befehl", {"zweck": "T"}) and not live._gueltig("fremd", {}), "Nur gültige registrierte Befehle")
	Einst.setze("helfer_direkt", false)
	pruefe(HelferKopf.mit_abo(), "Klassische Einstellung bleibt erhalten")
	Kosten.gespraech("ChefAI", "openai", "unbekannt", {}, 55, 10)
	Kosten.gespraech("Claude-App", "anthropic", "claude-sonnet-4-6", {"input_tokens": 75, "cache_read_input_tokens": 25}, 100, 10)
	tage = Kosten.summe(Time.get_date_string_from_system().left(7))
	pruefe(tage.offen >= 2 and is_equal_approx(tage.api["Claude-App · claude-sonnet-4-6"].usd, 0.0003825), "Unbekannte Preise und Desktop-Chat separat")
	var f := FensterProbe.new()
	var f2 := FensterProbe.new()
	f.eintrag = {"app": {"name": "ChatGPT"}, "titel": "Privater Fenstertitel"}
	f2.eintrag = f.eintrag
	Fenster.offene().append_array([f, f2])
	Kosten._sekunde()
	f.visible_test = false
	f2.visible_test = false
	Kosten._sekunde()
	f.visible_test = true
	Einst.setze("app_zeiten", false)
	Kosten._sekunde()
	Fenster.offene().erase(f)
	Fenster.offene().erase(f2)
	f.free()
	f2.free()
	pruefe(Kosten.summe(Time.get_date_string_from_system()).apps.get("ChatGPT") == 1 and not "Privater Fenstertitel" in JSON.stringify(Kosten.tage), "Keine doppelte Zeit oder Fenstertitel, Erfassung abschaltbar")
	os.oeffnen("einstellungen", "kosten")
	await get_tree().process_frame
	pruefe(taste(os.offen, "Dieser Monat"), "Monatsübersicht")
	await get_tree().process_frame
	var felder: Array = os.offen._inhalt.find_children("*", "LineEdit", true, false)
	if felder:
		felder[0].text = "12,99"
		felder[0].text_submitted.emit("12,99")
	pruefe(Einst.hole("app_preise").get("ChatGPT") == 1299, "Eigener Abopreis in Cent")
	await get_tree().create_timer(0.1).timeout
	pruefe(os.offen._inhalt.size.x <= os.offen._rolle.size.x, "Kostenansicht passt auf den Monitor")
	felder = os.offen._inhalt.find_children("*", "LineEdit", true, false)
	if felder:
		felder[0].text = ""
		felder[0].text_submitted.emit("")
	pruefe(not Einst.hole("app_preise").has("ChatGPT"), "Eigener Preis entfernbar")
	tcp.stop()
	tafel.queue_free()
	viewport.queue_free()
	b.queue_free()
	await get_tree().create_timer(0.25).timeout
	print("VOICE OK" if not fehler else "FEHLER %d" % fehler)
