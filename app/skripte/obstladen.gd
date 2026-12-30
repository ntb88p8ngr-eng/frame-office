extends Node
## Der App Store FruitBasket: Katalog, Suche und Installationen. Läuft weiter, wenn die App zu ist. Autoload "Obstladen".
## Quellen: Flathub (Linux), Web-Adressen, F-Droid (Android). Aus dem Katalog kommen nur geprüfte Kennungen und https-Adressen, nie Befehle.

signal geaendert                       ## Katalog oder installierte Apps
signal fortschritt(id: String)
signal fertig(id: String, erfolg: bool, text: String)

const KATEGORIEN := {"spiele": ["Spiele", "game"], "medien": ["Musik und Video", "audiovideo"], "netz": ["Internet und Chat", "network"], "kreativ": ["Kreativ", "graphics"], "buero": ["Büro und Lesen", "office"], "werkzeuge": ["Werkzeuge", "utility"]}
const VORSPANN := "unset LD_PRELOAD LD_LIBRARY_PATH; export LC_ALL=C.UTF-8 FLATPAK_FANCY_OUTPUT=0; "
const FLATHUB_REPO := "https://dl.flathub.org/repo/flathub.flatpakrepo"
const NACHLADEN := 21600.0

static var flathub := "https://flathub.org/api/v2"
static var fdroid := "https://f-droid.org/repo"
static var nachschub := "https://raw.githubusercontent.com/ntb88p8ngr-eng/frame-office/main/app/daten/fruitbasket.json"

var katalog: Array[Dictionary] = []
var empfohlen: Array = []
var stand := 0
var installiert := {}                  ## Flatpak-ID -> {"version", "ort": user oder system}
var neuere := {}                       ## Flatpak-ID -> neue Version
var auftraege := {}                    ## ID -> {"name", "tun", "stand": wartet, laeuft, fertig, fehler, abgebrochen; "anteil", "text", "pid"}
var android := {}                      ## Ergebnis von android_pruefen: {"weg", "text"}
var android_da := {}                   ## Paket -> {"version", "weg", "datei"}
var hat_flatpak := true
var _takt: Timer
var _aktiv := ""
var _nachgeladen := -NACHLADEN
var _merk := {}                        ## Abfragen an Flathub, eine halbe Stunde haltbar
var _lader: HTTPRequest


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://laden")
	_katalog_nehmen(Netz.lesen(FileAccess.get_file_as_string("res://daten/fruitbasket.json")))
	if FileAccess.file_exists("user://fruitbasket.json"):
		_katalog_nehmen(Netz.lesen(FileAccess.get_file_as_string("user://fruitbasket.json")))
	var a: Variant = Netz.lesen(FileAccess.get_file_as_string("user://android.json")) if FileAccess.file_exists("user://android.json") else null
	android_da = a if a is Dictionary else {}
	_takt = Timer.new()
	_takt.wait_time = 0.5
	_takt.timeout.connect(_nachsehen)
	add_child(_takt)


# ------------------------------------------------------------------ Katalog
static func flatpak_id_ok(id: String) -> bool:
	return id.length() <= 255 and RegEx.create_from_string("^[A-Za-z_][A-Za-z0-9_-]*(\\.[A-Za-z0-9_-]+){2,}$").search(id) != null


static func paket_ok(id: String) -> bool:
	return id.length() <= 200 and RegEx.create_from_string("^[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*)+$").search(id) != null


## Prüft einen Eintrag und gibt nur bekannte Felder weiter. Leer, wenn etwas nicht stimmt.
static func pruefen(e: Variant) -> Dictionary:
	if not e is Dictionary or not e.get("name") is String or not e.get("id") is String:
		return {}
	var id: String = e.id
	var gut := false
	match e.get("art"):
		"flathub": gut = flatpak_id_ok(id) and id + ".desktop" not in Programme.SPOTIFY_LINUX
		"android": gut = paket_ok(id)
		"web": gut = RegEx.create_from_string("^[a-z0-9-]{2,40}$").search(id) != null and Programme.adresse_ok(str(e.get("adresse", "")))
	if not gut:
		return {}
	var r := {"id": id, "art": e.art, "name": String(e.name).left(60), "adresse": str(e.get("adresse", "")) if e.art == "web" else ""}
	for f: Array in [["kurz", 160], ["text", 1500], ["hinweis", 400], ["kategorie", 20], ["zeichen", 20]]:
		r[f[0]] = str(e.get(f[0], "")).left(f[1])
	r["farbe"] = str(e.get("farbe", "")) if Color.html_is_valid(str(e.get("farbe", ""))) else "4a5bd8"
	r["drm"] = e.get("drm") == true
	r["arm"] = e.get("arm") != false
	return r


