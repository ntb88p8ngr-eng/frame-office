class_name KiAnfrage
extends RefCounted
## HTTP-Anfrage in einem eigenen Thread, damit Verschlüsselung und Netz nie ein Bild kosten.
## Kann Antworten Stück für Stück liefern (Server-Sent Events).

signal ereignis(daten: Dictionary)
signal verbunden                  ## ein Ereignisstrom steht
signal _ende(ergebnis: Dictionary)

const STILLE := 240.0             ## so lange darf ein Anbieter schweigen

static var _offene := []

var stille := STILLE
var grenze := 0                   ## größte erlaubte Antwort in Bytes, 0 = beliebig
var takt := 6                     ## ms zwischen zwei Blicken aufs Netz; lange Ströme schauen seltener
var _faden: Thread
var _halt := false


func holen(url: String, kopf: PackedStringArray) -> Dictionary:
	return await _starten(HTTPClient.METHOD_GET, url, kopf, "")


func senden(url: String, kopf: PackedStringArray, inhalt: Dictionary) -> Dictionary:
	return await _starten(HTTPClient.METHOD_POST, url, kopf, als_json(inhalt))


## JSON ohne rohe Steuerzeichen, etwa Farbcodes aus Befehlsausgaben: Damit lehnt der Anbieter die ganze Anfrage ab (Fehler 400).
static func als_json(inhalt: Variant) -> String:
	return RegEx.create_from_string("[\\x00-\\x1f]").sub(JSON.stringify(inhalt), " ", true)


## Beliebiger Inhalt, Antwort als Bytes in "roh"
func senden_roh(url: String, kopf: PackedStringArray, inhalt: PackedByteArray) -> Dictionary:
	return await _starten(HTTPClient.METHOD_POST, url, kopf, inhalt)


## Jede andere Methode (HTTPClient.METHOD_…), Inhalt als Text oder Bytes
func anfragen(art: int, url: String, kopf: PackedStringArray, inhalt: Variant = "") -> Dictionary:
	return await _starten(art, url, kopf, inhalt)


func abbrechen() -> void:
	_halt = true


## Beim Beenden der App: alle Verbindungen schließen und die Threads einsammeln
static func alle_beenden() -> void:
	for a: KiAnfrage in _offene:
		a._halt = true
	for a: KiAnfrage in _offene:
		if a._faden and a._faden.is_started():
			a._faden.wait_to_finish()
	_offene.clear()


func _starten(art: int, url: String, kopf: PackedStringArray, inhalt: Variant) -> Dictionary:
	_faden = Thread.new()
	_offene.append(self)
	_faden.start(_lauf.bind(art, url, kopf, inhalt))
	var e: Dictionary = await _ende
	if _faden.is_started():
		_faden.wait_to_finish()
	_offene.erase(self)
	return e


func _lauf(art: int, url: String, kopf: PackedStringArray, inhalt: Variant) -> void:
	var e := _arbeiten(art, url, kopf, inhalt)
	_ende.emit.call_deferred(e)


func _arbeiten(art: int, url: String, kopf: PackedStringArray, inhalt: Variant) -> Dictionary:
	var erg := {"code": 0, "text": "", "roh": PackedByteArray(), "warten": 0.0, "abbruch": false, "kopf": {}}
	var tls := url.begins_with("https://")
	var rest := url.trim_prefix("https://").trim_prefix("http://")
	var i := rest.find("/")
	var host := rest if i < 0 else rest.left(i)
	var pfad := "/" if i < 0 else rest.substr(i)
	var port := 443 if tls else 80
	if ":" in host:
		port = int(host.get_slice(":", 1))
		host = host.get_slice(":", 0)
	var c := HTTPClient.new()
	if c.connect_to_host(host, port, TLSOptions.client() if tls else null) != OK:
		return erg
	var frist := Time.get_ticks_msec() + 20000
	while c.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		c.poll()
		OS.delay_msec(4)
		if _halt or Time.get_ticks_msec() > frist:
			erg.abbruch = _halt
			return erg
	if c.get_status() != HTTPClient.STATUS_CONNECTED:
		return erg
	var ok := c.request_raw(art, pfad, kopf, inhalt) if inhalt is PackedByteArray else c.request(art, pfad, kopf, inhalt)
	if ok != OK:
		return erg
	frist = Time.get_ticks_msec() + int(stille * 1000)
	while c.get_status() == HTTPClient.STATUS_REQUESTING:
		c.poll()
		OS.delay_msec(5)
		if _halt or Time.get_ticks_msec() > frist:
			erg.abbruch = _halt
			return erg
	if not c.has_response():
		return erg
	erg.code = c.get_response_code()
	var antwortkopf := c.get_response_headers_as_dictionary()
	var strom := false
	for k: String in antwortkopf:
		erg.kopf[k.to_lower()] = antwortkopf[k]
		if k.to_lower() == "content-type" and "event-stream" in String(antwortkopf[k]):
			strom = true
		elif k.to_lower() == "retry-after":
			erg.warten = float(antwortkopf[k])
	if strom and erg.code == 200:
		verbunden.emit.call_deferred()
	var puffer := PackedByteArray()
	while c.get_status() == HTTPClient.STATUS_BODY:
		c.poll()
		if c.get_status() != HTTPClient.STATUS_BODY:
			break
		var stueck := c.read_response_body_chunk()
		if stueck.is_empty():
			OS.delay_msec(takt)
			if Time.get_ticks_msec() > frist:
				erg.code = 0
				return erg
		else:
			frist = Time.get_ticks_msec() + int(stille * 1000)
			puffer.append_array(stueck)
			if grenze > 0 and puffer.size() > grenze:
				erg.code = 0
				return erg
			if strom and erg.code == 200:
				puffer = _zerlegen(puffer)
		if _halt:
			erg.abbruch = true
			return erg
	if not strom or erg.code != 200:
		erg.roh = puffer
		var typ := ""
		for k: String in antwortkopf:
			if k.to_lower() == "content-type":
				typ = antwortkopf[k]
		if typ.is_empty() or "json" in typ or typ.begins_with("text/"):
			erg.text = puffer.get_string_from_utf8()
	return erg


## Schneidet fertige Ereignisse ab und meldet sie; der Rest bleibt für den nächsten Durchgang
func _zerlegen(b: PackedByteArray) -> PackedByteArray:
	var anfang := 0
	while true:
		var z := b.find(10, anfang)
		if z < 0:
			break
		var zeile := b.slice(anfang, z).get_string_from_utf8().strip_edges()
		anfang = z + 1
		if zeile.begins_with("data:"):
			var d: Variant = JSON.parse_string(zeile.substr(5).strip_edges()) if "[DONE]" not in zeile else null
			if d is Dictionary:
				ereignis.emit.call_deferred(d)
	return b.slice(anfang)
