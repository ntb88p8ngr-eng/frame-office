extends Node
## Die KI-Leute im Büro: einstellen, Aufträge, Fragen, Kosten, Projekte. Autoload "Team".
## Gearbeitet wird nur in der Cloud der Anbieter. Der Stand liegt in user://team.json und übersteht einen Neustart.

signal eingestellt(m: Mitarbeiter)
signal entlassen(m: Mitarbeiter)
signal geaendert(m: Mitarbeiter)
signal frage_gestellt(m: Mitarbeiter)
signal frage_beantwortet(m: Mitarbeiter)
signal frage_verschoben(m: Mitarbeiter)
signal kommt_ins_buero(m: Mitarbeiter)
signal bild_neu(m: Mitarbeiter, pfad: String)
signal aufgabe_fertig(m: Mitarbeiter)
signal mitteilung(m: Mitarbeiter, text: String)
signal auftrag_begonnen(m: Mitarbeiter)
signal verbucht(m: Mitarbeiter, tokens: int, usd: float)
signal datei_neu(m: Mitarbeiter, name_: String)
signal ziel_geaendert
signal projekt_geaendert
signal film_vorgelegt(projekt_id: String, rel: String)            ## die Büroleitung hat einen Film ins Kino gegeben
signal modell_vorgelegt(projekt_id: String, rel: String)          ## ein 3D-Modell steht für den Chef in der Galerie bereit
signal vorfuehrung_gewuenscht(projekt_id: String, erklaeren: bool)   ## der Schirm im Präsentationsraum hört darauf

const DATEI := "user://team.json"
const PLAETZE := 8
const LEITER := 8
const ROLLEN := [
	{"name": "Gameplay-Programmierung", "text": "Du baust Steuerung, Spielregeln, Gegner und Oberfläche. Halte den Code einfach und lesbar, ein Skript je Aufgabe, und sorge dafür, dass das Spiel jederzeit startet."},
	{"name": "Leveldesign", "text": "Du entwirfst Räume, Wege, Rätsel und Schwierigkeitskurven. Zeichne jedes Level zuerst als Skizze von oben und beschreibe, was die Spieler dort lernen."},
	{"name": "2D- und Pixelkunst", "text": "Du machst Figuren, Kacheln, Hintergründe und Symbole. Lege eine feste Farbpalette und Größe fest und zeige neue Grafiken immer auch in einer Übersicht als PNG."},
	{"name": "3D mit Blender", "text": "Du baust Modelle mit Blender im Hintergrundmodus (blender -b -P skript.py) und lieferst GLB. Rendere mit Cycles auf der CPU in kleiner Auflösung ein Vorschaubild von jedem Modell."},
	{"name": "Ton und Musik", "text": "Du erzeugst Geräusche und Musik selbst, zum Beispiel mit Python, numpy und sox, und lieferst OGG oder WAV. Zeichne zu jedem Stück eine Wellenform als PNG und beschreibe Stimmung und Einsatz."},
	{"name": "Story und Texte", "text": "Du schreibst Handlung, Figuren, Dialoge und Texte im Spiel. Kurz, bildhaft und ohne Klischees. Liefere Dialoge in einem Format, das der Code direkt einlesen kann."},
	{"name": "Tests und Qualität", "text": "Du spielst und prüfst, was die anderen bauen. Schreib automatische Tests, wo es geht, und melde jeden Fehler mit genauen Schritten, Erwartung und Ergebnis."},
	{"name": "Recherche", "text": "Du findest heraus, was das Team wissen muss: Vergleichsspiele, Technik, freie Materialien und Lizenzen. Nenne immer die Quelle und trenne Fakten von Vermutungen."},
]
const ROLLEN_OFFICE := [
	{"name": "Chef-OS", "text": "Du entwickelst Godot-Oberflächen, Apps und die Bedienung mit VR-Controllern."},
	{"name": "Linux und Fenster", "text": "Du betreust den X11-Helfer, Prozessstart, Eingaben und Leistung auf ARM64."},
	{"name": "Büro und 3D", "text": "Du baust maßstäbliche, sparsame GLB-Modelle mit Materialien für Frame Office und prüfst ihre Einbindung in Godot."},
	{"name": "Qualitätssicherung", "text": "Du prüfst Änderungen, ergänzt Regressionstests und dokumentierst, was noch auf der Steam Frame zu testen ist."},
]
const ROLLEN_FILM := [
	{"name": "Regie und Drehbuch", "text": "Du entwickelst Idee, Handlung und Rhythmus. Schreib ein kurzes Drehbuch und eine Liste aller Einstellungen mit Nummer, Dauer in Sekunden, Bildinhalt, Bewegung, Kamera und Ton. Erzähle in Bildern, wenig Text, eine klare Pointe."},
	{"name": "Storyboard und Layout", "text": "Du zeichnest zu jeder Einstellung ein Bild (1280 x 720, PNG, storyboard-01.png und so weiter) und schneidest daraus mit den geplanten Längen ein Animatic als MP4. Achte auf klare Umrisse, Blickführung und Anschlüsse."},
	{"name": "Figuren und Hintergründe", "text": "Du entwirfst eigene Figuren und Welten. Lege Farbpalette, Linienstil und Größen fest und liefere je Figur ein Blatt mit Ansichten, Mundformen und Posen, dazu Hintergründe in Ebenen, damit sich die Kamera bewegen kann."},
	{"name": "2D-Animation", "text": "Du animierst mit eigenem Code, zum Beispiel Python mit pillow, numpy und cairosvg. Arbeite mit Schlüsselposen, Vorbereitung, Nachschwingen, Stauchen und Strecken und weichem Beginn und Ende. Bewegungen sollen Gewicht haben, nichts gleitet einfach."},
	{"name": "3D-Animation mit Blender", "text": "Du baust Szenen und Figuren mit Blender im Hintergrundmodus (blender -b -P skript.py), animierst sie und renderst mit Cycles auf der CPU mit Entrauscher. Halte die Szenen klein, damit ein Bild wenige Sekunden braucht."},
	{"name": "Licht, Kamera und Rendern", "text": "Du gibst dem Film seinen Look: Licht, Farbstimmung, Tiefenschärfe, Kamerafahrten. Du planst die Rechenzeit, renderst erst klein zur Kontrolle und dann in voller Größe und prüfst jedes Ergebnis auf Rauschen und Flackern."},
	{"name": "Ton und Musik", "text": "Du machst Musik, Geräusche und Atmosphäre selbst, zum Beispiel mit Python, numpy und sox, passend auf die Sekunde. Liefere eine fertige Mischung als WAV mit 48 kHz in Stereo, ohne Übersteuern, dazu die einzelnen Spuren."},
	{"name": "Schnitt und Endkontrolle", "text": "Du setzt Szenen und Ton zusammen, gleichst Farben und Lautstärke an und lieferst film.mp4. Sieh dir den ganzen Film als Kontaktbogen an und prüfe Maße, Bildrate, Länge, Ton und Anschlüsse mit ffprobe."},
]
const ROLLEN_MODELL := [
	{"name": "Entwurf und Vorlagen", "text": "Du legst fest, wie die Modelle aussehen: Form, Stil, Farben, Größen. Zeichne je Modell ein Blatt mit Vorder-, Seiten- und Rückansicht als PNG, dazu eine Farbpalette, damit alles zusammenpasst."},
	{"name": "3D-Figuren", "text": "Du modellierst Figuren und Wesen mit Blender: klare Umrisse, saubere Topologie, Arme leicht abgespreizt, damit sie sich später animieren lassen. Trenne Körper, Augen und Kleidung in benannte Objekte."},
	{"name": "3D-Gegenstände", "text": "Du modellierst Requisiten, Möbel und Werkzeuge mit Blender, mit abgerundeten Kanten und glaubwürdigen Maßen in Metern."},
	{"name": "3D-Fahrzeuge und Technik", "text": "Du modellierst Fahrzeuge, Maschinen und Roboter mit Blender. Bewegliche Teile wie Räder, Türen und Gelenke sind eigene, benannte Objekte mit dem Drehpunkt an der richtigen Stelle."},
	{"name": "3D-Gebäude und Umgebung", "text": "Du modellierst Häuser, Landschaftsteile und Pflanzen mit Blender, am liebsten als Bausatz aus Teilen, die im Raster zusammenpassen."},
	{"name": "Materialien und Texturen", "text": "Du gibst den Modellen Farbe und Oberfläche: UV-Abwicklung, gemalte oder errechnete Texturen, Rauheit, Metall und Leuchten nach dem glTF-PBR-Modell. Backe Blender-Knoten in Bilder, sonst fehlen sie in der GLB."},
	{"name": "Prüfung und Optimierung", "text": "Du prüfst jede GLB: lädt sie fehlerfrei, stimmen Maße, Normalen, Drehpunkte, Namen und Dreieckszahl, sind Löcher oder doppelte Flächen drin? Du verkleinerst zu schwere Modelle, ohne dass man es sieht."},
]
const NAMEN := ["Mira", "Jonas", "Lea", "Emil", "Nora", "Theo", "Ida", "Finn", "Zoe", "Oskar", "Lina", "Paul", "Ada", "Milo", "Carla", "Anton", "Romy", "Karl", "Juna", "Levi"]
const LEITERNAME := "Vera"
const FARBEN := [Color("ff8a4c"), Color("4fb3ff"), Color("5fd38a"), Color("ffcf4d"), Color("c58bff"), Color("ff7fa8"), Color("4fd6cf"), Color("b9d14a"), Color("f2ede4")]

