class_name WerkzeugDienst
extends Node
## Reicht die Werkzeuge der App an Claude Code auf derselben Brille weiter (Model Context Protocol über HTTP).
## Hört nur auf 127.0.0.1 und nur, wer den Zufallsschlüssel dieser Sitzung mitschickt, bekommt eine Antwort.

signal gerufen(name_: String, angaben: Dictionary)

const GRENZE := 4000000

var liste := Callable()                     ## () -> Array wie KiGespraech.werkzeuge
var ausfuehren := Callable()                ## (name, angaben) -> String oder {"text", "bild"}
var schluessel := ""
var port := 0
var _server: TCPServer
var _gaeste: Array[Dictionary] = []


func an() -> bool:
	if _server:
		return true
	var s := TCPServer.new()
	if s.listen(0, "127.0.0.1") != OK:
		return false
	_server = s
	port = s.get_local_port()
	schluessel = Crypto.new().generate_random_bytes(32).hex_encode()
	return true


func aus() -> void:
	for g in _gaeste:
		(g.peer as StreamPeerTCP).disconnect_from_host()
	_gaeste.clear()
	if _server:
		_server.stop()
		_server = null
	schluessel = ""


func _exit_tree() -> void:
	aus()


func _process(_dt: float) -> void:
	if _server == null:
		return
	while _server.is_connection_available():
		var p := _server.take_connection()
		p.set_no_delay(true)
		if _gaeste.size() >= 24:
			p.disconnect_from_host()
		else:
			_gaeste.append({"peer": p, "daten": PackedByteArray(), "seit": Time.get_ticks_msec(), "stand": "liest", "puls": 0})
	for g: Dictionary in _gaeste.duplicate():
		var p: StreamPeerTCP = g.peer
		p.poll()
		var alt := Time.get_ticks_msec() - int(g.seit)
		if p.get_status() != StreamPeerTCP.STATUS_CONNECTED or g.stand == "liest" and alt > 15000 or g.stand == "fertig" and alt > 500:
			p.disconnect_from_host()
			_gaeste.erase(g)
			continue
		if g.stand == "arbeitet" and Time.get_ticks_msec() - int(g.puls) > 10000:      # Wartet der Chef mit der Antwort, bleibt die Leitung offen
			g.puls = Time.get_ticks_msec()
			p.put_data(": noch dabei\n\n".to_utf8_buffer())
		if g.stand != "liest":
			continue
		var n := p.get_available_bytes()
		if n > 0:
			var d: PackedByteArray = g.daten
			d.append_array(p.get_data(n)[1])
			g.daten = d
			if d.size() > GRENZE:
				_antwort(g, 413, "")
			else:
				_lesen(g)


func _lesen(g: Dictionary) -> void:
	var d: PackedByteArray = g.daten
	var ende := d.slice(0, 16384).get_string_from_ascii().find("\r\n\r\n")
	if ende < 0:
		if d.size() > 16384:
			_antwort(g, 431, "")
		return
	var zeilen := d.slice(0, ende).get_string_from_ascii().split("\r\n")
	var kopf := {}
	for z in zeilen.slice(1):
		kopf[z.get_slice(":", 0).to_lower()] = z.substr(z.find(":") + 1).strip_edges()
	var laenge := int(kopf.get("content-length", "0"))
	if d.size() < ende + 4 + laenge:
		return
	if schluessel.is_empty() or String(kopf.get("authorization", "")) != "Bearer " + schluessel:
		_antwort(g, 401, "")
		return
	if not zeilen[0].begins_with("POST "):
		_antwort(g, 200 if zeilen[0].begins_with("DELETE ") else 405, "")
		return
	var a: Variant = JSON.parse_string(d.slice(ende + 4, ende + 4 + laenge).get_string_from_utf8())
	if not a is Dictionary or not a.has("method"):
		_antwort(g, 400, "")
		return
	if not a.has("id"):                       # Mitteilungen brauchen keine Antwort
		_antwort(g, 202, "")
		return
	var nr: Variant = KiGespraech._ganze_zahlen(a.id)
	var ang: Dictionary = a.get("params", {}) if a.get("params") is Dictionary else {}
	match String(a.method):
		"initialize":
			_json(g, nr, {"protocolVersion": ang.get("protocolVersion", "2025-06-18"), "capabilities": {"tools": {}}, "serverInfo": {"name": "frame-office", "version": Einst.version()}})
		"ping":
			_json(g, nr, {})
		"tools/list":
			_json(g, nr, {"tools": (liste.call() as Array).map(func(w: Dictionary) -> Dictionary: return {"name": w.name, "description": w.text, "inputSchema": w.felder})})
		"tools/call":
			_rufen(g, nr, String(ang.get("name", "")), KiGespraech._ganze_zahlen(ang.get("arguments", {})) if ang.get("arguments") is Dictionary else {})
		_:
			_antwort(g, 200, JSON.stringify({"jsonrpc": "2.0", "id": nr, "error": {"code": -32601, "message": "unbekannt"}}))


## Kann dauern, wenn der Chef erst zustimmen muss: Die Antwort kommt deshalb als Strom
func _rufen(g: Dictionary, nr: Variant, n: String, a: Dictionary) -> void:
	g.stand = "arbeitet"
	g.puls = Time.get_ticks_msec()
	var p: StreamPeerTCP = g.peer
	p.put_data("HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n".to_utf8_buffer())
	var r: Variant = "Fehler: Dieses Werkzeug gibt es nicht."
	if (liste.call() as Array).any(func(w: Dictionary) -> bool: return w.name == n):
		gerufen.emit(n, a)
		r = await ausfuehren.call(n, a)
	if g not in _gaeste:
		return
	var teile := []
	if r is Dictionary:
		teile = [{"type": "text", "text": r.text if r.text else "OK"}, {"type": "image", "data": Marshalls.raw_to_base64(r.bild), "mimeType": KiGespraech._bildart(r.bild)}]
	else:
		teile = [{"type": "text", "text": String(r)}]
	p.put_data(("event: message\ndata: " + JSON.stringify({"jsonrpc": "2.0", "id": nr, "result": {"content": teile, "isError": r is String and r.begins_with("Fehler")}}) + "\n\n").to_utf8_buffer())
	g.stand = "fertig"
	g.seit = Time.get_ticks_msec()


func _json(g: Dictionary, nr: Variant, ergebnis: Dictionary) -> void:
	_antwort(g, 200, JSON.stringify({"jsonrpc": "2.0", "id": nr, "result": ergebnis}))


func _antwort(g: Dictionary, code: int, t: String) -> void:
	var b := t.to_utf8_buffer()
	var namen := {200: "OK", 202: "Accepted", 400: "Bad Request", 401: "Unauthorized", 405: "Method Not Allowed", 413: "Content Too Large", 431: "Headers Too Large"}
	(g.peer as StreamPeerTCP).put_data(("HTTP/1.1 %d %s\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [code, namen[code], b.size()]).to_utf8_buffer() + b)
	g.stand = "fertig"
	g.seit = Time.get_ticks_msec()
