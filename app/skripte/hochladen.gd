class_name Hochladen
extends Node
## Nimmt Bilder vom Handy oder PC im selben WLAN an. Läuft nur, solange die Seite in der Poster-App offen ist,
## verlangt eine vierstellige Zahl und lässt nur echte Bilder durch.

signal angekommen(pfad: String)

const GROESSTES := 40 * 1024 * 1024
const HTML := """<!doctype html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Bilder an Frame Office</title>
<style>body{font:18px system-ui;margin:0;background:#12141b;color:#f3f4f8;display:grid;place-items:center;min-height:100vh}main{width:min(92vw,420px);display:grid;gap:18px}h1{font-size:26px;margin:0}input,button,label.b{font:inherit;padding:16px;border-radius:16px;border:0;width:100%;box-sizing:border-box}input[type=text]{background:#232734;color:#fff;font-size:28px;letter-spacing:.4em;text-align:center}label.b,button{background:#ff8533;color:#1a0b00;font-weight:650;text-align:center;display:block}input[type=file]{position:absolute;opacity:0;width:1px;height:1px}input[type=file]:focus-visible+span{outline:3px solid #fff}#s{min-height:3em;color:#aeb4c4}</style>
<main><h1>Bilder an Frame Office</h1><label for="c">Zahl aus der Poster-App</label><input id="c" type="text" inputmode="numeric" maxlength="4" autocomplete="off"><label class="b"><input id="f" type="file" accept="image/jpeg,image/png,image/webp" multiple><span>Bilder auswählen</span></label><div id="s" role="status"></div></main>
<script>const s=document.getElementById('s');document.getElementById('f').onchange=async e=>{const c=document.getElementById('c').value.trim();if(c.length!=4){s.textContent='Erst die vierstellige Zahl eintippen.';e.target.value='';return}let n=0;for(const f of e.target.files){s.textContent='Sendet '+f.name+' …';try{const r=await fetch('/bild?name='+encodeURIComponent(f.name),{method:'POST',headers:{'X-Zahl':c},body:f});const t=await r.text();if(!r.ok){s.textContent=t;e.target.value='';return}n++}catch(x){s.textContent='Verbindung abgebrochen. Ist die Poster-App noch offen?';return}}s.textContent=n+(n==1?' Bild ist':' Bilder sind')+' angekommen.';e.target.value=''}</script></html>"""

var zahl := ""
var port := 0
var _server := TCPServer.new()
var _kunden: Array[Dictionary] = []
var _falsch := 0


static func ordner() -> String:
	var o := OS.get_environment("HOME").path_join("FrameOffice/Poster")
	DirAccess.make_dir_recursive_absolute(o)
	return o


func starten() -> bool:
	stoppen()
	zahl = "%04d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 10000)
	_falsch = 0
	for p in range(8420, 8440):
		if _server.listen(p) == OK:
			port = p
			set_process(true)
			return true
	return false


func stoppen() -> void:
	set_process(false)
	_server.stop()
	for k in _kunden:
		(k.s as StreamPeerTCP).disconnect_from_host()
	_kunden.clear()
	port = 0


func _exit_tree() -> void:
	stoppen()


## Adressen im eigenen Netz, wie man sie am Handy eintippt
func adressen() -> PackedStringArray:
	var l := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or RegEx.create_from_string("^172\\.(1[6-9]|2\\d|3[01])\\.").search(a):
			l.append("http://%s:%d" % [a, port])
	return l


func _process(_dt: float) -> void:
	while _server.is_connection_available() and _kunden.size() < 6:
		_kunden.append({"s": _server.take_connection(), "roh": PackedByteArray(), "kopf": {}, "seit": Time.get_ticks_msec()})
	for k: Dictionary in _kunden.duplicate():
		var s: StreamPeerTCP = k.s
		s.poll()
		if s.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() - int(k.seit) > 90000:
			s.disconnect_from_host()
			_kunden.erase(k)
			continue
		var n := s.get_available_bytes()
		if n > 0:
			var e := s.get_partial_data(mini(n, 1 << 20))
			if e[0] == OK:
				var r: PackedByteArray = k.roh
				r.append_array(e[1])
				k.roh = r
		_lesen(k)


