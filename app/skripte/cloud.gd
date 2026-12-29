class_name Cloud
extends RefCounted
## Claude Managed Agents: Arbeitsumgebungen, Agents und Sitzungen in der Cloud von Anthropic.
## Der Agent arbeitet dort in einem eigenen Container. Auf der Brille läuft nichts davon.

const BETA := "anthropic-beta: managed-agents-2026-04-01"
## Pakete je Umgebung. Blender ist groß, deshalb bekommt es nur, wer 3D macht.
const UMGEBUNGEN := {
	"standard": {"apt": ["ffmpeg", "imagemagick", "sox", "xvfb"], "pip": ["pillow", "numpy", "pygame-ce"]},
	"film": {"apt": ["blender", "ffmpeg", "imagemagick", "sox", "xvfb", "fonts-dejavu", "fonts-comfortaa"], "pip": ["pillow", "numpy", "scipy", "cairosvg", "trimesh"]},
	"3d": {"apt": ["blender", "imagemagick", "xvfb"], "pip": ["pillow", "numpy", "trimesh"]},
}

static var eile := 1.0             ## Test: Wartezeiten verkürzen
static var kennungen := {}         ## "umgebung:…" und "agent:…" -> id, bleibt in team.json


static func kopf() -> PackedStringArray:
	var k := Ki.kopf("anthropic")
	k.append(BETA)
	return k


