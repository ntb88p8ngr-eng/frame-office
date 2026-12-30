class_name OpenAIDirekt
extends KiGespraech
## ChefAI über die Realtime-API. Ein WebSocket pro Gespräch, ein aktiver Auftrag.
## Die lokale Sprechpause bestimmt das Ende. Das Transkript dient nur der Anzeige.
signal aufnahme(zeile: Dictionary)
signal mitschrift(zeile: Dictionary)
signal phase(text: String)

const MODELLE := ["gpt-realtime-2.1-mini", "gpt-realtime-2.1"]
const STIMMEN := ["marin", "cedar", "shimmer"]
const FORMAT := {"type": "audio/pcm", "rate": 24000}
const URL := "wss://api.openai.com/v1/realtime?model="
const RUHE := 75000

var per_mikro := false
var ton := DirektTon.new()
var _ws: WebSocketPeer
var _zustand := ""
var _frist := 0
var _nummer := 0
var _laut := true
var _nachricht := ""
var _eingabe_verlauf := {}
var _wartend: Array[PackedByteArray] = []
var _aufgenommen := 0
var _am_ende := false
var _eingaben := {}
var _antwort_id := ""
var _ausgabe := ""
var _alles := ""
var _aufrufe := {}
var _runden := 0
var _erwartet := false
var _hat_ton := false


func _init() -> void:
	anbieter = "openai"


## Erst hier: Godot schaltet _process beim Einfügen in den Baum ein, ein Aufruf in _init bliebe wirkungslos.
func _ready() -> void:
	set_process(_ws != null)


func in_sitzung() -> bool:
	return _ws != null and _zustand == "ruhe" and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func _anschluss(peer: WebSocketPeer) -> Error:
	var key := Ki.schluessel("openai")
	if not key or "\n" in key or "\r" in key:
		return ERR_INVALID_PARAMETER
	peer.handshake_headers = PackedStringArray(["Authorization: Bearer " + key])
	return peer.connect_to_url(URL + modell, TLSOptions.client())


func konfiguration() -> Dictionary:
	var funktionen := []
	for w: Dictionary in werkzeuge:
		funktionen.append({"type": "function", "name": w.name, "description": w.text, "parameters": w.felder})
	var stimme: String = Einst.hole("direkt_stimme")
	var aufnahmeformat := {"format": FORMAT, "turn_detection": null,
		"transcription": {"model": "gpt-transcribe", "prompt": "Gespräch in Frame Office mit ChefAI über Apps, Godot und das Büro."}}
	var ausgabeformat := {"format": FORMAT, "voice": stimme if stimme in STIMMEN else STIMMEN[0]}
	return {"type": "session.update", "session": {"type": "realtime", "instructions": system,
		"audio": {"input": aufnahmeformat, "output": ausgabeformat},
		"output_modalities": ["audio" if _laut else "text"], "tools": funktionen,
		"max_output_tokens": 2048, "reasoning": {"effort": "low"}}}


func senden(text: String) -> void:
	if laeuft:
		return
	if Strom.flug or not Ki.bereit("openai"):
		fehler.emit("Flugmodus ist an." if Strom.flug else "Für OpenAI direkt fehlt ein OpenAI-Key unter Einstellungen → KI-Zugänge.")
		return
	var wer := get_parent()
	Sprache.verstummen(wer)
	if not Sprache.direkt_belegen(wer):
		fehler.emit("Das Mikrofon oder die Sprachausgabe ist gerade belegt.")
		return
	_nummer += 1
	laeuft = true
	_laut = Einst.hole("direkt_ton")
	per_mikro = text.is_empty()
	_nachricht = text
	_am_ende = false
	_aufgenommen = 0
	_hat_ton = false
	_ausgabe = ""
	_alles = ""
	_aufrufe.clear()
	_runden = 0
	_antwort_id = ""
	_wartend.clear()
	var wahl: String = Einst.hole("direkt_modell")
	modell = wahl if wahl in MODELLE else MODELLE[0]
	if not _ws or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_ws = WebSocketPeer.new()
		_ws.inbound_buffer_size = 4194304
		_ws.outbound_buffer_size = 2097152
		_ws.max_queued_packets = 512
		_zustand = "verbinden"
		_frist = Time.get_ticks_msec() + 12000
		if _anschluss(_ws) != OK:
			_aus("Verbindung zu OpenAI fehlgeschlagen. Prüfe deinen Key und das WLAN.")
			return
		set_process(true)
	else:
		_bereit()
	phase.emit("Mikrofon wird geöffnet …" if per_mikro else "OpenAI antwortet …")
	if per_mikro:
		_aufnehmen()