var leute: Array[Mitarbeiter] = []       ## Plätze 0 bis 7, ohne den Büroleiter
var leiter: Mitarbeiter
var projekt := {}
var ziel := ""
var ziel_stand := ""                     ## "", "laeuft", "pause", "fertig"
var ziel_seit := 0
var ziel_kosten := 0.0
var ziel_zusatz := 0.0                   ## vom Chef nachträglich freigegeben
var plan: Array = []                     ## {"titel", "wer", "stand"}
var mehr_leute := 0                      ## so viele hat der Chef für dieses Ziel erlaubt
var budget_gefragt := false
var verbrauch := {}                      ## Tag -> {"usd", "tokens"}
var letzter_fehler := ""
var _werke := {}
var _helfer := {}
var _naechste := 1
var _neu := {}
var _takt: Timer
var _wache: Timer
var _runde: Timer
var _schmutzig := false
var _ohne_cloud_bis := 0
var _still_seit := 0                     ## seit wann niemand arbeitet, obwohl das Ziel offen ist
var _still_zahl := 0                     ## wie oft der Büroleiter deshalb schon angestoßen wurde
var still_eile := 1.0                    ## kleiner im Selbsttest


func _ready() -> void:
	_takt = _uhr(0.15, true, _verteilen)
	_wache = _uhr(1.0, false, _geduld)
	_runde = _uhr(60.0, false, _zwischenstand)
	_uhr(2.0, false, _stillstand).start()
	_uhr(8.0, false, func() -> void:
		if _schmutzig:
			sichern(false)).start()
	_laden()
	Ki.schluessel_geaendert.connect(func(a: String) -> void:
		if a == "anthropic":
			_ohne_cloud_bis = 0)


func _uhr(s: float, einmal: bool, tun: Callable) -> Timer:
	var t := Timer.new()
	t.wait_time = s
	t.one_shot = einmal
	t.timeout.connect(tun)
	add_child(t)
	return t


# ------------------------------------------------------------------ Nachschlagen
func alle() -> Array[Mitarbeiter]:
	var l := leute.duplicate()
	if leiter:
		l.append(leiter)
	return l


func finden(id: String) -> Mitarbeiter:
	for m in alle():
		if m.id == id:
			return m
	return null


func nach_name(n: String) -> Mitarbeiter:
	n = n.strip_edges().to_lower()
	for m in alle():
		if n and (m.name.to_lower() == n or m.id == n):
			return m
	return null


func auf_platz(platz: int) -> Mitarbeiter:
	for m in alle():
		if m.platz == platz:
			return m
	return null


func im_raum(raum: String) -> Array[Mitarbeiter]:
	return alle().filter(func(m: Mitarbeiter) -> bool: return m.raum() == raum)


func fragende() -> Array[Mitarbeiter]:
	return alle().filter(func(m: Mitarbeiter) -> bool: return not m.frage.is_empty())


func rollentext(rolle: String) -> String:
	for r: Dictionary in ROLLEN + ROLLEN_FILM + ROLLEN_MODELL + ROLLEN_OFFICE:
		if r.name == rolle:
			return r.text
	return ""


## Projektart für Arbeitsplatz, Rollen und Werkzeuge.
func art() -> String:
	return Projekt.art(projekt)


## Bei Filmen und 3D-Modellen sitzt das Team im Animationsstudio auf Etage 44
func im_studio() -> bool:
	return art() in ["film", "modell"]


func rollen() -> Array:
	return {"office": ROLLEN_OFFICE, "film": ROLLEN_FILM, "modell": ROLLEN_MODELL}.get(art(), ROLLEN)


## Ziele kommen auch gesprochen oder über ChefAI: Klingt das nach einem Film oder nach 3D-Modellen?
static func art_raten(text: String) -> String:
	var t := text.to_lower()
	if RegEx.create_from_string("\\b(frame[ -]?office|chef[ -]?os|die eigene app|unsere eigene app)\\b").search(t):
		return "office"
	var stelle := func(muster: String) -> int:
		var m := RegEx.create_from_string(muster).search(t)
		return m.get_start() if m else 1 << 30
	var f: int = stelle.call("animationsfilm|trickfilm|kurzfilm|zeichentrick|stop[- ]?motion|musikvideo|erklärvideo|animatic|\\bcartoon|\\bfilm\\b|\\bvideoclip|\\banimation\\b")
	var s: int = stelle.call("spiel|\\bgame|jump|\\blevel|shooter|puzzle|\\bapp\\b")
	var m: int = stelle.call("3d[- ]?mode|3d[- ]?objekt|3d[- ]?figur|\\bmodelle?\\b.*(blender|glb|3d)|\\bglb\\b")
	if t.contains("ohne animation") or t.contains("keine animation"):
		f = 1 << 30
	var erste := mini(f, mini(s, m))
	return "spiel" if erste == 1 << 30 or erste == s else "film" if erste == f else "modell"


func stand_text() -> String:
	var t := "Projekt: %s%s\nZiel: %s\n" % [projekt.get("name", "keins"), {"office": " (Frame Office weiterentwickeln)", "film": " (Animationsfilm)", "modell": " (nur 3D-Modelle, keine Animation)"}.get(art(), ""), ziel if ziel else "noch keins"]
	if ziel:
		t += "Stand: %s, bezahlt %s von %s (nur Kosten, die der Anbieter meldet)\n" % [{"laeuft": "läuft", "pause": "angehalten", "fertig": "abgeschlossen"}.get(ziel_stand, "offen"), TeamUI.geld(ziel_kosten), TeamUI.geld(budget_ziel())]
	if plan:
		t += "Plan:\n" + "\n".join(plan.map(func(s: Dictionary) -> String: return "- [%s] %s%s" % [s.stand, s.titel, " (%s)" % s.wer if s.wer else ""])) + "\n"
	t += "Leute:\n" + ("\n".join(leute.map(func(m: Mitarbeiter) -> String: return "- " + m.stand_text())) if leute else "- niemand")
	return t


