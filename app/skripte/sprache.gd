extends Node
## Sprechen und zuhören. Autoload "Sprache".
## Zuhören: mit dem Spracherkenner auf der Brille (starter/sprache-holen.sh, ohne Netz), sonst über einen OpenAI-Key.
## Vorlesen: über den OpenAI-Key.
## Vorgelesen wird immer nacheinander, nie gleichzeitig, und nie während das Mikrofon an ist.

signal zustand(z: String)
signal spricht(wer: Object, an: bool)      ## jemand beginnt oder endet, für Mundbewegung und Anzeige
signal mikrofon_offen                       ## jetzt sprechen
signal vorgelesen(nr: int)                 ## dieser Text ist durch, auch wenn er übersprungen wurde

const STIMMEN := ["alloy", "ash", "coral", "echo", "fable", "nova", "onyx", "sage", "shimmer"]
const MAX_AUFNAHME := 90.0
const WENIGSTENS := 0.12                   ## so lange muss jemand gesprochen haben, ein „Ja“ reicht

const SICHER := 2.0                        ## von Hand beendet und so lang: immer erkennen, auch wenn Musik die Stimme verdeckt

var besitzer: Object
var _aufgehoben := PackedByteArray()       ## Aufnahme, die keinen Text ergab. Nur im Arbeitsspeicher, bis zur nächsten.
var _aufgehoben_von := 0
var _z := ""
var _mikro: Mikrofon
var _fertig := Callable()
var _direkt: Object                      ## teilt sich Mikrofon und Lautsprecher mit Diktat und Vorlesen
var _block := Callable()
var _gesendet := 0
var _seit := 0.0
var ort := Callable()              ## (wer) -> Node3D: von dort kommt die Stimme. Ohne Ort klingt sie direkt am Ohr.
var pegel := 0.0
var _selbst := false               ## hört nach einer Sprechpause von allein auf
var _gemeldet := false
var _naechste_auswertung := 0
var behalten := false              ## nur für den Mikrofontest in den Einstellungen: die Aufnahme zum Anhören aufheben
var letzte := {}                   ## Messwerte der letzten Aufnahme, siehe _stoppen()
var _reihe: Array[Dictionary] = []
var _nr := 0
var _redet := {}
var _spieler: Node
var _holt := false
var _geduld := 1.6                 ## so lange Stille beendet eine Aufnahme, die von selbst aufhört
var laedt := false                 ## der Spracherkenner wird gerade geladen
var ladefehler := ""
var hoerfehler := ""               ## warum die letzte Aufnahme keinen Text ergab, wenn es nicht an der Stille lag


func _ready() -> void:
	Ki.schluessel_geaendert.connect(func(_a: String) -> void: zustand.emit(_z))


## Kann vorlesen
func bereit() -> bool:
	return Ki.schluessel("openai") != ""


## Kann zuhören
func hoert() -> bool:
	return offline() or bereit()


# ------------------------------------------------------------------ Spracherkenner auf der Brille
func ordner() -> String:
	var o := OS.get_environment("FRAME_OFFICE_SPRACHE")
	if o:
		return o
	o = OS.get_environment("XDG_DATA_HOME")
	return (o if o else OS.get_environment("HOME").path_join(".local/share")).path_join("frame-office-sprache")


func offline() -> bool:
	return FileAccess.file_exists(ordner().path_join("fertig"))


