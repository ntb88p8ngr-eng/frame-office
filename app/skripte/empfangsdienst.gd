class_name Empfangsdienst
extends RefCounted
## Die kleine Seite hinter „Vom Handy“, in einem eigenen Faden: Auch ein langer Film stört so kein einziges Bild in der Brille.
## Texte kommen in einem Stück. Dateien kommen in Teilen, jeder für sich verschlüsselt (AES-256-CBC) und geprüft (HMAC-SHA-256), mit
## Schlüsseln, die aus dem Code in der Brille entstehen.

const TEIL := 2 * 1024 * 1024
const GRENZE := 200000             ## größte Anfrage in Bytes, die kein Dateiteil ist
const HOECHSTENS := 300            ## Dateien in einem Schwung
const RESERVE := 1500000000        ## so viel Platz bleibt auf der Brille immer frei
const STILLE := 120000             ## so lange darf das Handy mitten in einer Datei schweigen, etwa bei gesperrtem Bildschirm

var halt := false
var nachlauf := false              ## nichts Neues mehr annehmen, nur Angefangenes noch zu Ende bringen
var bis := 0                       ## Zeitpunkt, zu dem die Seite von selbst zugeht
var _faden := Thread.new()
var _server: TCPServer
var _code: String
var _adresse: String
var _ablage: String
var _seite: PackedByteArray
var _melden: Callable              ## (Dienst, Art, Was), im Hauptfaden
var _gaeste: Array[Dictionary] = []
var _falsch := 0
var _grund := ""
var _salze := {}
var _schwuenge := {}               ## Kennung -> {"enc", "mac", "seit", "dateien": {Nummer -> Datei}}
var _sperre := Mutex.new()
var _stand := {}


func _init(server: TCPServer, code_: String, adresse_: String, seite: PackedByteArray, ablage: String, melden: Callable) -> void:
	_server = server
	_code = code_
	_adresse = adresse_
	_seite = seite
	_ablage = ablage
	_melden = melden
	verlaengern()
	_faden.start(_lauf)


func verlaengern() -> void:
	bis = Time.get_ticks_msec() + int(Empfang.DAUER * 1000)


func schliessen() -> void:
	halt = true
	if _faden.is_started():
		_faden.wait_to_finish()


## Woran gerade gearbeitet wird: {"name", "anteil", "nr", "von"} oder leer
func stand() -> Dictionary:
	_sperre.lock()
	var s := _stand.duplicate()
	_sperre.unlock()
	return s


# ------------------------------------------------------------------ im eigenen Faden
func _lauf() -> void:
	while not halt:
		var jetzt := Time.get_ticks_msec()
		if jetzt > bis:
			_grund = "zeit"
			break
		if _schwuenge and jetzt - _letztes() > STILLE:
			for id: String in _schwuenge.keys():
				if jetzt - int(_schwuenge[id].seit) > STILLE:
					_abbrechen(id)
		if nachlauf and _schwuenge.is_empty() and _gaeste.is_empty():
			break
		var getan := false
		while _server.is_connection_available():
			var p := _server.take_connection()
			if _gaeste.size() >= 24 or not Empfang.privat(p.get_connected_host()):
				p.disconnect_from_host()
			else:
				p.set_no_delay(true)
				_gaeste.append({"peer": p, "daten": PackedByteArray(), "seit": jetzt, "beginn": jetzt, "ende": 0})
			getan = true
		for g: Dictionary in _gaeste.duplicate():
			if _bedienen(g):
				getan = true
			if halt:
				break
		if not getan:
			OS.delay_msec(4)
	for g in _gaeste:
		(g.peer as StreamPeerTCP).disconnect_from_host()
	_gaeste.clear()
	for id: String in _schwuenge.keys():
		_abbrechen(id)
	_server.stop()
	_sagen("zu", _grund)


func _sagen(art: String, was: Variant) -> void:
	_melden.call_deferred(self, art, was)


func _letztes() -> int:
	var t := Time.get_ticks_msec()
	for id: String in _schwuenge:
		t = mini(t, _schwuenge[id].seit)
	return t


## Ein Besucher. Rückgabe: Es gab etwas zu tun.
func _bedienen(g: Dictionary) -> bool:
	var p: StreamPeerTCP = g.peer
	var jetzt := Time.get_ticks_msec()
	p.poll()
	if p.get_status() != StreamPeerTCP.STATUS_CONNECTED or jetzt - int(g.seit) > 12000 or jetzt - int(g.beginn) > 180000 or g.ende and jetzt - int(g.ende) > 400:
		p.disconnect_from_host()
		_gaeste.erase(g)
		return true
	if g.ende:                                  # erst alles hinausschicken
		return false
	var n := p.get_available_bytes()
	if n <= 0:
		return false
	var d: PackedByteArray = g.daten
	g.daten = PackedByteArray()                 # sonst kopiert jedes Anhängen alles Bisherige
	d.append_array(p.get_data(mini(n, 1 << 20))[1])
	g.daten = d
	g.seit = jetzt
	if not g.has("kopf") and not _kopf(g):
		return true
	if g.has("lang") and d.size() >= int(g.anfang) + int(g.lang):
		_anfrage(g)
	return true


