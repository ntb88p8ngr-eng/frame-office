class_name Empfang
extends Node
## Holt kurze Texte vom Handy oder PC in die Brille, zum Beispiel API-Keys. Solange man wartet, gibt es im eigenen WLAN eine
## kleine Seite; danach ist sie wieder weg. Der Code steht nur in der Brille: Aus ihm entsteht der Schlüssel, mit dem die Seite
## den Text verschlüsselt. Wer im selben WLAN mitliest, sieht also nichts, und ohne Code nimmt die Brille nichts an.

signal angekommen(text: String)
signal geaendert

const PORTE := [8420, 8421, 8422, 8423, 8424]
const ZEICHEN := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"      ## ohne 0, O, 1 und I
const RUNDEN := 20000
const DAUER := 300.0
const GRENZE := 200000             ## größte Anfrage in Bytes
const VERSUCHE := 5

var code := ""
var adresse := ""                  ## leer: es wird nicht gewartet
var fehler := ""
var rest := 0.0
var _server: TCPServer
var _gaeste: Array[Dictionary] = []
var _falsch := 0
var _seite := PackedByteArray()


func warten() -> bool:
	return _server != null


## Adresse dieser Brille im eigenen Netz. WLAN zuerst, nie eine öffentliche.
static func eigene_adresse() -> String:
	var best := ""
	for i: Dictionary in IP.get_local_interfaces():
		var n: String = i.name
		if n == "lo" or n.begins_with("docker") or n.begins_with("veth") or n.begins_with("virbr") or n.begins_with("tun") or n.begins_with("tailscale"):
			continue
		for a: String in i.addresses:
			if privat(a) and not ":" in a and (best.is_empty() or n.begins_with("wl")):
				best = a
	return best


static func privat(a: String) -> bool:
	a = a.trim_prefix("::ffff:")
	if a.begins_with("10.") or a.begins_with("192.168.") or a == "127.0.0.1":
		return true
	return a.begins_with("172.") and int(a.get_slice(".", 1)) >= 16 and int(a.get_slice(".", 1)) <= 31


## Öffnet die Seite. auf: nur für den Selbsttest
func an(auf := "") -> bool:
	aus()
	fehler = ""
	var a := auf if auf else eigene_adresse()
	if a.is_empty():
		fehler = "Die Brille ist in keinem WLAN."
		geaendert.emit()
		return false
	for p: int in PORTE:
		var s := TCPServer.new()
		if s.listen(p, a) == OK:
			_server = s
			adresse = "%s:%d" % [a, p]
			break
	if _server == null:
		fehler = "Der Empfang ließ sich nicht öffnen."
		geaendert.emit()
		return false
	code = ""
	for b in Crypto.new().generate_random_bytes(8):
		code += ZEICHEN[b & 31]
	_falsch = 0
	rest = DAUER
	if _seite.is_empty():
		_seite = FileAccess.get_file_as_bytes("res://assets/web/senden.html")
	geaendert.emit()
	return true


func aus() -> void:
	for g in _gaeste:
		(g.peer as StreamPeerTCP).disconnect_from_host()
	_gaeste.clear()
	if _server:
		_server.stop()
		_server = null
	code = ""
	adresse = ""
	rest = 0.0
	geaendert.emit()


func _exit_tree() -> void:
	aus()


func _process(dt: float) -> void:
	if _server == null:
		return
	rest -= dt
	if rest <= 0.0:
		aus()
		return
	while _server.is_connection_available():
		var p := _server.take_connection()
		if _gaeste.size() >= 8 or not privat(p.get_connected_host()):
			p.disconnect_from_host()
		else:
			_gaeste.append({"peer": p, "daten": PackedByteArray(), "seit": Time.get_ticks_msec(), "fertig": false})
	for g: Dictionary in _gaeste.duplicate():
		var p: StreamPeerTCP = g.peer
		p.poll()
		if p.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() - int(g.seit) > 12000:
			p.disconnect_from_host()
			_gaeste.erase(g)
			continue
		if g.fertig:
			if Time.get_ticks_msec() - int(g.ende) > 400:       # erst alles hinausschicken
				p.disconnect_from_host()
				_gaeste.erase(g)
			continue
		var n := p.get_available_bytes()
		if n > 0:
			var d: PackedByteArray = g.daten
			d.append_array(p.get_data(n)[1])
			g.daten = d
			if d.size() > GRENZE:
				_antworten(g, 413, "zu groß")
			else:
				_lesen(g)
		if _server == null:
			return


