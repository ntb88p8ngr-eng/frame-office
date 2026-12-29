extends RefCounted
## Selbsttest für die Etage: Sicht, Wege, Licht und die Figuren.

var p: Node


func laufen(wer: Node) -> void:
	p = wer
	var h: Node3D = p._haupt
	var w: Welt = h.welt
	# ---- Orte und Wege
	for o: String in Grundriss.orte:
		var z: Vector3 = Grundriss.orte[o][1]
		var q := Vector2(z.x, z.z)
		p._soll("Ort frei: " + o, Grundriss.orte[o].size() > 4 or Grundriss.freie_stelle(q, 1.0 if Grundriss.orte[o][3] else 0.45) != Vector2.INF, Grundriss.platz(q))
	for z: Array in [["platz0", ""], ["platz3", ""], ["platz1", "team_ost"], ["platz2", "team_ost"], ["platz_leiter", ""], ["treff0", ""], ["treff7", ""], ["kaffee", ""], ["buehne", ""], ["schuessel1", ""]]:
		var t := w.lage(z[0], z[1])
		var ziel := Grundriss.freie_stelle(Vector2(t.origin.x, t.origin.z), 1.4, 0.24)
		var weg := Grundriss.weg(Vector2(8.7, 0.7), ziel)
		p._soll("Weg vom Aufzug: %s %s" % z, weg.size() > 2 and _begehbar(weg), weg)
	p._soll("Weg ins Chefbüro", _begehbar(Grundriss.weg(Vector2(1.0, 9.0), Vector2(-0.95, -2.05))))
	p._soll("Weg ins zweite Chefbüro", _begehbar(Grundriss.weg(Vector2(8.7, 0.7), Vector2(6.1, 32.4))))
	for z: String in ["atelier_platz0", "atelier_platz7", "schnitt1", "wundertrommel"]:
		var t := w.lage(z)
		p._soll("Weg vom Aufzug auf Etage 44: " + z, _begehbar(Grundriss.weg(Vector2(8.7, 120.7), Grundriss.freie_stelle(Vector2(t.origin.x, t.origin.z), 1.8, 0.24))))
	p._soll("Weg in den Kinosaal", _begehbar(Grundriss.weg(Vector2(8.7, 120.7), Vector2(-4.6, 119.5))))
	# ---- Sicht
	var s := Grundriss.sichtbare(Vector2(-0.4, -0.15))
	p._soll("Vom Chef-PC aus bleibt das meiste ausgeblendet", s.has("chef") and s.has("lobby") and not s.has("archiv") and not s.has("kantine") and s.size() <= 8, s.keys())      # durch die offene Tür reicht der Blick bis zum Gang am WC
	s = Grundriss.sichtbare(Vector2(12.0, -7.6))
	p._soll("Toilette: nur der Nachbar", s.has("wc") and s.has("gang_nord") and not s.has("team_west") and not s.has("chef"), s.keys())
	s = Grundriss.sichtbare(Vector2(7.2, 10.0))
	p._soll("Flur: beide Teams", s.has("team_west") and s.has("team_ost") and s.has("gym") and s.has("leiter"), s.keys())
	h.spieler.setzen("kantine")
	await p._warte(1.2)
	p._soll("Cafeteria eingeblendet", w.raeume.kantine.visible and w.raeume.gang.visible)
	p._soll("Hinten in der Cafeteria sieht man die Büros nicht", not Grundriss.sichtbare(Vector2(14.5, -16.0)).has("leiter"), Grundriss.sichtbare(Vector2(14.5, -16.0)).keys())
	# ---- Licht
	w.licht("kantine", 0.0, 0.5)
	p._soll("Licht je Raum", w._stoffe.kantine[0].get_shader_parameter("schalter") == Vector2(0, 0.5) and w._stoffe.gym[0].get_shader_parameter("schalter") == Vector2(1, 1))
	p._soll("Figuren merken das Licht", w.raumlicht("kantine")[0] == Vector3.ZERO)
	w.licht("kantine", 1.0, 1.0)
	# ---- Bewegung
	var sp: Spieler = h.spieler
	sp.versetzen(Vector3(7.2, 0, 11.0), PI / 2)
	for i in 60:
		sp._gehen(Vector3(-0.05, 0, 0))
	p._soll("Durch die Tür ins Team West", Grundriss.zimmer(Vector2(sp.kamera.global_position.x, sp.kamera.global_position.z)) == "team_west", sp.kamera.global_position)
	sp.versetzen(Vector3(7.2, 0, 8.6), PI / 2)
	for i in 60:
		sp._gehen(Vector3(-0.05, 0, 0))
	p._soll("Nicht durch die Glaswand", sp.kamera.global_position.x > 5.0, sp.kamera.global_position)
	sp.setzen("chef")
	await _figuren(h)


