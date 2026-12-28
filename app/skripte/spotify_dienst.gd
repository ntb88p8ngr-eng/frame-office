class_name SpotifyDienst
extends Node
## Spotify Web API mit der eigenen Client-ID des Nutzers (OAuth mit PKCE, kein Client-Secret).
## Client-ID und Tokens liegen nur in der geschützten Schlüsseldatei.

signal geaendert                       ## verbunden, getrennt oder neuer Stand
signal anmeldung(erfolg: bool, text: String)

const PORT := 8912
const RECHTE := "user-read-playback-state user-modify-playback-state user-read-currently-playing playlist-read-private playlist-read-collaborative"

static var api := "https://api.spotify.com/v1"
static var konto := "https://accounts.spotify.com"

var stand := {}
var fehler := ""
var _zugang := ""
var _gueltig_bis := 0.0
var _pruefer := ""
var _zustand := ""
var _lauscher: TCPServer
var _gast: StreamPeerTCP
var _roh := ""
var _seit := 0
var _pause_bis := 0                    ## nach 429 so lange nichts fragen
var _erneuert := false


func _ready() -> void:
	set_process(false)


static func rueckweg() -> String:
	return "http://127.0.0.1:%d/callback" % PORT


func client_id() -> String:
	return Ki.geheimnis("spotify", "client_id")


## Die Client-ID ist eine Folge aus 32 Hexziffern
static func id_gueltig(t: String) -> bool:
	return RegEx.create_from_string("^[0-9a-fA-F]{32}$").search(t.strip_edges()) != null


func setze_client_id(t: String) -> void:
	Ki.setze_geheimnisse("spotify", {"client_id": t.strip_edges(), "refresh": ""})
	_zugang = ""
	stand = {}
	geaendert.emit()


func verbunden() -> bool:
	return client_id() != "" and Ki.geheimnis("spotify", "refresh") != ""


func trennen() -> void:
	Ki.setze_geheimnisse("spotify", {"refresh": ""})
	_zugang = ""
	stand = {}
	geaendert.emit()


