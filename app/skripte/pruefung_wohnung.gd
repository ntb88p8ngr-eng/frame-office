extends RefCounted
## Selbsttest für die Tiefgarage und das Apartment: Aufzug, Wagen, Hinfahrt, Räume, Spiegel, Heimweg.

var p: Node
var h: Node3D


func lauf(wer: Node) -> void:
	p = wer
	h = p._haupt
	var sp: Spieler = h.spieler
	var w: Welt = h.welt
	var vorher: bool = Einst.hole("heim_gefunden")
	p._soll("Apartment steht vorher nicht im Reisemenü", vorher or not Grundriss.orte.keys().any(func(o: String) -> bool: return o.begins_with("wohnung")), Grundriss.orte.keys())
	p._soll("Apartment ist beim Start noch nicht geladen", not Wohnung.steht() and not w.raeume.has("wohnen"))
	# Mit dem Aufzug hinunter
	sp.versetzen(Vector3(10.15, 0, 0.72), -PI / 2)
	await p._warte(0.6)
	h.fahrstuhl.fahren(0, 45)
	await p._warte(4.6)
	p._soll("Aufzug hält in der Tiefgarage", _wo() == "aufzug6" and h.fahrstuhl._offen[6], sp.kamera.global_position)
	for i in 60:
		sp._gehen(Vector3(-0.05, 0, 0))
	p._soll("In die Garage gelaufen", _wo() == "garage", sp.kamera.global_position)
	w.sicht(Vector2(7.7, 179.6))
	p._soll("Unten ist vom Büro nichts zu sehen", w.raeume.garage.visible and not w.raeume.gang.visible and not w.raeume.filmfoyer.visible, w.sichtbar.keys())
	p._soll("Unter der Erde scheint kein Himmel durch", w._umgebung.background_mode == Environment.BG_COLOR)
	for i in 8:                                    # früher lagen die Flügel vor dem Rahmen und offen auf denen der Nachbartür
		var t: MeshInstance3D = w._tueren[i][0]
		var weite: Vector2 = (t.material_override as ShaderMaterial).get_shader_parameter("oeffnung")
		var z: float = Fahrstuhl._kabine(i).z
		p._soll("Aufzugtür %d bleibt in ihrem Rahmen" % i, is_equal_approx(t.position.x, Welt.TUER_X) and absf(weite.x - z + 0.584) < 0.01 and absf(weite.y - z - 0.584) < 0.01, [t.position, weite])
	p._soll("Unten wird das Apartment schon geladen", Wohnung._vorrat.size() == Wohnung.dateien().size())
	# Der Wagen
	var o := Vector3(6.2, 1.55, 179.0)
	var ziel: Vector3 = Wohnung.jetzt._wagen.global_position
	p._soll("Der weiße Wagen lässt sich vom Aufzug aus antippen", Wohnung.jetzt._wagen.an and Wohnung.jetzt._wagen.strahl(o, (ziel - o).normalized()) > 1.0, ziel)
	p._soll("Vor dem Wagen ist Platz", Grundriss.frei(Vector2(Wohnung.HALT.x, Wohnung.HALT.z), 0.3) and not Grundriss.frei(Vector2(ziel.x, ziel.z)))
	Wohnung.jetzt.einsteigen()
	for i in 200:
		await p._warte(0.1)
		if Wohnung.steht() and _wo() == "wohnen" and not Wohnung.jetzt._unterwegs:
			break
	p._soll("Antippen bringt ins Apartment", _wo() == "wohnen", sp.kamera.global_position)
	await p._warte(0.6)
	w.sicht(Vector2(sp.kamera.global_position.x, sp.kamera.global_position.z))
	p._soll("Dort sieht man die Aussicht des Originals", Wohnung.jetzt._aussicht.visible and w.raeume.wohnen.visible and not w.raeume.garage.visible, w.sichtbar.keys())
	p._soll("Wände und Decken des Apartments sind immer zusammen da", w._rohbau != null and w._rohbau.visible and w._rohbau.get_child_count() > 12)
	p._soll("Jetzt steht es im Reisemenü", Einst.hole("heim_gefunden") and Grundriss.orte.has("wohnung") and Grundriss.orte.has("wohnung_pc"))
	for r in Grundriss.HEIM:
		p._soll("Raum steht mit Licht: " + r, w.raeume.has(r) and w._stoffe.has(r) and (r == "balkon" or h.lebendig.schalter.has(r)))
	var s: Array = h.einrichtung._schirme.get("wohnen", [])
	p._soll("Fernseher und beide Monitore laufen mit eigenem Chef-OS", s.size() == 3 and s.all(func(x: Schirm) -> bool: return x.ansicht.get_child(0) is ChefOS), s.size())
	p._soll("Möbel und Pflanzen sind die des Originals", ["Fenstergarten", "Modulsofa", "Tower_Glas_und_RGB", "Fruehstuecksinsel"].all(func(n: String) -> bool: return w.raeume.wohnen.find_child(n, true, false) is MeshInstance3D))
	await _schreibtisch(s)
	await _hochkant(s)
	p._soll("Hinter den Badspiegeln steht das Bad gespiegelt", w.raeume.bad.has_node("Spiegelbad") and is_equal_approx((w.raeume.bad.get_node("Spiegelbad") as Node3D).basis.z.z, -1.0))
	# Wege in alle Räume
	for z: Array in [["schlafen", Vector2(8.2, 240.2)], ["bad", Vector2(8.3, 242.5)], ["balkon", Vector2(4.8, 235.0)]]:
		var weg := Grundriss.weg(Vector2(6.0, 242.3), z[1])
		p._soll("Zu Fuß erreichbar: " + z[0], weg.size() >= 2 and _begehbar(weg), weg)
	for z: String in ["wohnen", "schlafen", "bad", "balkon"]:
		p._soll("Sitzplatz im Raum: " + z, h.sitze.plaetze.any(func(x: Dictionary) -> bool: return x.raum == z))
	# Plattenspieler ohne andere Musik
	if Medien.jetzt.is_empty():
		var t: Taster = Wohnung.jetzt.find_children("*", "Taster", true, false).filter(func(x: Taster) -> bool: return x.weite == 3.0 and x.mass.is_equal_approx(Vector3(0.36, 0.14, 0.44)))[0]
		t.gedrueckt.emit(null, Vector3.ZERO)
		p._soll("Plattenspieler läuft auf Antippen", Wohnung.jetzt._dreht)
		t.gedrueckt.emit(null, Vector3.ZERO)
		p._soll("und hält wieder an", not Wohnung.jetzt._dreht)
	# Durch die Tür zurück
	sp.versetzen(Vector3(6.4, 0, 242.6), PI)
	await p._warte(0.3)
	p._soll("Die Wohnungstür lässt sich antippen", Wohnung.jetzt._tuer.an and Wohnung.jetzt._tuer.strahl(sp.kamera.global_position, Vector3(0, -0.2, 1).normalized()) > 0.0)
	Wohnung.jetzt.hinunter()
	await p._warte(1.0)
	w.sicht(Vector2(sp.kamera.global_position.x, sp.kamera.global_position.z))
	p._soll("Durch die Tür geht es zurück zum Wagen", _wo() == "garage" and not Wohnung.jetzt._aussicht.visible, sp.kamera.global_position)
	# Aus dem Reisemenü direkt
	sp.reisen("wohnung_sofa")
	await p._warte(0.8)
	p._soll("Reisemenü führt aufs Sofa", _wo() == "wohnen" and sp.kamera.global_position.y < 1.5, sp.kamera.global_position)
	Einst.setze("heim_gefunden", vorher)
	sp.setzen("chef")
	await p._warte(0.8)


