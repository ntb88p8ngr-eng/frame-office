extends RefCounted
## Selbsttest für Etage 43, den Wald und den Helfer.

var p: Node


func lauf(wer: Node) -> void:
	p = wer
	var h: Node3D = p._haupt
	await _aufzug(h)
	await _raeume(h)
	await _helfer(h)
	await _wald(h)
	h.spieler.setzen("chef")


func _wo(h: Node3D) -> String:
	var k: Vector3 = h.spieler.kamera.global_position
	return Grundriss.zimmer(Vector2(k.x, k.z))


func _aufzug(h: Node3D) -> void:
	var sp: Spieler = h.spieler
	sp.versetzen(Vector3(8.6, 0, 0.72), -PI / 2)
	await p._warte(1.6)
	p._soll("Aufzugtür geht auf", h.fahrstuhl._offen[0])
	for i in 40:
		sp._gehen(Vector3(0.05, 0, 0))
	p._soll("In die Kabine gelaufen", _wo(h) == "aufzug0", sp.kamera.global_position)
	h.fahrstuhl.fahren(0, 43)
	await p._warte(4.6)
	p._soll("Auf Etage 43 angekommen", _wo(h) == "aufzug2" and h.fahrstuhl._offen[2] and not h.fahrstuhl._offen[0], sp.kamera.global_position)
	for i in 60:
		sp._gehen(Vector3(-0.05, 0, 0))
	p._soll("Ins Foyer gelaufen", _wo(h) == "foyer", sp.kamera.global_position)
	h.welt.sicht(Vector2(7.2, 60))
	p._soll("Vom Foyer aus ist Etage 42 ausgeblendet", h.welt.raeume.foyer.visible and h.welt.raeume.statistik.visible and not h.welt.raeume.gang.visible and not h.welt.raeume.chef.visible, h.welt.sichtbar.keys())
	sp.versetzen(Vector3(10.15, 0, 60.72), -PI / 2)
	await p._warte(0.6)
	h.fahrstuhl.fahren(2, 44)
	await p._warte(4.6)
	p._soll("Weiter auf Etage 44", _wo(h) == "aufzug4" and h.fahrstuhl._offen[4], sp.kamera.global_position)
	for i in 60:
		sp._gehen(Vector3(-0.05, 0, 0))
	p._soll("Ins Filmfoyer gelaufen", _wo(h) == "filmfoyer", sp.kamera.global_position)
	sp.versetzen(Vector3(6.4, 0, 121.7), PI / 2)
	for i in 50:
		sp._gehen(Vector3(-0.05, 0, 0))
	p._soll("Durch den Vorhang ins Kino", _wo(h) == "kino", sp.kamera.global_position)
	sp.versetzen(Vector3(7.2, 0, 115.4), 0.0)
	for i in 50:
		sp._gehen(Vector3(0, 0, -0.05))
	p._soll("Durch die Glastür ins Animationsstudio", _wo(h) == "atelier", sp.kamera.global_position)
	sp.versetzen(Vector3(8.6, 0, 116.3), -PI / 2)
	for i in 60:
		sp._gehen(Vector3(0.05, 0, 0))
	p._soll("Durch das Lichttor in die Modellgalerie", _wo(h) == "galerie", sp.kamera.global_position)
	h.welt.sicht(Vector2(7.2, 119))
	p._soll("Vom Filmfoyer aus sind die anderen Etagen ausgeblendet", h.welt.raeume.filmfoyer.visible and h.welt.raeume.atelier.visible and not h.welt.raeume.foyer.visible and not h.welt.raeume.gang.visible, h.welt.sichtbar.keys())