func _aufnehmen() -> void:
	Sprache.direkt_hoeren(get_parent(), _block, _gesprochen)


func _block(p: PackedFloat32Array) -> void:
	if laeuft and per_mikro and not _am_ende:
		_wartend.append(DirektTon.pcm(p))
		_aufgenommen += p.size()


func _gesprochen(grund: String, gehoert: bool) -> void:
	if not laeuft:
		return
	if grund or not gehoert or _aufgenommen < 1600:
		_aus(grund if grund else "Ich habe nichts gehört. Tippe auf das Mikrofon, um erneut zu sprechen.")
		return
	_am_ende = true
	phase.emit("OpenAI antwortet …")


func _schicken(e: Dictionary) -> bool:
	if not _ws or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN or _ws.send_text(JSON.stringify(e)) != OK:
		_aus("OpenAI konnte die Daten nicht empfangen. Bitte erneut versuchen.")
		return false
	return true


func _nachricht_anlegen(rolle: String, text: String) -> bool:
	return _schicken({"type": "conversation.item.create", "item": {"type": "message", "role": rolle,
		"content": [{"type": "output_text" if rolle == "assistant" else "input_text", "text": text}]}})


func _bereit() -> void:
	_zustand = "eingabe"
	_frist = Time.get_ticks_msec() + 100000


func _eingabe() -> void:
	if per_mikro:
		for i in mini(_wartend.size(), 8):
			if _ws.get_current_outbound_buffered_amount() > 262144:
				return
			if not _schicken({"type": "input_audio_buffer.append", "audio": Marshalls.raw_to_base64(_wartend.pop_front())}):
				return
		if not _am_ende or _wartend:
			return
		if not _schicken({"type": "input_audio_buffer.commit"}):
			return
		_zustand = "bestaetigen"
		_frist = Time.get_ticks_msec() + 10000
	elif _nachricht_anlegen("user", _nachricht):
		_eingabe_verlauf = {"role": "user", "content": _nachricht}
		_anfordern()


func _anfordern() -> void:
	_runden += 1
	if _runden > max_runden:
		_aus("Pause nach %d Schritten. Bitte neu beauftragen." % max_runden)
		return
	_antwort_id = ""
	_ausgabe = ""
	_zustand = "antwort"
	_frist = Time.get_ticks_msec() + 30000
	if _schicken({"type": "response.create"}):
		_erwartet = true


func _process(_dt: float) -> void:
	if not _ws:                              # im Release stürzt ein Aufruf auf null die ganze App ab
		set_process(false)
		return
	if Strom.flug or not Ki.bereit("openai"):
		_aus("OpenAI direkt wurde getrennt. Prüfe Flugmodus und API-Key." if laeuft else "")
		return
	_ws.poll()
	for i in mini(48, _ws.get_available_packet_count()):
		var d: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if d is Dictionary:
			_event(d)
		if not _ws:
			return
	if _ws.get_ready_state() in [WebSocketPeer.STATE_CLOSING, WebSocketPeer.STATE_CLOSED]:
		_aus("Verbindung zu OpenAI beendet. Prüfe WLAN, API-Key und Modellzugriff." if laeuft else "")
		return
	if Time.get_ticks_msec() > _frist:
		_aus("Zeitlimit bei OpenAI direkt erreicht. Bitte erneut versuchen." if laeuft else "")
		return
	if _zustand == "eingabe":
		_eingabe()
	if not laeuft:
		return
	var fertig_gesprochen := ton.pumpen(get_parent(), _zustand == "ausklang")
	if fertig_gesprochen < 0:
		_aus("Die Tonwiedergabe ist fehlgeschlagen. Prüfe das Ausgabegerät.")
	elif fertig_gesprochen == 1:
		_abschliessen()


