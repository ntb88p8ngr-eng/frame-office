class_name Spielserver
extends RefCounted
## Liefert einem Web-Spiel seine eigenen Dateien aus, nur auf dieser Brille und nur, solange es läuft. Läuft in einem eigenen Faden.
## Jede Antwort verbietet dem Spiel, irgendetwas von anderen Adressen zu laden oder dorthin zu schicken.

const ARTEN := {"html": "text/html; charset=utf-8", "htm": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8", "mjs": "text/javascript; charset=utf-8", "css": "text/css; charset=utf-8",
	"json": "application/json", "map": "application/json", "wasm": "application/wasm", "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "gif": "image/gif", "webp": "image/webp", "avif": "image/avif", "svg": "image/svg+xml", "ico": "image/x-icon",
	"mp3": "audio/mpeg", "ogg": "audio/ogg", "oga": "audio/ogg", "opus": "audio/ogg", "wav": "audio/wav", "m4a": "audio/mp4", "mp4": "video/mp4", "webm": "video/webm",
	"woff": "font/woff", "woff2": "font/woff2", "ttf": "font/ttf", "otf": "font/otf", "glb": "model/gltf-binary", "gltf": "model/gltf+json", "txt": "text/plain; charset=utf-8", "xml": "application/xml"}
const STUECK := 262144

var port := 0
var _wurzel := ""
var _server: TCPServer
var _faden: Thread
var _halt := false


func starten(ordner: String) -> bool:
	_wurzel = ordner.simplify_path()
	_server = TCPServer.new()
	if _server.listen(0, "127.0.0.1") != OK:
		return false
	port = _server.get_local_port()
	_faden = Thread.new()
	return _faden.start(_lauf) == OK


func stoppen() -> void:
	_halt = true
	if _faden and _faden.is_started():
		_faden.wait_to_finish()
	if _server:
		_server.stop()


func _lauf() -> void:
	var gaeste: Array[Dictionary] = []
	while not _halt:
		var tat := false
		while _server.is_connection_available():
			var p := _server.take_connection()
			p.set_no_delay(true)
			gaeste.append({"peer": p, "daten": PackedByteArray(), "seit": Time.get_ticks_msec(), "datei": null, "rest": 0, "puffer": PackedByteArray()})
			tat = true
		for i in range(gaeste.size() - 1, -1, -1):
			var g := gaeste[i]
			var p: StreamPeerTCP = g.peer
			p.poll()
			if p.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() - int(g.seit) > 30000:
				gaeste.remove_at(i)
				continue
			if g.datei == null and (g.puffer as PackedByteArray).is_empty():
				var n := p.get_available_bytes()
				if n > 0:
					var d: PackedByteArray = g.daten
					d.append_array(p.get_data(mini(n, 32768))[1])
					g.daten = d
					tat = true
					var ende := d.get_string_from_ascii().find("\r\n\r\n")
					if ende >= 0:
						_antworten(g, d.slice(0, ende).get_string_from_ascii().split("\r\n"))
					elif d.size() > 32768:
						gaeste.remove_at(i)
			else:
				if (g.puffer as PackedByteArray).is_empty() and g.rest > 0:
					g.puffer = (g.datei as FileAccess).get_buffer(mini(STUECK, g.rest))
					g.rest -= (g.puffer as PackedByteArray).size()
				var r := p.put_partial_data(g.puffer)
				if r[0] != OK:
					gaeste.remove_at(i)
					continue
				if r[1] > 0:
					g.seit = Time.get_ticks_msec()
					tat = true
				g.puffer = (g.puffer as PackedByteArray).slice(r[1])
				if (g.puffer as PackedByteArray).is_empty() and g.rest <= 0:
					p.disconnect_from_host()
					gaeste.remove_at(i)
		if not tat:
			OS.delay_msec(3 if gaeste else 15)
	for g in gaeste:
		(g.peer as StreamPeerTCP).disconnect_from_host()


func _antworten(g: Dictionary, zeilen: PackedStringArray) -> void:
	var kopf := {}
	for z in zeilen.slice(1):
		kopf[z.get_slice(":", 0).to_lower()] = z.substr(z.find(":") + 1).strip_edges()
	var t := zeilen[0].split(" ")
	if t.size() != 3 or t[0] not in ["GET", "HEAD"] or String(kopf.get("host", "")) != "127.0.0.1:%d" % port:      # auch keine fremde Seite, die auf diese Adresse zeigt
		_kopf(g, "403 Forbidden", "txt", 0)
		return
	var v := datei(_wurzel, t[1])
	var f := FileAccess.open(v, FileAccess.READ) if v else null
	if f == null:
		_kopf(g, "404 Not Found", "txt", 0)
		return
	var gross := f.get_length()
	var von := 0
	var bis := gross - 1
	var teil := RegEx.create_from_string("^bytes=(\\d*)-(\\d*)$").search(String(kopf.get("range", "")))
	if teil and gross > 0 and (teil.get_string(1) or teil.get_string(2)):
		if teil.get_string(1).is_empty():
			von = maxi(0, gross - int(teil.get_string(2)))
		else:
			von = int(teil.get_string(1))
			bis = mini(int(teil.get_string(2)), bis) if teil.get_string(2) else bis
		if von > bis:
			_kopf(g, "416 Range Not Satisfiable", "txt", 0, "Content-Range: bytes */%d\r\n" % gross)
			return
		_kopf(g, "206 Partial Content", v.get_extension(), bis - von + 1, "Content-Range: bytes %d-%d/%d\r\n" % [von, bis, gross])
	else:
		_kopf(g, "200 OK", v.get_extension(), gross)
	if t[0] == "GET":
		f.seek(von)
		g.datei = f
		g.rest = bis - von + 1


func _kopf(g: Dictionary, stand: String, endung: String, laenge: int, mehr := "") -> void:
	g.puffer = ("HTTP/1.1 %s\r\nContent-Type: %s\r\nContent-Length: %d\r\n%sAccept-Ranges: bytes\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\nCross-Origin-Opener-Policy: same-origin\r\nCross-Origin-Embedder-Policy: require-corp\r\nCross-Origin-Resource-Policy: same-origin\r\nPermissions-Policy: camera=(), microphone=(), geolocation=(), clipboard-read=()\r\nContent-Security-Policy: default-src 'self' 'unsafe-inline' 'unsafe-eval' data: blob:; form-action 'self'; frame-ancestors 'self'\r\nConnection: close\r\n\r\n" % [stand, ARTEN.get(endung.to_lower(), "application/octet-stream"), laenge, mehr]).to_utf8_buffer()


## Datei zu einer angefragten Adresse, "" wenn sie fehlt oder hinausführt
static func datei(wurzel: String, adresse: String) -> String:
	var a := adresse.get_slice("?", 0).get_slice("#", 0).uri_decode()
	if not a.begins_with("/") or "\\" in a or a.contains("\u0000") or ".." in a.split("/"):
		return ""
	var v := wurzel
	var d := DirAccess.open(wurzel)
	if d == null:
		return ""
	for t in a.split("/", false):
		v = v.path_join(t)
		if d.is_link(v):
			return ""
	if DirAccess.dir_exists_absolute(v):
		v = v.path_join("index.html")
	return v if FileAccess.file_exists(v) and not d.is_link(v) else ""