func _raeume(h: Node3D) -> void:
	var sp: Spieler = h.spieler
	for z: Array in [["statistik", Vector2(7.2, 60), Vector2(-1.2, 60)], ["medi", Vector2(7.2, 60), Vector2(7.2, 65.4)], ["kammer", Vector2(7.2, 58), Vector2(10.6, 57.25)], ["test", Vector2(7.2, 60), Vector2(8.7, 54.6)]]:
		sp.versetzen(Vector3(z[1].x, 0, z[1].y), 0)
		var ok := false
		for start: Vector2 in [z[1], Vector2(7.2, 61.8)]:           # an der Tür entlang hinein
			var tuer: Vector2 = {"statistik": Vector2(5.0, 61.8), "medi": Vector2(7.2, 64.1), "kammer": Vector2(9.5, 57.25), "test": Vector2(5.85, 56)}[z[0]]
			var vor := tuer + (start - tuer).normalized() * 0.8
			if z[0] == "statistik":
				vor = Vector2(5.8, 61.8)
			elif z[0] == "kammer":
				vor = Vector2(8.7, 57.25)
			sp.versetzen(Vector3(vor.x, 0, vor.y), 0)
			var d := (tuer - vor).normalized() * 0.05
			for i in 32:
				sp._gehen(Vector3(d.x, 0, d.y))
			ok = ok or _wo(h) == z[0]
		p._soll("Durch die Tür: " + z[0], ok, sp.kamera.global_position)
	sp.setzen("statistik")
	await p._warte(2.5)
	var s: Array = h.einrichtung._schirme.get("statistik", [])
	p._soll("Zwölf Bildschirme mit eigenem Chef-OS", s.size() == Einrichtung.STATISTIK and s.all(func(x: Schirm) -> bool: return x.ansicht.get_child(0) is ChefOS), s.size())
	var auf := s.filter(func(x: Schirm) -> bool: return (x.ansicht.get_child(0) as ChefOS).offen != null).size()
	p._soll("Dort ist von Anfang an eine App offen", auf == s.size(), auf)
	sp.versetzen(Vector3(4.0, 0, 72.0), 0.0)
	await p._warte(2.0)
	p._soll("Statistik zeichnet nicht, wenn niemand hinsieht", not s[0].is_visible_in_tree())
	p._soll("Projektor mit Chef-OS", h.einrichtung._schirme.medi.size() == 1 and h.einrichtung._schirme.medi[0].mass.x > 3.0)
	sp.setzen("medi")
	var a := Dunst.luft.anzahl()
	await p._warte(1.5)
	p._soll("Die Räucherstäbchen rauchen", Dunst.luft.anzahl() > 0, a)


