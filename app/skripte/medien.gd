extends Node
## Was gerade spielt: eigene Musik-App, andere Programme (MPRIS) oder Spotify auf irgendeinem Gerät. Autoload "Medien".
## Gefragt wird nur, solange ein Widget oder eine App zu sehen ist, die sich mit brauche() gemeldet hat.

signal geaendert                       ## Titel, Zustand oder Auswahl sind anders

const TAKT := 2.0
const SCHLEIFEN := ["None", "Playlist", "Track"]

var spotify := SpotifyDienst.new()
var jetzt := {}                        ## der ausgewählte Spieler, leer wenn nichts da ist. Felder siehe Mpris._stand
var alle: Array[Dictionary] = []
var _lokal: Node                       ## Musik-App, die zuletzt etwas gespielt hat
var _kunden: Array[Control] = []
var _wahl := ""
var _abgefragt := 0
var _laeuft := false
var _runde := 0
var _ruhe := 0
var _abdruck := ""
var _gesperrt_bis := 0                 ## kurz nach einem Tastendruck gilt unsere Vermutung


func _ready() -> void:
	add_child(spotify)
	spotify.geaendert.connect(abfragen)
	var t := Timer.new()
	t.wait_time = TAKT
	t.autostart = true
	t.timeout.connect(func() -> void:
		_ruhe += 1
		# Spielt nirgends etwas, reicht alle sechs Sekunden ein Blick
		if (alle or _ruhe % 3 == 0) and _sichtbar():
			abfragen())
	add_child(t)


func brauche(k: Control) -> void:
	if k in _kunden:
		return
	_kunden.append(k)
	k.visibility_changed.connect(func() -> void:
		if k.is_visible_in_tree() and Time.get_ticks_msec() - _abgefragt > 900:
			abfragen())
	k.tree_exiting.connect(func() -> void: _kunden.erase(k))
	if k.is_visible_in_tree():
		abfragen.call_deferred()


func _sichtbar() -> bool:
	return _kunden.any(func(k: Control) -> bool: return is_instance_valid(k) and WidgetBasis.gesehen(k))


## Die Musik-App meldet sich, sobald sie spielt
func lokal(app: Node) -> void:
	_lokal = app
	_wahl = "lokal"
	abfragen()


func abfragen() -> void:
	if _laeuft:
		return
	_laeuft = true
	_runde += 1
	var l: Array[Dictionary] = []
	if is_instance_valid(_lokal):
		var s: Dictionary = _lokal.medien_stand()
		if s:
			l.append(s)
	l.append_array(await Mpris.liste())
	if spotify.verbunden() and (_runde % 3 == 1 or spotify.stand.is_empty()):
		await spotify.stand_holen()
	if spotify.verbunden() and spotify.stand:
		# Spielt das Programm hier auf der Brille, kommt es schon über MPRIS
		var t: String = spotify.stand.titel
		if not l.any(func(x: Dictionary) -> bool: return x.quelle == "mpris" and x.titel == t):
			l.append(spotify.stand)
	_abgefragt = Time.get_ticks_msec()
	for s: Dictionary in l:
		s["wann"] = _abgefragt
	alle = l
	_laeuft = false
	_auswaehlen()


func _auswaehlen() -> void:
	var neu := {}
	for s in alle:
		if s.id == _wahl:
			neu = s
	if neu.is_empty() or not neu.laeuft:
		for s in alle:
			if s.laeuft and (neu.is_empty() or s.id != _wahl):
				neu = s
				break
	if neu.is_empty() and alle:
		neu = alle[0]
	if Time.get_ticks_msec() < _gesperrt_bis and jetzt and neu.get("id") == jetzt.id:
		neu.laeuft = jetzt.laeuft
	jetzt = neu
	_melden()


func _melden() -> void:
	var a := ""
	if jetzt:
		a = JSON.stringify([jetzt.id, jetzt.titel, jetzt.kuenstler, jetzt.album, jetzt.bild_url, jetzt.laeuft, jetzt.zufall, jetzt.schleife, snappedf(jetzt.laut, 0.02), roundi(jetzt.laenge), alle.size()])
	if a != _abdruck:
		_abdruck = a
		geaendert.emit()


## Bestimmten Spieler bevorzugen
func waehlen(id: String) -> void:
	_wahl = id
	_auswaehlen()


## Stelle im Lied, zwischen zwei Abfragen hochgerechnet
func stelle() -> float:
	if jetzt.is_empty():
		return 0.0
	var s := float(jetzt.stelle) + ((Time.get_ticks_msec() - int(jetzt.wann)) / 1000.0 if jetzt.laeuft else 0.0)
	return clampf(s, 0.0, jetzt.laenge) if jetzt.laenge > 0 else s


## umschalten, vor, zurueck, springen (Sekunden), laut (0 bis 1), zufall, schleife
func tun(was: String, wert: Variant = null) -> void:
	if jetzt.is_empty():
		return
	var s := jetzt
	match was:
		"umschalten":
			s.stelle = stelle()
			s.wann = Time.get_ticks_msec()
			s.laeuft = not s.laeuft
			wert = s.laeuft                  # inzwischen kann ein neuer Stand gekommen sein
			_gesperrt_bis = Time.get_ticks_msec() + 1200
		"zufall":
			wert = s.zufall != true
			s.zufall = wert
		"schleife":
			wert = SCHLEIFEN[(SCHLEIFEN.find(s.schleife) + 1) % 3]
			s.schleife = wert
		"laut":
			s.laut = clampf(wert, 0, 1)
		"springen":
			s.stelle = clampf(wert, 0, s.laenge)
			s.wann = Time.get_ticks_msec()
	_wahl = s.id
	_melden()
	match s.quelle:
		"lokal":
			if is_instance_valid(_lokal):
				_lokal.medien_tun(was, wert)
		"mpris":
			await Mpris.tun(s, was, wert)
		"spotify":
			await spotify.tun(was, wert)
	if was in ["vor", "zurueck", "umschalten"]:
		await get_tree().create_timer(0.35 if s.quelle != "spotify" else 0.8).timeout
		if s.quelle == "spotify":
			await spotify.stand_holen()
		abfragen()


## Kurzer Name der Quelle für die Anzeige
func quelle() -> String:
	if jetzt.is_empty():
		return ""
	return "Spotify · %s" % jetzt.geraet if jetzt.quelle == "spotify" and jetzt.get("geraet") else String(jetzt.name)


func _exit_tree() -> void:
	Shell.abschliessen()
	KiAnfrage.alle_beenden()