# ------------------------------------------------------------------ Einstellen und entlassen
## daten: rolle, anbieter; optional modell, name, aufgabe, platz, von. Rückgabe null bei Fehler, siehe letzter_fehler.
func einstellen(daten: Dictionary) -> Mitarbeiter:
	var platz := int(daten.get("platz", -1))
	if platz < 0 or platz >= PLAETZE or auf_platz(platz):
		platz = range(PLAETZE).filter(func(i: int) -> bool: return auf_platz(i) == null).front() if leute.size() < PLAETZE else -1
	if platz < 0:
		letzter_fehler = "Alle acht Plätze sind besetzt."
		return null
	var m := _anlegen(daten, platz)
	if m == null:
		return null
	if projekt.is_empty():
		var aufgabe := String(daten.get("aufgabe", ""))
		projekt_neu(aufgabe.left(40) if aufgabe else "Neues Projekt", art_raten(aufgabe))
	leute.append(m)
	leute.sort_custom(func(a: Mitarbeiter, b: Mitarbeiter) -> bool: return a.platz < b.platz)
	_werk_bauen(m)
	eingestellt.emit(m)
	melde(m)
	if String(daten.get("aufgabe", "")).strip_edges():
		auftrag(m.id, String(daten.aufgabe))
	else:
		_angekommen(m)
	return m


func _angekommen(m: Mitarbeiter) -> void:
	await get_tree().create_timer(2.5).timeout
	if m.zustand == "kommt":
		m.zustand = "bereit"
		m.taetigkeit = "Wartet auf eine Aufgabe"
		melde(m)


## Wird kurz vor dem Speichern geprüft. Ein zwischenzeitlich gestarteter Auftrag bleibt unberührt.
func modell_wechseln(m: Mitarbeiter, anbieter: String, modell: String) -> String:
	if finden(m.id) != m:
		return "Diese Person ist nicht mehr im Büro."
	if not Ki.ANBIETER.has(anbieter) or not Ki.bereit(anbieter) or not (Ki.modelle.get(anbieter, []) as Array).any(func(x: Dictionary) -> bool: return x.id == modell):
		return "Dieser Zugang oder dieses Modell ist nicht mehr verfügbar."
	if m.anbieter == anbieter and m.modell == modell:
		return ""
	var alt := werk(m.id)
	if m.zustand not in ["kommt", "bereit", "fehler"] or m.frage or m.warteschlange or alt.laeuft or (alt is WerkSchleife and alt.g.laeuft) or (alt is WerkLeiter and alt.beschaeftigt()) or (_helfer.has(m.id) and _helfer[m.id].laeuft):
		return "Lass die laufende Aufgabe oder das Gespräch zuerst enden."
	# Das Archivieren der alten Cloud-Sitzung kann noch laufen, während die neue schon arbeitet.
	if alt is WerkCloud:
		alt.m = Mitarbeiter.aus_daten(m.als_daten().duplicate(true))
	alt.beenden()
	m.cloud = {}
	m.anbieter = anbieter
	m.modell = modell
	m.programm = Ki.ANBIETER[anbieter].programm
	m.hinweis = ""
	if _helfer.has(m.id):
		_helfer[m.id].g.fortsetzen([])
		_helfer[m.id].g.anbieter = anbieter
	_werk_bauen(m)
	m.notiere("info", "Modell gewechselt auf " + m.programm + " · " + modell)
	melde(m)
	sichern()
	return ""


func leiter_einstellen(anbieter := "", modell := "") -> Mitarbeiter:
	if leiter:
		return leiter
	if anbieter.is_empty():
		anbieter = String(Einst.hole("leiter_anbieter"))
	if anbieter.is_empty():
		anbieter = Ki.verfuegbare().front() if Ki.verfuegbare() else "anthropic"
	if not modell and anbieter == Einst.hole("leiter_anbieter"):
		modell = String(Einst.hole("leiter_modell"))
	var m := _anlegen({"rolle": "Büroleitung", "anbieter": anbieter, "modell": modell, "name": LEITERNAME}, LEITER)
	if m == null:
		return null
	leiter = m
	_werk_bauen(m)
	eingestellt.emit(m)
	_angekommen(m)
	melde(m)
	return m


func _anlegen(d: Dictionary, platz: int) -> Mitarbeiter:
	var a := String(d.get("anbieter", ""))
	if not Ki.ANBIETER.has(a) or not Ki.bereit(a):
		letzter_fehler = "Für %s fehlt der API-Key. Trag ihn in den Einstellungen ein." % (Ki.ANBIETER[a].programm if Ki.ANBIETER.has(a) else "diesen Anbieter")
		return null
	letzter_fehler = ""
	var m := Mitarbeiter.new()
	m.id = "m%d" % _naechste
	_naechste += 1
	m.name = String(d.get("name", "")).strip_edges().left(16)
	if m.name.is_empty() or nach_name(m.name):
		var frei := NAMEN.filter(func(n: String) -> bool: return nach_name(n) == null)
		m.name = frei[(_naechste * 7) % frei.size()]
	m.rolle = String(d.get("rolle", "")).strip_edges().left(48)
	if m.rolle.is_empty():
		m.rolle = "Allgemeines"
	m.anbieter = a
	m.modell = String(d.get("modell", ""))
	if m.modell.is_empty() and Ki.modelle.has(a):
		m.modell = Ki.vorschlag(a)
	m.programm = Ki.ANBIETER[a].programm
	m.platz = platz
	m.farbe = FARBEN[platz]
	m.stimme = Sprache.STIMMEN[platz % Sprache.STIMMEN.size()]
	m.von = String(d.get("von", "chef"))
	m.taetigkeit = "Ist auf dem Weg ins Büro"
	return m


func _werk_bauen(m: Mitarbeiter) -> void:
	var w: Werk
	if m.ist_leiter():
		w = WerkLeiter.new()
	elif m.anbieter == "anthropic" and m.hinweis.is_empty() and Time.get_ticks_msec() >= _ohne_cloud_bis:
		w = WerkCloud.new()
	else:
		w = WerkSchleife.new()
		if m.anbieter != "anthropic":
			m.hinweis = "Hat keine eigene Maschine, kann nur Dateien lesen und schreiben."
		elif m.hinweis.is_empty():
			m.hinweis = OHNE_CLOUD
	w.m = m
	_werke[m.id] = w
	add_child(w)


const OHNE_CLOUD := "Dein Claude-Konto hat keinen Zugang zu Managed Agents. Ich arbeite ohne eigene Maschine und kann nur Dateien lesen und schreiben."


## Kein Zugang zu Managed Agents: gleiche Person, gleicher Auftrag, aber mit der einfachen Arbeitsweise
func ohne_cloud(m: Mitarbeiter) -> void:
	_ohne_cloud_bis = Time.get_ticks_msec() + 3600000
	m.hinweis = OHNE_CLOUD
	m.notiere("fehler", OHNE_CLOUD)
	var alt: Werk = _werke[m.id]
	_werk_bauen(m)
	alt.queue_free()
	if m.prompt:
		_werke[m.id].senden(m.prompt)
	melde(m)


func werk(id: String) -> Werk:
	return _werke.get(id)


func entlassen_(id: String) -> void:
	var m := finden(id)
	if m == null:
		return
	var gefragt := not m.frage.is_empty()
	m.frage = {}
	m.weitere_fragen.clear()
	m.warteschlange.clear()
	_ins_projekt(m)
	leute.erase(m)
	if m == leiter:
		leiter = null
	var w: Werk = _werke.get(id)
	_werke.erase(id)
	if w:
		w.beenden()
	if _helfer.has(id):
		_helfer[id].queue_free()
		_helfer.erase(id)
	m.zustand = "bereit"
	m.taetigkeit = "Geht nach Hause"
	if gefragt:
		frage_beantwortet.emit(m)
	entlassen.emit(m)
	sichern(false)