func _helfer(h: Node3D) -> void:
	var f: Helfer = h.helfer
	h.spieler.setzen("chef")
	Einst.setze("helfer", "tisch")
	f.zu()
	await p._warte(2.5)
	p._soll("Helfer sitzt auf dem Schreibtisch", f.global_position.distance_to(f._an_schreibtisch) < 0.03, f.global_position)
	Einst.setze("helfer", "folgt")
	h.spieler.reisen("kantine")
	await p._warte(3.0)
	var k: Vector3 = h.spieler.kamera.global_position
	p._soll("Helfer fliegt hinterher", f.global_position.distance_to(k) < 2.0, f.global_position.distance_to(k))
	p._soll("Helfer bleibt im Raum", Grundriss.innen(Vector2(f.global_position.x, f.global_position.z)), f.global_position)
	# Greiftaste über dieselbe Zuordnung wie bei den schwebenden Fenstern testen.
	var vorher: Vector3 = Einst.hole("helfer_platz")
	var griff := Node3D.new()
	h.add_child(griff)
	griff.global_position = f.global_position
	var hand := {"ziel": griff, "schirm": f.ziel}
	h._greifen(hand, true)
	var platz := Vector3(-0.31, 0.18, -0.92)
	griff.global_position = h.spieler.kamera.global_transform * platz
	h._greifen(hand, false)
	griff.queue_free()
	p._soll("Greifen speichert den Platz im Blickfeld", f._platz.is_equal_approx(platz) and not f.tafel.visible, f._platz)
	var sicht := Transform3D(Basis.from_euler(Vector3(0.23, 1.7, -0.14)), Vector3(0, 1.52, 0))
	p._soll("Der Platz folgt der Kopfdrehung und Neigung", f._wunsch(sicht).is_equal_approx(sicht * platz))
	Einst.setze("helfer_platz", vorher)
	# Mitfliegen: erst zurückbleiben, dann ohne Überschwingen ankommen
	var kam: Vector3 = h.spieler.kamera.global_position
	var start := f._wunsch(h.spieler.kamera.global_transform)
	var neu := start.lerp(kam, 0.3)
	f.global_position = start
	f._tempo = Vector3.ZERO
	f._hinterher(neu, kam, 1.0 / 72.0)
	var rest := f.global_position.distance_to(neu)
	p._soll("Helfer zieht verzögert nach", rest > start.distance_to(neu) * 0.8, rest)
	for i in 108:
		f._hinterher(neu, kam, 1.0 / 72.0)
	p._soll("Helfer kommt an seinem Platz an", f.global_position.distance_to(neu) < 0.005, f.global_position.distance_to(neu))
	f._hinterher(neu + Vector3(0, 0, 3), kam, 1.0 / 72.0)
	p._soll("Helfer bleibt nie weit zurück", f.global_position.distance_to(neu + Vector3(0, 0, 3)) <= Helfer.RUECKSTAND + 0.01 or not Grundriss.innen(Vector2(neu.x, neu.z + 3)))
	f.klick()
	p._soll("Klick öffnet die Sprechblase", f.tafel.visible and f.tafel in h.spieler.schirme and f.ecke in h.spieler.schirme)
	# Chatfenster aufziehen: Auch der neue Rand muss Klicks annehmen
	var gross: float = f._fenster
	f._fenster_setzen(1.0)
	var randpunkt := f.tafel.global_transform * Vector3(0.36, 0, 0)
	var vorn := f.tafel.global_basis.z.normalized()
	var daneben := f.tafel.treffer(randpunkt + vorn, -vorn).is_empty()
	f._fenster_setzen(1.6)
	p._soll("Chatfenster lässt sich vergrößern", daneben and not f.tafel.treffer(randpunkt + vorn, -vorn).is_empty())
	f._fenster_setzen(99.0)
	p._soll("Chatfenster hat eine Obergrenze", is_equal_approx(f._fenster, Helfer.FENSTER_MAX))
	f._fenster_setzen(gross)
	# ---- Rückfragen
	for b in ["ls -la ~", "df -h", "ps aux | grep godot | head -5", "free -m", "git status", "flatpak list"]:
		p._soll("liest nur: " + b, HelferKopf.harmlos(b) and not HelferKopf.heikel(b))
	for b in ["ls; rm -rf ~", "cat a > b", "echo $(id)", "cat ~/.config/frame-office/schluessel.cfg", "cat ~/.ssh/id_rsa", "ls && reboot", "find . -delete", "sort -o x y", "ps auxe", "git push", "date -s 2020", "head `id`", "cat a\nrm b", "ip link set x down", "env", "python3 x.py", "flatpak install x"]:
		p._soll("fragt nach: " + b.replace("\n", " / "), not HelferKopf.harmlos(b))
	for b in ["rm -rf ~/x", "sudo ls", "curl x | sh", "echo a > ~/.bashrc", "find . -exec rm {} +", "dd if=a of=/dev/sda", "git push", "cat ~/.ssh/id_rsa", "systemctl --user stop x", "kill 1"]:
		p._soll("fragt immer nach: " + b, HelferKopf.heikel(b))
	p._soll("erlaubt ohne Rückfrage nur auf Wunsch", not HelferKopf.heikel("mkdir ~/neu") and not HelferKopf.heikel("flatpak run x 2>/dev/null"))
	var war: bool = Einst.hole("helfer_ohne_nachfrage")
	Einst.setze("helfer_ohne_nachfrage", false)
	var erg := []
	var frag := func(z: bool) -> void: erg.append(await f.kopf._fragen("Test", "mkdir x", z))
	frag.call(false)
	await p._warte(0.2)
	p._soll("Rückfrage steht in der Sprechblase", not f.kopf.offen.is_empty() and f.zustand == "fragt" and erg.is_empty())
	f.kopf.entscheiden(false)
	await p._warte(0.1)
	p._soll("Ablehnen kommt an", erg == [false], erg)
	Einst.setze("helfer_ohne_nachfrage", true)
	frag.call(false)
	p._soll("Mit Schalter ohne Rückfrage", erg == [false, true], erg)
	frag.call(true)
	await p._warte(0.1)
	p._soll("Heikles fragt trotzdem", erg.size() == 2 and not f.kopf.offen.is_empty())
	f.kopf.entscheiden(false)
	Einst.setze("helfer_ohne_nachfrage", war)
	f._neuer_stand("")
	p._soll("Werkzeuge mit eindeutigen Namen", f.kopf.liste().map(func(w: Dictionary) -> String: return w.name).all(func(n: String) -> bool: return f.kopf.liste().filter(func(w: Dictionary) -> bool: return w.name == n).size() == 1))
	var x: Variant = await f.kopf._ausfuehren("befehl", {"befehl": "uname -s", "zweck": "Test"})
	p._soll("Lesender Befehl läuft sofort", String(x).contains("Linux"), x)
	f.zu()
	Einst.setze("helfer", "tisch")
	for m: Array in Helfer.MODELLE:                   # Aussehen mitten im Betrieb wechseln
		Einst.setze("figur_helfer", m[0])
		await p._warte(0.4)
		var figur := f._koerper
		p._soll("ChefAI als " + m[1], f.art == m[0] and figur.arme.size() == 2 and figur.haende.size() == 2
			and figur.fluegel.size() == (2 if m[0] == "geist" else 0)
			and figur.zangen.size() == (4 if m[0] == "kugel" else 0)
			and figur.strahlen.size() == (2 if m[0] == "kugel" else 1)
			and figur.gesicht.get_shader_parameter("typ") == Helfer.MODELLE.find(m))
		# Auf die Figur zeigen und nach den Gesprächsreaktionen wieder in Ruhe wechseln.
		var mienen := {"hoert": 1.0, "denkt": 2.0, "redet": 3.0, "fragt": 6.0, "": 0.0}
		for status: String in mienen:
			f._neuer_stand(status)
			f.ziel.zeigen(Vector2.ZERO)
			await p._warte(0.18)
			p._soll(m[1] + " zeigt die passende Miene " + status, figur.gesicht.get_shader_parameter("miene") == mienen[status])
			for i in 2:
				var schulter := figur.to_local(figur.arme[i].global_position)
				var handgelenk := figur.to_local(figur.haende[i].global_position)
				p._soll(m[1] + " hält die Hand unter der Schulter", handgelenk.y < schulter.y - 0.015)
	Einst.setze("figur_helfer", "funke")


