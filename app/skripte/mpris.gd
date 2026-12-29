class_name Mpris
extends RefCounted
## Liest und steuert laufende Musikprogramme über D-Bus (MPRIS), mit busctl oder ersatzweise gdbus.

const PFAD := "/org/mpris/MediaPlayer2"
const SPIELER := "org.mpris.MediaPlayer2.Player"
const VORSPANN := "unset LD_PRELOAD LD_LIBRARY_PATH; export LC_ALL=C.UTF-8; "
## Alle Spieler auf einmal: je Spieler eine Zeile @@Name, dann Zustand und Anzeigename. playerctld wäre doppelt.
const FRAGE := VORSPANN + "if [ -z \"$NUR_GDBUS\" ] && command -v busctl >/dev/null; then
l=$(timeout 3 busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ListNames 2>/dev/null)
elif command -v gdbus >/dev/null; then g=1
l=$(timeout 3 gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus --method org.freedesktop.DBus.ListNames 2>/dev/null)
else echo '@@KEINS'; exit; fi
for n in $(printf '%s' \"$l\" | grep -o 'org\\.mpris\\.MediaPlayer2\\.[A-Za-z0-9._-]*' | grep -v playerctld | sort -u | head -8); do
echo \"@@$n\"
if [ -n \"$g\" ]; then
timeout 2 gdbus call --session --dest $n --object-path /org/mpris/MediaPlayer2 --method org.freedesktop.DBus.Properties.GetAll org.mpris.MediaPlayer2.Player 2>/dev/null
echo '@='; timeout 2 gdbus call --session --dest $n --object-path /org/mpris/MediaPlayer2 --method org.freedesktop.DBus.Properties.Get org.mpris.MediaPlayer2 Identity 2>/dev/null
else
timeout 2 busctl --user --json=short call $n /org/mpris/MediaPlayer2 org.freedesktop.DBus.Properties GetAll s org.mpris.MediaPlayer2.Player 2>/dev/null
echo '@='; timeout 2 busctl --user --json=short call $n /org/mpris/MediaPlayer2 org.freedesktop.DBus.Properties Get ss org.mpris.MediaPlayer2 Identity 2>/dev/null
fi; done"

static var geht := true
static var nur_gdbus := false           ## für den Selbsttest


static func gueltig(name_: String) -> bool:
	return RegEx.create_from_string("^org\\.mpris\\.MediaPlayer2\\.[A-Za-z0-9._-]+$").search(name_) != null


static func liste() -> Array[Dictionary]:
	var leer: Array[Dictionary] = []
	if not geht:
		return leer
	var a := await Shell.warte(["sh", "-c", ("NUR_GDBUS=1; " if nur_gdbus else "") + FRAGE])
	if a.text.begins_with("@@KEINS"):
		geht = false
		return leer
	return auswerten(a.text)


static func auswerten(t: String) -> Array[Dictionary]:
	var erg: Array[Dictionary] = []
	for teil in t.split("@@", false):
		var zeile := teil.find("\n")
		if zeile < 0:
			continue
		var bus := teil.left(zeile).strip_edges()
		var rest := teil.substr(zeile + 1).split("@=")
		var d: Variant = _wert(rest[0])
		if not gueltig(bus) or not d is Dictionary or not d.has("PlaybackStatus"):
			continue
		var n: Variant = _wert(rest[1]) if rest.size() > 1 else null
		erg.append(_stand(bus, d, n if n is String else bus.trim_prefix("org.mpris.MediaPlayer2.").get_slice(".", 0).capitalize()))
	return erg


static func _stand(bus: String, d: Dictionary, name_: String) -> Dictionary:
	var m: Dictionary = d.Metadata if d.get("Metadata") is Dictionary else {}
	var wer: Variant = m.get("xesam:artist", "")
	var bild := str(m.get("mpris:artUrl", ""))
	return {"quelle": "mpris", "id": bus, "name": name_,
		"titel": str(m.get("xesam:title", "")), "kuenstler": ", ".join((wer as Array).map(func(x: Variant) -> String: return str(x))) if wer is Array else str(wer), "album": str(m.get("xesam:album", "")),
		"bild_url": bild if bild.begins_with("https://") or bild.begins_with("file://") else "", "spur": str(m.get("mpris:trackid", "")),
		"laeuft": d.PlaybackStatus == "Playing", "laenge": float(m.get("mpris:length", 0)) / 1e6, "stelle": float(d.get("Position", 0)) / 1e6,
		"laut": float(d.Volume) if d.has("Volume") else -1.0, "zufall": d.get("Shuffle"), "schleife": d.get("LoopStatus"),
		"vor": d.get("CanGoNext") != false, "zurueck": d.get("CanGoPrevious") != false, "springen": d.get("CanSeek") == true}


## was: umschalten, vor, zurueck, springen (Sekunden), laut (0 bis 1), zufall (bool), schleife (None, Track, Playlist)
static func tun(stand: Dictionary, was: String, wert: Variant = null) -> void:
	if not gueltig(stand.id):
		return
	var ziel := "%s %s" % [stand.id, PFAD]
	var rufe := {"umschalten": "PlayPause", "vor": "Next", "zurueck": "Previous", "anhalten": "Pause"}
	var b := ""
	var g := ""
	if rufe.has(was):
		b = "call %s %s %s" % [ziel, SPIELER, rufe[was]]
		g = "%s.%s" % [SPIELER, rufe[was]]
	elif was == "spulen":                         # um so viele Sekunden vor oder zurück
		var um := str(int(float(wert) * 1e6))
		b = "call -- %s %s Seek x %s" % [ziel, SPIELER, um]
		g = "%s.Seek -- %s" % [SPIELER, um]
	elif was == "springen":
		var spur := str(stand.get("spur", ""))
		var us := str(int(float(wert) * 1e6))
		if spur.begins_with("/") and RegEx.create_from_string("^[A-Za-z0-9_/]+$").search(spur):
			b = "call %s %s SetPosition ox %s %s" % [ziel, SPIELER, spur, us]
			g = "%s.SetPosition %s %s" % [SPIELER, spur, us]
		else:
			us = str(int((float(wert) - float(stand.stelle)) * 1e6))
			b = "call -- %s %s Seek x %s" % [ziel, SPIELER, us]
			g = "%s.Seek -- %s" % [SPIELER, us]
	else:
		var e: Array = {"laut": ["Volume", "d", "%.3f" % float(wert if was == "laut" else 0.0), "<%.3f>"], "zufall": ["Shuffle", "b", "true" if wert else "false", "<%s>"], "schleife": ["LoopStatus", "s", str(wert), "<'%s'>"]}.get(was, [])
		if e.is_empty() or (was == "schleife" and wert not in ["None", "Track", "Playlist"]):
			return
		b = "set-property %s %s %s %s %s" % [ziel, SPIELER, e[0], e[1], e[2]]
		g = "org.freedesktop.DBus.Properties.Set %s %s \"%s\"" % [SPIELER, e[0], String(e[3]).replace("%.3f", e[2]).replace("%s", e[2])]
	var gd := "timeout 3 gdbus call --session --dest %s --object-path %s --method %s" % [stand.id, PFAD, g]
	await Shell.warte(["sh", "-c", VORSPANN + (gd if nur_gdbus else "if command -v busctl >/dev/null; then timeout 3 busctl --user %s; else %s; fi" % [b, gd]) + " >/dev/null 2>&1"])


# ------------------------------------------------------------------ Lesen beider Ausgabeformate
static func _wert(t: String) -> Variant:
	t = t.strip_edges()
	if t.begins_with("{"):
		var j := JSON.new()
		if j.parse(t) != OK:
			return null
		var d: Variant = _glatt(j.data)
		return d[0] if d is Array and d else d
	if t.begins_with("("):
		var w: Variant = GVariant.new(t).lesen()
		return w[0] if w is Array and w else null
	return null


## busctl verpackt jeden Wert als {"type", "data"}
static func _glatt(v: Variant) -> Variant:
	if v is Dictionary:
		if v.size() == 2 and v.has("type") and v.has("data"):
			return _glatt(v.data)
		var d := {}
		for k: Variant in v:
			d[k] = _glatt(v[k])
		return d
	if v is Array:
		return v.map(_glatt)
	return v


## Liest die Textform von gdbus: ({'PlaybackStatus': <'Playing'>, …},)
class GVariant:
	var t: String
	var i := 0

	func _init(text: String) -> void:
		t = text

	func lesen() -> Variant:
		_leer()
		var c := t[i] if i < t.length() else ""
		match c:
			"'", "\"":
				return _text(c)
			"<":
				i += 1
				var v: Variant = lesen()
				_nimm(">")
				return v
			"(", "[":
				return _liste(")" if c == "(" else "]")
			"{":
				return _tafel()
			"@":                                       # Typangabe wie @a{sv}
				i = maxi(t.find(" ", i), i + 1)
				return lesen()
		var a := i
		while i < t.length() and t[i] not in " ,)]}>:":
			i += 1
		var w := t.substr(a, i - a)
		if w.is_empty():
			i += 1
			return null
		if w == "true" or w == "false":
			return w == "true"
		if w.is_valid_float():
			return w.to_float()
		if w == "nothing":
			return null
		return lesen() if i < t.length() else null      # Typangabe wie int64 oder @as: der Wert folgt

	func _leer() -> void:
		while i < t.length() and t[i] in " \n\t":
			i += 1

	func _nimm(c: String) -> bool:
		_leer()
		if i < t.length() and t[i] == c:
			i += 1
			return true
		return false

	func _text(ende: String) -> String:
		var s := ""
		i += 1
		while i < t.length() and t[i] != ende:
			if t[i] == "\\" and i + 1 < t.length():
				i += 1
				if t[i] == "u" or t[i] == "U":
					var n := 4 if t[i] == "u" else 8
					s += String.chr(t.substr(i + 1, n).hex_to_int())
					i += n + 1
					continue
				s += {"n": "\n", "t": "\t"}.get(t[i], t[i])
			else:
				s += t[i]
			i += 1
		i += 1
		return s

	func _liste(ende: String) -> Array:
		var l := []
		i += 1
		while i < t.length() and not _nimm(ende):
			l.append(lesen())
			_nimm(",")
		return l

	func _tafel() -> Dictionary:
		var d := {}
		i += 1
		while i < t.length() and not _nimm("}"):
			var k: Variant = lesen()
			_nimm(":")
			d[k] = lesen()
			_nimm(",")
		return d