func _event(d: Dictionary) -> void:
	var typ := String(d.get("type", ""))
	match typ:
		"error":
			# Fehlertexte können Anmelde- oder Gesprächsdaten enthalten.
			var code := String(d.error.get("code", "")) if d.get("error") is Dictionary else ""
			var hinweis := "Prüfe Modellzugriff und Key unter KI-Zugänge."
			if code in ["insufficient_quota", "rate_limit_exceeded"]:
				hinweis = "Prüfe dein API-Guthaben oder versuch es später erneut."
			_aus("OpenAI hat die Anfrage abgelehnt. " + hinweis)
		"session.created":
			if _zustand == "verbinden":
				_zustand = "einrichten"
				_schicken(konfiguration())
		"session.updated":
			if _zustand != "einrichten":
				return
			# Beim Wiederverbinden nur die letzten Textnachrichten übernehmen.
			for z: Dictionary in verlauf.slice(-12):
				if z.get("role") in ["user", "assistant"] and z.get("content") is String:
					if not _nachricht_anlegen(z.role, String(z.content).left(1600)):
						return
			_bereit()
		"input_audio_buffer.committed":
			if _zustand != "bestaetigen" or not d.get("item_id"):
				return
			var z := {"art": "ich", "text": "Sprachnachricht"}
			var v := {"role": "user", "content": z.text}
			_eingabe_verlauf = v
			_eingaben[d.item_id] = {"zeile": z, "eintrag": v, "dauer": _aufgenommen / float(Mikrofon.RATE)}
			aufnahme.emit(z)
			_anfordern()
		"conversation.item.input_audio_transcription.completed", "conversation.item.input_audio_transcription.failed":
			var id := String(d.get("item_id", ""))
			if not _eingaben.has(id):
				return
			var e: Dictionary = _eingaben[id]
			_eingaben.erase(id)
			if typ.ends_with("completed"):
				Kosten.transkript("gpt-transcribe", e.dauer, d.usage if d.get("usage") is Dictionary else {})
				var t := String(d.get("transcript", "")).strip_edges()
				if t:
					e.zeile.text = t
					e.eintrag.content = t
					mitschrift.emit(e.zeile)
			else:
				Kosten.buchen("Mitschrift · gpt-transcribe", -1, 0, e.dauer)
		"response.created":
			if _zustand == "antwort" and not _antwort_id:
				_antwort_id = String(d.response.id)
		"response.output_audio.delta", "response.output_text.delta", "response.output_audio_transcript.delta":
			if _zustand != "antwort" or not _antwort_id or d.get("response_id") != _antwort_id:
				return
			_frist = Time.get_ticks_msec() + 30000
			if typ == "response.output_audio.delta":
				if _laut:
					_hat_ton = true
					if not ton.anhaengen(Marshalls.base64_to_raw(d.delta)):
						_aus("Die Audiodaten sind unvollständig oder zu lang.")
			else:
				_ausgabe += String(d.delta)
				text_stueck.emit(d.delta)
		"response.done":
			if _zustand == "antwort" and _antwort_id and d.response.get("id") == _antwort_id:
				_antwort_fertig(d.response)


func _antwort_fertig(r: Dictionary) -> void:
	_erwartet = false
	Kosten.realtime(modell, r.usage if r.get("usage") is Dictionary else {})
	if r.get("status") != "completed":
		_aus("Die OpenAI-Antwort wurde unterbrochen. Prüfe API-Zugang und Guthaben.")
		return
	var funktionen := []
	var text := ""
	for o: Dictionary in r.get("output", []):
		if o.get("type") == "function_call":
			funktionen.append(o)
		elif o.get("type") == "message":
			for c: Dictionary in o.get("content", []):
				text += String(c.get("text", c.get("transcript", "")))
	if not _ausgabe and text:
		_ausgabe = text
		text_stueck.emit(text)
	if _ausgabe:
		_alles += ("\n" if _alles else "") + _ausgabe
	if funktionen:
		_zustand = "werkzeug"
		_frist = Time.get_ticks_msec() + 180000
		_ausfuehren_liste(funktionen, _nummer)
	elif not _alles and not _hat_ton:
		_aus("OpenAI hat keine Antwort geliefert.")
	else:
		_zustand = "ausklang"
		_frist = Time.get_ticks_msec() + 100000


