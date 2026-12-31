extends RefCounted
## Selbsttest für die Filmetage: Projektart, Anweisungen, Filmhelfer, Saal, App, Modellgalerie und das Team im Animationsstudio.

var p: Node
var o := ""
var probe := {}


func lauf(wer: Node) -> void:
	p = wer
	var alt := [Team.projekt, Team.ziel, Team.ziel_stand, Team.plan]
	_art()
	_anweisungen()
	_projekt()
	await _film()
	await _saal()
	await _app()
	await _modelle()
	await _team()
	Kino.beenden()
	Galerie.leeren()
	Team.projekt = alt[0]
	Team.ziel = alt[1]
	Team.ziel_stand = alt[2]
	Team.plan = alt[3]
	Team.projekt_geaendert.emit()
	p._haupt.spieler.setzen("chef")


func _art() -> void:
	for a: Array in [["Ein kurzer Trickfilm über einen Roboter im Schnee", "film"], ["Mach eine Animation mit einem hüpfenden Ball", "film"], ["Ein Jump-and-Run mit drei Levels", "spiel"], ["Ein Spiel mit schöner Animation beim Springen", "spiel"], ["Stop-Motion mit Knetfiguren", "film"], ["Eine kleine Wetter-App", "spiel"], ["Bau mir 3D-Modelle von drei Robotern", "modell"], ["Ein 3D-Modell von einem Schiff, noch ohne Animation", "modell"], ["Ein 3D-Spiel mit einem Drachen", "spiel"]]:
		p._soll("Kino: Art erkannt: " + a[0].left(34), Team.art_raten(a[0]) == a[1], Team.art_raten(a[0]))


func _anweisungen() -> void:
	var s := Werk.fuer_art(WerkCloud.SYSTEM, "film")
	p._soll("Kino: Filmleute bekommen Filmregeln", "Trickfilmstudio" in s and "film.mp4" in s and "Testraum" not in s and "Spiel" not in s and "Godot" not in s, s.left(200))
	p._soll("Kino: Platzhalter bleiben heil", s.count("%s") == WerkCloud.SYSTEM.count("%s") and (s % ["A", "B"]).length() > 500)
	p._soll("Kino: Spieleleute unverändert", Werk.fuer_art(WerkCloud.SYSTEM, "spiel") == WerkCloud.SYSTEM and "Testraum" in WerkCloud.SYSTEM)
	var l := WerkLeiter.new()
	var mo := Werk.fuer_art(WerkCloud.SYSTEM, "modell")
	p._soll("Modelle: Leute bekommen Regeln für GLB", "Studio für 3D-Modelle" in mo and ".glb" in mo and "keine Animationen" in mo and "Testraum" not in mo and mo.count("%s") == WerkCloud.SYSTEM.count("%s"), mo.left(200))
	var war := Team.projekt
	Team.projekt = {"id": "x", "art": "modell", "name": "x"}
	var ml := l._system()
	p._soll("Modelle: Leitung baut nur Modelle", "Studios für 3D-Modelle" in ml and "modell_vorlegen" in ml and "3D-Figuren" in ml and "Animatic" not in ml and "Testraum" not in ml, ml.left(200))
	Team.projekt = {"id": "x", "art": "film", "name": "x"}
	var f := l._system()
	var rollen := Team.rollen()
	Team.projekt = {"id": "x", "name": "x"}
	var sp := l._system()
	Team.projekt = war
	l.free()
	p._soll("Kino: Leitung kennt den Weg zum Film", "film_vorlegen" in f and "Animatic" in f and "Schnitt und Endkontrolle" in f and "Testraum" not in f)
	p._soll("Kino: bei Spielen bleibt alles beim Alten", "Testraum" in sp and "film_vorlegen" not in sp and "Leveldesign" in sp)
	p._soll("Kino: jede Filmrolle hat ihren Text", rollen.size() == 8 and rollen.all(func(r: Dictionary) -> bool: return Team.rollentext(r.name).length() > 80))