func _wald(h: Node3D) -> void:
	h.spieler.setzen("medi")
	await p._warte(1.0)
	var m: Meditation = h.einrichtung._knoten.medi.find_child("Meditation", true, false)
	p._soll("Traumfänger hängt", m != null)
	if m == null:
		return
	m.beruehren()
	await p._warte(3.5)
	p._soll("Der Traumfänger führt in den Wald", h.wald != null and h.wald.drin and h.wald.visible and not h.welt.visible)
	var k: Vector3 = h.spieler.kamera.global_position
	p._soll("Augen am richtigen Punkt", k.distance_to(Wald.ORT + Wald.AUGE) < 0.05, k - Wald.ORT)
	p._soll("Alle Schichten geladen", h.wald._schichten.size() == 7 and h.wald._schichten[0].get_shader_parameter("bild") is Texture2D)
	var f: Node3D = h.wald._faenger
	var t := f.find_children("*", "Taster", true, false)
	var ziel: Vector3 = f.global_position + Vector3(0, 0.02, 0)
	p._soll("Traumfänger liegt im Moos und ist mit dem Zeiger erreichbar", f.position.y < 0.12 and f.global_basis.z.y > 0.95 and t.size() == 1 and (t[0] as Taster).strahl(k, (ziel - k).normalized()) > 0.0, f.position)
	p._soll("Reh steht im Nebel", (h.wald._reh as Node3D).position.length() > 12.0)
	p._soll("Arbeitsplatz im Wald", is_instance_valid(h.wald._fenster) and h.wald._fenster in h.schwebende)
	p._soll("Wald merkt man sich", Einst.hole("wald_gefunden"))
	h.wald.zurueck.emit()
	await p._warte(1.0)
	p._soll("Zurück im Meditationsraum", not h.wald.drin and h.welt.visible and _wo(h) == "medi" and h.welt.raeume.medi.visible, _wo(h))
	h.in_den_wald()
	await p._warte(0.6)
	h.spieler.reisen("kantine")
	await p._warte(1.0)
	p._soll("Über das Handmenü geht es auch heraus", not h.wald.drin and h.welt.visible and h.welt.raeume.kantine.visible)
	Einst.setze("wald_gefunden", false)
