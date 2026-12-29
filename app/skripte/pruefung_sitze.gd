extends RefCounted
## Selbsttest für die Sitzplätze: Punkte, Hinsetzen, Teleportbogen, besetzte Stühle, Aufstehen.

var p: Node


func lauf(wer: Node) -> void:
	p = wer
	var h: Node3D = p._haupt
	var s: Sitze = h.sitze
	var sp: Spieler = h.spieler
	p._soll("Sitze: jeder Stuhl und jedes Sofa hat Plätze", s.plaetze.size() == 127, s.plaetze.size())
	var raeume := {}
	var schlecht := []
	for i in s.plaetze.size():
		var q := s.plaetze[i]
		raeume[q.raum] = true
		if Welt.raum_bei(q.ziel) != q.raum or q.ort.y < 0.1 or q.ort.y > (1.1 if q.raum == "kino" else 0.9):         # im Kino stehen die hinteren Reihen auf Stufen
			schlecht.append([i, q.raum, q.ort])
		for j in i:
			if s.plaetze[j].ort.distance_to(q.ort) < 0.3:
				schlecht.append([i, j, q.raum])
	p._soll("Sitze: alle liegen in ihrem Raum und nicht aufeinander", schlecht.is_empty(), schlecht)
	p._soll("Sitze: in allen Räumen", raeume.size() == 19, raeume.keys())
	# Besprechungsraum: ohne Zielen ist nichts zu sehen, beim Zeigen erscheinen die Punkte in der Nähe, dann hinsetzen
	sp.setzen("treff")
	await p._warte(0.6)
	s.set_process(false)                         # die Maus zeigt im Test irgendwohin: Strahlen hier von Hand
	s._belegung()
	var k: Vector3 = sp.kamera.global_position
	var nr := -1
	for i in s.plaetze.size():
		if s.plaetze[i].raum == "treff" and s.frei(i) and s.punkt(i).distance_to(k) > 1.2 and (nr < 0 or s.punkt(i).distance_to(k) < s.punkt(nr).distance_to(k)):
			nr = i
	p._soll("Sitze: im Raum ist ein Platz frei", nr >= 0)
	if nr < 0:
		return
	var r := (s.punkt(nr) - k).normalized()
	var alle := func(von: Vector3, ri: Vector3) -> int: return range(s.plaetze.size()).filter(func(i: int) -> bool: return s._frei[i] and s.angepeilt(i, von, ri, 9.0)).size()
	p._soll("Sitze: nur wohin der Laser zeigt, erscheinen Punkte", s.angepeilt(nr, k, r, 9.0) and not s.angepeilt(nr, k, -r, 9.0) and not s.angepeilt(nr, k, r, 0.5) and alle.call(k, Vector3.UP) == 0 and alle.call(k, r) < 12, [alle.call(k, r), alle.call(k, Vector3.UP)])
	var t := s.am_strahl(k, r)
	p._soll("Sitze: Zeigestrahl trifft den Punkt", t and t[0] == nr and s._taster.strahl(k, r) > 0.0, t)
	s.set_process(true)
	sp.kamera.look_at(s.punkt(nr))
	await p._warte(0.5)
	for i in 12:
		s.zeigen(nr)
		await p.get_tree().process_frame
	p._soll("Sitze: der angepeilte Punkt leuchtet auf", s._hell[nr] > 0.0 and s._punkte.visible)
	s._taster.gedrueckt.emit(null, Vector3.ZERO)
	await p._warte(0.3)
	var o := s.plaetze[nr]
	k = sp.kamera.global_position
	p._soll("Sitze: man sitzt auf dem Stuhl, in Sitzhöhe und richtig herum", Vector2(k.x - o.ziel.x, k.z - o.ziel.z).length() < 0.05 and absf(k.y - o.auge) < 0.02 and absf(angle_difference(sp.kamera.global_rotation.y, o.gier)) < 0.02 and s.aktuell == nr, [k, o.auge])
	await p._warte(0.8)
	p._soll("Sitze: der eigene Punkt verschwindet", s._an[nr] == 0.0 and not s.frei(nr))
	# Teleportbogen rastet ein
	sp.setzen("kantine")
	await p._warte(0.8)
	var stuhl := -1
	for i in s.plaetze.size():
		if s.plaetze[i].raum == "kantine" and s.plaetze[i].art == "stuhl" and s.frei(i) and (stuhl < 0 or s.plaetze[i].ort.distance_to(sp.kamera.global_position) < s.plaetze[stuhl].ort.distance_to(sp.kamera.global_position)):
			stuhl = i
	var von: Vector3 = sp.kamera.global_position + Vector3(0, -0.4, 0)
	var ziel: Vector3 = s.plaetze[stuhl].ort
	var flach := Vector3(ziel.x - von.x, 0, ziel.z - von.z)
	var getroffen := false
	for w in range(-30, 40, 2):                    # irgendein Winkel des Bogens trifft den Stuhl
		var q := flach.normalized() * cos(deg_to_rad(w)) + Vector3(0, sin(deg_to_rad(w)), 0)
		sp._teleport.zielen(von, q, 0.0, s)
		if sp._teleport.sitz == stuhl:
			getroffen = true
			break
	p._soll("Sitze: Teleportbogen rastet auf dem Stuhl ein", getroffen and is_equal_approx(sp._teleport.gier, s.plaetze[stuhl].gier) and sp._teleport.ziel != null)
	sp._teleport.beenden()
	p._soll("Sitze: nach dem Zielen ist nichts mehr gemerkt", sp._teleport.sitz == -1)
	# Besetzt
	s.plaetze[stuhl].besetzt = true
	s.setzen(stuhl)
	p._soll("Sitze: auf einen besetzten Stuhl setzt man sich nicht", s.aktuell != stuhl)
	s.plaetze[stuhl].besetzt = false
	# Aufstehen: gehen bringt die Stehhöhe zurück, der Punkt kommt wieder
	s.setzen(stuhl)
	await p._warte(0.2)
	sp.versetzen(Vector3(8.0, 0, -10.6), 0.0)
	await p._warte(1.2)
	p._soll("Sitze: nach dem Weggehen ist der Platz wieder frei", s.aktuell == -1 and s.frei(stuhl) and s._frei[stuhl] == 1 and absf(sp.kamera.global_position.y - 1.68 - float(Einst.hole("kopfhoehe"))) < 0.02)
	Einst.setze("sitzpunkte", false)
	await p._warte(0.8)
	p._soll("Sitze: Punkte lassen sich ausschalten", not s._punkte.visible and not s._taster.bereit())
	Einst.setze("sitzpunkte", true)
	sp.setzen("chef")