func _katalog_nehmen(d: Variant) -> bool:
	if not d is Dictionary or not d.get("apps") is Array or int(d.get("stand", 0)) <= stand:
		return false
	var l: Array[Dictionary] = []
	for e: Variant in d.apps:
		var p := pruefen(e)
		if p:
			l.append(p)
	if l.is_empty():
		return false
	katalog = l
	stand = int(d.stand)
	empfohlen = (d.get("empfohlen", []) as Array).filter(func(x: Variant) -> bool: return x is String and not finden(x).is_empty()) if d.get("empfohlen") is Array else []
	geaendert.emit()
	return true


## Holt die neueste Fassung des Katalogs, höchstens alle sechs Stunden
func nachladen() -> void:
	if Time.get_ticks_msec() / 1000.0 - _nachgeladen < NACHLADEN:
		return
	_nachgeladen = Time.get_ticks_msec() / 1000.0
	var a := await Netz.rufen(nachschub, [], HTTPClient.METHOD_GET, "", 1 << 20)
	if a.code == 200 and _katalog_nehmen(Netz.lesen(a.text)):
		var f := FileAccess.open("user://fruitbasket.json", FileAccess.WRITE)
		if f:
			f.store_string(a.text)


func finden(id: String) -> Dictionary:
	for e in katalog:
		if e.id == id:
			return e
	return {}


func symbol(e: Dictionary) -> String:
	return "kachel:%s:%s" % [e.get("zeichen", "welt") if e.get("zeichen") else "welt", e.get("farbe", "4a5bd8")]


# ------------------------------------------------------------------ Flathub
func _fragen(url: String, koerper := "") -> Variant:
	var s := url + koerper
	if _merk.has(s) and Time.get_ticks_msec() - _merk[s][0] < 1800000:
		return _merk[s][1]
	var a := await Netz.rufen(flathub + url, ["Content-Type: application/json"] if koerper else [], HTTPClient.METHOD_POST if koerper else HTTPClient.METHOD_GET, koerper)
	var d: Variant = Netz.lesen(a.text) if a.code == 200 else null
	if d != null:
		_merk[s] = [Time.get_ticks_msec(), d]
	return d


static func treffer(d: Variant) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if d is Dictionary and d.get("hits") is Array:
		for h: Variant in d.hits:
			if h is Dictionary and flatpak_id_ok(str(h.get("app_id", ""))) and h.get("type") in ["desktop-application", "console-application", "desktop", null]:
				if String(h.app_id) + ".desktop" in Programme.SPOTIFY_LINUX:
					continue
				var bild := str(h.get("icon", ""))
				l.append({"id": h.app_id, "art": "flathub", "name": str(h.get("name", h.app_id)), "kurz": str(h.get("summary", "")), "text": "", "hinweis": "", "firma": str(h.developer_name) if h.get("developer_name") != null else "",
					"bild": bild if bild.begins_with("https://") else "", "arm": h.get("arches") == null or "aarch64" in h.arches, "geprueft": h.get("verification_verified") == true})
	return l


## Suche in Flathub. null ohne Verbindung. Was auf der Brille läuft, steht vorn.
func suchen(t: String) -> Variant:
	var d: Variant = await _fragen("/search?locale=de", JSON.stringify({"query": t, "hits_per_page": 24, "page": 1}))
	return null if d == null else _arm_zuerst(treffer(d))


func kategorie(k: String, seite := 1) -> Variant:
	var d: Variant = await _fragen("/collection/category/%s?page=%d&per_page=24&locale=de" % [KATEGORIEN[k][1], seite])
	return null if d == null else _arm_zuerst(treffer(d))


static func _arm_zuerst(l: Array[Dictionary]) -> Array[Dictionary]:
	var a := l.filter(func(e: Dictionary) -> bool: return e.arm)
	a.append_array(l.filter(func(e: Dictionary) -> bool: return not e.arm))
	return a