## Liest die Kopfzeilen, sobald sie ganz da sind
func _kopf(g: Dictionary) -> bool:
	var d: PackedByteArray = g.daten
	var ende := -1
	var i := d.find(13)
	while i >= 0 and i < 8192 and i + 3 < d.size():
		if d[i + 1] == 10 and d[i + 2] == 13 and d[i + 3] == 10:
			ende = i
			break
		i = d.find(13, i + 1)
	if ende < 0:
		if d.size() > 8192:
			_antworten(g, 400, "")
		return false
	var zeilen := d.slice(0, ende).get_string_from_ascii().split("\r\n")
	var kopf := {}
	for z in zeilen.slice(1):
		kopf[z.get_slice(":", 0).to_lower()] = z.substr(z.find(":") + 1).strip_edges()
	g["kopf"] = kopf
	g["anfang"] = ende + 4
	g["art"] = zeilen[0].get_slice(" ", 0)
	g["pfad"] = zeilen[0].get_slice(" ", 1)
	var weg: String = (g.pfad as String).get_slice("?", 0)
	# Fremde Seiten im Browser des Handys dürfen hier nichts abschicken
	if kopf.get("host", "") != _adresse or kopf.get("origin", "http://" + _adresse) != "http://" + _adresse:
		_antworten(g, 400, "")
	elif g.art == "GET" and g.pfad == "/":
		_antworten(g, 200, "", true)
	elif g.art == "POST" and weg in ["/senden", "/dateien", "/teil"]:
		var lang := int(kopf.get("content-length", "0"))
		if lang <= 0 or lang > (TEIL + 64 if weg == "/teil" else GRENZE):
			_antworten(g, 413, "")
		else:
			g["lang"] = lang
			g["weg"] = weg
			return true
	else:
		_antworten(g, 404, "")
	return false


func _anfrage(g: Dictionary) -> void:
	var b: PackedByteArray = (g.daten as PackedByteArray).slice(g.anfang, int(g.anfang) + int(g.lang))
	g.daten = PackedByteArray()
	if g.weg == "/teil":
		_teil(g, b)
		return
	if nachlauf:
		_antworten(g, 410, "")
		return
	var datei: bool = g.weg == "/dateien"
	var roh := b.get_string_from_utf8()
	var k := []
	var t: Variant = Empfang.oeffnen(_code, roh, "d" if datei else "", k)            # rund 10 ms
	if t == null:
		_falsch += 1
		_antworten(g, 403, "")
		if _falsch >= Empfang.VERSUCHE:
			_grund = "falsch"
			OS.delay_msec(300)                      # die Antwort soll noch ankommen
			halt = true
		return
	if _salze.has(k[1]):                            # mitgeschnitten und noch einmal geschickt
		_antworten(g, 409, "")
		return
	_salze[k[1]] = true
	verlaengern()
	if datei:
		_schwung(g, t, k[0])
	else:
		_antworten(g, 200, "ok")
		_sagen("text", t)


## Das Handy kündigt an, was kommt: {"dateien": [[Name, Größe], …]}
func _schwung(g: Dictionary, t: String, k: PackedByteArray) -> void:
	var j: Variant = JSON.parse_string(t)
	if not j is Dictionary or not j.get("dateien") is Array or (j.dateien as Array).size() > HOECHSTENS or _schwuenge.size() >= 4:
		_antworten(g, 400, "")
		return
	var d := DirAccess.open(_ablage)
	var frei := d.get_space_left() - RESERVE if d else 0
	for id: String in _schwuenge:
		for x: Dictionary in _schwuenge[id].dateien.values():
			frei -= int(x.gross)
	var id := Crypto.new().generate_random_bytes(8).hex_encode()
	var dateien := {}
	var nein := []
	for i in (j.dateien as Array).size():
		var e: Variant = j.dateien[i]
		if not e is Array or e.size() != 2 or not e[0] is String or not (e[1] is float or e[1] is int):
			_antworten(g, 400, "")
			return
		var gross := int(e[1])
		if gross <= 0:
			nein.append([i, "leer"])
		elif gross > frei:
			nein.append([i, "platz"])
		else:
			frei -= gross
			dateien[i] = {"name": (e[0] as String).left(240), "gross": gross, "fehlt": ceili(gross / float(TEIL)), "teile": {}, "tmp": _ablage.path_join(".%s-%d.teil" % [id, i])}
	var c := Crypto.new()
	if dateien:
		_schwuenge[id] = {"enc": c.hmac_digest(HashingContext.HASH_SHA256, k, "fenc".to_ascii_buffer()), "mac": c.hmac_digest(HashingContext.HASH_SHA256, k, "fmac".to_ascii_buffer()), "seit": Time.get_ticks_msec(), "dateien": dateien, "von": dateien.size(), "bytes": 0, "alle": dateien.values().reduce(func(a: int, x: Dictionary) -> int: return a + int(x.gross), 0)}
		_zeigen(id, dateien.values()[0].name)
		_sagen("beginn", {"id": id, "zahl": dateien.size()})
	_antworten(g, 200, JSON.stringify({"id": id, "teil": TEIL, "nein": nein}))