static func warte(s: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(maxf(s * eile, 0.02)).timeout


## Anfrage mit Wiederholung bei Überlastung. Ergebnis zusätzlich mit "d": gelesenes JSON.
static func anfrage(art: int, pfad: String, inhalt: Variant = null, versuche := 4) -> Dictionary:
	var e := {}
	for v in versuche:
		e = await KiAnfrage.new().anfragen(art, Ki.url("anthropic") + pfad, kopf(), JSON.stringify(inhalt) if inhalt != null else "")
		if not (e.code in [429, 500, 502, 503, 504, 529] or (e.code == 0 and art == HTTPClient.METHOD_GET)) or v == versuche - 1:
			break
		await warte(clampf(e.warten if e.warten > 0 else pow(2, v + 1), 1, 40))
	e["d"] = JSON.parse_string(e.text) if String(e.text).begins_with("{") else null
	if not e.d is Dictionary:
		e.d = {}
	return e


static func holen(pfad: String) -> Dictionary:
	return await anfrage(HTTPClient.METHOD_GET, pfad)


static func posten(pfad: String, inhalt: Dictionary) -> Dictionary:
	return await anfrage(HTTPClient.METHOD_POST, pfad, inhalt)


static func meldung(e: Dictionary) -> String:
	var f: Variant = e.d.get("error")
	return String(f.get("message", "")) if f is Dictionary else ""


## Hat dieses Konto überhaupt Zugang? Ein falscher Key ist etwas anderes.
static func kein_zugang(e: Dictionary) -> bool:
	var t := meldung(e).to_lower()
	return e.code in [403, 404, 405] or (e.code == 400 and ("beta" in t or "managed" in t))


static func _pruefsumme(t: String) -> String:
	return t.sha256_text().left(16)


## Rückgabe: {"id"} oder {"fehler": Antwort}
static func umgebung(art: String) -> Dictionary:
	var u: Dictionary = UMGEBUNGEN[art]
	var s := "umgebung:%s:%s" % [art, _pruefsumme(JSON.stringify(u))]
	if kennungen.has(s):
		return {"id": kennungen[s]}
	var d := {"name": "Frame Office " + art, "config": {"type": "cloud", "networking": {"type": "unrestricted"}, "packages": u}}
	var e := await posten("/environments", d)
	if e.code == 400 and not kein_zugang(e):
		d.config.erase("packages")       # lieber ohne Zusatzpakete als gar nicht
		e = await posten("/environments", d)
	if e.code != 200 or not e.d.has("id"):
		return {"fehler": e}
	kennungen[s] = String(e.d.id)
	return {"id": e.d.id}


static func agent(rolle: String, modell: String, system: String, werkzeuge: Array) -> Dictionary:
	var d := {"name": "Frame Office: " + rolle, "model": modell, "system": system, "tools": [{"type": "agent_toolset_20260401"}] + werkzeuge.map(
		func(w: Dictionary) -> Dictionary: return {"type": "custom", "name": w.name, "description": w.text, "input_schema": w.felder})}
	var s := "agent:" + _pruefsumme(JSON.stringify(d))
	if kennungen.has(s):
		return {"id": kennungen[s]}
	var e := await posten("/agents", d)
	if e.code != 200 or not e.d.has("id"):
		return {"fehler": e}
	kennungen[s] = String(e.d.id)
	return {"id": e.d.id}


static func betrag(usd: float) -> Dictionary:
	return {"type": "limit", "max_list_cost": {"amount": str(maxi(1, roundi(usd * 100))), "currency": "USD"}}


## Listenpreis aus einer Verbrauchsmeldung in Dollar, -1 = nicht gemeldet
static func preis(verbrauch: Dictionary) -> float:
	var l: Variant = verbrauch.get("list_cost")
	return float(String(l.get("amount", "0"))) / 100.0 if l is Dictionary else -1.0


## Alle Ereignisse ab einem Zeitpunkt (einschließlich), ältestes zuerst
static func ereignisse(sitzung: String, ab := "") -> Dictionary:
	var l := []
	var seite := ""
	for i in 40:
		var e := await holen("/sessions/%s/events?limit=100&order=asc%s%s" % [sitzung, "&created_at%5Bgte%5D=" + ab.uri_encode() if ab else "", "&page=" + seite.uri_encode() if seite else ""])
		if e.code != 200:
			return {"code": e.code, "liste": l}
		l.append_array(e.d.get("data", []))
		seite = String(e.d.next_page) if e.d.get("next_page") else ""
		if seite.is_empty():
			break
	return {"code": 200, "liste": l}


static func dateiliste(sitzung: String) -> Array:
	var e := await holen("/files?limit=1000&scope_id=" + sitzung.uri_encode())
	return e.d.get("data", []) if e.code == 200 else []


static func laden(datei: String) -> PackedByteArray:
	var k := kopf()
	var u := Ki.url("anthropic") + "/files/%s/content" % datei.uri_encode()
	for i in 3:
		var e: Dictionary = await KiAnfrage.new().anfragen(HTTPClient.METHOD_GET, u, k)
		if e.code == 200:
			return e.roh
		if e.code in [301, 302, 307, 308] and String(e.kopf.get("location", "")).begins_with("https://"):
			u = e.kopf.location
			k = PackedStringArray(["User-Agent: frame-office"])     # der Key geht nie an eine andere Adresse
			continue
		if e.code not in [0, 429, 500, 502, 503, 529]:
			break
		await warte(2)
	return PackedByteArray()


## Lädt eine Datei hoch, damit ein anderer Agent sie in seinem Container findet. Rückgabe: id oder "".
static func hochladen(name_: String, inhalt: PackedByteArray) -> String:
	var g := "frameoffice%d" % Time.get_ticks_usec()
	var b := ("--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"%s\"\r\nContent-Type: application/octet-stream\r\n\r\n" % [g, name_.replace("\"", "").replace("\n", "")]).to_utf8_buffer()
	b.append_array(inhalt)
	b.append_array(("\r\n--%s--\r\n" % g).to_utf8_buffer())
	var k := kopf()
	for i in k.size():
		if k[i].begins_with("Content-Type"):
			k[i] = "Content-Type: multipart/form-data; boundary=" + g
	var e: Dictionary = await KiAnfrage.new().senden_roh(Ki.url("anthropic") + "/files", k, b)
	var d: Variant = JSON.parse_string(e.text) if e.code == 200 else null
	return String(d.get("id", "")) if d is Dictionary else ""