## Wer im Projekt gearbeitet hat, bleibt im Archiv stehen
func _ins_projekt(m: Mitarbeiter) -> void:
	var p := projekt_von(m)
	if p.is_empty():
		return
	var l: Array = p.get("leute", []).filter(func(x: Dictionary) -> bool: return x.get("id") != m.id)
	l.append({"id": m.id, "name": m.name, "rolle": m.rolle, "programm": m.programm, "modell": m.modell, "farbe": m.farbe.to_html(false), "tokens": m.tokens_ein + m.tokens_aus, "kosten": m.kosten, "preis_bekannt": m.preis_bekannt,
		"aufgaben": m.erledigt.map(func(e: Dictionary) -> String: return e.text), "ergebnis": m.ergebnis.left(3000)})
	p["leute"] = l
	Projekt.sichern(p)


# ------------------------------------------------------------------ Aufträge
## Gibt eine Aufgabe. Arbeitet die Person noch, kommt sie in die Schlange (Rückgabe false).
func auftrag(id: String, text: String) -> bool:
	var m := finden(id)
	text = text.strip_edges()
	if m == null or text.is_empty():
		return false
	if m.ist_leiter():
		_werke[id].wecken("Der Chef sagt: " + text)
		return true
	if m.beschaeftigt() or m.zustand == "pause":
		anweisen(id, text)
		return false
	if m.projekt != projekt.get("id", ""):          # anderes Projekt: neue Maschine, neues Gespräch
		if m.projekt:
			_werke[id].vergessen()
		m.projekt = projekt.get("id", "")
	m.aufgabe = text
	m.schritte = 0
	m.fortschritt = -1.0
	m.ergebnis = ""
	m.cloud["auftrag_ab"] = m.kosten
	m.cloud["zusatz"] = 0.0
	m.seit = int(Time.get_unix_time_from_system())
	auftrag_begonnen.emit(m)
	_still_zahl = 0
	_los(m, _auftragstext(m, text))
	sichern(false)
	return true


## Nachricht für später: stört die laufende Arbeit nicht
func anweisen(id: String, text: String) -> void:
	var m := finden(id)
	text = text.strip_edges()
	if m == null or text.is_empty():
		return
	if m.ist_leiter() or not (m.beschaeftigt() or m.zustand == "pause"):
		auftrag(id, text)
		return
	m.warteschlange.append(text)
	m.notiere("info", "Kommt danach dran: " + text)
	melde(m)


func _auftragstext(m: Mitarbeiter, text: String) -> String:
	var t := "Du heißt %s. Projekt: %s." % [m.name, projekt.get("name", "")]
	if art() == "office":
		t += "\n" + Werk.REGEL_OFFICE
	if ziel:
		t += "\nZiel des ganzen Büros (nur zur Einordnung): " + ziel
	if Projekt.mit_github(projekt):
		if Github.haupt_erlaubt(projekt.repo):
			t += "\nArbeite direkt im Git-Zweig %s, mach kleine Commits und hol vor jedem Push den neuesten Stand. Schreib keine Geschichte um (kein force-push)." % Projekt.zweig(projekt)
		else:
			t += "\nArbeite im Git-Zweig %s (leg ihn an, falls er fehlt), mach kleine Commits, hol vor jedem Push den neuesten Stand und schieb nie direkt auf den Hauptzweig. Pull Requests legt der Chef selbst an." % Projekt.zweig(projekt)
		if werk(m.id) is WerkCloud:
			t += "\n" + git_einrichten(m)
	var da := leute.filter(func(x: Mitarbeiter) -> bool: return x != m)
	if da:
		t += "\nKollegen: " + ", ".join(da.map(func(x: Mitarbeiter) -> String: return "%s (%s)" % [x.name, x.rolle]))
	return t + "\n\nDeine Aufgabe:\n" + text


## Damit man später sieht, wer was gemacht hat: Name als Autor und zwei Zeilen am Ende jeder Nachricht
static func git_einrichten(m: Mitarbeiter) -> String:
	var a := Github.autor(m.name)
	var zeilen := ["Agent: " + Github.sauber(m.name), "Agent-Rolle: " + Github.sauber(m.rolle)]
	return "Richte Git vor dem ersten Commit einmal so ein, damit deine Commits deinen Namen tragen:\ncd /workspace/repo && git config user.name \"%s\" && git config user.email \"%s\" && printf '%%s\\n' '#!/bin/sh' 'git interpret-trailers --in-place --if-exists doNothing --trailer \"%s\" --trailer \"%s\" \"$1\"' > .git/hooks/commit-msg && chmod +x .git/hooks/commit-msg" % [a.name, a.email, zeilen[0], zeilen[1]]


func _los(m: Mitarbeiter, prompt: String) -> void:
	if _ziel_voll(m):
		return
	m.prompt = prompt
	m.zustand = "denkt"
	m.pause_grund = ""
	m.live = ""
	m.notiere("auftrag", prompt.get_slice("\n\nDeine Aufgabe:\n", 1) if "\n\nDeine Aufgabe:\n" in prompt else prompt)
	melde(m)
	_werke[m.id].senden(prompt)


func pause(id: String, grund := "chef") -> void:
	var m := finden(id)
	if m == null or m.zustand in ["pause", "bereit", "kommt"]:
		return
	m.zustand = "pause"
	m.pause_grund = grund
	m.taetigkeit = "Angehalten" if grund == "chef" else "Angehalten, das Budget ist erreicht"
	_werke[id].unterbrechen()
	melde(m)


func weiter(id: String) -> void:
	var m := finden(id)
	if m == null or m.zustand not in ["pause", "fehler"]:
		return
	if _ziel_voll(m):
		return
	if m.frage:                    # erst die Antwort, dann geht es von selbst weiter
		m.zustand = "frage"
		melde(m)
		return
	if m.ist_leiter():
		m.zustand = "wartet"
		_werke[id].wecken("Der Chef sagt: Mach weiter.\n\n" + stand_text())
		return
	if m.cloud.get("am_limit", false):   # die Sitzung hängt nur am Budget und läuft nach dem Anheben von selbst weiter
		m.zustand = "denkt"
		m.pause_grund = ""
		melde(m)
		_werke[id].mehr_geld()
		return
	var t := "Mach dort weiter, wo du aufgehört hast."
	if m.warteschlange:
		t += "\n\nDazu vom Chef:\n" + "\n".join(m.warteschlange)
		m.warteschlange.clear()
	elif m.cloud.get("sitzung", "") == "" and m.prompt and m.zustand == "fehler":
		t = m.prompt                # die Arbeit hat nie angefangen
	_los(m, t)


## Bricht die Aufgabe ab
func stopp(id: String) -> void:
	var m := finden(id)
	if m == null or m.zustand in ["bereit", "kommt"]:
		return
	var gefragt := not m.frage.is_empty()
	m.frage = {}
	m.weitere_fragen.clear()
	m.warteschlange.clear()
	m.zustand = "bereit"
	m.taetigkeit = "Aufgabe abgebrochen"
	m.live = ""
	m.notiere("info", "Der Chef hat die Aufgabe abgebrochen.")
	_werke[id].unterbrechen()
	if m.cloud.get("am_limit", false):
		m.cloud.erase("sitzung")
	if gefragt:
		frage_beantwortet.emit(m)
	melde(m)
	if m.von == "leiter":
		_leiter_sagen("Der Chef hat die Aufgabe von %s abgebrochen: %s" % [m.name, m.aufgabe.left(200)])