## Lädt den Spracherkenner. Leer, wenn es geklappt hat, sonst der Grund.
func laden() -> String:
	if laedt:
		return ""
	laedt = true
	ladefehler = ""
	zustand.emit(_z)
	var e := await Shell.warte(["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "bash", Programme.skript("sprache-holen.sh")], true)
	laedt = false
	if e.code != 0:
		var z := String(e.text).strip_edges().split("\n")
		ladefehler = z[-1].left(200) if z[-1] else "Der Download hat nicht geklappt."
	zustand.emit(_z)
	return ladefehler


## Anteil des Downloads, 0 bis 1
func geladen() -> float:
	var n := 0
	for d: String in ["programm.tar.bz2", "modell.tar.bz2"]:
		var f := FileAccess.open(ordner().path_join("laden").path_join(d), FileAccess.READ)
		if f:
			n += f.get_length()
	return clampf(n / 516.2e6, 0.0, 1.0)


func entfernen() -> void:
	await Shell.warte(["bash", Programme.skript("sprache-holen.sh"), "weg"], true)
	zustand.emit(_z)


func nimmt_auf() -> bool:
	return _z == "auf"


## Das Mikrofon ist offen, ab jetzt geht kein Wort mehr verloren
func offen() -> bool:
	return _z == "auf" and _mikro != null and _mikro.bereit()


func text_zustand() -> String:
	return {"auf": "Sprich jetzt … tippe nochmal aufs Mikrofon, wenn du fertig bist." if offen() else "Moment …", "schreibt": "Verstehe …"}.get(_z, "")


## Dasselbe für schmale Felder
func kurz() -> String:
	return {"auf": "Sprich jetzt …" if offen() else "Moment …", "schreibt": "Verstehe …"}.get(_z, "")


func _setze(z: String) -> void:
	_z = z
	if z == "auf":                                 # Töne der App leiser, damit das Mikrofon dich hört und nicht sie
		AudioServer.set_bus_volume_db(0, AudioServer.get_bus_volume_db(0) - 16.0)
	else:
		Einst.anwenden_ton()
	zustand.emit(z)


## Fängt gleich an zuzuhören und hört nach einer Sprechpause selbst auf
func zuhoeren(wer: Object, fertig: Callable) -> void:
	if _z == "" and not _direkt and hoert():
		umschalten(wer, fertig)
		_selbst = true


## Diktat: Der erste Aufruf nimmt auf, ein zweiter beendet. Eine längere Sprechpause beendet auch.
func diktieren(wer: Object, fertig: Callable) -> void:
	if _direkt:
		return
	var neu := _z == ""
	umschalten(wer, fertig)
	if neu and _z == "auf":
		_selbst = true
		_geduld = float(Einst.hole("sprechpause")) + 0.6


## Aufnahme verwerfen, z. B. wenn die Tafel zugeht
func abbrechen(wer: Object) -> void:
	if _z == "auf" and besitzer == wer:
		_fertig = Callable()
		_block = Callable()
		_mikro.stopp()
		_mikro = null
		_setze("")


func umschalten(wer: Object, fertig: Callable) -> void:
	if _direkt:
		return
	if _z == "auf":
		_stoppen(true)
	elif _z == "":
		_selbst = false
		_geduld = float(Einst.hole("sprechpause"))
		besitzer = wer
		_fertig = fertig
		_starten()


## Ein Audiokanal je Runde. Die normale Texterkennung wird dabei nie aufgerufen.
func direkt_belegen(wer: Object) -> bool:
	if _z != "" or _direkt or _redet:
		return false
	_direkt = wer
	return true


func direkt_hoeren(wer: Object, block: Callable, ende: Callable, quelle := Mikrofon.new()) -> void:
	if _direkt != wer or _z != "":
		return
	besitzer = wer
	_fertig = ende
	_block = block
	_gesendet = 0
	_selbst = true
	_geduld = clampf(float(Einst.hole("sprechpause")) * 0.4, 0.44, 1.1)
	_starten(quelle)


func direkt_fertig(wer: Object) -> void:
	if _direkt == wer and nimmt_auf():
		_stoppen()


func direkt_frei(wer: Object) -> void:
	if _direkt == wer:
		abbrechen(wer)
		_direkt = null
		_naechster.call_deferred()


func _weitergeben(m: Mikrofon, rest := false) -> void:
	if not _block.is_valid():
		return
	var bis := m.proben.size() & ~1
	if bis > _gesendet and (rest or bis - _gesendet >= 640):
		_block.call(m.proben.slice(_gesendet, bis))
		_gesendet = bis


func _starten(quelle := Mikrofon.new()) -> void:
	_seit = 0
	pegel = 0.0
	_gemeldet = false
	_naechste_auswertung = 0
	_aufgehoben = PackedByteArray()
	_mikro = quelle
	_mikro.start(Einst.hole("mikrofon"), self)
	_setze("auf")


func _process(dt: float) -> void:
	if _z != "auf":
		return
	_seit += dt
	var geht := _mikro.lesen(self)
	if not _gemeldet and _mikro.bereit():
		_gemeldet = true
		_seit = 0
		mikrofon_offen.emit()
		zustand.emit(_z)
	var st := _mikro.stufen
	_weitergeben(_mikro)
	if st:
		pegel = lerpf(pegel, clampf((20.0 * log(maxf(st[-1], 0.00001)) / log(10.0) + 62.0) / 44.0, 0.0, 1.0), 0.4)
	if not geht or _seit > MAX_AUFNAHME or not is_instance_valid(besitzer):
		_stoppen()
	elif _selbst and st.size() >= _naechste_auswertung:
		_naechste_auswertung = st.size() + 6
		if zu_ende(st, _geduld):
			_stoppen()


## Hat jemand gesprochen und ist dann still geblieben? Oder kam die ganze Zeit nichts?
static func zu_ende(st: PackedFloat32Array, geduld: float) -> bool:
	var e := Mikrofon.auswerten(st)
	return e.still > geduld if e.gesprochen >= WENIGSTENS else st.size() * 0.02 > 9.0


## Lohnt sich der Erkenner, obwohl die Lautstärke allein keine Sprache zeigt? Bei Musik im Raum hebt sich die Stimme kaum ab.
static func trotzdem(dauer: float, oben: float, von_hand: bool) -> bool:
	return von_hand and dauer >= SICHER and oben >= 0.00003


func _stoppen(von_hand := false) -> void:
	von_hand = von_hand or not _selbst
	var m := _mikro
	_mikro = null
	m.stopp()
	hoerfehler = ""
	var e := Mikrofon.auswerten(m.stufen)
	letzte = {"oben": e.oben, "boden": e.boden, "dauer": m.proben.size() / float(Mikrofon.RATE), "gesprochen": e.gesprochen, "zu_laut": m.zu_laut}
	var fertig := _fertig
	if _direkt:
		_weitergeben(m, true)
		_block = Callable()
		_fertig = Callable()
		_setze("")
		if fertig.is_valid():
			fertig.call(m.fehler, e.gesprochen >= WENIGSTENS)
		return
	var leise: bool = e.gesprochen < WENIGSTENS
	if leise and trotzdem(letzte.dauer, e.oben, von_hand):
		leise = false
		e.erst = -1                                # nichts abschneiden, die Grenzen sind hier geraten
	if leise or not is_instance_valid(besitzer):
		hoerfehler = m.fehler if m.fehler else "Das Mikrofon liefert nur Stille. Ist es stummgeschaltet?" if e.oben < 0.00003 else "Ich habe nichts gehört."
		_melden()
		_setze("")
		if fertig.is_valid() and is_instance_valid(besitzer):
			fertig.call("")
		_naechster()
		return
	_setze("schreibt")
	var ton: PackedByteArray = await Shell.im_hintergrund(Mikrofon.wav.bind(m.proben, m.stufen, e))
	if behalten:
		letzte.ton = ton
	await _erkennen(ton, fertig)


func _erkennen(ton: PackedByteArray, fertig: Callable) -> void:
	var wer := besitzer.get_instance_id() if is_instance_valid(besitzer) else 0
	var t := await hoeren(ton)
	if t:
		_aufgehoben = PackedByteArray()
	else:
		if hoerfehler.is_empty():
			hoerfehler = "Ich habe nichts verstanden."
		_aufgehoben = ton
		_aufgehoben_von = wer
		_melden()
	_setze("")
	if fertig.is_valid():
		fertig.call(t)
	_naechster()


## Grund und Messwerte ins Log, nie das Gesagte
func _melden() -> void:
	print("Spracheingabe ohne Text: %s (%.1f s, davon Sprache %.1f s, laut %.5f, Raum %.5f, Erkenner %s)" % [hoerfehler,
		letzte.get("dauer", 0.0), letzte.get("gesprochen", 0.0), letzte.get("oben", 0.0), letzte.get("boden", 0.0), erkenner()])


## Gibt es von dieser Person eine Aufnahme, die noch einmal erkannt werden kann?
func hat_aufnahme(wer: Object) -> bool:
	return not _aufgehoben.is_empty() and _aufgehoben_von == wer.get_instance_id()


func nochmal(wer: Object, fertig: Callable) -> void:
	if _z != "" or _direkt or not hat_aufnahme(wer):
		return
	besitzer = wer
	hoerfehler = ""
	_setze("schreibt")
	await _erkennen(_aufgehoben, fertig)


func vergessen(wer: Object) -> void:
	if hat_aufnahme(wer):
		_aufgehoben = PackedByteArray()


# ------------------------------------------------------------------ Verstehen
## Wer erkennt? "brille", "openai" oder "" (niemand)
func erkenner() -> String:
	var w: String = Einst.hole("sprache_mit")
	if w == "openai" and bereit():
		return w
	return "brille" if offline() else "openai" if bereit() else ""


func _sprachen() -> PackedStringArray:
	return String(Einst.hole("sprache_sprachen")).split(",", false)


## Namen und Begriffe, die hier oft fallen. Beide Erkenner hören sie dann eher heraus.
func woerter() -> PackedStringArray:
	var l := PackedStringArray(["ChefAI", "Frame Office", "YouTube", "Steam Link", "Spotify", "GitHub", "Blender", "Godot", "Weltraumspiel", "Jump and Run", "Flipper", "Büroleitung", "Levels", "Pixelgrafik"])
	for m in Team.alle():
		l.append(m.name)
	for w: String in [Team.projekt.get("name", "")] + Array(Einst.hole("programme")).map(func(x: Variant) -> String: return String(x.get("name", "")) if x is Dictionary else ""):
		l.append(w)
	var erlaubt := RegEx.create_from_string("^[A-Za-zÄÖÜäöüß][A-Za-zÄÖÜäöüß0-9 \\-]{2,38}$")
	var r := PackedStringArray()
	for w in l:
		if erlaubt.search(w.strip_edges()) and w.strip_edges() not in r:
			r.append(w.strip_edges())
	return r.slice(0, 60)


func hoeren(ton: PackedByteArray) -> String:
	if erkenner() == "brille":
		return await _hier(ton)
	var sp := _sprachen()
	var hinweis := "Jemand spricht mit den Mitarbeitern in seinem Büro für Spieleentwicklung." if "de" in sp else "Someone is talking to the staff of their game development office."
	for m: String in ["gpt-transcribe", "gpt-4o-transcribe", "gpt-4o-mini-transcribe", "whisper-1"]:
		var felder := [["model", m], ["response_format", "json"]]
		if m == "gpt-transcribe":
			felder.append(["prompt", hinweis])
			for x in sp:
				felder.append(["languages[]", x])
			for w in woerter():
				felder.append(["keywords[]", w])
		else:
			felder.append(["prompt", hinweis + " " + ", ".join(woerter()) + "."])
			if sp.size() == 1:
				felder.append(["language", sp[0]])
		var g := "frameoffice%d" % Time.get_ticks_usec()
		var b := PackedByteArray()
		for f: Array in felder:
			b.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [g, f[0], f[1]]).to_utf8_buffer())
		b.append_array(("--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"a.wav\"\r\nContent-Type: audio/wav\r\n\r\n" % g).to_utf8_buffer())
		b.append_array(ton)
		b.append_array(("\r\n--%s--\r\n" % g).to_utf8_buffer())
		var e: Dictionary = await KiAnfrage.new().senden_roh(Ki.url("openai") + "/audio/transcriptions",
			["Authorization: Bearer " + Ki.schluessel("openai"), "Content-Type: multipart/form-data; boundary=" + g], b)
		if e.code == 200:
			var d: Variant = JSON.parse_string(e.text)
			var nutzung: Dictionary = d.usage if d is Dictionary and d.get("usage") is Dictionary else {}
			Kosten.transkript(m, maxi(0, ton.size() - 44) / (Mikrofon.RATE * 2.0), nutzung)
			return String(d.get("text", "")).strip_edges() if d is Dictionary else ""
		if e.code not in [400, 403, 404]:
			break
	if offline():                                  # ohne Netz geht es immer noch auf der Brille
		return await _hier(ton)
	hoerfehler = "OpenAI hat nicht geantwortet."
	return ""