## Beschreibung, Größe und Eignung zu einer Flathub-App; leer ohne Verbindung
func genauer(id: String) -> Dictionary:
	if not flatpak_id_ok(id):
		return {}
	var a: Variant = await _fragen("/appstream/%s?locale=de" % id)
	var s: Variant = await _fragen("/summary/" + id)
	var e := {}
	if a is Dictionary:
		e = {"name": str(a.get("name", id)), "kurz": str(a.get("summary", "")), "text": html_text(str(a.get("description", ""))), "lizenz": str(a.project_license) if a.get("project_license") != null else "",
			"firma": str(a.developer_name) if a.get("developer_name") != null else "", "bild": str(a.icon) if str(a.get("icon", "")).begins_with("https://") else ""}
		if a.get("releases") is Array and a.releases:
			e["version"] = str(a.releases[0].get("version", ""))
		if a.get("screenshots") is Array and a.screenshots and a.screenshots[0].get("sizes") is Array:
			var bestes := 0
			for g: Variant in a.screenshots[0].sizes:
				if g is Dictionary and int(str(g.get("width", 0))) > bestes and int(str(g.get("width", 0))) <= 1300 and str(g.get("src", "")).begins_with("https://"):
					bestes = int(str(g.width))
					e["foto"] = g.src
	if s is Dictionary and s.get("arches") is Array:
		e["arm"] = "aarch64" in s.arches
		e["laden"] = float(s.get("download_size", 0))
		e["platz"] = float(s.get("installed_size", 0))
		if s.get("metadata") is Dictionary:
			e["laufzeit"] = str(s.metadata.get("runtime", "")).get_slice("/", 0) + "/" + str(s.metadata.get("runtime", "")).get_slice("/", 2)
	return e


static func html_text(t: String) -> String:
	t = RegEx.create_from_string("\\s+").sub(t, " ", true)
	t = RegEx.create_from_string("(?i)<li>\\s*").sub(t, "\n•  ", true)
	t = RegEx.create_from_string("(?i)</(p|ul|ol|h[1-6])>\\s*").sub(t, "\n\n", true)
	t = RegEx.create_from_string("<[^>]*>").sub(t, "", true)
	t = t.xml_unescape()
	return RegEx.create_from_string("\n{3,}").sub(t, "\n\n", true).strip_edges()


static func groesse(b: float) -> String:
	return "%s GB" % Boerse.zahl(b / 1e9, 1) if b >= 1e9 else "%d MB" % maxi(1, roundi(b / 1e6))


# ------------------------------------------------------------------ Was ist da?
func bestand_laden(auch_neuere := false) -> void:
	var a := await Shell.warte(["sh", "-c", VORSPANN + "command -v flatpak >/dev/null || { echo FEHLT; exit; }; flatpak list --app --columns=application,version,installation"])
	hat_flatpak = not a.text.begins_with("FEHLT")
	installiert = {}
	for z in String(a.text).split("\n", false):
		var w := z.split("\t")
		if w.size() >= 3 and flatpak_id_ok(w[0]):
			installiert[w[0]] = {"version": w[1], "ort": "user" if w[2].strip_edges() == "user" else "system"}
	if auch_neuere and hat_flatpak:
		var n := await Shell.warte(["sh", "-c", VORSPANN + "timeout 60 flatpak remote-ls --user --updates --app --columns=application,version"])
		neuere = {}
		for z in String(n.text).split("\n", false):
			var w := z.split("\t")
			if flatpak_id_ok(w[0]) and installiert.has(w[0]):
				neuere[w[0]] = w[1] if w.size() > 1 else ""
	geaendert.emit()


func ist_da(e: Dictionary) -> bool:
	match e.art:
		"flathub": return installiert.has(e.id)
		"android": return android_da.has(e.id)
	return Programme.auf_startseite().any(func(p: Dictionary) -> bool: return p.id == "web:" + e.id)


## Eintrag für os.programm() zu einer installierten App; leer, wenn sie sich hier nicht starten lässt
func starter(e: Dictionary) -> Dictionary:
	match e.art:
		"web":
			return {"id": "web:" + e.id, "name": e.name, "befehl": "", "symbol": symbol(e), "terminal": false, "web": e.adresse}
		"flathub":
			for p in Programme.liste():
				if p.id == e.id + ".desktop":
					return p
			for p in Programme.liste():
				if (" " + e.id) in p.befehl:
					return p
		"android":
			match android_da.get(e.id, {}).get("weg"):
				"waydroid":
					return {"id": "android:" + e.id, "name": e.name, "befehl": "waydroid app launch " + Programme._q(e.id), "symbol": symbol(e), "terminal": false}
	return {}


