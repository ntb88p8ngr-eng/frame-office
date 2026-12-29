class_name Mitarbeiter
extends RefCounted
## Ein KI-Agent im Büro: wer er ist, was er gerade tut, was er gekostet hat.

const ZUSTAENDE := {"kommt": "Kommt gerade", "bereit": "Bereit", "denkt": "Denkt nach", "arbeitet": "Arbeitet", "wartet": "Wartet", "frage": "Hat eine Frage", "pause": "Pause", "fehler": "Fehler"}
const PROTOKOLL := 160
const TEAMRAEUME: PackedStringArray = ["team_west", "team_ost", "atelier"]
const RAEUME := {"team_west": "Team West", "team_ost": "Team Ost", "leiter": "Büroleitung", "atelier": "Animationsstudio"}

var id := ""
var name := ""
var rolle := ""
var anbieter := ""
var modell := ""
var programm := ""
var farbe := Color.WHITE
var platz := 0
var stimme := "alloy"
var von := "chef"                  ## wer ihn eingestellt hat: "chef" oder "leiter"
var zustand := "kommt"
var aufgabe := ""                  ## was zu tun ist, in den Worten des Auftrags
var projekt := ""                  ## Kennung des Projekts, zu dem die Aufgabe gehört
var prompt := ""                   ## zuletzt gesendeter Text
var taetigkeit := ""               ## eine Zeile: was gerade passiert
var live := ""                     ## Text, der gerade entsteht
var ergebnis := ""                 ## letzte fertige Antwort
var fortschritt := -1.0            ## 0 bis 1, -1 = keine Angabe
var hinweis := ""                  ## Dauerhafte Besonderheit, z. B. ohne eigene Cloud-Maschine
var protokoll: Array = []          ## {"zeit", "art", "text"}; art: auftrag, text, schritt, frage, antwort, fehler, info
var bilder: Array[String] = []
var weitere_fragen: Array = []     ## kommen dran, sobald die offene beantwortet ist
var frage := {}                    ## {} oder {"text", "optionen", "seit", "art", …}
var tokens_ein := 0
var tokens_aus := 0
var kosten := 0.0
var preis_bekannt := false         ## false: Der Anbieter meldet keine Preise, dann zählen nur Tokens
var seit := 0                      ## Beginn der Aufgabe
var schritte := 0                  ## Werkzeugaufrufe in dieser Aufgabe
var warteschlange: Array[String] = []
var erledigt: Array = []           ## {"text", "dauer", "zeit"}
var pause_grund := ""              ## "", "chef", "budget", "neustart"
var cloud := {}                    ## Sitzung in der Cloud: {"sitzung", "letztes", "dateien", …}


func raum() -> String:
	return raum_von(platz)


## Bei Animationsprojekten arbeitet das Team im Studio auf Etage 44
static func raum_von(nr: int) -> String:
	return "leiter" if nr >= 8 else "atelier" if Team.im_studio() else "team_west" if nr < 4 else "team_ost"


static func platzname(nr: int) -> String:
	return "%s, Platz %d" % [RAEUME[raum_von(nr)], nr + 1 if raum_von(nr) == "atelier" else nr % 4 + 1]


func ist_leiter() -> bool:
	return platz >= 8


## Läuft gerade ein Durchgang, den man nicht stören soll?
func beschaeftigt() -> bool:
	return zustand in ["denkt", "arbeitet", "frage"]


func notiere(art: String, text: String) -> void:
	text = text.strip_edges()
	if text.is_empty():
		return
	protokoll.append({"zeit": int(Time.get_unix_time_from_system()), "art": art, "text": text.left(4000)})
	if protokoll.size() > PROTOKOLL:
		protokoll = protokoll.slice(-PROTOKOLL)


func dauer() -> int:
	return maxi(0, int(Time.get_unix_time_from_system()) - seit) if seit > 0 else 0


func stand_text() -> String:
	var t := "%s (%s, %s %s): %s" % [name, rolle, programm, modell, ZUSTAENDE.get(zustand, zustand)]
	if aufgabe:
		t += "\n  Aufgabe: " + aufgabe.left(300)
	if taetigkeit and beschaeftigt():
		t += "\n  Gerade: " + taetigkeit
	if fortschritt >= 0:
		t += "\n  Fortschritt laut eigener Angabe: %d %%" % roundi(fortschritt * 100)
	if seit > 0 and beschaeftigt():
		t += "\n  Arbeitet daran seit %d Min., %d Schritte" % [dauer() / 60.0, schritte]
	if frage:
		t += "\n  Offene Frage an den Chef: " + String(frage.text)
	if warteschlange:
		t += "\n  Wartet in der Schlange: " + " | ".join(warteschlange)
	if ergebnis and not beschaeftigt():
		t += "\n  Letztes Ergebnis: " + ergebnis.left(700)
	if hinweis:
		t += "\n  Hinweis: " + hinweis
	return t


const FELDER := ["id", "name", "rolle", "anbieter", "modell", "programm", "platz", "stimme", "von", "zustand", "aufgabe", "prompt", "projekt", "taetigkeit", "ergebnis", "fortschritt", "hinweis",
	"protokoll", "bilder", "frage", "weitere_fragen", "tokens_ein", "tokens_aus", "kosten", "preis_bekannt", "seit", "schritte", "warteschlange", "erledigt", "pause_grund", "cloud"]


func als_daten() -> Dictionary:
	var d := {"farbe": farbe.to_html(false)}
	for f: String in FELDER:
		d[f] = get(f)
	return d


static func aus_daten(d: Dictionary) -> Mitarbeiter:
	var m := Mitarbeiter.new()
	m.farbe = Color.html(String(d.get("farbe", "ffffff")))
	for f: String in FELDER:
		if not d.has(f) or d[f] == null:
			continue
		match typeof(m.get(f)):
			TYPE_INT:
				m.set(f, int(d[f]))
			TYPE_ARRAY:
				(m.get(f) as Array).assign(d[f])
			TYPE_DICTIONARY:
				if d[f] is Dictionary:
					m.set(f, d[f])
			TYPE_STRING:
				m.set(f, str(d[f]))
			_:
				m.set(f, d[f])
	return m
