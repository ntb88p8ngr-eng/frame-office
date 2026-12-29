class_name WerkSchleife
extends Werk
## Agents der anderen Anbieter: Das Modell läuft beim Anbieter, die App führt nur Datei- und Büro-Werkzeuge aus.
## Es gibt bewusst keine Shell. Kein Agent startet etwas auf der Brille: Spiele laufen nur, wenn der Chef sie im Testraum startet, und dort abgeschottet.

const ORDNER := "user://team"
const SYSTEM := """Du arbeitest als Fachkraft für %s in einem kleinen Spielestudio. Dein Chef sitzt in einem VR-Büro und sieht deine Arbeit auf Bildschirmen an der Wand.
%s

Du hast keine eigene Maschine und kannst nichts ausführen. Du liest und schreibst Dateien im gemeinsamen Projekt (%s). Prüfe Code deshalb besonders gründlich durch Lesen und sag dazu, dass er noch nicht gelaufen ist.
Zeichnungen und Entwürfe kannst du als SVG-Datei schreiben, die App zeigt sie dem Chef als Bild auf der Tafel.""" + Werk.REGELN

var g: KiGespraech
var _halt := false
var _stand := [0, 0]
var _zuletzt := ""
var _ohne_suche := false


func _ready() -> void:
	g = KiGespraech.new()
	g.anbieter = m.anbieter
	g.modell = m.modell
	g.ausfuehren = _ausfuehren
	g.werkzeuge.assign(_werkzeugliste())
	g.max_runden = 60
	add_child(g)
	g.denkt.connect(func() -> void: _zustand("denkt"))
	g.text_stueck.connect(func(t: String) -> void:
		m.live = (m.live + t).right(3000)
		Team.melde(m))
	g.werkzeug.connect(_schritt)
	g.fertig.connect(_fertig)
	g.fehler.connect(_fehler)
	_laden()


func _werkzeugliste() -> Array[Dictionary]:
	var l := gemeinsame()
	l.append_array([
		werkzeug("dateien_auflisten", "Listet alle Dateien des gemeinsamen Projekts mit ihrer Größe.", {}, []),
		werkzeug("datei_lesen", "Liest eine Textdatei des Projekts.", {"pfad": feld("Pfad im Projekt, z. B. skripte/spieler.gd")}, ["pfad"]),
		werkzeug("datei_schreiben", "Schreibt eine Textdatei ins Projekt oder ersetzt sie. Gib immer den vollständigen Inhalt an. Lies eine vorhandene Datei vorher, damit nichts verloren geht.", {"pfad": feld("Pfad im Projekt"), "inhalt": feld("Vollständiger Inhalt")}, ["pfad", "inhalt"]),
	])
	return l


func _system() -> String:
	return fuer_art(SYSTEM, Projekt.art(Team.projekt_von(m))) % [m.rolle, Team.rollentext(m.rolle), "GitHub-Repo, eigener Arbeitszweig" if Projekt.mit_github(Team.projekt_von(m)) else "Projektordner"]


func _datei() -> String:
	return ORDNER.path_join(m.id + ".json")


func _laden() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(_datei())) if FileAccess.file_exists(_datei()) else null
	if d is Array:
		g.fortsetzen(d)


func _merken() -> void:
	Ablage.schreiben(_datei(), g.verlauf)


func _zustand(z: String) -> void:
	_zaehlen()
	if m.zustand != "frage" and laeuft:
		m.zustand = z
		if z == "denkt":
			m.live = ""
	Team.melde(m)


func _zaehlen() -> void:
	Team.verbuchen(m, g.tokens_ein - _stand[0], g.tokens_aus - _stand[1], 0.0, false)
	_stand = [g.tokens_ein, g.tokens_aus]


# ------------------------------------------------------------------ Aufträge
func senden(text: String) -> void:
	laeuft = true
	_halt = false
	_zustand("denkt")
	while g.laeuft:                     # ein angehaltener Durchgang räumt noch auf
		await get_tree().process_frame
	if m.modell.is_empty():
		if not Ki.modelle.has(m.anbieter):
			var f: String = await Ki.modelle_laden(m.anbieter)
			if f:
				laeuft = false
				Team.werk_fehler(m, f)
				return
		m.modell = Ki.vorschlag(m.anbieter)
	if _halt:
		return
	g.modell = m.modell
	g.system = _system()
	g.max_tokens_auftrag = int(Einst.hole("tokens_auftrag"))
	g.cloud = _suche()
	_zuletzt = text
	g.senden(text)