# ------------------------------------------------------------------ Aufträge
## tun: installieren, aktualisieren, entfernen
func auftrag(e: Dictionary, tun := "installieren") -> void:
	if auftraege.get(e.id, {}).get("stand") in ["wartet", "laeuft"]:
		return
	if e.art == "web":
		if tun == "entfernen":
			Programme.entfernen("web:" + e.id)
		elif Programme.adresse_ok(e.adresse):
			Programme.hinzufuegen(starter(e))
		geaendert.emit()
		return
	if e.art == "flathub" and tun != "entfernen" and String(e.id) + ".desktop" in Programme.SPOTIFY_LINUX:
		return
	if e.art == "flathub" and not flatpak_id_ok(e.id) or e.art == "android" and not paket_ok(e.id):
		return
	auftraege[e.id] = {"e": e, "name": e.name, "tun": tun, "stand": "wartet", "anteil": 0.0, "text": "Wartet", "pid": 0}
	fortschritt.emit(e.id)
	_naechster()


func arbeitet() -> bool:
	return _aktiv != ""


func _naechster() -> void:
	if _aktiv:
		return
	for id: String in auftraege:
		if auftraege[id].stand == "wartet":
			_aktiv = id
			auftraege[id].stand = "laeuft"
			if auftraege[id].e.art == "android":
				_android(id)
			else:
				_flatpak(id)
			return


func abbrechen(id: String) -> void:
	var a: Dictionary = auftraege.get(id, {})
	if a.is_empty() or a.stand not in ["wartet", "laeuft"]:
		return
	var lief: bool = a.stand == "laeuft"
	a.stand = "abgebrochen"
	a.text = "Abgebrochen"
	if a.pid > 0:
		Programme.gruppe_beenden(a.pid)
	if is_instance_valid(_lader):
		_lader.cancel_request()
	fortschritt.emit(id)
	if lief:
		_takt.stop()
		_aktiv = ""
		_naechster()


func _protokoll(id: String) -> String:
	return ProjectSettings.globalize_path("user://laden/%s.log" % id)


func _flatpak(id: String) -> void:
	var a: Dictionary = auftraege[id]
	a.text = "Bereite vor"
	var q := Programme._q(id)
	var befehl: String = {
		"installieren": "flatpak remote-add --user --if-not-exists flathub %s && flatpak install --user -y flathub %s" % [FLATHUB_REPO, q],
		"aktualisieren": "flatpak update --user -y %s" % q,
		"entfernen": "flatpak uninstall --user -y %s" % q}[a.tun]
	var log := Programme._q(_protokoll(id))
	a.pid = OS.create_process("/bin/sh", ["-c", "%s{ command -v flatpak >/dev/null && { %s; }; echo \"@ENDE $?\"; } >%s 2>&1 </dev/null" % [VORSPANN, befehl, log]])
	if a.pid <= 0:
		_schluss(id, false, "Der Befehl ließ sich nicht starten.")
		return
	fortschritt.emit(id)
	_takt.start()


## Letzte Meldung von flatpak auswerten, z. B. "Installing 2/3… ████ 45%  2.3 MB/s"
static func anteil(t: String) -> float:
	for z in _zeilen(t, true):
		var p := RegEx.create_from_string("(\\d+)\\s?%").search(z)
		var n := RegEx.create_from_string("(\\d+)/(\\d+)").search(z.left(p.get_start()) if p else z)
		if p == null and n == null:
			continue
		var x := clampf(float(p.get_string(1)) / 100.0, 0, 1) if p else 0.0
		return clampf((int(n.get_string(1)) - 1 + x) / maxf(int(n.get_string(2)), 1.0), 0, 1) if n else x
	return -1.0


static func _zeilen(t: String, rueckwaerts := false) -> PackedStringArray:
	var l := t.replace("\r", "\n").split("\n", false)
	if rueckwaerts:
		l.reverse()
	return l