## Vom Werk: Durchgang zu Ende
func runde_fertig(m: Mitarbeiter, text: String) -> void:
	if finden(m.id) == null or m.zustand == "pause":
		return
	m.live = ""
	if text:
		m.ergebnis = text
	if m.ist_leiter():
		m.zustand = "wartet" if leute.any(func(x: Mitarbeiter) -> bool: return x.beschaeftigt()) else "bereit"
		m.taetigkeit = "Wartet auf das Team" if m.zustand == "wartet" else "Hat gerade nichts zu tun"
		melde(m)
		return
	if m.warteschlange:
		var t := "\n\n".join(m.warteschlange)
		m.warteschlange.clear()
		melde(m)
		_los(m, "Neue Anweisung vom Chef:\n" + t)
		return
	m.zustand = "bereit"
	m.taetigkeit = "Fertig: " + m.aufgabe.left(90)
	m.fortschritt = 1.0
	m.erledigt.append({"text": m.aufgabe, "dauer": m.dauer(), "zeit": int(Time.get_unix_time_from_system())})
	_ins_projekt(m)
	melde(m)
	sichern(false)
	aufgabe_fertig.emit(m)
	if m.von == "leiter" or ziel_stand == "laeuft":
		_leiter_sagen("%s (%s) ist fertig mit: %s\n\nBericht:\n%s" % [m.name, m.rolle, m.aufgabe.left(300), text.left(5000)])


func werk_fehler(m: Mitarbeiter, text: String) -> void:
	if finden(m.id) == null:
		return
	m.zustand = "fehler"
	m.taetigkeit = text.left(240)
	m.live = ""
	m.notiere("fehler", text)
	melde(m)
	if m.ist_leiter():
		mitteilen(m, "Ich komme nicht weiter: " + text)
	elif m.von == "leiter" and leiter:
		_leiter_sagen("%s (%s) kommt nicht weiter. Meldung: %s\nAufgabe war: %s" % [m.name, m.rolle, text, m.aufgabe.left(300)])
	else:
		mitteilen(m, "Ich komme nicht weiter: " + text)


func _leiter_sagen(text: String) -> void:
	if leiter and ziel_stand == "laeuft":
		_werke[leiter.id].wecken(text)


## Das Ziel ist offen, aber niemand arbeitet und niemand wartet auf eine Antwort: Das passiert, wenn der Büroleiter seine
## Antwort beendet, ohne etwas zu verteilen, wenn sein Anbieter gerade nicht antwortet oder nach einem Neustart.
## Dann stößt ihn das Büro an, erst von selbst, nach dem dritten Mal entscheidet der Chef.
func _stillstand() -> void:
	if ziel_stand != "laeuft" or leiter == null or not _werke.has(leiter.id) or Strom.flug:      # im Flugmodus wartet das Büro einfach
		_still_seit = 0
		return
	var w: WerkLeiter = _werke[leiter.id]
	if w.beschaeftigt() or leiter.frage or leiter.zustand in ["pause", "kommt"] or leute.any(func(m: Mitarbeiter) -> bool: return m.beschaeftigt() or m.frage or m.zustand in ["kommt", "pause"]):
		_still_seit = 0
		return
	var jetzt := Time.get_ticks_msec()
	if _still_seit == 0:
		_still_seit = jetzt
		return
	var kaputt := leiter.zustand == "fehler"
	if jetzt - _still_seit < 1000.0 * still_eile * ((30.0 * pow(3, _still_zahl)) if kaputt else 10.0):
		return
	_still_seit = 0
	_still_zahl += 1
	if _still_zahl > 3:
		_still_zahl = 0
		fragen(leiter, "Ich komme mit dem Ziel nicht weiter: %s Wie soll es weitergehen?" % (leiter.taetigkeit.trim_suffix(".") + "." if kaputt else "Gerade arbeitet niemand, und ich weiß keinen nächsten Schritt."), ["Weitermachen", "Ziel abschließen"], "stillstand")
		return
	if kaputt:
		leiter.notiere("info", "Neuer Versuch nach dem Fehler")
		leiter.zustand = "wartet"
		w.wecken("Vorhin ging etwas schief: %s\nDas kann vorbei sein. Mach dort weiter, wo du warst.\n\n%s" % [leiter.taetigkeit, stand_text()])
		return
	leiter.notiere("info", "Niemand arbeitet, das Büro stößt den nächsten Schritt an")
	var fertig := plan and plan.all(func(s: Dictionary) -> bool: return s.stand == "fertig")
	w.wecken("Das Büro steht still: Niemand arbeitet, keine Frage ist offen, das Ziel ist aber noch nicht abgeschlossen. %s\n\n%s" % [
		"Alle Schritte im Plan sind fertig. Prüfe das Ergebnis und ruf ziel_abschliessen auf, oder verteile, was noch fehlt." if fertig else "Tu jetzt genau eines davon mit einem Werkzeug: gib die nächste Aufgabe mit auftrag_geben oder einstellen, frag den Chef mit chef_fragen, oder schließ mit ziel_abschliessen ab.", stand_text()])


func _zwischenstand() -> void:
	if ziel_stand != "laeuft" or leiter == null or _werke[leiter.id].laeuft or leiter.zustand not in ["wartet", "bereit"]:
		return
	if leute.any(func(m: Mitarbeiter) -> bool: return m.beschaeftigt()) and Time.get_unix_time_from_system() - leiter.seit > float(Einst.hole("leiter_takt")) * 60.0:
		_werke[leiter.id].wecken("Zwischenstand. Greif nur ein, wenn etwas schiefläuft.\n\n" + stand_text())


# ------------------------------------------------------------------ Fragen
## art: "agent" (geht an den Agent zurück), "budget_auftrag", "budget_ziel", "tokens"
func fragen(m: Mitarbeiter, text: String, optionen: Array, art := "agent", mehr := {}) -> void:
	var f := {"text": text.strip_edges().left(600), "optionen": optionen, "seit": int(Time.get_unix_time_from_system()), "ab": Time.get_ticks_msec(), "art": art, "gemeldet": false}
	f.merge(mehr)
	if m.frage:
		m.weitere_fragen.append(f)
		return
	m.frage = f
	m.zustand = "frage"
	m.taetigkeit = "Wartet auf deine Antwort"
	m.notiere("frage", f.text)
	_wache.start()
	melde(m)
	frage_gestellt.emit(m)
	if Einst.hole("stimme_agents"):
		Sprache.vorlesen("%s fragt: %s" % [m.name, f.text], m.stimme, m)


