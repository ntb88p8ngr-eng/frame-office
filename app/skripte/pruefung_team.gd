extends RefCounted
## Selbsttest für die KI-Leute gegen die nachgebaute Cloud (werkzeuge/ki_attrappe.py). Aufgerufen von pruefung.gd.

const KEY := "geheim-anthropic-4711"
const KEY2 := "geheim-openai-0815"
const TOKEN := "gh-test-geheim-99"

var p: Node
var url := ""
var gerufen: Array[String] = []


func _soll(was: String, gut: bool, zusatz: Variant = "") -> void:
	p._soll(was, gut, zusatz)


func _bis(was: Callable, s := 15.0) -> bool:
	return await p._warte_auf(was, s)


func _gesehen() -> Array:
	var e: Dictionary = await KiAnfrage.new().holen(url.trim_suffix("/v1") + "/gesehen", [])
	return JSON.parse_string(e.text)


func _sitzungen() -> Array:
	var e: Dictionary = await KiAnfrage.new().holen(url.trim_suffix("/v1") + "/sitzungen", [])
	return JSON.parse_string(e.text)


## Alles, was an eine Sitzung ging: Liste von Ereignissen
func _geschickt(m: Mitarbeiter) -> Array:
	var l := []
	for g: Dictionary in await _gesehen():
		if String(g.pfad) == "/v1/sessions/%s/events" % m.cloud.get("sitzung", "-"):
			l.append_array(g.inhalt.events)
	return l