func _nachsehen() -> void:
	var a: Dictionary = auftraege.get(_aktiv, {})
	if a.is_empty() or a.pid <= 0:
		_takt.stop()
		return
	var f := FileAccess.open(_protokoll(_aktiv), FileAccess.READ)
	var t := ""
	if f:
		f.seek(maxi(0, f.get_length() - 6000))
		t = f.get_buffer(6000).get_string_from_ascii()       # der Schnitt kann mitten in einem Zeichen liegen
	var ende := t.rfind("@ENDE ")
	if ende < 0:
		if not OS.is_process_running(a.pid):
			_schluss(_aktiv, false, "Der Vorgang ist abgebrochen.")
			return
		var x := anteil(t)
		if x >= 0 and (absf(x - a.anteil) > 0.004 or a.text == "Bereite vor"):
			a.anteil = maxf(x, a.anteil)
			var v := RegEx.create_from_string("%\\s+([0-9.,]+\\s?[kMG]?B/s)").search(t.right(400))
			a.text = ({"installieren": "Lädt", "aktualisieren": "Aktualisiert", "entfernen": "Entfernt"}[a.tun] as String) + (" · " + v.get_string(1) if v else "")
			fortschritt.emit(_aktiv)
		return
	var gut := t.substr(ende + 6).strip_edges() == "0"
	var id := _aktiv
	_takt.stop()
	OS.is_process_running(a.pid)
	if gut:
		await bestand_laden()
		var e: Dictionary = a.e
		neuere.erase(id)
		Programme.liste(true)
		if a.tun == "installieren":
			var p := starter(e)
			if p:
				Programme.hinzufuegen(p)
		elif a.tun == "entfernen":
			for p: Dictionary in Programme.auf_startseite().duplicate():
				if p.id == id + ".desktop":
					Programme.entfernen(p.id)
	_schluss(id, gut, "" if gut else _grund(t.left(ende)))


static func _grund(t: String) -> String:
	var k := t.to_lower()
	if t.strip_edges().is_empty():
		return "Flatpak fehlt auf diesem System."
	if "no space left" in k or "not enough disk space" in k:
		return "Der Speicher der Brille ist voll."
	if "could not resolve" in k or "while fetching" in k or "timeout" in k or "network" in k:
		return "Flathub ist nicht erreichbar. Prüfe das WLAN."
	if "not found" in k or "nothing matches" in k or "no remote refs" in k:
		return "Diese App gibt es nicht für den Prozessor der Brille."
	for z in _zeilen(t, true):
		if "error" in z.to_lower():
			return z.strip_edges().left(220)
	return _zeilen(t, true)[0].left(220)


func _schluss(id: String, gut: bool, text: String) -> void:
	var a: Dictionary = auftraege.get(id, {})
	if a and a.stand == "laeuft":
		a.stand = "fertig" if gut else "fehler"
		a.anteil = 1.0
		a.text = text if text else "Fertig"
		a.pid = 0
	if _aktiv == id:
		_aktiv = ""
	fortschritt.emit(id)
	geaendert.emit()
	fertig.emit(id, gut, text)
	_naechster()