## Suche im Netz läuft beim Anbieter. Nur wo der Name des Werkzeugs feststeht.
func _suche() -> Array:
	if _ohne_suche:
		return []
	match m.anbieter:
		"anthropic": return [{"type": "web_search_20250305", "name": "web_search", "max_uses": 5}]
		"openai": return [{"type": "web_search"}]
	return []


func unterbrechen() -> void:
	_halt = true
	laeuft = false
	m.live = ""
	g.abbrechen()
	antwort_da.emit("")


func antwort(text: String, frage: Dictionary) -> String:
	if g.laeuft and laeuft:
		antwort_da.emit(text)
	else:
		senden("Antwort des Chefs auf deine Frage „%s“: %s" % [frage.get("text", ""), text])
	return ""


func vergessen() -> void:
	g.verlauf = []


func beenden() -> void:
	unterbrechen()
	while g.laeuft:
		await get_tree().process_frame
	Ablage.abschliessen()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_datei()))
	queue_free()


func _fertig(t: String) -> void:
	_zaehlen()
	_merken()
	laeuft = false
	if t:
		m.notiere("text", t)
	Team.runde_fertig(m, t)


func _fehler(t: String) -> void:
	_zaehlen()
	_merken()
	if _halt:
		return
	if g.cloud and not _ohne_suche and "search" in t.to_lower():
		_ohne_suche = true              # die Suche ist bei diesem Konto oder Modell nicht frei: ohne sie weiter
		senden(_zuletzt)
		return
	laeuft = false
	if t.begins_with("Pause"):
		Team.fragen(m, "Ich habe für diesen Auftrag schon viel verbraucht (%s Tokens insgesamt). Soll ich weitermachen?" % TeamUI.zahl(m.tokens_ein + m.tokens_aus), ["Weitermachen", "Hier aufhören"], "tokens")
	else:
		Team.werk_fehler(m, t)


func _schritt(n: String, a: Dictionary) -> void:
	_zaehlen()
	m.schritte += 1
	var p := String(a.get("pfad", "")).get_file()
	var t: String = {"dateien_auflisten": "Sieht sich das Projekt an", "datei_lesen": "Liest " + p, "datei_schreiben": "Schreibt " + p, "cloud:web_search": "Sucht im Netz: " + String(a.get("query", ""))}.get(n, "")
	if m.live.strip_edges():
		m.notiere("text", m.live)
		m.live = ""
	if t:
		m.taetigkeit = t.left(110)
		m.notiere("schritt", t)
	if laeuft and m.zustand != "frage":
		m.zustand = "arbeitet"
	Team.melde(m)


## Führt ein Werkzeug aus. Alles bleibt im Projekt, nichts davon startet ein Programm.
func _ausfuehren(n: String, a: Dictionary) -> Variant:
	var p := Team.projekt_von(m)
	var pfad := String(a.get("pfad", ""))
	match n:
		"chef_fragen":
			Team.fragen(m, String(a.get("frage", "")), optionen(a), "agent")
			return await antwort_da
		"stand_melden":
			melde_stand(a)
			return "Ist angezeigt."
		"dateien_auflisten":
			if Projekt.mit_github(p):
				return await Projekt.gh_liste(p)
			var l := Projekt.dateien(p).map(func(f: Dictionary) -> String: return "%s (%d Bytes)" % [f.rel, f.gross])
			return "\n".join(l) if l else "Das Projekt hat noch keine Dateien."
		"datei_lesen":
			return await Projekt.gh_lesen(p, pfad) if Projekt.mit_github(p) else Projekt.lesen(p, pfad)
		"datei_schreiben":
			var t := String(a.get("inhalt", ""))
			if t.length() > Projekt.MAX_TEXT:
				return "Fehler: Die Datei ist zu groß. Teile sie auf."
			var r := Projekt.schreiben(p, pfad, t.to_utf8_buffer())
			if r.begins_with("Fehler"):
				return r
			if pfad.get_extension().to_lower() == "svg":
				Team.bild_da(m, Projekt.svg_bild(p, t, pfad.get_file()))
			return await Projekt.gh_schreiben(p, pfad, t.to_utf8_buffer(), m.name, m.rolle) if Projekt.mit_github(p) else r
	return "Fehler: Dieses Werkzeug gibt es nicht."