func _lesen(g: Dictionary) -> void:
	var d: PackedByteArray = g.daten
	var ende := -1
	for i in range(0, mini(d.size() - 3, 8192)):
		if d[i] == 13 and d[i + 1] == 10 and d[i + 2] == 13 and d[i + 3] == 10:
			ende = i
			break
	if ende < 0:
		if d.size() > 8192:
			_antworten(g, 400, "")
		return
	var zeilen := d.slice(0, ende).get_string_from_ascii().split("\r\n")
	var kopf := {}
	for z in zeilen.slice(1):
		kopf[z.get_slice(":", 0).to_lower()] = z.substr(z.find(":") + 1).strip_edges()
	var art := zeilen[0].get_slice(" ", 0)
	var pfad := zeilen[0].get_slice(" ", 1)
	# Fremde Seiten im Browser des Handys dürfen hier nichts abschicken
	if kopf.get("host", "") != adresse or kopf.get("origin", "http://" + adresse) != "http://" + adresse:
		_antworten(g, 400, "")
	elif art == "GET" and pfad == "/":
		_antworten(g, 200, "", true)
	elif art == "POST" and pfad == "/senden":
		var lang := int(kopf.get("content-length", "0"))
		if lang <= 0 or lang > GRENZE:
			_antworten(g, 413, "")
		elif d.size() >= ende + 4 + lang:
			_pruefen(g, d.slice(ende + 4, ende + 4 + lang).get_string_from_utf8())
	else:
		_antworten(g, 404, "")


func _pruefen(g: Dictionary, roh: String) -> void:
	var t: Variant = oeffnen(code, roh)             # rund 10 ms
	if t == null:
		_falsch += 1
		_antworten(g, 403, "")
		if _falsch >= VERSUCHE:
			await get_tree().create_timer(0.4).timeout
			aus()
			fehler = "Zu oft ein falscher Code. Für einen neuen tippst du noch einmal auf das Handy."
			geaendert.emit()
		return
	_antworten(g, 200, "ok")
	rest = DAUER
	angekommen.emit(t)


func _antworten(g: Dictionary, nummer: int, text: String, seite := false) -> void:
	var b := _seite if seite else text.to_utf8_buffer()
	var k := "HTTP/1.1 %d %s\r\nContent-Type: %s; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\nContent-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'\r\nConnection: close\r\n\r\n" % [
		nummer, "OK" if nummer == 200 else "Nein", "text/html" if seite else "text/plain", b.size()]
	(g.peer as StreamPeerTCP).put_data(k.to_ascii_buffer() + b)
	g.fertig = true
	g["ende"] = Time.get_ticks_msec()


# ------------------------------------------------------------------ Verschlüsselung, passend zu assets/web/senden.html
static func _hash(a: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(a)
	return h.finish()


## Text zu einer Sendung, oder null, wenn der Code nicht passt
static func oeffnen(code_: String, roh: String) -> Variant:
	var j: Variant = JSON.parse_string(roh)
	if not j is Dictionary or not (j.get("s") is String and j.get("d") is String and j.get("t") is String):
		return null
	var z := (j.s as String).hex_decode()
	var d := (j.d as String).hex_decode()
	var t := (j.t as String).hex_decode()
	if z.size() != 16 or d.is_empty() or t.size() != 32:
		return null
	var k := _hash(code_.to_ascii_buffer() + z)
	var h := HashingContext.new()
	for i in RUNDEN:
		h.start(HashingContext.HASH_SHA256)
		h.update(k)
		h.update(z)
		k = h.finish()
	var c := Crypto.new()
	var a := c.hmac_digest(HashingContext.HASH_SHA256, k, "enc".to_ascii_buffer())
	var m := c.hmac_digest(HashingContext.HASH_SHA256, k, "mac".to_ascii_buffer())
	if not c.constant_time_compare(c.hmac_digest(HashingContext.HASH_SHA256, m, z + d), t):
		return null
	for i in range(0, d.size(), 32):
		var s := c.hmac_digest(HashingContext.HASH_SHA256, a, str(i / 32).to_ascii_buffer())
		for q in mini(32, d.size() - i):
			d[i + q] ^= s[q]
	return d.get_string_from_utf8()