func _projekt() -> void:
	probe = Projekt.neu("Kinoprobe", "Ein Test", "film")
	Team.projekt = probe
	Team.projekt_geaendert.emit()
	p._soll("Kino: Projektart bleibt gespeichert", Projekt.art(Projekt.finden(probe.id)) == "film" and Team.art() == "film" and Team.im_studio())
	p._soll("Kino: Filme dürfen größer sein", Projekt.grenze("a/film.mp4") > 100000000 and Projekt.grenze("a/bild.png") == Projekt.MAX_DATEI)
	p._soll("Kino: ohne Datei kein Film", Team.film_vorlegen("Mira/film.mp4", "x", "fertig") != "" and Team.film_vorlegen("../../x.mp4", "x", "fertig") != "")
	var v := Kino.vorfilm()
	p._soll("Kino: Vorfilm ist dabei", not v.is_empty() and FileAccess.file_exists(v.pfad))
	if v:
		Projekt.schreiben(probe, "Mira/film.webm", FileAccess.get_file_as_bytes(v.pfad))
		Projekt.schreiben(probe, "Mira/szene-01.webm", FileAccess.get_file_as_bytes(v.pfad))
	var gemeldet := []
	var merken := func(e: Dictionary) -> void: gemeldet.append(e)
	Kino.neuer_film.connect(merken)
	p._soll("Kino: Film vorgelegt", Team.film_vorlegen("Mira/film.webm", "Der erste Schnee", "fertig") == "")
	Kino.neuer_film.disconnect(merken)
	p._soll("Kino: Chef erfährt davon", gemeldet.size() == 1 and gemeldet[0].titel == "Der erste Schnee", gemeldet)
	var l := Kino.filme()
	p._soll("Kino: fertige Fassung steht vorn", l[0].titel == "Der erste Schnee" and l[0].stand == "fertig" and l.any(func(e: Dictionary) -> bool: return e.rel == "Mira/szene-01.webm" and e.stand == "szene") and l[-1].stand == "haus", l.map(func(e: Dictionary) -> String: return e.titel))


func _film() -> void:
	p._soll("Kino: Filmhelfer ist da", FileAccess.file_exists(Film.helfer()), Film.helfer())
	var e: Dictionary = Kino.filme()[0]
	var a := await Film.angaben(e.pfad)
	p._soll("Kino: Angaben zum Film", a.get("mass", Vector2i.ZERO).x >= 640 and a.get("dauer", 0.0) > 5.0 and a.get("ton", false), a)
	var b := await Film.standbild(e.pfad, 6.0, 320)
	p._soll("Kino: Standbild", b != null and b.get_width() == 320, b)
	var falsch := ProjectSettings.globalize_path("user://kein-film.mp4")
	var f := FileAccess.open(falsch, FileAccess.WRITE)
	f.store_string("Das ist kein Film, sondern nur Text.".repeat(40))
	f.close()
	p._soll("Kino: falsche Datei wird abgelehnt", (await Film.angaben(falsch)).is_empty() and await Film.standbild(falsch, 0, 320) == null)
	var x := Film.new()
	p.add_child(x)
	p._soll("Kino: falsche Datei meldet sich verständlich", not await x.oeffnen(falsch) and x.zustand == "fehler" and "MP4" in x.meldung, x.meldung)
	p._soll("Kino: Film öffnet", await x.oeffnen(e.pfad) and x.zustand == "pause" and x.textur.get_width() == a.mass.x, x.zustand)
	x.lautstaerke = 0.0
	x.spielen()
	var g := x.gezeigt
	await p._warte(2.0)
	p._soll("Kino: Bilder laufen", x.gezeigt - g > 15 and x.stelle() > 0.8, [x.gezeigt - g, x.stelle()])
	x.springen(a.dauer - 0.8)
	await p._warte_auf(func() -> bool: return x.zustand == "ende", 12.0)
	p._soll("Kino: Film endet", x.zustand == "ende", [x.zustand, x.stelle()])
	x.spielen()
	await p._warte(0.6)
	p._soll("Kino: noch einmal von vorn", x.laeuft() and x.stelle() < 3.0, x.stelle())
	var sp := x._speicher
	x.queue_free()
	await p._warte(0.4)
	p._soll("Kino: hinterlässt nichts im Speicher", not FileAccess.file_exists(sp))