# ------------------------------------------------------------------ Android
## Sucht einen Weg, Android-Apps zu starten. SteamOS 0.5 der Steam Frame nimmt .apk-Dateien über "Zu Steam hinzufügen" an und startet sie mit Lepton.
const SUCHE_ANDROID := VORSPANN + "alt=
if s=$(command -v steamos-add-to-steam); then grep -qi android \"$s\" && { echo steam; exit; }; alt=1; fi
command -v waydroid >/dev/null && { echo waydroid; exit; }
if command -v adb >/dev/null; then adb start-server >/dev/null 2>&1 </dev/null; timeout 4 adb connect localhost:5555 2>/dev/null </dev/null | grep -q '^\\(already \\)\\?connected' && { echo adb; exit; }; fi
[ -n \"$alt\" ] && echo alt || echo keiner"


func android_pruefen() -> void:
	var a := await Shell.warte(["sh", "-c", SUCHE_ANDROID])
	var w := String(a.text).strip_edges()
	android = {"weg": w if w in ["steam", "waydroid", "adb"] else "", "text": {
		"steam": "Installiert über „Zu Steam hinzufügen“. Die App steht danach in Steam unter „Nicht-Steam-Spiele“ und läuft mit Lepton.",
		"waydroid": "Installiert mit Waydroid.",
		"adb": "Installiert in das laufende Lepton (Android) der Brille.",
		"alt": "Noch nicht möglich: Dein SteamOS nimmt noch keine Android-Apps an. Das kann es ab SteamOS 0.5. Herunterladen und Prüfen geht schon."}.get(w, "Noch nicht möglich: Auf diesem System ist kein Android-Unterbau (Lepton oder Waydroid) zu finden. Herunterladen und Prüfen geht schon.")}
	geaendert.emit()


func fdroid_stand() -> Dictionary:
	var d: Variant = Netz.lesen(FileAccess.get_file_as_string("user://fdroid.json")) if FileAccess.file_exists("user://fdroid.json") else null
	return d if d is Dictionary else {}


## Lädt eine große Datei und meldet dabei den Anteil zwischen von und bis. Rückgabe: Fehlertext oder "".
func _herunterladen(id: String, url: String, ziel: String, gross: float, von: float, bis: float) -> String:
	if not Netz.erlaubt(url):
		return "Die Adresse ist nicht erlaubt."
	var a: Dictionary = auftraege[id]
	_lader = HTTPRequest.new()
	_lader.download_chunk_size = 262144         # ohne eigenen Faden, der hielte beim Beenden die ganze App auf
	_lader.download_file = ziel
	add_child(_lader)
	var l := _lader
	if l.request(url, [Netz.KENNUNG]) != OK:
		l.queue_free()
		return "Der Download ließ sich nicht starten."
	var erg := []
	l.request_completed.connect(func(r: int, code: int, _k: PackedStringArray, _b: PackedByteArray) -> void: erg.append([r, code]))
	while erg.is_empty():
		await get_tree().create_timer(0.4).timeout
		if a.stand != "laeuft":
			l.queue_free()
			DirAccess.remove_absolute(ziel)
			return "Abgebrochen"
		a.anteil = von + (bis - von) * clampf(l.get_downloaded_bytes() / maxf(gross, 1.0), 0, 1)
		fortschritt.emit(id)
	l.queue_free()
	if erg[0][0] != HTTPRequest.RESULT_SUCCESS or erg[0][1] != 200:
		DirAccess.remove_absolute(ziel)
		return "Der Download hat nicht geklappt. Prüfe das WLAN."
	return ""


func _android(id: String) -> void:
	var a: Dictionary = auftraege[id]
	if a.tun == "entfernen":
		await _android_weg(id)
		return
	var f := await _android_holen(id, a)
	if a.stand != "laeuft":
		return                            # inzwischen abgebrochen
	if f:
		_schluss(id, false, f)
		return
	var info: Dictionary = fdroid_stand().apps[id]
	var datei := _apk(id, info)
	a.text = "Installiert"
	fortschritt.emit(id)
	await android_pruefen()
	var q := Programme._q(datei)
	var befehl: String = {"steam": "steamos-add-to-steam %s", "waydroid": "waydroid app install %s", "adb": "adb -s localhost:5555 install -r %s"}.get(android.weg, "")
	if befehl:
		var e := await Shell.warte(["sh", "-c", VORSPANN + "{ timeout 90 " + befehl % q + "; } </dev/null 2>&1 | tail -c 600"], true)
		if "failure" in String(e.text).to_lower() or "error" in String(e.text).to_lower():
			_schluss(id, false, "Android hat die App abgelehnt: " + String(e.text).strip_edges().right(200))
			return
		android_da[id] = {"version": info.version, "weg": android.weg, "datei": datei}
		_android_sichern()
		var s := starter(a.e)
		if s:
			Programme.hinzufuegen(s)
		_schluss(id, true, "In Steam unter „Nicht-Steam-Spiele“" if android.weg == "steam" else "")
	else:
		_schluss(id, true, "Geladen und geprüft, wartet auf Android-Unterstützung")


func apk_geladen(id: String) -> bool:
	var i: Dictionary = fdroid_stand().get("apps", {}).get(id, {})
	return not i.is_empty() and FileAccess.file_exists(_apk(id, i))


func _apk(id: String, i: Dictionary) -> String:
	return Einst.ordner("Android").path_join("%s_%d.apk" % [id, int(i.code)])


func _android_sichern() -> void:
	var f := FileAccess.open("user://android.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(android_da))


## Verzeichnis von F-Droid und danach die App holen, beides gegen SHA-256 geprüft
func _android_holen(id: String, a: Dictionary) -> String:
	var st := fdroid_stand()
	if Time.get_unix_time_from_system() - float(st.get("zeit", 0)) > 604800.0 or not st.get("apps", {}).has(id):
		a.text = "Lädt das Verzeichnis von F-Droid (rund 80 MB, einmal je Woche)"
		var kopf: Variant = await Netz.json(fdroid + "/entry.json")
		if not kopf is Dictionary or not kopf.get("index") is Dictionary:
			return "F-Droid ist nicht erreichbar. Prüfe das WLAN."
		var pfad := ProjectSettings.globalize_path("user://laden/index.json")
		var f := await _herunterladen(id, fdroid + "/index-v2.json", pfad, float(kopf.index.get("size", 8e7)), 0.0, 0.7)
		if f:
			return f
		a.text = "Prüft das Verzeichnis"
		fortschritt.emit(id)
		var pakete: Array = katalog.filter(func(e: Dictionary) -> bool: return e.art == "android").map(func(e: Dictionary) -> String: return e.id)
		if id not in pakete:
			pakete.append(id)
		var soll := str(kopf.index.get("sha256", "")).to_lower()
		var apps: Variant = await Shell.im_hintergrund(func() -> Variant: return aus_index(pfad, pakete) if FileAccess.get_sha256(pfad) == soll else null)
		DirAccess.remove_absolute(pfad)
		if apps == null:
			return "Das Verzeichnis von F-Droid passt nicht zu seiner Prüfsumme. Versuch es später nochmal."
		st = {"zeit": Time.get_unix_time_from_system(), "apps": apps}
		var d := FileAccess.open("user://fdroid.json", FileAccess.WRITE)
		if d:
			d.store_string(JSON.stringify(st))
			d.close()
	var i: Dictionary = st.apps.get(id, {})
	if i.is_empty():
		return "F-Droid hat davon keine Fassung für den Prozessor der Brille."
	var ziel := _apk(id, i)
	var da: bool = FileAccess.file_exists(ziel) and await Shell.im_hintergrund(func() -> String: return FileAccess.get_sha256(ziel)) == i.sha256
	if not da:
		a.text = "Lädt " + groesse(i.groesse)
		var f := await _herunterladen(id, fdroid + String(i.datei).uri_encode().replace("%2F", "/"), ziel, i.groesse, 0.7, 0.97)
		if f:
			return f
		if await Shell.im_hintergrund(func() -> String: return FileAccess.get_sha256(ziel)) != i.sha256:
			DirAccess.remove_absolute(ziel)
			return "Die Datei passt nicht zur Prüfsumme von F-Droid und wurde gelöscht."
	return ""


func _android_weg(id: String) -> void:
	var d: Dictionary = android_da.get(id, {})
	if d.get("weg") == "waydroid":
		await Shell.warte(["sh", "-c", VORSPANN + "timeout 60 waydroid app remove %s </dev/null >/dev/null 2>&1" % Programme._q(id)])
	elif d.get("weg") == "adb":
		await Shell.warte(["sh", "-c", VORSPANN + "timeout 60 adb -s localhost:5555 uninstall %s </dev/null >/dev/null 2>&1" % Programme._q(id)])
	var aus_steam: bool = d.get("weg") == "steam"
	if d.get("datei") and String(d.datei).begins_with(Einst.ordner("Android")):
		OS.move_to_trash(d.datei)
	android_da.erase(id)
	_android_sichern()
	Programme.entfernen("android:" + id)
	_schluss(id, true, "Den Eintrag in Steam musst du dort selbst entfernen." if aus_steam else "")


## Zieht einzelne Pakete aus dem großen Verzeichnis, ohne es ganz als JSON zu laden (das wären mehrere hundert MB)
static func aus_index(pfad: String, pakete: Array) -> Dictionary:
	var f := FileAccess.open(pfad, FileAccess.READ)
	var erg := {}
	var offen := pakete.duplicate()
	const STUECK := 4 << 20
	const RAND := 1024
	var ab := 0
	while f and ab < f.get_length() and offen:
		f.seek(ab)
		var t := f.get_buffer(STUECK + RAND).get_string_from_ascii()
		for p: String in offen.duplicate():
			var i := t.find("\"%s\"" % p)
			while i >= 0:
				var m := RegEx.create_from_string("^\"[^\"]+\"\\s*:\\s*(\\{)\\s*\"metadata\"").search(t.substr(i, 512))
				if m:
					var d: Variant = _objekt(f, ab + i + m.get_start(1))
					var v := _beste(d) if d is Dictionary else {}
					if v:
						erg[p] = v
					offen.erase(p)
					break
				i = t.find("\"%s\"" % p, i + 1)
		ab += STUECK
	return erg


## Liest ab einer öffnenden Klammer genau ein JSON-Objekt
static func _objekt(f: FileAccess, ab: int) -> Variant:
	f.seek(ab)
	var roh := PackedByteArray()
	var tiefe := 0
	var text := false
	var i := 0
	while roh.size() < 24 << 20:
		var neu := f.get_buffer(1 << 18)
		if neu.is_empty():
			return null
		roh.append_array(neu)
		while i < roh.size():
			var c := roh[i]
			if text:
				if c == 92:
					i += 1
				elif c == 34:
					text = false
			elif c == 34:
				text = true
			elif c == 123:
				tiefe += 1
			elif c == 125:
				tiefe -= 1
				if tiefe == 0:
					return Netz.lesen(roh.slice(0, i + 1).get_string_from_utf8())
			i += 1
	return null


## Neueste fertige Fassung, die auf ARM64 läuft
static func _beste(d: Dictionary) -> Dictionary:
	var b := {}
	if not d.get("versions") is Dictionary:
		return b
	for v: Variant in d.versions.values():
		if not v is Dictionary or not v.get("manifest") is Dictionary or not v.get("file") is Dictionary or v.get("releaseChannels"):
			continue
		var abi: Variant = v.manifest.get("nativecode")
		if abi is Array and abi and "arm64-v8a" not in abi:
			continue
		var code := int(v.manifest.get("versionCode", 0))
		var name_ := str(v.file.get("name", ""))
		if code > int(b.get("code", 0)) and RegEx.create_from_string("^/[A-Za-z0-9._-]+\\.apk$").search(name_) and str(v.file.get("sha256", "")).length() == 64:
			b = {"code": code, "version": str(v.manifest.get("versionName", "")), "datei": name_, "sha256": str(v.file.sha256).to_lower(), "groesse": float(v.file.get("size", 0))}
	return b


## Kennung des Eintrags in Steam, damit sich eine Android-App von hier starten lässt. "" wenn nicht gefunden.
func steam_kennung(id: String) -> String:
	var datei: String = String(android_da.get(id, {}).get("datei", "")).get_file()
	var o := OS.get_environment("HOME").path_join(".local/share/Steam/userdata")
	if datei.is_empty() or not DirAccess.dir_exists_absolute(o):
		return ""
	for u in DirAccess.get_directories_at(o):
		var roh := FileAccess.get_file_as_bytes(o.path_join(u).path_join("config/shortcuts.vdf")) if FileAccess.file_exists(o.path_join(u).path_join("config/shortcuts.vdf")) else PackedByteArray()
		var h := roh.hex_encode()
		var i := h.find(datei.to_utf8_buffer().hex_encode())
		var marke := h.to_lower().rfind("02" + "appid".to_ascii_buffer().hex_encode() + "00", i) if i >= 0 else -1
		if marke >= 0:
			@warning_ignore("integer_division")
			var nr := roh.decode_u32(marke / 2 + 7)
			return String.num_uint64((nr << 32) | 0x02000000)
	return ""


## Öffnet eine Android-App. Rückgabe: Hinweis für den Nutzer oder "".
func android_oeffnen(e: Dictionary) -> String:
	match android_da.get(e.id, {}).get("weg"):
		"steam":
			var k := steam_kennung(e.id)
			OS.create_process("sh", ["-c", VORSPANN + "exec steam steam://%s >/dev/null 2>&1 </dev/null" % ("rungameid/" + k if k else "open/games")])
			return "Steam startet die App." if k else "Du findest die App in Steam unter „Nicht-Steam-Spiele“."
		"adb":
			await Shell.warte(["sh", "-c", VORSPANN + "timeout 15 adb -s localhost:5555 shell monkey -p %s -c android.intent.category.LAUNCHER 1 </dev/null >/dev/null 2>&1" % Programme._q(e.id)])
			return "Die App startet in Lepton."
	return "Diese App lässt sich hier noch nicht starten."