func antworten(id: String, text: String) -> void:
	var m := finden(id)
	text = text.strip_edges()
	if m == null or m.frage.is_empty() or text.is_empty():
		return
	var f := m.frage
	m.notiere("antwort", text)
	Sprache.verstummen(m)
	_frage_weg(m)
	var ja := text.to_lower().begins_with("weiter") or text.to_lower().begins_with("ja") or text.begins_with("Budget")
	match String(f.art):
		"budget_auftrag":
			if ja:
				m.cloud["zusatz"] = float(m.cloud.get("zusatz", 0.0)) + float(Einst.hole("budget_auftrag"))
				_werke[id].mehr_geld()
			else:
				m.zustand = "bereit"
				m.taetigkeit = "Aufgabe beendet, das Budget war aufgebraucht"
				m.cloud.erase("sitzung")
				_leiter_sagen("%s hat aufgehört, das Budget für die Aufgabe war aufgebraucht." % m.name)
		"budget_ziel":
			if ja:
				ziel_zusatz += float(Einst.hole("budget_ziel")) * 0.5
				ziel_stand = "laeuft"
				for x in alle():
					if x.zustand == "pause" and x.pause_grund == "budget":
						weiter(x.id)
				if m.zustand == "frage" or m.zustand == "pause":
					m.zustand = "pause"
					weiter(id)
			else:
				ziel_stand = "pause"
				m.zustand = "pause"
				m.taetigkeit = "Angehalten, das Budget ist aufgebraucht"
			ziel_geaendert.emit()
		"stillstand":
			_still_zahl = 0
			m.zustand = "wartet"
			_werke[id].wecken("Der Chef sagt: " + ("Schließ das Ziel jetzt ab. Prüfe kurz, was da ist, und ruf ziel_abschliessen auf." if text == "Ziel abschließen" else "Mach weiter und verteile den nächsten Schritt." if ja else text) + "\n\n" + stand_text())
		"tokens":
			if ja:
				m.zustand = "pause"
				weiter(id)
			else:
				m.zustand = "bereit"
				m.taetigkeit = "Aufgabe beendet"
		_:
			m.zustand = "denkt"
			m.taetigkeit = "Liest deine Antwort"
			var fehler: String = await _werke[id].antwort(text, f)
			if fehler:
				werk_fehler(m, "Deine Antwort kam nicht an. " + fehler)
	melde(m)
	if m.weitere_fragen and m.frage.is_empty():
		var n: Dictionary = m.weitere_fragen.pop_front()
		fragen(m, n.text, n.optionen, n.art, n)


func _frage_weg(m: Mitarbeiter) -> void:
	m.frage = {}
	if fragende().is_empty():
		_wache.stop()
	frage_beantwortet.emit(m)


## Die Frage hat sich erledigt, ohne dass der Chef geantwortet hat
func frage_zurueck(m: Mitarbeiter) -> void:
	_frage_weg(m)
	if m.zustand == "frage":
		m.zustand = "denkt"
	melde(m)


## "Später": Die Geduld beginnt von vorn
func verschieben(id: String) -> void:
	var m := finden(id)
	if m and m.frage:
		m.frage["ab"] = Time.get_ticks_msec()
		m.frage["gemeldet"] = false
		frage_verschoben.emit(m)


func _geduld() -> void:
	for m in fragende():
		if not m.frage.get("gemeldet", false) and Time.get_ticks_msec() - int(m.frage.get("ab", 0)) > float(Einst.hole("frage_geduld")) * 1000.0:
			m.frage["gemeldet"] = true
			kommt_ins_buero.emit(m)
			frage_gestellt.emit(m)         # vorgelesen wird sie, wenn die Figur im Büro ankommt


func mitteilen(m: Mitarbeiter, text: String) -> void:
	text = text.strip_edges().left(400)
	if text.is_empty():
		return
	m.notiere("text", text)
	mitteilung.emit(m, text)
	if Einst.hole("stimme_agents"):
		Sprache.vorlesen(text, m.stimme, m)


# ------------------------------------------------------------------ Mit jemandem reden
## Stört die Arbeit nicht: Ein Assistent antwortet und gibt Anweisungen weiter.
func ansprechen(id: String, text: String, laut := false) -> Assistent:
	var m := finden(id)
	if m == null:
		return null
	var h := assistent(id)
	h.fragen(text, laut)
	return h


func assistent(id: String) -> Assistent:
	if not _helfer.has(id):
		var h := Assistent.new()
		h.m = finden(id)
		_helfer[id] = h
		add_child(h)
	return _helfer[id]


# ------------------------------------------------------------------ Ziel und Projekt
## art_: "spiel", "film", "modell" oder "office"; leer: Ein laufendes Projekt bleibt, was es ist, bei einem neuen entscheidet der Text
func ziel_setzen(text: String, art_ := "") -> bool:
	text = text.strip_edges()
	if text.is_empty():
		return false
	if leiter == null and leiter_einstellen() == null:
		return false
	var neu := ziel_stand in ["", "fertig"] or ziel.is_empty()
	if not art_ and neu and art_raten(text) == "office":
		art_ = "office"
	if projekt.is_empty() or projekt.get("stand") == "fertig":
		projekt_neu(text.get_slice("\n", 0).left(44), art_ if art_ else art_raten(text))
	elif art_ and art_ != art():
		if projekt.get("ziel", ""):                 # etwas ganz anderes: Das alte Projekt bleibt, wie es ist
			projekt_neu(text.get_slice("\n", 0).left(44), art_)
			neu = true
		else:
			projekt["art"] = art_
			projekt_geaendert.emit()
	if neu:
		ziel_kosten = 0.0
		ziel_zusatz = 0.0
		mehr_leute = 0
		budget_gefragt = false
		plan = []
		_still_zahl = 0
		ziel_seit = int(Time.get_unix_time_from_system())
	ziel = text
	ziel_stand = "laeuft"
	projekt["ziel"] = text
	Projekt.sichern(projekt)
	leiter.aufgabe = text
	_werke[leiter.id].wecken("%s\n%s\n\nIm Büro sind gerade: %s" % ["Neues Ziel vom Chef:" if neu else "Der Chef hat das Ziel geändert. Neu lautet es:", text,
		"\n".join(leute.map(func(m: Mitarbeiter) -> String: return m.stand_text())) if leute else "niemand"])
	_runde.start()
	sichern(false)
	ziel_geaendert.emit()
	return true


func ziel_pause(an: bool) -> void:
	if ziel.is_empty() or ziel_stand == "fertig":
		return
	ziel_stand = "pause" if an else "laeuft"
	for m in alle():
		if an:
			pause(m.id)
		elif m.zustand == "pause":
			weiter(m.id)
	ziel_geaendert.emit()


func ziel_abschliessen(zusammenfassung := "") -> void:
	if ziel.is_empty():
		return
	ziel_stand = "fertig"
	_runde.stop()
	for s: Dictionary in plan:
		s["stand"] = "fertig"
	for m in leute.duplicate():
		if m.von == "leiter":
			entlassen_(m.id)
		else:
			_ins_projekt(m)
	projekt["stand"] = "fertig"
	projekt["ende"] = int(Time.get_unix_time_from_system())
	projekt["zusammenfassung"] = zusammenfassung
	projekt["plan"] = plan
	Projekt.sichern(projekt)
	_schmutzig = true
	ziel_geaendert.emit()
	projekt_geaendert.emit()


func ziel_fortschritt() -> float:
	if plan.is_empty():
		return 1.0 if ziel_stand == "fertig" else 0.0
	var s := 0.0
	for p: Dictionary in plan:
		s += 1.0 if p.stand == "fertig" else 0.4 if p.stand == "laeuft" else 0.0
	return s / plan.size()


func plan_setzen(schritte: Array, projektname := "") -> String:
	plan = []
	for s: Variant in schritte:
		if s is Dictionary and String(s.get("titel", "")).strip_edges() and plan.size() < 20:
			var st := String(s.get("stand", "offen")).replace("läuft", "laeuft")
			plan.append({"titel": String(s.titel).strip_edges().left(140), "wer": String(s.get("wer", "")).left(40), "stand": st if st in ["offen", "laeuft", "fertig"] else "offen"})
	if projektname.strip_edges() and projekt:
		projekt["name"] = projektname.strip_edges().left(40)
		projekt_geaendert.emit()
	if projekt:
		projekt["plan"] = plan
		Projekt.sichern(projekt)
	_schmutzig = true
	ziel_geaendert.emit()
	return "Der Plan mit %d Schritten hängt an der Wand." % plan.size()


func projekt_neu(name_: String, art_ := "spiel") -> void:
	for m in leute:
		_ins_projekt(m)
	projekt = Projekt.neu(name_ if name_.strip_edges() else "Neues Projekt", "", art_)
	_schmutzig = true
	projekt_geaendert.emit()