## Erkennt die Aufnahme auf der Brille. Sie liegt nur dafür kurz im Arbeitsspeicher.
func _hier(ton: PackedByteArray) -> String:
	var p := "/dev/shm/frame-office-sprache-%d.wav" % OS.get_process_id()
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		hoerfehler = "Die Aufnahme ließ sich nicht ablegen."
		return ""
	FileAccess.set_unix_permissions(p, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	f.store_buffer(ton)
	f.close()
	var m := ordner().path_join("modell")
	var w := "/dev/shm/frame-office-sprache-%d.txt" % OS.get_process_id()
	var mit := PackedStringArray()
	if await Shell.im_hintergrund(_woerterbuch.bind(m)):
		f = FileAccess.open(w, FileAccess.WRITE)
		if f:
			FileAccess.set_unix_permissions(w, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
			f.store_string("\n".join(woerter()) + "\n")
			f.close()
			mit = ["--decoding-method=modified_beam_search", "--hotwords-file=" + w, "--hotwords-score=1.8", "--modeling-unit=bpe", "--bpe-vocab=" + m.path_join("bpe.vocab")]
	var befehl := PackedStringArray(["env", "-u", "LD_PRELOAD", "-u", "LD_LIBRARY_PATH", "timeout", "90", ordner().path_join("bin/sherpa-onnx-offline"),
		"--num-threads=%d" % clampi(OS.get_processor_count() / 2, 2, 4), "--model-type=nemo_transducer", "--encoder=" + m.path_join("encoder.int8.onnx"),
		"--decoder=" + m.path_join("decoder.int8.onnx"), "--joiner=" + m.path_join("joiner.int8.onnx"), "--tokens=" + m.path_join("tokens.txt")])
	var e := await Shell.warte(befehl + mit + PackedStringArray([p]), true)
	if mit and "\n{" not in "\n" + String(e.text):     # ohne die Wortliste geht es immer
		e = await Shell.warte(befehl + PackedStringArray([p]), true)
	DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(w)
	for z in String(e.text).split("\n"):
		if z.begins_with("{"):
			var d: Variant = JSON.parse_string(z)
			if d is Dictionary and d.has("text"):
				var t := String(d.text).strip_edges()
				if t.is_empty():
					hoerfehler = "Ich habe nichts verstanden."
				return t
	print("Spracherkenner ohne Ergebnis, Code %d" % e.code)
	hoerfehler = "Der Spracherkenner hat zu lange gebraucht." if e.code == 124 else "Der Spracherkenner hat kein Ergebnis geliefert. Vielleicht ist der Speicher knapp."
	return ""


## Die Wortteile des Modells in der Form, die der Erkenner für die Wortliste braucht
static func _woerterbuch(modell: String) -> bool:
	var z := modell.path_join("bpe.vocab")
	if FileAccess.file_exists(z):
		return true
	var t := PackedStringArray()
	for l in FileAccess.get_file_as_string(modell.path_join("tokens.txt")).split("\n", false):
		var i := l.rfind(" ")
		if i > 0 and not l.begins_with("<blk>"):
			t.append("%s\t-%s" % [l.left(i), l.substr(i + 1)])
	if t.size() < 1000:
		return false
	var f := FileAccess.open(z + ".neu", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("\n".join(t) + "\n")
	f.close()
	return DirAccess.rename_absolute(z + ".neu", z) == OK


# ------------------------------------------------------------------ Vorlesen
## Stellt den Text in die Reihe. Rückgabe: Nummer für das Signal vorgelesen, 0 = keine Stimme verfügbar.
func vorlesen(text: String, stimme: String, wer: Object = null) -> int:
	if not bereit():
		return 0
	_nr += 1
	_reihe.append({"nr": _nr, "text": text, "stimme": stimme, "wer": wer})
	_naechster()
	return _nr


## Alles von dieser Person abbrechen, auch was noch wartet
func verstummen(wer: Object) -> void:
	for r in _reihe.filter(func(x: Dictionary) -> bool: return x.wer == wer):
		_reihe.erase(r)
		vorgelesen.emit(r.nr)
	if _redet and _redet.wer == wer:
		if is_instance_valid(_spieler):
			_spieler.queue_free()
		_ende_rede()


func redet(wer: Object) -> bool:
	return not _redet.is_empty() and _redet.wer == wer


func _naechster() -> void:
	if _direkt or _redet or _holt or _reihe.is_empty() or _z != "":
		return
	var r: Dictionary = _reihe.pop_front()
	_redet = r
	_holt = true
	var s := await _ton(r.text, r.stimme)
	_holt = false
	if _redet != r:                # inzwischen abgebrochen
		_naechster()
		return
	if s == null:
		_ende_rede()
		return
	while _z != "":                # nicht ins Mikrofon hineinreden
		await zustand
	if _redet != r:
		_naechster()
		return
	var wo: Variant = ort.call(r.wer) if ort.is_valid() and is_instance_valid(r.wer) else null
	if wo is Node3D:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 4.0
		p.max_distance = 24.0
		_spieler = p
		wo.add_child(p)
	else:
		_spieler = AudioStreamPlayer.new()
		add_child(_spieler)
	_spieler.set("stream", s)
	_spieler.connect("finished", _ende_rede)
	_spieler.tree_exiting.connect(func() -> void:
		if _redet == r:
			_ende_rede())
	_spieler.call("play")
	spricht.emit(r.wer, true)


func _ende_rede() -> void:
	if _redet.is_empty():
		return
	var r := _redet
	_redet = {}
	if is_instance_valid(_spieler):
		_spieler.queue_free()
	_spieler = null
	spricht.emit(r.wer if is_instance_valid(r.wer) else null, false)
	vorgelesen.emit(r.nr)
	_naechster.call_deferred()


## Text als Tonspur. Code und Überlänge fallen weg.
func _ton(text: String, stimme: String) -> AudioStream:
	var t := RegEx.create_from_string("```[\\s\\S]*?```").sub(text, " ", true)
	t = RegEx.create_from_string("[*_#`>|]").sub(t, "", true).strip_edges()
	if t.length() > 1200:
		t = t.left(1200).rsplit(".", true, 1)[0] + "."
	if t.is_empty():
		return null
	for m in ["gpt-4o-mini-tts", "tts-1"]:
		var e: Dictionary = await KiAnfrage.new().senden(Ki.url("openai") + "/audio/speech", Ki.kopf("openai"),
			{"model": m, "voice": stimme if stimme in STIMMEN else "alloy", "input": t, "response_format": "mp3"})
		if e.code == 200:
			var s := AudioStreamMP3.new()
			s.data = e.roh
			var sek := s.get_length()
			# Audio-Responses enthalten keine Tokenzahlen. Bei Mini TTS nur Näherung nach Dauer.
			var usd := t.length() * 15.0 / 1e6 if m == "tts-1" else sek * 0.015 / 60.0 if sek > 0 else -1.0
			Kosten.buchen("Vorlesen · " + m, usd, 0, sek)
			return s if s.get_length() > 0 else null
		if e.code not in [400, 403, 404]:
			break
	return null