## Der Rechner im Apartment: gebogener Monitor, Tastatur und Maus des Originals bedienen sein Chef-OS
func _schreibtisch(schirme: Array) -> void:
	var sp: Spieler = h.spieler
	sp.setzen("wohnung_pc")
	await p._warte(0.8)
	var pc: Bogenschirm = schirme.filter(func(x: Schirm) -> bool: return x is Bogenschirm)[0]
	var o: ChefOS = pc.ansicht.get_child(0)
	p._soll("Am Schreibtisch sitzt man vor dem Monitor", pc.global_position.distance_to(sp.kamera.global_position) < 1.4 and absf(pc.global_position.y - sp.kamera.global_position.y) < 0.2, sp.kamera.global_position)
	p._soll("Monitor gehört zu den bedienbaren Bildschirmen", pc in sp.schirme)
	# Zeigen: Rand und Mitte treffen auf der Wölbung genau
	for u: float in [-0.48, -0.25, 0.0, 0.25, 0.48]:
		var ziel := pc._quad.global_transform * pc._punkt(u * pc.mass.x, 0.1)
		var von := sp.kamera.global_position
		var t := pc.treffer(von, (ziel - von).normalized())
		p._soll("Laser trifft die Wölbung bei %.2f" % u, not t.is_empty() and absf(t.pixel.x / pc.spanne() - (u + 0.5)) < 0.002 and (t.punkt as Vector3).distance_to(ziel) < 0.002, t)
		p._soll("Finger trifft die Wölbung bei %.2f" % u, absf(pc.finger(ziel).get("tiefe", 9.0)) < 0.002)
	# Tippen auf der Original-Tastatur
	var feld := LineEdit.new()
	feld.position = Vector2(300, 200)
	feld.size = Vector2(700, 60)
	o.add_child(feld)
	sp.aktiv = pc
	var ta: Originaltastatur = Wohnung.jetzt.tastatur
	p._soll("85 Tasten", ta.tasten.size() == 85, ta.tasten.size())
	p._soll("Eingaben gehen an den Monitor darüber", Tischtastatur.ziel_bei(ta.global_position) == pc)
	if feld:
		var warten := Tischtastatur.warten
		Tischtastatur.warten = 60000               # hier dauert ein Bild manchmal länger als die Zeit bis zur Wiederholung
		feld.grab_focus()
		feld.text = ""
		for z: Array in [[KEY_SHIFT, 0], [KEY_H, 0], [KEY_A, 0], [KEY_L, 0], [KEY_L, 0], [KEY_O, 0], [KEY_SPACE, 0], ["ü".to_upper().unicode_at(0), 0], [KEY_Z, 0], [KEY_7, 0]]:
			var n := ta.nummer(z[0] as Key, z[1])
			# über den Ort der Taste, so wie der Finger sie trifft
			var q := ta._ebene.global_transform.affine_inverse() * ta.ort_von(n)
			p._soll("Taste %s liegt, wo sie steht" % OS.get_keycode_string(z[0]), n >= 0 and ta.taste_bei(Vector2(q.x, q.z)) == n)
			ta.druecken(n)
			await p._warte(0.05)
			ta.los(n)
			await p._warte(0.05)
		Tischtastatur.warten = warten
		p._soll("Getippter Text kommt am Monitor an", feld.text == "Hallo üz7", feld.text)
	ta.druecken(ta.nummer(KEY_ENTER))
	await p._warte(0.3)
	p._soll("Die Kappe gibt sichtbar nach", (ta._kappenstoffe[0].get_shader_parameter("druck") as PackedFloat32Array)[ta.nummer(KEY_ENTER)] > 0.9)
	ta.los(ta.nummer(KEY_ENTER))
	# Maus
	var m: Originalmaus = Wohnung.jetzt.maus
	p._soll("Maus steht auf dem Tisch", m.steht() and m.global_position.distance_to(h.welt.lage("maus07").origin) < 0.01, m.global_position)
	m.ziel = pc
	pc.zeigen(Vector2(900, 400))
	m._melden(Vector2(0.02, 0.0))
	p._soll("Maus nach rechts, Zeiger nach rechts", pc._letzte.x > 950.0 and absf(pc._letzte.y - 400.0) < 1.0, pc._letzte)
	feld.queue_free()
	await p._warte(0.3)


