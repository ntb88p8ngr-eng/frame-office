class_name Empfang
extends Node
## Holt Texte, Bilder, 3D-Modelle, Filme und andere Dateien vom Handy oder PC in die Brille, zum Beispiel auch API-Keys. Solange man
## wartet, gibt es im eigenen WLAN eine kleine Seite; danach ist sie wieder weg. Der Code steht nur in der Brille: Aus ihm entstehen die
## Schlüssel, mit denen die Seite alles verschlüsselt. Wer im selben WLAN mitliest, sieht also nichts, und ohne Code nimmt die Brille
## nichts an. Die Seite selbst bedient der Empfangsdienst.

signal angekommen(text: String)
signal dateien_da(liste: Array)    ## ein Schwung ist komplett und einsortiert, siehe Ankunft.ablegen
signal geaendert

const PORTE := [8420, 8421, 8422, 8423, 8424]
const ZEICHEN := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"      ## ohne 0, O, 1 und I
const RUNDEN := 20000
const DAUER := 300.0
const VERSUCHE := 5

var code := ""
var adresse := ""                  ## leer: es wird nicht gewartet
var fehler := ""
var rest: float:
	get:
		return maxf(0.0, (_dienst.bis - Time.get_ticks_msec()) / 1000.0) if _dienst else 0.0
var _dienst: Empfangsdienst
var _stapel := {}                  ## Schwung -> was davon schon einsortiert ist
var _schlange: Array[Dictionary] = []
var _ordnet := false


func warten() -> bool:
	return _dienst != null and not _dienst.nachlauf


## Was gerade hereinkommt: {"name", "anteil", "nr", "von"} oder leer
func stand() -> Dictionary:
	return _dienst.stand() if _dienst else {}


## Kommt gerade etwas herein oder wird einsortiert?
func beschaeftigt() -> bool:
	return _ordnet or not stand().is_empty()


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
	fehler = ""
	if _dienst and _dienst.nachlauf and not _dienst.halt:         # es lädt noch: dieselbe Seite bleibt einfach offen
		_dienst.nachlauf = false
		_dienst.verlaengern()
		geaendert.emit()
		return true
	aus()
	var a := auf if auf else eigene_adresse()
	if a.is_empty():
		fehler = "Die Brille ist in keinem WLAN."
		geaendert.emit()
		return false
	var server: TCPServer
	for p: int in PORTE:
		var s := TCPServer.new()
		if s.listen(p, a) == OK:
			server = s
			adresse = "%s:%d" % [a, p]
			break
	if server == null:
		fehler = "Der Empfang ließ sich nicht öffnen."
		geaendert.emit()
		return false
	code = ""
	for b in Crypto.new().generate_random_bytes(8):
		code += ZEICHEN[b & 31]
	if not _ordnet:
		_reste_weg()
	_dienst = Empfangsdienst.new(server, code, adresse, FileAccess.get_file_as_bytes("res://assets/web/senden.html"), Ankunft.eingang(), _meldung)
	geaendert.emit()
	return true


## Sofort zu, auch mitten in einer Datei
func aus() -> void:
	if _dienst:
		var d := _dienst
		_dienst = null
		d.schliessen()
	code = ""
	adresse = ""
	geaendert.emit()


## Nichts Neues mehr, aber was gerade lädt, darf noch fertig werden
func loslassen() -> void:
	if _dienst and _dienst.stand():
		_dienst.nachlauf = true
		geaendert.emit()
	else:
		aus()


func _exit_tree() -> void:
	aus()


## Halbe Dateien von einem Abbruch
static func _reste_weg() -> void:
	var o := Ankunft.eingang()
	var d := DirAccess.open(o)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		if f.begins_with(".") and f.ends_with(".teil"):
			DirAccess.remove_absolute(o.path_join(f))


func _meldung(d: Empfangsdienst, art: String, was: Variant) -> void:
	match art:
		"text":
			if d == _dienst:
				angekommen.emit(was)
		"beginn":
			_stapel[was.id] = []
			geaendert.emit()
		"datei":
			_schlange.append(was)
			_einordnen()
		"zu":
			if d == _dienst:
				aus()
				if was == "falsch":
					fehler = "Zu oft ein falscher Code. Für einen neuen tippst du noch einmal auf das Handy."
					geaendert.emit()


func _einordnen() -> void:
	if _ordnet:
		return
	_ordnet = true
	while _schlange:
		var w: Dictionary = _schlange.pop_front()
		if w.tmp:
			(_stapel[w.id] as Array).append(await Ankunft.ablegen(w.tmp, w.name))
		if w.offen == 0:
			var l: Array = _stapel[w.id]
			_stapel.erase(w.id)
			if l:
				dateien_da.emit(l)
	_ordnet = false
	geaendert.emit()


# ------------------------------------------------------------------ Verschlüsselung der Texte, passend zu assets/web/senden.html
static func _hash(a: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(a)
	return h.finish()


## Text zu einer Sendung, oder null, wenn der Code nicht passt. zweck trennt Texte und Dateien; merken bekommt Schlüssel und Salz.
static func oeffnen(code_: String, roh: String, zweck := "", merken := []) -> Variant:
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
	var a := c.hmac_digest(HashingContext.HASH_SHA256, k, (zweck + "enc").to_ascii_buffer())
	var m := c.hmac_digest(HashingContext.HASH_SHA256, k, (zweck + "mac").to_ascii_buffer())
	if not c.constant_time_compare(c.hmac_digest(HashingContext.HASH_SHA256, m, z + d), t):
		return null
	for i in range(0, d.size(), 32):
		var s := c.hmac_digest(HashingContext.HASH_SHA256, a, str(i / 32).to_ascii_buffer())
		for q in mini(32, d.size() - i):
			d[i + q] ^= s[q]
	merken.append_array([k, z.hex_encode()])
	return d.get_string_from_utf8()