# ------------------------------------------------------------------ Anmelden
static func _b64(roh: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(roh).replace("+", "-").replace("/", "_").replace("=", "")


## Beginnt die Anmeldung und liefert die Adresse für den Browser. Leer, wenn der Port belegt ist.
func anmelden() -> String:
	var z := Crypto.new()
	_pruefer = _b64(z.generate_random_bytes(64))
	_zustand = z.generate_random_bytes(16).hex_encode()
	_beenden()
	_lauscher = TCPServer.new()
	if _lauscher.listen(PORT, "127.0.0.1") != OK:
		_lauscher = null
		return ""
	_seit = Time.get_ticks_msec()
	set_process(true)
	return "%s/authorize?response_type=code&client_id=%s&scope=%s&code_challenge_method=S256&code_challenge=%s&state=%s&redirect_uri=%s" % [konto, client_id().uri_encode(), RECHTE.uri_encode(), _b64(_pruefer.sha256_buffer()), _zustand, rueckweg().uri_encode()]


func _beenden() -> void:
	set_process(false)
	if _lauscher:
		_lauscher.stop()
	_lauscher = null
	_gast = null
	_roh = ""


## Wartet auf die Rückleitung des Browsers, höchstens zehn Minuten
func _process(_dt: float) -> void:
	if _lauscher == null or Time.get_ticks_msec() - _seit > 600000:
		_beenden()
		return
	if _gast == null:
		if not _lauscher.is_connection_available():
			return
		_gast = _lauscher.take_connection()
		_roh = ""
	_gast.poll()
	if _gast.get_status() != StreamPeerTCP.STATUS_CONNECTED or _roh.length() > 8192:
		_gast = null
		return
	var n := _gast.get_available_bytes()
	if n > 0:
		_roh += _gast.get_string(mini(n, 8192))
	var ende := _roh.find("\r\n")
	if ende < 0:
		return
	var w := _roh.left(ende).split(" ")
	var ok := false
	if w.size() > 1 and w[0] == "GET" and w[1].begins_with("/callback?"):
		var f := {}
		for p in w[1].get_slice("?", 1).split("&"):
			f[p.get_slice("=", 0)] = p.get_slice("=", 1).uri_decode()
		if f.get("state", "") == _zustand:
			ok = true
			_antworten("Fertig. Du kannst zurück zu Frame Office." if f.get("code") else "Die Anmeldung wurde abgebrochen.")
			_beenden()
			if f.get("code"):
				_einloesen(f.code)
			else:
				anmeldung.emit(false, "Du hast die Anmeldung abgebrochen.")
	if not ok and _gast:
		_antworten("Diese Seite gehört zu Frame Office.")
		_gast = null


func _antworten(t: String) -> void:
	var s := ("<!doctype html><meta charset=utf-8><title>Frame Office</title><body style='font:28px sans-serif;background:#0c0d11;color:#f5f6fa;display:grid;place-items:center;height:90vh'>" + t).to_utf8_buffer()
	_gast.put_data(("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % s.size()).to_utf8_buffer() + s)
	_gast.disconnect_from_host()


func _einloesen(code: String) -> void:
	var gut := await _token({"grant_type": "authorization_code", "code": code, "redirect_uri": rueckweg(), "client_id": client_id(), "code_verifier": _pruefer})
	_pruefer = ""
	anmeldung.emit(gut, "Spotify ist verbunden." if gut else fehler)
	geaendert.emit()


func _token(werte: Dictionary) -> bool:
	var k := "&".join(werte.keys().map(func(n: String) -> String: return n + "=" + String(werte[n]).uri_encode()))
	var a := await Netz.rufen(konto + "/api/token", ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, k)
	var d: Variant = Netz.lesen(a.text)
	if a.code != 200 or not d is Dictionary or not d.has("access_token"):
		fehler = "Keine Verbindung zu Spotify." if a.code == 0 else "Spotify hat die Anmeldung abgelehnt. Prüfe Client-ID und Rückleitung."
		if a.code == 400 and werte.grant_type == "refresh_token":
			Ki.setze_geheimnisse("spotify", {"refresh": ""})      # Zugang widerrufen
			stand = {}
		return false
	_zugang = d.access_token
	_gueltig_bis = Time.get_unix_time_from_system() + float(d.get("expires_in", 3600)) - 60
	if d.get("refresh_token"):
		Ki.setze_geheimnisse("spotify", {"refresh": d.refresh_token})
	fehler = ""
	return true


## Neuen Zugang holen. Mehrere Anfragen gleichzeitig teilen sich einen Versuch, denn Spotify nimmt jedes Token nur einmal.
func _erneuern(alt: String) -> bool:
	while _erneuert:
		await get_tree().process_frame
	if _zugang and _zugang != alt:
		return true
	_erneuert = true
	var gut := await _token({"grant_type": "refresh_token", "refresh_token": Ki.geheimnis("spotify", "refresh"), "client_id": client_id()})
	_erneuert = false
	return gut


# ------------------------------------------------------------------ Aufrufe
## {"code", "daten"}; der Grund eines Fehlers steht danach in "fehler"
func rufen(pfad: String, methode := HTTPClient.METHOD_GET, inhalt: Variant = null, nochmal := true) -> Dictionary:
	if not verbunden():
		fehler = "Spotify ist nicht verbunden."
		return {"code": 0, "daten": null}
	if Time.get_ticks_msec() < _pause_bis:
		fehler = "Spotify bremst gerade. Gleich nochmal."
		return {"code": 429, "daten": null}
	if _zugang.is_empty() or Time.get_unix_time_from_system() > _gueltig_bis:
		if not await _erneuern(_zugang):
			return {"code": 0, "daten": null}
	var zugang := _zugang
	var a := await Netz.rufen(api + pfad, ["Authorization: Bearer " + _zugang, "Content-Type: application/json"], methode, "" if inhalt == null else JSON.stringify(inhalt))
	if a.code == 401 and nochmal and await _erneuern(zugang):
		return await rufen(pfad, methode, inhalt, false)
	fehler = ""
	match int(a.code):
		0: fehler = "Keine Verbindung zu Spotify."
		401: fehler = "Spotify nimmt die Anmeldung nicht mehr an. Verbinde dich neu."
		403: fehler = "Spotify erlaubt das nicht. Fernsteuern braucht Premium, und dein Konto muss in der Spotify-App im Dashboard eingetragen sein."
		404: fehler = "Kein aktives Gerät. Starte Spotify irgendwo oder wähle unter Geräte eines aus."
		429:
			fehler = "Spotify bremst gerade. Gleich nochmal."
			var s := 10
			for k: String in a.kopf:
				if k.to_lower().begins_with("retry-after:"):
					s = clampi(int(k.get_slice(":", 1)), 1, 3600)
			_pause_bis = Time.get_ticks_msec() + s * 1000
	if a.code >= 500:
		fehler = "Spotify ist gerade gestört."
	return {"code": a.code, "daten": Netz.lesen(a.text) if a.text else null}


func stand_holen() -> void:
	var a := await rufen("/me/player")
	if a.code == 204 or (a.code == 200 and a.daten == null):
		stand = {}
	elif a.code == 200 and a.daten is Dictionary:
		stand = lesen(a.daten)


static func lesen(d: Dictionary) -> Dictionary:
	if not d.get("item") is Dictionary:
		return {}
	var g: Dictionary = d.device if d.get("device") is Dictionary else {}
	var verboten: Dictionary = d.get("actions", {}).get("disallows", {}) if d.get("actions") is Dictionary else {}
	var s := stueck(d.item)
	s.merge({"quelle": "spotify", "id": "spotify", "name": "Spotify", "spur": "", "geraet": str(g.get("name", "")),
		"laeuft": d.get("is_playing") == true, "stelle": float(d.progress_ms if d.get("progress_ms") != null else 0) / 1000.0,
		"laut": float(g.volume_percent) / 100.0 if g.get("volume_percent") != null and g.get("supports_volume") != false else -1.0,
		"zufall": d.get("shuffle_state") == true, "schleife": {"track": "Track", "context": "Playlist"}.get(d.get("repeat_state"), "None"),
		"vor": not verboten.get("skipping_next", false), "zurueck": not verboten.get("skipping_prev", false), "springen": not verboten.get("seeking", false)})
	return s


## Titel, Folge, Album oder Playlist in unsere Form
static func stueck(i: Dictionary) -> Dictionary:
	var al: Dictionary = i.album if i.get("album") is Dictionary else i.show if i.get("show") is Dictionary else i
	var bilder: Array = al.images if al.get("images") is Array else []
	var wer := ""
	if i.get("artists") is Array:
		wer = ", ".join((i.artists as Array).map(func(x: Dictionary) -> String: return str(x.get("name", ""))))
	elif i.get("owner") is Dictionary:
		wer = str(i.owner.get("display_name", ""))
	return {"titel": str(i.get("name", "")), "kuenstler": wer, "album": str(al.get("name", "")) if al != i else "", "bild_url": str(bilder[0].get("url", "")) if bilder else "",
		"laenge": float(i.get("duration_ms", 0)) / 1000.0, "uri": str(i.get("uri", "")), "art": str(i.get("type", ""))}


func tun(was: String, wert: Variant = null) -> bool:
	var p := HTTPClient.METHOD_PUT
	var a := {}
	match was:
		"umschalten": a = await rufen("/me/player/play" if stand.get("laeuft") else "/me/player/pause", p)
		"vor": a = await rufen("/me/player/next", HTTPClient.METHOD_POST)
		"zurueck": a = await rufen("/me/player/previous", HTTPClient.METHOD_POST)
		"springen": a = await rufen("/me/player/seek?position_ms=%d" % int(float(wert) * 1000), p)
		"laut": a = await rufen("/me/player/volume?volume_percent=%d" % clampi(roundi(float(wert) * 100), 0, 100), p)
		"zufall": a = await rufen("/me/player/shuffle?state=%s" % ("true" if wert else "false"), p)
		"schleife": a = await rufen("/me/player/repeat?state=" + String({"Track": "track", "Playlist": "context"}.get(wert, "off")), p)
	return a.get("code", 0) in [200, 202, 204]


func geraete() -> Array:
	var a := await rufen("/me/player/devices")
	return (a.daten.devices as Array).filter(func(g: Dictionary) -> bool: return g.get("id") != null) if a.daten is Dictionary and a.daten.get("devices") is Array else []


func geraet_waehlen(id: String) -> bool:
	var a := await rufen("/me/player", HTTPClient.METHOD_PUT, {"device_ids": [id], "play": true})
	return a.code in [200, 202, 204]


func playlists() -> Array[Dictionary]:
	var a := await rufen("/me/playlists?limit=50")
	return _stuecke(a.daten)


## Titel, Alben und Playlists; Spotify liefert seit 2026 höchstens zehn je Art
func suche(t: String) -> Dictionary:
	var a := await rufen("/search?type=track,album,playlist&limit=10&q=" + t.uri_encode())
	var e := {}
	if a.daten is Dictionary:
		for n: String in ["tracks", "albums", "playlists"]:
			e[n] = _stuecke(a.daten.get(n))
	return e


static func _stuecke(d: Variant) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if d is Dictionary and d.get("items") is Array:
		for i: Variant in d["items"]:
			if i is Dictionary:
				l.append(stueck(i))
	return l


func spielen(uri: String) -> bool:
	if RegEx.create_from_string("^spotify:[a-z]+:[A-Za-z0-9]+$").search(uri) == null:
		return false
	var a := await rufen("/me/player/play", HTTPClient.METHOD_PUT, {"uris": [uri]} if ":track:" in uri or ":episode:" in uri else {"context_uri": uri})
	return a.code in [200, 202, 204]