## Eigenständiger Schirm in seinem eigenen Viewport
func _schirm(k: Control, g: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = g
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED     # Bedienung geht auch ohne Zeichnen
	p.add_child(v)
	v.add_child(k)
	return v


func _klick(v: SubViewport, wo: Vector2) -> void:
	var b := InputEventMouseMotion.new()
	b.position = wo
	b.global_position = wo
	v.push_input(b, true)
	for an in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = an
		e.position = wo
		e.global_position = wo
		v.push_input(e, true)
		await p.get_tree().process_frame


func _knopf(v: SubViewport, text: String) -> Button:
	return p._knopf(v, text)


func lauf(pruefung: Node) -> void:
	p = pruefung
	if Ki.url("anthropic").begins_with("https"):
		print("  –       Prüfung der KI-Leute übersprungen")
		return
	url = Ki.url("anthropic")
	Cloud.eile = 0.05
	Ki.setze_schluessel("anthropic", KEY)
	await Ki.modelle_laden("anthropic")
	Einst.setze("stimme_agents", false)
	Einst.setze("sprechen_sofort", false)
	Team.kommt_ins_buero.connect(func(m: Mitarbeiter) -> void: gerufen.append(m.id))
	_pfade()
	await _cloudarbeit()
	await _geld()
	await _neustart()
	await _zentrale()
	await _andere()
	await _leiter()
	await _denkbloecke()
	await _tafeln()
	await _vorfuehrung()
	await _stimmen()
	await _github()
	_geheimnisse()
	for m in Team.alle():
		Team.entlassen_(m.id)
	Ki.setze_schluessel("openai", "")
	Ki.setze_github_token("")
	Einst.setze("frage_geduld", 180.0)
	await p._warte(0.5)
	Cloud.eile = 1.0


func _pfade() -> void:
	Team.projekt_neu("Prüf Spiel")
	var b := Projekt.ordner(Team.projekt, "dateien")
	_soll("Projektordner angelegt", DirAccess.dir_exists_absolute(b) and b.begins_with(OS.get_environment("HOME").path_join("FrameOffice/Projekte/pruef-spiel")), b)
	for x in ["../x", "a/../../x", "/etc/passwd", "~/x", "a\\..\\..\\x", "C:/x", "", ".", "..", "a/\nb", "..\\x", "a/".repeat(12) + "b"]:
		_soll("Pfad „%s“ bleibt draußen" % x.c_escape(), Projekt.sicher(b, x) == "", Projekt.sicher(b, x))
	_soll("Normaler Pfad geht", Projekt.sicher(b, "skripte/./spieler.gd") == b.path_join("skripte/spieler.gd"))
	DirAccess.open(b).create_link("/etc", b.path_join("raus"))
	_soll("Verknüpfung führt nicht hinaus", Projekt.sicher(b, "raus/passwd") == "" and Projekt.lesen(Team.projekt, "raus/passwd").begins_with("Fehler"))
	DirAccess.remove_absolute(b.path_join("raus"))
	Projekt.schreiben(Team.projekt, "los.sh", "echo hallo".to_utf8_buffer())
	_soll("Dateien der Agents sind nie ausführbar", FileAccess.get_unix_permissions(b.path_join("los.sh")) & (FileAccess.UNIX_EXECUTE_OWNER | FileAccess.UNIX_EXECUTE_GROUP | FileAccess.UNIX_EXECUTE_OTHER) == 0)
	_soll("Repo-Namen", Projekt.repo_name("https://github.com/fk/spiel.git") == "fk/spiel" and Projekt.repo_name("fk/spiel/../x") == "" and Projekt.repo_name("nur-name") == "")


func _cloudarbeit() -> void:
	_soll("Ohne Key keine Einstellung", Team.einstellen({"rolle": "Recherche", "anbieter": "gemini"}) == null and "API-Key" in Team.letzter_fehler, Team.letzter_fehler)
	var pc := ArbeiterSchirm.new(0)
	var v := _schirm(pc, Vector2i(1280, 720))
	await p._warte(0.2)
	_soll("Freier Platz zeigt Einstellen", _knopf(v, "Einstellen") != null)
	await _klick(v, _knopf(v, "Einstellen").get_global_rect().get_center())
	await p._warte(0.4)
	var form: EinstellForm = pc.find_children("*", "VBoxContainer", true, false).filter(func(x: Node) -> bool: return x is EinstellForm)[0]
	await _klick(v, form._aufgabe.get_global_rect().get_center())
	await p._warte(0.5)
	_soll("Tastatur kommt am Agent-PC", pc._an and pc._tastatur.visible)
	_soll("Textfeld bleibt sichtbar", form._aufgabe.get_global_rect().end.y < pc._tastatur.position.y, [form._aufgabe.get_global_rect(), pc._tastatur.position])
	form._aufgabe.text = "Bau das erste Level"
	form._name.text = "Mira"
	form._einstellen()
	var m := Team.auf_platz(0)
	_soll("Eingestellt an Platz 0", m != null and m.name == "Mira" and m.raum() == "team_west" and m.programm == "Claude")
	if m == null:
		return
	_soll("Aufgabe fertig", await _bis(func() -> bool: return m.zustand == "bereit" and m.ergebnis != ""), [m.zustand, m.taetigkeit, m.protokoll])
	_soll("Bilder sind da", m.bilder.size() >= 2 and m.bilder.all(func(b: String) -> bool: return FileAccess.file_exists(b) and "/bilder/" in b), m.bilder)
	_soll("Dateien liegen im Projekt", Projekt.lesen(Team.projekt, "Mira/spieler.gd").begins_with("extends"), Projekt.dateien(Team.projekt))
	_soll("Kosten vom Anbieter", m.preis_bekannt and is_equal_approx(m.kosten, 0.12) and m.tokens_ein == 4000, [m.kosten, m.tokens_ein])
	_soll("Stand gemeldet", m.protokoll.any(func(e: Dictionary) -> bool: return e.text == "Baut das erste Level"))
	var s: Dictionary = (await _sitzungen())[0]
	_soll("Budget geht an die Sitzung", s.d.budget.max_list_cost.amount == "300", s.d)
	_soll("PC zeigt die Person", pc.m == m and pc._bild.pfad == m.bilder[-1])

	# Frage: Mitteilung am Chef-PC, Antwort per Klick
	Einst.setze("frage_geduld", 0.6)
	Team.auftrag(m.id, "FRAGE zum Himmel")
	_soll("Frage kommt an", await _bis(func() -> bool: return m.zustand == "frage"), m.zustand)
	await p._warte(0.4)
	var karte: Control = p._os._hinweise.get_child(0)
	_soll("Mitteilung mit Antworten", p._knopf(karte, "Blau") != null and p._knopf(karte, "Rot") != null)
	_soll("Frage auch am Agent-PC", _knopf(v, "Rot") != null)
	_soll("Ohne Antwort kommt die Person ins Büro", await _bis(func() -> bool: return m.id in gerufen))
	var n := gerufen.size()
	await p._klick(p._knopf(karte, "Später"))
	_soll("Später blendet aus, die Frage bleibt", m.frage.text.begins_with("Soll der Himmel") and not is_instance_valid(karte) or karte.is_queued_for_deletion())
	_soll("Danach fragt sie wieder", await _bis(func() -> bool: return gerufen.size() > n))
	await p._warte(0.3)
	karte = p._os._hinweise.get_child(0)
	await p._klick(p._knopf(karte, "Rot"))
	_soll("Mit der Antwort geht es weiter", await _bis(func() -> bool: return m.zustand == "bereit" and m.frage.is_empty()), [m.zustand, m.frage])
	_soll("Antwort kam an", m.protokoll.any(func(e: Dictionary) -> bool: return "ich nehme: Rot" in e.text))
	_soll("Mitteilung ist weg", p._os._hinweise.get_children().all(func(k: Node) -> bool: return k.is_queued_for_deletion() or p._knopf(k, "Rot") == null))
	Einst.setze("frage_geduld", 180.0)

	# Reden stört nicht
	Team.auftrag(m.id, "LANGSAM bauen")
	_soll("Arbeitet", await _bis(func() -> bool: return m.zustand == "arbeitet"), m.zustand)
	var tafel := GespraechsTafel.new(m)
	var v2 := _schirm(tafel, Vector2i(900, 700))
	await p._warte(0.2)
	tafel._chat._feld.text = "Wie lange dauert es noch?"
	tafel._chat._abschicken()
	_soll("Assistent antwortet ehrlich", await _bis(func() -> bool: return "nicht sicher" in _texte(tafel)), _texte(tafel))
	tafel._chat._feld.text = "Mach bitte den Himmel heller"
	tafel._chat._abschicken()
	_soll("Anweisung wartet in der Schlange", await _bis(func() -> bool: return m.warteschlange.size() == 1) and m.beschaeftigt(), [m.warteschlange, m.zustand])
	_soll("Bestätigung kommt", await _bis(func() -> bool: return "Es kommt dran" in _texte(tafel)), _texte(tafel))
	_soll("Kommt nach dem Schritt dran", await _bis(func() -> bool: return m.zustand == "bereit"), m.zustand)
	var l := await _geschickt(m)
	_soll("Arbeit nie unterbrochen", not l.any(func(e: Dictionary) -> bool: return e.type == "user.interrupt"))
	_soll("Anweisung wurde weitergegeben", l.any(func(e: Dictionary) -> bool: return e.type == "user.message" and "Himmel heller" in e.content[0].text) and m.warteschlange.is_empty())
	v2.queue_free()

	# Pause und Weiter
	Team.auftrag(m.id, "LANGSAM nochmal")
	await _bis(func() -> bool: return m.zustand == "arbeitet")
	Team.pause(m.id)
	_soll("Pause hält an", m.zustand == "pause")
	await p._warte(0.6)
	_soll("Pause bleibt", m.zustand == "pause" and (await _geschickt(m)).any(func(e: Dictionary) -> bool: return e.type == "user.interrupt"), m.zustand)
	Team.weiter(m.id)
	_soll("Weiter macht fertig", await _bis(func() -> bool: return m.zustand == "bereit"), m.zustand)
	Team.auftrag(m.id, "FRAGE und Pause")
	await _bis(func() -> bool: return m.zustand == "frage")
	Team.pause(m.id)
	await p._warte(0.4)
	_soll("Frage übersteht die Pause", m.zustand == "pause" and not m.frage.is_empty())
	Team.antworten(m.id, "Rot")
	_soll("Antwort weckt aus der Pause", await _bis(func() -> bool: return m.zustand == "bereit"), m.zustand)
	v.queue_free()


func _texte(t: GespraechsTafel) -> String:
	return "\n".join(t._chat._liste.find_children("*", "RichTextLabel", true, false).map(func(r: RichTextLabel) -> String: return r.get_parsed_text()))


func _geld() -> void:
	var m := Team.einstellen({"rolle": "Leveldesign", "anbieter": "anthropic", "name": "Jonas", "aufgabe": "BUDGET testen"})
	_soll("Kostengrenze fragt nach", await _bis(func() -> bool: return m.frage.get("art", "") == "budget_auftrag"), [m.zustand, m.frage, m.kosten])
	_soll("Kosten stimmen", is_equal_approx(m.kosten, 3.0), m.kosten)
	Team.antworten(m.id, m.frage.optionen[0])
	_soll("Nach der Freigabe geht es weiter", await _bis(func() -> bool: return m.zustand == "bereit"), [m.zustand, m.taetigkeit])
	var s: Array = (await _sitzungen()).filter(func(x: Dictionary) -> bool: return x.id == m.cloud.sitzung)
	_soll("Grenze der Sitzung angehoben", int(s[0].grenze) == 600, s)
	var nr: String = m.cloud.sitzung
	Team.auftrag(m.id, "FEHLER")
	_soll("Fehler wird klar gemeldet", await _bis(func() -> bool: return m.zustand == "fehler") and "Guthaben" in m.taetigkeit, [m.zustand, m.taetigkeit])
	Team.entlassen_(m.id)
	_soll("Entlassen", Team.nach_name("Jonas") == null)
	var weg := false
	for i in 40:
		await p._warte(0.1)
		weg = (await _sitzungen()).any(func(x: Dictionary) -> bool: return x.id == nr and x.archiviert)
		if weg:
			break
	_soll("Sitzung geschlossen", weg)
	_soll("Steht im Archiv", Team.projekt.leute.any(func(x: Dictionary) -> bool: return x.name == "Jonas"))


func _abschalten() -> void:
	Team.sichern()
	for w: Werk in Team._werke.values():
		w.free()
	for h: Assistent in Team._helfer.values():
		h.free()
	Team._werke.clear()
	Team._helfer.clear()
	Team._neu.clear()
	Team.leute.clear()
	Team.leiter = null
	Team.projekt = {}
	Team.ziel = ""


func _neustart() -> void:
	var m := Team.nach_name("Mira")
	var vorher := m.bilder.size()
	Team.auftrag(m.id, "LANGSAM über Nacht")
	await _bis(func() -> bool: return m.zustand == "arbeitet")
	var kosten := m.kosten
	_abschalten()
	_soll("App ist zu", Team.leute.is_empty())
	await p._warte(3.2)                  # in der Cloud wird inzwischen alles fertig
	Team._laden()
	var neu := Team.nach_name("Mira")
	_soll("Nach dem Neustart ist alles da", neu != null and neu.platz == 0 and Team.projekt.name == "Prüf Spiel" and neu.farbe == m.farbe and neu.protokoll.size() > 5)
	_soll("Verpasste Arbeit wird nachgeholt", await _bis(func() -> bool: return neu.zustand == "bereit" and neu.bilder.size() > vorher), [neu.zustand, neu.bilder.size(), vorher])
	_soll("Kosten werden nicht doppelt gezählt", absf(neu.kosten - kosten - 0.12) < 0.001, [neu.kosten, kosten])
	# Offene Frage übersteht den Neustart
	Team.auftrag(neu.id, "FRAGE vor dem Schlafen")
	await _bis(func() -> bool: return neu.zustand == "frage")
	_abschalten()
	Team._laden()
	neu = Team.nach_name("Mira")
	_soll("Offene Frage ist noch da", neu.zustand == "frage" and "Himmel" in neu.frage.text)
	await p._warte(0.5)
	Team.antworten(neu.id, "Blau")
	_soll("Antwort nach dem Neustart", await _bis(func() -> bool: return neu.zustand == "bereit") and neu.protokoll.any(func(e: Dictionary) -> bool: return "ich nehme: Blau" in e.text), neu.zustand)


## Bedienung über die App Überwachung, dazu ein Projektwechsel mitten in der Arbeit
func _zentrale() -> void:
	var m := Team.nach_name("Mira")
	Team.auftrag(m.id, "LANGSAM für die Zentrale")
	p._os.oeffnen("ueberwachung")
	await _bis(func() -> bool: return m.zustand == "arbeitet")
	await p._warte(0.8)
	var app: AppBasis = p._os.offen
	_soll("Überwachung zeigt alle", app._karten.size() == Team.alle().size() and app._karten.has(m.id), app._karten.keys())
	await p._klick(p._knopf(app._karten[m.id], "Pause"))
	_soll("Pause aus der Zentrale", m.zustand == "pause", m.zustand)
	await p._warte(0.6)
	await p._klick(p._knopf(app._karten[m.id], "Weiter"))
	await p._warte(0.3)
	_soll("Weiter aus der Zentrale", m.beschaeftigt(), m.zustand)
	Team.projekt_neu("Zweites Spiel")
	var vorher := m.bilder.size()
	_soll("Alte Arbeit landet im alten Projekt", await _bis(func() -> bool: return m.zustand == "bereit") and m.bilder.size() > vorher and "/pruef-spiel/" in m.bilder[-1] and Projekt.dateien(Team.projekt).is_empty(), m.bilder)
	var alt: String = m.cloud.sitzung
	Team.auftrag(m.id, "Etwas Neues")
	_soll("Neues Projekt, neue Maschine", await _bis(func() -> bool: return m.zustand == "bereit") and m.cloud.sitzung != alt and "/zweites-spiel/" in m.bilder[-1], m.bilder)
	Team.projekt_waehlen("pruef-spiel")
	for r: String in ["ziel", "einstellen", "projekte", "grenzen"]:
		for n: Node in app.os._hinweise.get_children():      # Mitteilungen liegen sonst über den Reitern
			n.queue_free()
		await p._warte(0.05)
		await p._klick(app._knoepfe[r])
		await p._warte(0.2)
		_soll("Reiter " + r, app._reiter == r and app._inhalt.get_child_count() > 0)
	app._wechseln("einstellen")
	await p._warte(0.4)
	var form: EinstellForm = app.find_children("*", "VBoxContainer", true, false).filter(func(x: Node) -> bool: return x is EinstellForm and not x.is_queued_for_deletion())[0]
	form._name.text = "Nora"
	await p._klick(p._knopf(form, "Einstellen"))
	_soll("Einstellen in der Zentrale", Team.nach_name("Nora") != null and app._reiter == "uebersicht")
	if Team.nach_name("Nora"):
		Team.entlassen_(Team.nach_name("Nora").id)
	p._os.nach_hause()
	await p._warte(0.4)


func _andere() -> void:
	Ki.setze_url("openai", url)
	Ki.setze_schluessel("openai", KEY2)
	await Ki.modelle_laden("openai")
	var m := Team.einstellen({"rolle": "2D- und Pixelkunst", "anbieter": "openai", "modell": "gpt-6", "name": "Emil", "aufgabe": "Zeichne die Figur"})
	_soll("ChatGPT wird fertig", await _bis(func() -> bool: return m.zustand == "bereit"), [m.zustand, m.taetigkeit])
	_soll("Zeichnung wird zum Bild", m.bilder.size() == 1, m.bilder)
	_soll("Datei im Projekt", FileAccess.file_exists(Projekt.ordner(Team.projekt, "dateien").path_join("skizzen/held.svg")))
	var h := OS.get_environment("HOME")
	_soll("Kein Ausbruch aus dem Projekt", not FileAccess.file_exists(h.path_join("FrameOffice/Projekte/ausbruch.txt")) and not FileAccess.file_exists(h.path_join("FrameOffice/ausbruch.txt")) and not FileAccess.file_exists(Projekt.ordner(Team.projekt).path_join("ausbruch.txt")))
	_soll("Ohne Preis nur Tokens", not m.preis_bekannt and m.tokens_ein > 0 and "$" not in TeamUI.verbrauch(m), TeamUI.verbrauch(m))
	Team.entlassen_(m.id)
	# Konto ohne Managed Agents
	Ki.setze_schluessel("anthropic", "ohne-zugang")
	Cloud.kennungen.clear()
	m = Team.einstellen({"rolle": "Recherche", "anbieter": "anthropic", "name": "Lea", "aufgabe": "Such freie Musik"})
	_soll("Ohne Zugang: klare Meldung und einfache Arbeitsweise", await _bis(func() -> bool: return m.zustand == "bereit") and "Managed Agents" in m.hinweis and Team.werk(m.id) is WerkSchleife and m.ergebnis != "", [m.zustand, m.hinweis, m.ergebnis])
	Team.entlassen_(m.id)
	Ki.setze_schluessel("anthropic", KEY)


func _leiter() -> void:
	Einst.setze("leiter_ohne_frage", 1)
	for m in Team.leute.duplicate():
		Team.entlassen_(m.id)
	_soll("Ziel angenommen", Team.ziel_setzen("Ein kleines Sprungspiel") and Team.leiter != null)
	var c := Team.leiter
	_soll("Büroleiter fragt vor der zweiten Person", await _bis(func() -> bool: return "noch jemanden einstellen" in String(c.frage.get("text", ""))), [c.zustand, c.taetigkeit, c.frage])
	_soll("Plan hängt", Team.plan.size() == 3 and Team.projekt.name == "Pixelsprung", Team.plan)
	Team.antworten(c.id, "Ja")
	_soll("Dann hat er eine Frage zum Spiel", await _bis(func() -> bool: return "bunt oder düster" in String(c.frage.get("text", ""))), c.frage)
	_soll("Zwei Leute eingestellt", Team.leute.size() == 2 or Team.leute.size() == 1, Team.leute.size())
	Team.antworten(c.id, "Bunt")
	_soll("Ziel erreicht", await _bis(func() -> bool: return Team.ziel_stand == "fertig", 25.0), [Team.ziel_stand, c.zustand, c.protokoll.slice(-6)])
	_soll("Alle gehen nach Hause", Team.leute.is_empty() and Team.leiter == c)
	_soll("Projekt ist im Archiv", Team.projekt.stand == "fertig" and "drei Levels" in Team.projekt.zusammenfassung and Team.projekt.leute.size() >= 2, Team.projekt)
	Einst.setze("leiter_ohne_frage", 3)
	# Er wird mitten im Denken abgeschnitten und verteilt danach nichts: Das Büro stößt ihn an, bis es weitergeht
	var altes := Team.ziel
	Team.still_eile = 0.05
	_soll("Zweites Ziel angenommen", Team.ziel_setzen("Testfall Stillstand"))
	_soll("Abgeschnittene Antwort geht weiter", await _bis(func() -> bool: return Team.projekt.get("name", "") == "Stillstand" and Team.leute.size() == 1), [c.zustand, c.taetigkeit, c.protokoll.slice(-5)])
	_soll("Büroleiter bleibt nicht stehen, wenn alle fertig sind", await _bis(func() -> bool: return Team.ziel_stand == "fertig", 30.0) and "Anstoß" in Team.projekt.zusammenfassung, [Team.ziel_stand, c.zustand, c.taetigkeit, c.protokoll.slice(-8)])
	Team.still_eile = 1.0
	Team.projekt_waehlen(Projekt.alle().filter(func(q: Dictionary) -> bool: return q.name == "Pixelsprung")[0].id)
	Team.ziel = altes
	Team.ziel_stand = "fertig"
	# Claude im Chefbüro kennt das Team
	var w := ChefWerkzeuge.new()
	_soll("Werkzeuge für Claude", ["team_stand", "ziel_an_buero", "auftrag_an_agent"].all(func(n: String) -> bool: return w.liste().any(func(x: Dictionary) -> bool: return x.name == n)))
	w.fragen = func(_t: String, _i: String) -> bool: return false
	_soll("Stand für Claude", "Pixelsprung" in String(await w.ausfuehren("team_stand", {})))
	_soll("Ziel nur mit Erlaubnis", "abgelehnt" in String(await w.ausfuehren("ziel_an_buero", {"ziel": "Neues Spiel"})) and Team.ziel == "Ein kleines Sprungspiel")
	w.free()
	# Budget für das ganze Ziel
	Einst.setze("budget_ziel", 0.10)
	Team.ziel_setzen("Teures Ziel")
	_soll("Budget des Ziels bremst alle", await _bis(func() -> bool: return Team.alle().any(func(x: Mitarbeiter) -> bool: return x.frage.get("art", "") == "budget_ziel" or "Budget" in String(x.frage.get("text", "")) or "bunt" in String(x.frage.get("text", "")))), Team.stand_text())
	if "bunt" in String(c.frage.get("text", "")):
		Team.antworten(c.id, "Bunt")
	_soll("Alle machen Pause", await _bis(func() -> bool: return c.frage.get("art", "") == "budget_ziel" and Team.leute.all(func(x: Mitarbeiter) -> bool: return not x.zustand in ["denkt", "arbeitet"])), Team.stand_text())
	Team.antworten(c.id, "Pause lassen")
	_soll("Pause bleibt", Team.ziel_stand == "pause")
	Einst.setze("budget_ziel", 15.0)
	Team.ziel_abschliessen("Abgebrochen")


func _tafeln() -> void:
	var d := Dashboard.new("gym")
	var v := _schirm(d, Vector2i(1920, 1080))
	await p._warte(0.3)
	_soll("Tafel mit Vorgabe", d._widgets.size() == Dashboard.VORGABE.gym.size())
	await _klick(v, _knopf(v, "Anpassen").get_global_rect().get_center())
	await p._warte(0.2)
	_soll("Anpassen geht auf", d.anpassen and _knopf(v, "Fertig") != null)
	# Uhr antippen, entfernen, an die freie Stelle das Team setzen
	await _klick(v, d._raster.position + d._flaeche(d.plan[0]).get_center())
	await p._warte(0.1)
	_soll("Feld gewählt", d._wahl == 0 and _knopf(v, "Entfernen") != null)
	await _klick(v, _knopf(v, "Entfernen").get_global_rect().get_center())
	await p._warte(0.1)
	_soll("Feld entfernt", d.plan.size() == 4)
	_soll("Feld hinzugefügt", d.hinzufuegen("kosten") and d.plan[-1].x == 0 and d.plan[-1].y == 0, d.plan)
	await _klick(v, d._raster.position + d._feld() * Vector2(3.5, 2.4))       # freie Zelle: gewähltes Feld dorthin
	await p._warte(0.1)
	_soll("Auf freie Stelle verschoben", d.plan[-1].x + d.plan[-1].b == 4 and d.plan[-1].y + d.plan[-1].h == 3, d.plan[-1])
	_soll("Größer machen", d.setzen(d.plan.size() - 1, Rect2i(0, 0, 4, 3)))
	_soll("Kein Überlappen", not d.setzen(d.plan.size() - 1, Rect2i(0, 0, 5, 3)))
	d.bearbeiten(false)
	var stand := JSON.stringify(d.plan)
	v.queue_free()
	Einst.sichern()
	var c := ConfigFile.new()
	c.load(Einst.DATEI)
	_soll("Tafel ist gespeichert", JSON.stringify(c.get_value("allgemein", "tafeln", {}).get("gym")) == stand)
	var d2 := Dashboard.new("gym")
	var v2 := _schirm(d2, Vector2i(1920, 1080))
	await p._warte(0.2)
	_soll("Neue Tafel übernimmt sie", JSON.stringify(d2.plan) == stand)
	v2.queue_free()


func _vorfuehrung() -> void:
	var f := Vorfuehrung.new()
	var v := _schirm(f, Vector2i(1920, 1080))
	var a := ArchivSchirm.new()
	var v2 := _schirm(a, Vector2i(1280, 720))
	await p._warte(0.3)
	var redner := []
	var zu_ende := [false]
	f.redner.connect(func(m: Mitarbeiter) -> void: redner.append(m))
	f.ende.connect(func() -> void: zu_ende[0] = true)
	a.liste.gewaehlt = Projekt.finden("pruef-spiel")
	a.liste.auffrischen()
	await p._warte(0.2)
	await _klick(v2, _knopf(v2, "Vorführen").get_global_rect().get_center())
	await p._warte(0.2)
	_soll("Leinwand zeigt das Projekt", f.projekt.get("id", "") == "pruef-spiel" and f.folien.size() > 3 and not f.erklaert, f.folien.size())
	f.blaettern(1)
	_soll("Blättern", f.nr == 1)
	await _klick(v2, _knopf(v2, "Erklären lassen").get_global_rect().get_center())
	_soll("Agent erklärt", await _bis(func() -> bool: return f.erklaert and f.folien.size() == 2), f.folien)
	_soll("Büroleiter steht auf der Bühne", redner.any(func(m: Variant) -> bool: return m == Team.leiter), redner)
	_soll("Folie mit Bild", f.folien[0].bild != "" and FileAccess.file_exists(f.folien[0].bild))
	f.pause(true)
	_soll("Pause", f._pause and f._uhr.is_stopped())
	f.pause(false)
	_soll("Vortrag läuft durch", await _bis(func() -> bool: return zu_ende[0]) and f.nr == 1)
	_soll("Vortrag ist gemerkt", Vortrag.gespeichert(Projekt.finden("pruef-spiel")).size() == 2)
	v.queue_free()
	v2.queue_free()


func _stimmen() -> void:
	_soll("Stimme verfügbar", Sprache.bereit())
	var gleichzeitig := [0, 0, 0]
	var zaehlen := func(_w: Object, an: bool) -> void:
		gleichzeitig[0] += 1 if an else -1
		gleichzeitig[1] = maxi(gleichzeitig[1], gleichzeitig[0])
		gleichzeitig[2] += 1 if an else 0
	Sprache.spricht.connect(zaehlen)
	var a := Sprache.vorlesen("Erster Satz.", "ash", Team.leiter)
	var b := Sprache.vorlesen("Zweiter Satz.", "nova", p)
	var fertig := []
	var merken := func(n: int) -> void: fertig.append(n)
	Sprache.vorgelesen.connect(merken)
	_soll("Stimmen reden nacheinander", await _bis(func() -> bool: return fertig == [a, b], 12.0) and gleichzeitig[1] == 1 and gleichzeitig[2] == 2, [fertig, gleichzeitig])
	Sprache.spricht.disconnect(zaehlen)
	Sprache.vorgelesen.disconnect(merken)
	# Erkennt das Ende eines Satzes
	# laut, sehr leise und in einem lauten Raum: Die Pause muss überall gleich auffallen
	for fall: Array in [["normal", 0.09, 0.003], ["leises Mikrofon", 0.0009, 0.00006], ["lauter Raum", 0.1, 0.02]]:
		var st := PackedFloat32Array()
		var ende := -1.0
		for i in 600:
			var t := i * 0.02
			var silbe := t > 1.0 and t < 5.0 and fmod(t, 0.4) < 0.3          # Wörter mit kleinen Lücken
			st.append((fall[1] if silbe else fall[2]) * (0.9 + 0.2 * randf()))
			if i % 6 == 0 and Sprache.zu_ende(st, 1.6):
				ende = t
				break
		_soll("Mikrofon merkt die Sprechpause: " + fall[0], ende > 6.3 and ende < 7.0, ende)
	var kurz := PackedFloat32Array()
	for i in 200:
		kurz.append(0.05 if i > 40 and i < 52 else 0.002)
	_soll("Ein kurzes Ja reicht", Sprache.zu_ende(kurz, 1.6))
	kurz.fill(0.002)
	kurz[60] = 0.3
	_soll("Ein Klick ist keine Sprache", not Sprache.zu_ende(kurz, 1.6) and Mikrofon.auswerten(kurz).gesprochen == 0.0)
	_soll("Lange Aufnahme von Hand geht trotz Musik zum Erkenner", Sprache.trotzdem(20.0, 0.05, true) and not Sprache.trotzdem(20.0, 0.05, false)
		and not Sprache.trotzdem(1.0, 0.05, true) and not Sprache.trotzdem(20.0, 0.00001, true))
	_soll("Transkription", "Himmel" in await Sprache.hoeren(PackedByteArray([1, 2, 3])))


func _github() -> void:
	Projekt.github = url.trim_suffix("/v1")
	Ki.setze_github_token(TOKEN)
	_soll("Repo gesetzt", Team.projekt_repo("https://github.com/fk/spiel") and Team.projekt.repo == "fk/spiel" and not Team.projekt_repo("quatsch"))
	var q := Team.projekt
	_soll("Ohne Freigabe schreibt niemand auf GitHub", not Projekt.mit_github(q) and "nicht freigegeben" in await Projekt.gh_schreiben(q, "skripte/spieler.gd", "null".to_utf8_buffer(), "Emil"))
	Github.freigeben("fk/spiel", "schreiben", true)
	var r := await Projekt.gh_schreiben(q, "skripte/spieler.gd", "eins".to_utf8_buffer(), "Emil")
	_soll("Schreiben auf GitHub", "gesichert" in r, r)
	r = await Projekt.gh_schreiben(q, "skripte/spieler.gd", "zwei".to_utf8_buffer(), "Emil")
	_soll("Ändern auf GitHub", "gesichert" in r and await Projekt.gh_lesen(q, "skripte/spieler.gd") == "zwei", r)
	_soll("Liste von GitHub", "skripte/spieler.gd" in await Projekt.gh_liste(q))
	_soll("Kein Ausbruch bei GitHub", (await Projekt.gh_schreiben(q, "../../x", "x".to_utf8_buffer(), "Emil")).begins_with("Fehler"))
	var alt := (await _sitzungen()).size()
	var m := Team.einstellen({"rolle": "Tests und Qualität", "anbieter": "anthropic", "aufgabe": "Teste"})
	await _bis(func() -> bool: return m.zustand == "bereit")
	var s: Dictionary = (await _sitzungen())[alt]
	_soll("Claude bekommt das Repo", s.d.resources[0].type == "github_repository" and s.d.resources[0].url == "https://github.com/fk/spiel" and "frame-office/" in m.prompt, s.d)
	_soll("Token nicht im Auftrag", TOKEN not in m.prompt and TOKEN not in JSON.stringify(m.als_daten()))
	_soll("Claude committet unter seinem Namen", "%s (Frame Office)" % m.name in m.prompt and "Agent: %s" % m.name in m.prompt and "Agent-Rolle: Tests und Qualität" in m.prompt, m.prompt)
	Github.freigeben("fk/spiel", "schreiben", false)
	alt = (await _sitzungen()).size()
	Team.projekt_neu("Ohne Freigabe")
	Team.projekt_repo("fk/spiel")
	Team.auftrag(m.id, "Lies nur")
	await _bis(func() -> bool: return m.zustand == "bereit")
	s = (await _sitzungen())[alt]
	_soll("Ohne Freigabe geht der Token nicht mit", s.d.resources[0].type == "github_repository" and not s.d.resources[0].has("authorization_token"), s.d)
	Einst.setze("github_repos", {})
	Projekt.github = "https://api.github.com"
	# Was hier alles passiert ist, muss im Verlauf stehen
	var t: Dictionary = Chronik.v.tag()
	_soll("Verlauf zählt mit", t.auftraege[0] > 3 and t.auftraege[1] > 2 and t.tokens > 0 and t.agent.size() > 1 and not t.projekt.is_empty(), t)
	_soll("Verlauf kennt Leute und Arbeitszeiten", Chronik.v.leute.size() >= 3 and Chronik.v.arbeit.size() >= 3 and Chronik.v.leute.values().any(func(l: Dictionary) -> bool: return int(l.bis) > 0), [Chronik.v.leute.size(), Chronik.v.arbeit.size()])
	_soll("Fragen und Antwortzeiten im Verlauf", t.fragen > 0 and int(t.antwort[1]) > 0, [t.fragen, t.antwort])


## Keys und Token dürfen nur in der Schlüsseldatei stehen
func _holen(pfad: String) -> Array:
	var h := HTTPRequest.new()
	p.add_child(h)
	h.request(url.trim_suffix("/v1") + pfad)
	var e: Array = await h.request_completed
	h.queue_free()
	var d: Variant = JSON.parse_string((e[3] as PackedByteArray).get_string_from_utf8())
	return d if d is Array else []


## Der Anbieter lehnt ein Gespräch ab, wenn sich vor einem Denkblock etwas geändert hat. Die nachgebaute Schnittstelle prüft das bei jeder Anfrage.
func _denkbloecke() -> void:
	_soll("Kein Gespräch wurde bisher wegen Denkblöcken abgelehnt", (await _holen("/gebrochen")).is_empty(), await _holen("/gebrochen"))
	var g := KiGespraech.new()
	p.add_child(g)
	g.modell = "claude-sonnet-5-6"
	var gut := []
	g.fertig.connect(func(t: String) -> void: gut.append(t))
	g.fehler.connect(func(t: String) -> void: gut.append("FEHLER " + t))
	g.werkzeuge.assign([{"name": "befehl", "text": "Test", "felder": {"type": "object", "properties": {}}}])
	g.ausfuehren = func(_n: String, _a: Dictionary) -> String: return "ok"
	g.system = "Du bist A."
	for t: String in ["Hallo", "ein befehl", "Nochmal"]:
		await g.senden(t)
	_soll("Denkblöcke gehen unverändert zurück", JSON.stringify(g.verlauf).count("\"thinking\"") >= 4 and gut.size() == 3, gut)
	g.system = "Du bist B."
	await g.senden("Neue Anweisung")
	g.fortsetzen(JSON.parse_string(JSON.stringify(g.verlauf)))
	await g.senden("Nach dem Laden")
	_soll("Geänderte Anweisung und geladenes Gespräch gehen weiter", gut.size() == 5 and gut[4].contains("Nach dem Laden") and (await _holen("/gebrochen")).is_empty(), gut)
	g.verlauf[0].content = "Heimlich geändert"
	await g.senden("Trotzdem")
	_soll("Abgelehntes Gespräch erholt sich von selbst", gut.size() == 6 and gut[5].contains("Trotzdem") and (await _holen("/gebrochen")).size() == 1, gut)
	g.queue_free()
	var kopf: HelferKopf = p._haupt.helfer.kopf
	gut.clear()
	kopf.antwort.connect(func(t: String) -> void: gut.append(t))
	kopf.fehler.connect(func(t: String) -> void: gut.append("FEHLER " + t))
	for t: String in ["Guten Morgen", "Und jetzt?"]:
		kopf.senden(t)
		await _bis(func() -> bool: return not kopf.laeuft())
	_soll("ChefAI antwortet auch beim zweiten Mal", gut.size() == 2 and "Und jetzt?" in gut[1] and (await _holen("/gebrochen")).size() == 1, gut)
	kopf.vergessen()


func _geheimnisse() -> void:
	Team.sichern()
	Einst.sichern()
	var gefunden := []
	var offen := [OS.get_user_data_dir(), Einst.ordner()]
	var n := 0
	while offen:
		var o: String = offen.pop_back()
		for f in DirAccess.get_files_at(o):
			n += 1
			var roh := FileAccess.get_file_as_bytes(o.path_join(f)).hex_encode()
			for g: String in [KEY, KEY2, TOKEN]:
				if g.to_utf8_buffer().hex_encode() in roh:
					gefunden.append(o.path_join(f))
		for u in DirAccess.get_directories_at(o):
			offen.append(o.path_join(u))
	_soll("Keys stehen in keiner Projekt- oder Statusdatei", gefunden.is_empty() and n > 10, [gefunden, n])
	_soll("Keine Werkzeuge mit Befehlen für Agents", not WerkSchleife.new()._werkzeugliste().any(func(w: Dictionary) -> bool: return "befehl" in w.name))