func _gueltig(n: String, a: Variant) -> bool:
	if not a is Dictionary:
		return false
	for w in werkzeuge:
		if w.name != n:
			continue
		var schema: Dictionary = w.felder
		for k: String in schema.get("required", []):
			if not a.has(k):
				return false
		for k: String in a:
			if not schema.properties.has(k):
				return false
			var feld: Dictionary = schema.properties[k]
			if feld.has("enum") and a[k] not in feld["enum"]:
				return false
			match feld.type:
				"string":
					if not a[k] is String: return false
				"boolean":
					if not a[k] is bool: return false
				"integer":
					if not a[k] is int: return false
				"number":
					if not (a[k] is int or a[k] is float): return false
				_:
					return false
		return true
	return false


func _ausfuehren_liste(l: Array, nr: int) -> void:
	for o: Dictionary in l:
		var id := String(o.get("call_id", ""))
		if not id or _aufrufe.has(id) or _aufrufe.size() >= 24:
			_aus("Ungültiger oder wiederholter Werkzeugaufruf.")
			return
		_aufrufe[id] = true
		var a: Variant = _ganze_zahlen(JSON.parse_string(String(o.get("arguments", ""))))
		var ergebnis := "Fehler im Werkzeugnamen oder in den Argumenten."
		var bild := PackedByteArray()
		if _gueltig(String(o.get("name", "")), a):
			werkzeug.emit(o.name, a)
			var wert: Variant = await ausfuehren.call(o.name, a)
			if nr != _nummer or not laeuft:
				return
			if wert is Dictionary:
				ergebnis = wert.get("text", "")
				bild = wert.get("bild", PackedByteArray())
			else:
				ergebnis = str(wert)
		if not _schicken({"type": "conversation.item.create", "item": {"type": "function_call_output", "call_id": id, "output": ergebnis.left(14000)}}):
			return
		if bild:
			var daten := "data:image/jpeg;base64," + Marshalls.raw_to_base64(bild)
			if not _schicken({"type": "conversation.item.create", "item": {"type": "message", "role": "user", "content": [{"type": "input_image", "image_url": daten}]}}):
				return
	_anfordern()


func _abschliessen() -> void:
	_zustand = "ruhe"
	_frist = Time.get_ticks_msec() + RUHE
	laeuft = false
	ton.stoppen(get_parent())
	Sprache.direkt_frei(get_parent())
	# Nur abgeschlossene Runden bei einem neuen Verbindungsaufbau übertragen.
	if _alles:
		verlauf.append(_eingabe_verlauf)
		verlauf.append({"type": "message", "role": "assistant", "content": _alles})
	_eingabe_verlauf = {}
	verlauf = verlauf.slice(-24)
	fertig.emit(_alles)


func abbrechen() -> void:
	_aus("Abgebrochen." if laeuft else "")


func _aus(meldung: String) -> void:
	_nummer += 1
	set_process(false)
	var aktiv := laeuft
	laeuft = false
	if _ws:
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			if _erwartet:
				_ws.send_text('{"type":"response.cancel"}')
			_ws.close()
		_ws = null
	if _erwartet:
		Kosten.buchen("ChefAI · " + modell, -1)
	_erwartet = false
	for e: Dictionary in _eingaben.values():
		Kosten.buchen("Mitschrift · gpt-transcribe", -1, 0, e.dauer)
	_eingaben.clear()
	_eingabe_verlauf = {}
	_wartend.clear()
	_zustand = ""
	ton.stoppen(get_parent())
	Sprache.direkt_frei(get_parent())
	if aktiv and meldung:
		fehler.emit(meldung)


func _exit_tree() -> void:
	_aus("")