func _zeigen(id: String, name_: String) -> void:
	var s: Dictionary = _schwuenge.get(id, {})
	_sperre.lock()
	_stand = {} if s.is_empty() else {"name": name_, "anteil": float(s.bytes) / maxf(1.0, s.alle), "nr": int(s.von) - (s.dateien as Dictionary).size() + 1, "von": s.von}
	_sperre.unlock()


## /teil?d=Schwung&f=Datei&n=Teil, dahinter Startwert, Verschlüsseltes und Prüfsumme. n=weg: Diese Datei kommt nicht mehr
func _teil(g: Dictionary, b: PackedByteArray) -> void:
	var w := {}
	for x in (g.pfad as String).get_slice("?", 1).split("&"):
		w[x.get_slice("=", 0)] = x.get_slice("=", 1)
	var id: String = w.get("d", "")
	var s: Dictionary = _schwuenge.get(id, {})
	if s.is_empty():
		_antworten(g, 410, "")
		return
	var c := Crypto.new()
	var wo := "%s/%s/%s/" % [id, w.get("f", ""), w.get("n", "")]
	var n := b.size() - 32
	if n < 32 or n % 16 or not c.constant_time_compare(c.hmac_digest(HashingContext.HASH_SHA256, s.mac, wo.to_ascii_buffer() + b.slice(0, n)), b.slice(n)):
		_antworten(g, 403, "")
		return
	s.seit = Time.get_ticks_msec()
	verlaengern()
	var i := int(w.f)
	var d: Dictionary = s.dateien.get(i, {})
	if d.is_empty():                                # schon fertig, nur die Antwort war unterwegs verloren
		_antworten(g, 200, "ok")
		return
	if w.n == "weg":
		_antworten(g, 200, "ok")
		_datei_ende(id, i, false)
		return
	var nr := int(w.n)
	var soll := mini(TEIL, int(d.gross) - nr * TEIL)
	if d.teile.has(nr):
		_antworten(g, 200, "ok")
		return
	var a := AESContext.new()
	if nr < 0 or soll <= 0 or a.start(AESContext.MODE_CBC_DECRYPT, s.enc, b.slice(0, 16)) != OK:
		_antworten(g, 400, "")
		return
	var klar := a.update(b.slice(16, n))
	a.finish()
	var rand := klar[-1]
	if rand < 1 or rand > 16 or klar.size() - rand != soll:
		_antworten(g, 400, "")
		return
	var f: FileAccess = d.get("f")
	if f == null:
		f = FileAccess.open(d.tmp, FileAccess.WRITE)
		d["f"] = f
	if f:
		f.seek(nr * TEIL)
		f.store_buffer(klar.slice(0, soll))
	if f == null or f.get_error() != OK:
		_antworten(g, 507, "")
		_datei_ende(id, i, false)
		return
	d.teile[nr] = true
	d.fehlt -= 1
	s.bytes += soll
	_antworten(g, 200, "ok")
	if d.fehlt == 0:
		_datei_ende(id, i, true)
	else:
		_zeigen(id, d.name)


func _datei_ende(id: String, i: int, gut: bool) -> void:
	var s: Dictionary = _schwuenge[id]
	var d: Dictionary = s.dateien[i]
	if d.get("f"):
		(d.f as FileAccess).flush()
		gut = gut and (d.f as FileAccess).get_error() == OK
		(d.f as FileAccess).close()
	if not gut:
		DirAccess.remove_absolute(d.tmp)
		s.alle -= int(d.gross)
		s.bytes -= mini(int(d.gross), d.teile.size() * TEIL)
	s.dateien.erase(i)
	var offen: int = s.dateien.size()
	_sagen("datei", {"id": id, "name": d.name, "tmp": d.tmp if gut else "", "offen": offen})
	if offen == 0:
		_schwuenge.erase(id)
	_zeigen(id, s.dateien.values()[0].name if offen else "")


func _abbrechen(id: String) -> void:
	for i: int in (_schwuenge[id].dateien as Dictionary).keys():
		_datei_ende(id, i, false)


func _antworten(g: Dictionary, nummer: int, text: String, seite := false) -> void:
	var b := _seite if seite else text.to_utf8_buffer()
	var k := "HTTP/1.1 %d %s\r\nContent-Type: %s; charset=utf-8\r\nContent-Length: %d\r\nCache-Control: no-store\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\nContent-Security-Policy: default-src 'none'; img-src blob:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; form-action 'none'; base-uri 'none'; frame-ancestors 'none'\r\nConnection: close\r\n\r\n" % [
		nummer, "OK" if nummer == 200 else "Nein", "text/html" if seite else "text/plain", b.size()]
	(g.peer as StreamPeerTCP).put_data(k.to_ascii_buffer() + b)
	g.ende = Time.get_ticks_msec()