func _lesen(k: Dictionary) -> void:
	var roh: PackedByteArray = k.roh
	if (k.kopf as Dictionary).is_empty():
		var ende := roh.slice(0, 16384).get_string_from_ascii().find("\r\n\r\n")
		if ende < 0:
			if roh.size() > 16384:
				_antwort(k, 431, "Zu lang")
			return
		var z := roh.slice(0, ende).get_string_from_utf8().split("\r\n")
		var a := z[0].split(" ")
		if a.size() < 2:
			_antwort(k, 400, "Anfrage nicht verstanden")
			return
		var kopf := {"art": a[0], "pfad": a[1], "laenge": 0, "zahl": ""}
		for i in range(1, z.size()):
			var w := z[i].split(":", true, 1)
			if w.size() == 2:
				match w[0].strip_edges().to_lower():
					"content-length":
						kopf.laenge = int(w[1].strip_edges())
					"x-zahl":
						kopf.zahl = w[1].strip_edges()
		k.kopf = kopf
		k.roh = roh.slice(ende + 4)
		roh = k.roh
		if kopf.art == "GET":
			if String(kopf.pfad).get_slice("?", 0) == "/":
				_antwort(k, 200, HTML, "text/html; charset=utf-8")
			else:
				_antwort(k, 404, "Hier ist nichts")
			return
		if kopf.art != "POST" or not String(kopf.pfad).begins_with("/bild"):
			_antwort(k, 404, "Hier ist nichts")
			return
		if kopf.zahl != zahl:
			_falsch += 1
			_antwort(k, 403, "Die Zahl stimmt nicht.")
			if _falsch >= 6:                         # nicht durchprobieren lassen
				zahl = "%04d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 10000)
				_falsch = 0
			return
		if kopf.laenge <= 0 or kopf.laenge > GROESSTES:
			_antwort(k, 413, "Das Bild ist zu groß. Höchstens 40 MB.")
			return
	if roh.size() < int(k.kopf.laenge):
		return
	var p := sichern(roh.slice(0, int(k.kopf.laenge)), String(k.kopf.pfad).get_slice("name=", 1).get_slice("&", 0).uri_decode() if "name=" in k.kopf.pfad else "Bild")
	if p:
		_antwort(k, 200, "Angekommen")
		angekommen.emit(p)
	else:
		_antwort(k, 415, "Das ist kein Bild, das ich lesen kann. JPG, PNG und WebP gehen.")


## Legt ein Bild im Poster-Ordner ab. Der Name wird gesäubert, die Endung kommt vom Inhalt.
static func sichern(b: PackedByteArray, name_: String) -> String:
	var art := Projekt.bildart(b)
	if art == "":
		return ""
	var n := RegEx.create_from_string("[^\\p{L}\\p{N} _-]").sub(name_.get_file().get_basename(), "", true).strip_edges().left(60)
	if n.is_empty():
		n = "Bild"
	var p := ordner().path_join("%s.%s" % [n, art])
	var i := 2
	while FileAccess.file_exists(p):
		p = ordner().path_join("%s %d.%s" % [n, i, art])
		i += 1
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(b)
	f.close()
	return p


func _antwort(k: Dictionary, code: int, text: String, art := "text/plain; charset=utf-8") -> void:
	var b := text.to_utf8_buffer()
	var s: StreamPeerTCP = k.s
	s.put_data(("HTTP/1.1 %d OK\r\nContent-Type: %s\r\nContent-Length: %d\r\nX-Content-Type-Options: nosniff\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [code, art, b.size()]).to_ascii_buffer())
	s.put_data(b)
	_kunden.erase(k)
	get_tree().create_timer(1.0).timeout.connect(func() -> void: s.disconnect_from_host())