## Altes Projekt wieder aufnehmen
func projekt_waehlen(id: String) -> void:
	var p := Projekt.finden(id)
	if p.is_empty():
		return
	if p.id == projekt.get("id", ""):
		if projekt.get("stand") == "fertig":            # weiter am selben Projekt, sonst würde aus dem nächsten Ziel ein neues
			projekt["stand"] = "laufend"
			Projekt.sichern(projekt)
			projekt_geaendert.emit()
		return
	for m in leute:
		_ins_projekt(m)
	projekt = p
	projekt["stand"] = "laufend"
	plan = p.get("plan", [])
	ziel = String(p.get("ziel", ""))
	ziel_stand = ""
	Projekt.sichern(projekt)
	_schmutzig = true
	projekt_geaendert.emit()
	ziel_geaendert.emit()


func projekt_repo(repo: String) -> bool:
	var r := Projekt.repo_name(repo)
	if repo.strip_edges() and r.is_empty():
		return false
	if projekt.is_empty():
		projekt_neu("Neues Projekt")
	projekt["repo"] = r
	if r.to_lower().ends_with("/frame-office") and art() == "spiel" and not ziel:
		projekt["art"] = "office"
	Projekt.sichern(projekt)
	projekt_geaendert.emit()
	return true


## Ein Film des Projekts kommt ins Kino. stand: "zwischen" oder "fertig". Rückgabe: Fehler oder "".
func film_vorlegen(rel: String, titel: String, stand: String) -> String:
	var v := Projekt.sicher(Projekt.ordner(projekt, "dateien"), rel) if projekt else ""
	if v.is_empty() or not FileAccess.file_exists(v) or not Film.ist_film(v):
		return "Diese Filmdatei gibt es im Projekt nicht."
	var l: Dictionary = projekt.get("filme", {})
	l[rel] = {"titel": titel.strip_edges().left(60) if titel.strip_edges() else String(projekt.name), "stand": "fertig" if stand == "fertig" else "zwischen", "zeit": int(Time.get_unix_time_from_system())}
	projekt["filme"] = l
	Projekt.sichern(projekt)
	film_vorgelegt.emit(String(projekt.id), rel)
	return ""


## Ein 3D-Modell des Projekts ist zum Ansehen bereit. Rückgabe: Fehler oder "".
func modell_vorlegen(rel: String, titel: String, stand: String) -> String:
	var v := Projekt.sicher(Projekt.ordner(projekt, "dateien"), rel) if projekt else ""
	if v.is_empty() or not FileAccess.file_exists(v) or not Modell.ist_modell(v):
		return "Diese GLB-Datei gibt es im Projekt nicht."
	var l: Dictionary = projekt.get("modelle", {})
	l[rel] = {"titel": titel.strip_edges().left(60) if titel.strip_edges() else rel.get_file().get_basename().capitalize(), "stand": "fertig" if stand == "fertig" else "zwischen", "zeit": int(Time.get_unix_time_from_system())}
	projekt["modelle"] = l
	Projekt.sichern(projekt)
	modell_vorgelegt.emit(String(projekt.id), rel)
	return ""


## Dasselbe Projekt geht anders weiter: Aus den Modellen wird zum Beispiel ein Film. Alle Dateien bleiben.
func projekt_art(art_: String) -> void:
	if projekt and art_ in ["spiel", "film", "modell", "office"] and art() != art_:
		projekt["art"] = art_
		Projekt.sichern(projekt)
		_schmutzig = true
		projekt_geaendert.emit()


## Wer noch an einem älteren Projekt sitzt, legt seine Ergebnisse auch dort ab
func projekt_von(m: Mitarbeiter) -> Dictionary:
	if m.projekt.is_empty() or m.projekt == projekt.get("id", ""):
		return projekt
	var p := Projekt.finden(m.projekt)
	return p if p else projekt


# ------------------------------------------------------------------ Dateien und Bilder aus der Cloud
func datei(m: Mitarbeiter, name_: String, inhalt: PackedByteArray) -> void:
	name_ = name_.get_file()
	var r := Projekt.schreiben(projekt_von(m), m.name + "/" + name_, inhalt)
	m.notiere("fehler" if r.begins_with("Fehler") else "info", r if r.begins_with("Fehler") else "Abgelegt: " + name_)
	if not r.begins_with("Fehler"):
		datei_neu.emit(m, name_)
	if Projekt.bildart(inhalt):
		bild(m, inhalt, name_)
	elif name_.get_extension().to_lower() == "svg":
		bild_da(m, Projekt.svg_bild(projekt_von(m), inhalt.get_string_from_utf8(), name_))
	melde(m)


func bild(m: Mitarbeiter, inhalt: PackedByteArray, name_: String) -> void:
	bild_da(m, Projekt.bild_sichern(projekt_von(m), inhalt, name_))


func bild_da(m: Mitarbeiter, pfad: String) -> void:
	if pfad.is_empty() or pfad in m.bilder:
		return
	m.bilder.append(pfad)
	if m.bilder.size() > 40:
		m.bilder = m.bilder.slice(-40)
	bild_neu.emit(m, pfad)
	melde(m)


# ------------------------------------------------------------------ Kosten
static func heute() -> String:
	return Time.get_date_string_from_system()


func verbuchen(m: Mitarbeiter, ein: int, aus: int, usd: float, bekannt: bool) -> void:
	m.tokens_ein = maxi(0, m.tokens_ein + ein)
	m.tokens_aus = maxi(0, m.tokens_aus + aus)
	m.kosten += usd
	m.preis_bekannt = m.preis_bekannt or bekannt
	if ein == 0 and aus == 0 and is_zero_approx(usd):
		return
	var h: Dictionary = verbrauch.get(heute(), {"usd": 0.0, "tokens": 0})
	h.usd = float(h.usd) + usd
	h.tokens = maxi(0, int(h.tokens) + ein + aus)
	verbrauch[heute()] = h
	verbucht.emit(m, ein + aus, usd)
	if projekt:
		projekt["kosten"] = float(projekt.get("kosten", 0.0)) + usd
		projekt["tokens"] = maxi(0, int(projekt.get("tokens", 0)) + ein + aus)
	if ziel_stand == "laeuft":
		ziel_kosten += usd
		if ziel_kosten >= budget_ziel():
			_ziel_budget_voll()


func budget_ziel() -> float:
	return float(Einst.hole("budget_ziel")) + ziel_zusatz


func erlaubte_leute() -> int:
	return maxi(int(Einst.hole("leiter_ohne_frage")), mehr_leute)


## So viel darf diese Person jetzt noch ausgeben
func spielraum(m: Mitarbeiter) -> float:
	var s := float(Einst.hole("budget_auftrag")) + float(m.cloud.get("zusatz", 0.0)) - (m.kosten - float(m.cloud.get("auftrag_ab", 0.0)))
	if ziel_stand == "laeuft":
		s = minf(s, budget_ziel() - ziel_kosten)
	return maxf(s, 0.01)


func budget_erreicht(m: Mitarbeiter) -> void:
	if ziel_stand == "laeuft" and ziel_kosten >= budget_ziel() * 0.97:
		_ziel_budget_voll()
		return
	fragen(m, "Ich habe das Budget für diesen Auftrag aufgebraucht (%s). Soll ich weitermachen?" % TeamUI.geld(m.kosten - float(m.cloud.get("auftrag_ab", 0.0))), ["Weiter, noch %s" % TeamUI.geld(Einst.hole("budget_auftrag")), "Hier aufhören"], "budget_auftrag")


func _ziel_voll(m: Mitarbeiter) -> bool:
	if ziel_stand == "laeuft" and ziel_kosten >= budget_ziel():
		_ziel_budget_voll()
		if m.zustand != "frage":
			m.zustand = "pause"
			m.pause_grund = "budget"
			m.taetigkeit = "Angehalten, das Budget ist erreicht"
			melde(m)
		return true
	return false