func _saal() -> void:
	var h: Node3D = p._haupt
	var w: Welt = h.welt
	h.spieler.setzen("filmfoyer" if Grundriss.orte.has("filmfoyer") else "atelier")
	await p._warte(1.0)
	h.spieler.setzen("kino")
	await p._warte(1.2)
	var k: Vector3 = h.spieler.kamera.global_position
	p._soll("Kino: Platz in der zweiten Reihe, erhöht", Grundriss.zimmer(Vector2(k.x, k.z)) == "kino" and k.y > 1.3, k)
	var saal: Kinosaal = h.einrichtung._knoten.kino.find_children("*", "Kinosaal", true, false)[0]
	await p._warte_auf(func() -> bool: return saal.offen > 0.98, 20.0)
	p._soll("Kino: Vorhang geht auf", saal.offen > 0.98, saal.offen)
	var s := saal.schirm
	var kachel: Kinoprogramm = s.ansicht.find_children("*", "Kinoprogramm", true, false)[0]
	p._soll("Kino: Programm auf der Leinwand", kachel.is_visible_in_tree() and not kachel.leer())
	var e: Dictionary = Kino.filme()[0]
	p._soll("Kino: Film beginnt", await Kino.zeigen(e) and Kino.film.laeuft())
	Kino.film.lautstaerke = 0.0
	await p._warte_auf(func() -> bool: return w.schalter("kino").x < 0.02, 20.0)
	p._soll("Kino: Licht geht aus", w.schalter("kino").x < 0.02, w.schalter("kino"))
	Kino.film.springen(5.0)
	await p._warte(1.5)
	p._soll("Kino: Leinwand beleuchtet den Saal", (w._schein.kino as Vector3).length() > 0.02 and (w.raumlicht("kino")[2] as Vector3).length() > 0.0, w._schein.kino)
	p._soll("Kino: Andere Monitore halten sich zurück", Kino.schirm() == s)
	Kino.film.springen(0.5)
	await p._warte(0.3)
	h.spieler.setzen("atelier")
	await p._warte_auf(func() -> bool: return Kino.film.zustand == "pause", 12.0)
	p._soll("Kino: Film hält an, wenn niemand zusieht", Kino.film.zustand == "pause", Kino.film.zustand)
	Kino.beenden()
	h.spieler.setzen("kino")
	await p._warte_auf(func() -> bool: return w.schalter("kino").x > 0.95, 20.0)
	p._soll("Kino: danach wird es wieder hell", w.schalter("kino").x > 0.95 and kachel.is_visible_in_tree(), w.schalter("kino"))