func _begehbar(weg: PackedVector2Array) -> bool:
	for i in range(1, weg.size() - 1):
		var n := maxi(1, ceili(weg[i - 1].distance_to(weg[i]) / 0.1))
		for k in range(1 if i > 1 else n, n + 1):
			if Grundriss.platz(weg[i - 1].lerp(weg[i], float(k) / n)) < 0.17:
				return false
	return true


func _figuren(h: Node3D) -> void:
	var b: Belegschaft = h.einrichtung.belegschaft
	for m in Team.alle():
		Team.entlassen_(m.id)
	Engine.time_scale = 6.0
	await p._warte_auf(func() -> bool: return b.leute.is_empty(), 60.0)
	p._soll("Entlassene fahren mit dem Aufzug weg", b.leute.is_empty(), b.leute.size())
	var m := Team.einstellen({"rolle": "Leveldesign", "anbieter": "anthropic", "name": "Probe", "platz": 1})
	p._soll("Einstellung klappt", m != null, Team.letzter_fehler)
	if m == null:
		Engine.time_scale = 1.0
		return
	var f := b.figur(m.id)
	p._soll("Figur steht im Aufzug", f != null and f.position.x > 9.4, f.position if f else null)
	p._soll("Programmname über dem Kopf", b.leute[m.id].schild.text == m.programm, b.leute[m.id].schild.text)
	await p._warte_auf(func() -> bool: return f.sitzt, 60.0)
	await p._warte(1.5)
	for a: Array in Figur.MODELLE:
		var vorher := f.position
		Einst.setze("figur_team", a[0])
		await p._warte(0.3)
		p._soll("Mitarbeiter als " + a[1], f._netz.mesh.get_surface_count() == 2 and f.sitzt and f.position == vorher and (f.modell == a[0] or a[0] == "gemischt"), f.modell)
	Einst.setze("figur_team", "robo")
	p._soll("Sitzt am Platz", f.sitzt and f.position.distance_to(b.leute[m.id].sitzplatz.origin) < 0.1, f.position)
	# Anklicken über den echten Zeigerweg
	h.spieler.setzen("team_west")
	await p._warte(1.0)
	var auge: Vector3 = h.spieler.kamera.global_position
	var z: FigurZiel = b.leute[m.id].ziel
	var kopf := f.global_position + Vector3(0, 1.1, 0)
	p._soll("Zeiger trifft die Figur", not z.treffer(auge, (kopf - auge).normalized()).is_empty())
	p._soll("Figur ist anklickbar", z in h.spieler.schirme)
	z.druecken(true)
	z.druecken(false)
	await p._warte(0.3)
	p._soll("Gespräch geht auf", is_instance_valid(h.einrichtung.gespraech) and h.einrichtung.gespraech in h.spieler.schirme)
	z.druecken(true)
	z.druecken(false)
	await p._warte(0.3)
	p._soll("Gespräch geht zu", not is_instance_valid(h.einrichtung.gespraech))
	# Unbeantwortete Frage: kommt ins Büro und geht nach der Antwort zurück
	Team.fragen(m, "Rot oder Blau?", ["Rot", "Blau"], "test")
	b.besuchen(m)
	await p._warte_auf(func() -> bool: return b.leute[m.id].wo == "besuch", 60.0)
	p._soll("Kommt mit der Frage ins Chefbüro", Grundriss.zimmer(Vector2(f.position.x, f.position.z)) == "chef", f.position)
	Team.antworten(m.id, "Blau")
	await p._warte_auf(func() -> bool: return b.leute[m.id].wo == "platz" and f.sitzt, 60.0)
	p._soll("Geht nach der Antwort zurück", f.sitzt)
	b.besprechung(true)
	await p._warte_auf(func() -> bool: return b.leute[m.id].wo == "treff", 60.0)
	p._soll("Besprechung", Grundriss.zimmer(Vector2(f.position.x, f.position.z)) == "treff", f.position)
	b.besprechung(false)
	Team.entlassen_(m.id)
	await p._warte_auf(func() -> bool: return b.leute.is_empty(), 60.0)
	p._soll("Und wieder weg", b.leute.is_empty())
	Engine.time_scale = 1.0
	h.spieler.setzen("chef")