func _ziel_budget_voll() -> void:
	var wer: Mitarbeiter = leiter if leiter else leute[0] if leute else null
	var schon := func(f: Dictionary) -> bool: return f.get("art", "") == "budget_ziel"
	if wer == null or alle().any(func(x: Mitarbeiter) -> bool: return schon.call(x.frage) or x.weitere_fragen.any(schon)):
		return
	for x in alle():
		if x.beschaeftigt():
			if x.frage:
				continue
			pause(x.id, "budget")
	fragen(wer, "Das Budget für dieses Ziel ist aufgebraucht: %s. Alle machen Pause. Wie geht es weiter?" % TeamUI.geld(ziel_kosten), ["Budget um %s erhöhen" % TeamUI.geld(float(Einst.hole("budget_ziel")) * 0.5), "Pause lassen"], "budget_ziel")


# ------------------------------------------------------------------ Melden und Sichern
## Sammelt Änderungen, damit schnelle Folgen die Schirme nur ein paarmal je Sekunde neu zeichnen
func melde(m: Mitarbeiter) -> void:
	_neu[m.id] = m
	_schmutzig = true
	if _takt.is_stopped():
		_takt.start()


func _verteilen() -> void:
	var l := _neu.values()
	_neu.clear()
	for m: Mitarbeiter in l:
		geaendert.emit(m)


## sofort: erst fertig, wenn es auf der Platte ist (beim Beenden)
func sichern(sofort := true) -> void:
	_schmutzig = false
	var d := {"fassung": 1, "naechste": _naechste, "leute": leute.map(func(m: Mitarbeiter) -> Dictionary: return m.als_daten()), "leiter": leiter.als_daten() if leiter else null,
		"projekt": projekt.get("id", ""), "ziel": ziel, "ziel_stand": ziel_stand, "ziel_seit": ziel_seit, "ziel_kosten": ziel_kosten, "ziel_zusatz": ziel_zusatz, "plan": plan, "mehr_leute": mehr_leute,
		"budget_gefragt": budget_gefragt, "verbrauch": verbrauch, "kennungen": Cloud.kennungen}
	if sofort:
		Ablage.abschliessen()
		Ablage.jetzt(DATEI, d)
	else:
		Ablage.schreiben(DATEI, d)
	if projekt:
		Projekt.sichern(projekt)


func _laden() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATEI)) if FileAccess.file_exists(DATEI) else null
	if not d is Dictionary:
		return
	_naechste = int(d.get("naechste", 1))
	projekt = Projekt.finden(String(d.get("projekt", "")))
	ziel = String(d.get("ziel", ""))
	ziel_stand = String(d.get("ziel_stand", ""))
	ziel_seit = int(d.get("ziel_seit", 0))
	ziel_kosten = float(d.get("ziel_kosten", 0))
	ziel_zusatz = float(d.get("ziel_zusatz", 0))
	mehr_leute = int(d.get("mehr_leute", 0))
	budget_gefragt = bool(d.get("budget_gefragt", false))
	plan = d.get("plan", [])
	verbrauch = d.get("verbrauch", {})
	var tage := verbrauch.keys()
	tage.sort()
	for t: String in tage.slice(0, maxi(0, tage.size() - 40)):
		verbrauch.erase(t)
	Cloud.kennungen = d.get("kennungen", {})
	for x: Dictionary in d.get("leute", []):
		leute.append(Mitarbeiter.aus_daten(x))
	if d.get("leiter") is Dictionary:
		leiter = Mitarbeiter.aus_daten(d.leiter)
	for m in alle():
		_werk_bauen(m)
		_aufnehmen(m)
	if fragende():
		_wache.start()
	if ziel_stand == "laeuft":
		_runde.start()


## Nach dem Start: Wer in der Cloud weitergearbeitet hat, wird wieder abgehört. Alle anderen warten auf „Weiter“.
func _aufnehmen(m: Mitarbeiter) -> void:
	if m.zustand == "kommt":
		m.zustand = "bereit"
	if m.frage:
		m.frage["ab"] = Time.get_ticks_msec()
		m.frage["gemeldet"] = false
	var w: Werk = _werke[m.id]
	if w is WerkCloud and String(m.cloud.get("sitzung", "")):
		if m.zustand in ["denkt", "arbeitet"] or (m.frage and m.frage.art == "agent"):
			w.fortsetzen.call_deferred()
	elif w is WerkLeiter:
		w.fortsetzen.call_deferred()
	elif m.zustand in ["denkt", "arbeitet"]:
		m.zustand = "pause"
		m.pause_grund = "neustart"
		m.taetigkeit = "Unterbrochen, als Frame Office zu war. Tippe auf Weiter."


func _exit_tree() -> void:
	sichern()
	KiAnfrage.alle_beenden()


# ------------------------------------------------------------------ Werkzeuge für Claude im Chefbüro
func chef_werkzeuge() -> Array[Dictionary]:
	return [
		Werk.werkzeug("team_stand", "Zeigt, woran die KI-Leute im Büro arbeiten: Ziel, Plan, Personen, offene Fragen, Kosten.", {}, []),
		Werk.werkzeug("ziel_an_buero", "Gibt dem Büroleiter ein Ziel. Er plant, stellt Leute ein und verteilt die Arbeit. Kostet Geld, der Nutzer muss es erlauben.", {"ziel": Werk.feld("Das Ziel, vollständig und verständlich"), "art": {"type": "string", "enum": ["spiel", "film", "modell", "office"], "description": "office: Frame Office selbst, seine 3D-Ausstattung oder Chef-OS weiterentwickeln. film: Es soll eine Animation, ein Trickfilm oder Video entstehen. modell: nur 3D-Modelle zum Ansehen, noch keine Animation. Sonst spiel."}}, ["ziel"]),
		Werk.werkzeug("auftrag_an_agent", "Gibt einer eingestellten Person eine Aufgabe. Arbeitet sie noch, kommt der Text in ihre Warteschlange. Kostet Geld, der Nutzer muss es erlauben.", {"name": Werk.feld("Name der Person"), "aufgabe": Werk.feld("Vollständige Aufgabe")}, ["name", "aufgabe"]),
	]


## erlaubt: (titel, inhalt) -> bool
func chef_werkzeug(n: String, a: Dictionary, erlaubt: Callable) -> String:
	match n:
		"team_stand":
			return stand_text() + ("\nBüroleitung: " + leiter.stand_text() if leiter else "")
		"ziel_an_buero":
			var z := String(a.get("ziel", ""))
			if not await erlaubt.call("Dem Büro ein Ziel geben (Budget %s)" % TeamUI.geld(budget_ziel()), z):
				return "Der Nutzer hat das abgelehnt."
			return "Der Büroleiter hat das Ziel und fängt an." if ziel_setzen(z, String(a.get("art", "")) if a.get("art") in ["spiel", "film", "modell", "office"] else "") else "Fehler: " + letzter_fehler
		"auftrag_an_agent":
			var m := nach_name(String(a.get("name", "")))
			if m == null:
				return "Fehler: Diese Person gibt es nicht. Da sind: " + (", ".join(alle().map(func(x: Mitarbeiter) -> String: return x.name)) if alle() else "niemand")
			if not await erlaubt.call("%s eine Aufgabe geben" % m.name, String(a.get("aufgabe", ""))):
				return "Der Nutzer hat das abgelehnt."
			return "%s fängt an." % m.name if auftrag(m.id, String(a.get("aufgabe", ""))) else "%s arbeitet noch. Die Aufgabe kommt danach dran." % m.name
	return "Fehler: unbekanntes Werkzeug."