func _app() -> void:
	var os: ChefOS = p._os
	p._haupt.spieler.setzen("chef")
	os.oeffnen("kino", "programm")
	await p._warte(1.5)
	var app: AppBasis = os.offen
	p._soll("Kino: App öffnet", app != null and app.info.id == "kino")
	for d: Array in app.DIENSTE:
		var k: Button = p._knopf(p._haupt.monitor.ansicht, d[1])
		p._soll("Kino: Knopf " + d[1], k != null and k.is_visible_in_tree() and k.icon != null)
	p._soll("Kino: ARD und Netflix starten direkt", app.dienst("ard").get("web", "") == "https://www.ardmediathek.de" and app.dienst("netflix").get("web", "") == "https://www.netflix.com", [app.dienst("ard"), app.dienst("netflix")])
	p._soll("Kino: YouTube in der Fernsehfassung", app.YOUTUBE.eintrag().id == "youtube" and app.YOUTUBE.ID in app.YOUTUBE.eintrag().befehl, app.dienst("youtube"))
	if OS.get_environment("FO_BILD"):
		p._haupt.monitor.ansicht.get_texture().get_image().save_png(OS.get_environment("FO_BILD"))
	var e: Dictionary = Kino.filme()[0]
	app._oeffnen(e)
	await p._warte(1.0)
	p._soll("Kino: Rückmeldung möglich", is_instance_valid(app._feld))
	var b: Button = p._knopf(p._haupt.monitor.ansicht, "Hier ansehen")
	await p._klick_auf(p._haupt.monitor, b)
	await p._warte_auf(func() -> bool: return Kino.film.laeuft(), 10.0)
	Kino.film.lautstaerke = 0.0
	p._soll("Kino: läuft auch auf dem Chef-PC", Kino.film.laeuft() and app._film.is_visible_in_tree() and Kino.schirm() == p._haupt.monitor, Kino.film.zustand)
	await p._warte(0.6)
	p._haupt.monitor.zeigen(Vector2(900, 500))         # auf das Bild zeigen: Die Leiste erscheint
	p._haupt.monitor.zeigen(Vector2(940, 520))
	await p._warte(0.2)
	var weg: Button = p._knopf(p._haupt.monitor.ansicht, "Beenden")
	p._soll("Kino: Knopf zum Verlassen ist da", weg != null and weg.is_visible_in_tree())
	UI.leeren(os._hinweise)                            # die Mitteilung zum neuen Film liegt sonst über dem Knopf
	await p._warte(0.1)
	await p._klick_auf(p._haupt.monitor, weg)
	await p._warte(0.4)
	p._soll("Kino: verlassen", not app._film.visible and not Kino.film.laeuft())
	Kino.gewaehlt = e
	p._soll("Kino: leere Rückmeldung geht nicht", Kino.zurueckmelden("  ") != "")
	os.nach_hause()