## Der zweite Monitor steht hochkant: eigene Startseite, und jede App passt in die Breite
func _hochkant(schirme: Array) -> void:
	var m: Schirm = schirme[2]
	var o: ChefOS = m.ansicht.get_child(0)
	var sp: Spieler = h.spieler
	p._soll("Zweiter Monitor steht hochkant", o.hochkant and o.tief > o.breit * 1.7 and m.mass.y > m.mass.x * 1.7 and m in sp.schirme, m.mass)
	var auge := sp.kamera.global_position
	var t := m.treffer(auge, (m.global_position - auge).normalized())
	p._soll("Laser trifft ihn vom Stuhl aus", not t.is_empty() and (t.pixel as Vector2).distance_to(Vector2(o.breit, o.tief) / 2) < 3.0, t)
	var vorher: Dictionary = (Einst.hole("menue") as Dictionary).duplicate(true)
	p._soll("Startseite im Hochformat", o._start.plan.spalten == 4 and o._start._dock.end.y < o.tief and o._start._dock.end.x < o.breit and o._start._flaeche.position.y > 500.0, o._start._flaeche)
	Startseite.setze("hochkant07", "leiste_ort", "oben")
	p._soll("Anordnen ändert nur diesen Monitor", Startseite.eigenes("hochkant07") and Einst.hole("menue").hash() == vorher.hash())
	Startseite.speichern("hochkant07", {})
	p._soll("Zurücksetzen räumt die eigene Anordnung weg", not Startseite.eigenes("hochkant07") and Einst.hole("menue").hash() == vorher.hash())
	for a: Dictionary in ChefOS.APPS:
		o.oeffnen(a.id)
		await p._warte(0.15)
		var r := Rect2()
		for c in o.offen.get_children():
			if c is Container and c.visible:
				r = r.merge(o._rahmen(o.offen).get_global_transform().affine_inverse() * c.get_global_rect())   # ohne das Federn beim Öffnen
		p._soll("App passt ins Hochformat: " + a.id, r.end.x <= o.breit + 1.0 and r.end.y <= o.tief + 1.0 and r.position.x > -1.0, r)
	o.oeffnen("notizen")
	o._tastatur_zeigen(true)
	await p._warte(0.6)
	var q := o._tastatur.get_global_rect()
	p._soll("Tastatur passt ins Hochformat", q.position.x >= 0.0 and q.end.x <= o.breit and q.end.y <= o.tief and o._tastatur.scale.x > 0.4, q)
	o._tastatur_zeigen(false)
	o.nach_hause()
	await p._warte(0.6)
	p._soll("Zurück zur Startseite", o.offen == null)


func _wo() -> String:
	var k: Vector3 = h.spieler.kamera.global_position
	return Grundriss.zimmer(Vector2(k.x, k.z))


func _begehbar(weg: PackedVector2Array) -> bool:
	for i in range(1, weg.size()):
		var n := maxi(1, ceili(weg[i - 1].distance_to(weg[i]) / 0.1))
		for k in n + 1:
			if Grundriss.platz(weg[i - 1].lerp(weg[i], float(k) / n)) < 0.12:
				return false
	return true