func _modelle() -> void:
	var h: Node3D = p._haupt
	var haus := Galerie.hausmodell()
	p._soll("Modelle: Beispiel ist dabei", not haus.is_empty() and FileAccess.file_exists(haus.pfad))
	if haus.is_empty():
		return
	var a := Modell.pruefen(haus.pfad)
	p._soll("Modelle: Angaben ohne Laden", int(a.get("dreiecke", 0)) > 1000 and int(a.get("stoffe", 0)) > 2, a)
	var m := await Modell.laden(haus.pfad)
	p._soll("Modelle: geladen", m.get("teile", []).size() > 3 and absf((m.kasten as AABB).size.y - 0.32) < 0.06, m.get("kasten"))
	# Fremde Dateien
	var o := ProjectSettings.globalize_path("user://")
	var schreib := func(n: String, j: Dictionary) -> String:
		var t := JSON.stringify(j).to_utf8_buffer()
		while t.size() % 4:
			t.append(32)
		var b := PackedByteArray()
		b.resize(20)
		b.encode_u32(0, 0x46546c67)
		b.encode_u32(4, 2)
		b.encode_u32(8, 20 + t.size())
		b.encode_u32(12, t.size())
		b.encode_u32(16, 0x4e4f534a)
		b.append_array(t)
		var f := FileAccess.open(o.path_join(n), FileAccess.WRITE)
		f.store_buffer(b)
		f.close()
		return o.path_join(n)
	var netz := {"asset": {"version": "2.0"}, "nodes": [{"mesh": 0}], "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}], "accessors": [{"count": 300}]}
	p._soll("Modelle: Verweise auf andere Dateien sind gesperrt", "andere Dateien" in String(Modell.pruefen(schreib.call("a.glb", netz.merged({"buffers": [{"uri": "/etc/passwd", "byteLength": 9}]}))).get("fehler", "")) and "andere Dateien" in String(Modell.pruefen(schreib.call("b.glb", netz.merged({"images": [{"uri": "file:///etc/passwd"}]}))).get("fehler", "")))
	p._soll("Modelle: gepackte Dateien werden erklärt", "Kompression" in String(Modell.pruefen(schreib.call("c.glb", netz.merged({"extensionsRequired": ["KHR_draco_mesh_compression"]}))).get("fehler", "")))
	p._soll("Modelle: riesige Dateien werden abgelehnt", "zu groß" in String(Modell.pruefen(schreib.call("d.glb", netz.merged({"accessors": [{"count": 90000000}]}, true))).get("fehler", "")))
	var leer := FileAccess.open(o.path_join("e.glb"), FileAccess.WRITE)
	leer.store_string("Das ist kein Modell, nur etwas Text zum Ausprobieren.")
	leer.close()
	p._soll("Modelle: falsche Datei wird abgelehnt", (await Modell.laden(o.path_join("e.glb"))).has("fehler"))
	# Projekt und Galerie
	Team.projekt_neu("Modellprobe", "modell")
	Projekt.schreiben(Team.projekt, "Lea/modell-knetfigur.glb", FileAccess.get_file_as_bytes(haus.pfad))
	var gemeldet := []
	var merken := func(e: Dictionary) -> void: gemeldet.append(e)
	Galerie.neues_modell.connect(merken)
	p._soll("Modelle: ohne Datei kein Modell", Team.modell_vorlegen("Lea/gibt-es-nicht.glb", "x", "fertig") != "")
	p._soll("Modelle: vorgelegt, Chef erfährt davon", Team.modell_vorlegen("Lea/modell-knetfigur.glb", "Kleiner Held", "fertig") == "" and gemeldet.size() == 1 and gemeldet[0].titel == "Kleiner Held", gemeldet)
	Galerie.neues_modell.disconnect(merken)
	p._soll("Modelle: Team sitzt im Studio", Team.im_studio() and Mitarbeiter.raum_von(2) == "atelier" and Team.rollen() == Team.ROLLEN_MODELL)
	h.spieler.setzen("galerie")
	await p._warte(1.0)
	var b: Modellbuehne = h.einrichtung._knoten.galerie.find_children("*", "Modellbuehne", true, false)[0]
	await p._warte_auf(func() -> bool: return b.projektion.modell.size() > 0 and b.projektion.aufbau() >= 1.0, 20.0)
	p._soll("Modelle: neuestes steht von selbst auf der Bühne", Galerie.gewaehlt.get("titel", "") == "Kleiner Held" and b.projektion.modell.size() > 0, Galerie.gewaehlt.get("titel", ""))
	await p._warte_auf(func() -> bool: return b.sockel[0].modell.size() > 0, 15.0)
	p._soll("Modelle: und klein auf dem ersten Sockel", b.sockel[0].modell.size() > 0)
	var hoch := (Galerie.modell.kasten as AABB).size.y
	var breit := Vector2((Galerie.modell.kasten as AABB).size.x, (Galerie.modell.kasten as AABB).size.z).length()
	p._soll("Modelle: passend vergrößert", absf(maxf(hoch * b.projektion.faktor / Modellbuehne.PLATZ.y, breit * b.projektion.faktor / Modellbuehne.PLATZ.x) - 1.0) < 0.01, hoch * b.projektion.faktor)
	Galerie.setze("echte_groesse", true)
	p._soll("Modelle: echte Größe", is_equal_approx(b.projektion.faktor, 1.0), b.projektion.faktor)
	Galerie.setze("gross", 0.5)
	for x: Array in Projektion.ARTEN:
		Galerie.setze("art", x[0])
		await p._warte(0.3)
	Galerie.setze("art", "echt")
	p._soll("Modelle: alle Ansichten", b.projektion.art == "echt" and not b.projektion._stoffe.is_empty())
	Galerie.setze("drehen", false)
	var w := b.projektion._dreh.rotation.y
	b.projektion.gedreht(0.7)
	await p._warte(0.3)
	p._soll("Modelle: von Hand gedreht, sonst steht es still", absf(wrapf(b.projektion._dreh.rotation.y - w, -PI, PI) - 0.7) < 0.01, b.projektion._dreh.rotation.y - w)
	Galerie.setze("drehen", true)
	p._soll("Modelle: Projektion leuchtet in den Raum", (h.welt._schein.galerie as Vector3).length() > 0.05, h.welt._schein.galerie)
	h.spieler.setzen("chef")
	p._os.oeffnen("modelle")
	await p._warte(1.5)
	p._soll("Modelle: App zeigt Liste und Rückmeldung", p._os.offen.info.id == "modelle" and p._os.offen.find_children("*", "TextEingabe", true, false).size() == 1, [p._os.offen.info.id, p._os.offen._wahl._e, p._os.offen.find_children("*", "TextEingabe", true, false).size(), Schirm.zeigt(p._os.offen._wahl)])
	p._os.nach_hause()
	var id := String(Team.projekt.id)
	Team.projekt_art("film")
	p._soll("Modelle: aus dem Projekt wird ein Film, die Dateien bleiben", Team.projekt.id == id and Team.art() == "film" and Galerie.modelle().any(func(e: Dictionary) -> bool: return e.projekt == id))
	Galerie.leeren()


func _team() -> void:
	var h: Node3D = p._haupt
	var b: Belegschaft = h.einrichtung.belegschaft
	for m in Team.alle():
		Team.entlassen_(m.id)
	Engine.time_scale = 6.0
	await p._warte_auf(func() -> bool: return b.leute.is_empty(), 60.0)
	Team.projekt = Projekt.finden(probe.id)
	Team.projekt_geaendert.emit()
	var m := Team.einstellen({"rolle": "2D-Animation", "anbieter": "anthropic", "name": "Trick", "platz": 5})
	if m == null:
		Engine.time_scale = 1.0
		p._soll("Kino: Einstellung klappt (vorher Teil claude laufen lassen)", false, Team.letzter_fehler)
		return
	var f := b.figur(m.id)
	p._soll("Kino: kommt mit dem Aufzug auf Etage 44", f != null and Grundriss.etage_bei(f.position.z) == "44" and m.raum() == "atelier", f.position if f else null)
	await p._warte_auf(func() -> bool: return f.sitzt, 60.0)
	await p._warte(1.5)
	p._soll("Kino: sitzt im Animationsstudio", f.sitzt and f.position.distance_to(h.welt.lage("atelier_platz5").origin) < 0.4, f.position)
	h.spieler.setzen("atelier")
	await p._warte(1.0)
	var schirme: Array = h.einrichtung._schirme.atelier
	p._soll("Kino: Bildschirm am Platz zeigt die Arbeit", schirme.any(func(s: Schirm) -> bool: return s.ansicht.find_children("*", "ArbeiterSchirm", true, false).any(func(x: ArbeiterSchirm) -> bool: return x.platz == 5 and x.m == m)))
	b.besuchen(m)
	await p._warte_auf(func() -> bool: return b.leute[m.id].wo == "besuch", 90.0)
	p._soll("Kino: fährt mit einer Frage ins Chefbüro", Grundriss.zimmer(Vector2(f.position.x, f.position.z)) == "chef", f.position)
	b._zurueck_vom_besuch(m)
	await p._warte_auf(func() -> bool: return b.leute[m.id].wo == "platz" and f.sitzt, 90.0)
	p._soll("Kino: und wieder zurück ins Studio", Grundriss.zimmer(Vector2(f.position.x, f.position.z)) == "atelier", f.position)
	Team.projekt_neu("Doch ein Spiel")
	await p._warte_auf(func() -> bool: return b.leute[m.id].wo == "platz" and f.sitzt and Grundriss.etage_bei(f.position.z) == "42", 90.0)
	p._soll("Kino: beim Spiel zieht das Team zurück in den Teamraum", Grundriss.zimmer(Vector2(f.position.x, f.position.z)) == "team_ost", f.position)
	Team.entlassen_(m.id)
	await p._warte_auf(func() -> bool: return b.leute.is_empty(), 60.0)
	Engine.time_scale = 1.0
