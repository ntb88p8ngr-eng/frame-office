extends RefCounted
## Selbsttest für die einstellbare Startseite: Anordnung als Daten und Ziehen mit dem Zeiger.

var p: Node


func lauf(wer: Node) -> void:
	p = wer
	_daten()
	await _kopien()
	_wischer()
	await _wischen()
	await _oberflaeche()
	await _strom()


## Rechnung des Wischens ohne Oberfläche: folgen, Schwung, Gummi, Zugreifen
func _wischer() -> void:
	var lauf := func(w: Wischer) -> Array:
		var weit := [w.ort, w.ort]
		for i in 200:
			if not w.schritt(1.0 / 72.0):
				return [i, weit[0], weit[1]]
			weit = [minf(weit[0], w.ort), maxf(weit[1], w.ort)]
		return [999, 0, 0]
	var w := Wischer.new()
	w.einrichten(1000, 3, 0)
	w.greifen(800, 0.0)
	for i in 20:
		w.ziehen(800 - i * 10, i * 0.014)
		w.schritt(0.014)
	p._soll("Wischen: Seite folgt der Bewegung", absf(w.ort - 190) < 12, w.ort)
	for i in 10:
		w.ziehen(610, 0.28 + i * 0.014)
		w.schritt(0.014)
	w.loslassen(0.42)
	var e: Array = lauf.call(w)
	p._soll("Wischen: kurz gezogen und angehalten federt zurück", w.seite == 0 and w.ort == 0.0 and e[0] < 60, [w.seite, e])
	w.greifen(800, 1.0)
	for i in 8:
		w.ziehen(800 - i * 22, 1.0 + i * 0.014)
		w.schritt(0.014)
	w.loslassen(1.0 + 7 * 0.014)
	e = lauf.call(w)
	p._soll("Wischen: ein kurzer Schwung reicht für die nächste Seite, ohne darüber hinauszuschießen", w.seite == 1 and w.ort == 1000.0 and e[2] <= 1000.01 and e[0] < 60, [w.seite, e])
	w.federn(2)
	for i in 12:
		w.schritt(0.014)
	var da := w.ort
	w.greifen(500, 2.0)
	w.schritt(0.014)
	p._soll("Wischen: Zugreifen hält die Bewegung an", absf(w.ort - da) < 0.5 and da > 1100 and da < 1990, [da, w.ort])
	w.einrichten(1000, 3, 2)
	w.greifen(900, 3.0)
	for i in 40:
		w.ziehen(900 - i * 15, 3.0 + i * 0.014)
		w.schritt(0.014)
	da = w.ort
	w.loslassen(3.0 + 39 * 0.014)
	e = lauf.call(w)
	p._soll("Wischen: am Ende gibt es nach wie Gummi und kommt zurück", da > 2080 and da < 2350 and w.ort == 2000.0, [da, w.ort])


## Dasselbe über den Strahl auf dem Monitor: auf einem Symbol beginnen, ohne die App zu öffnen
func _wischen() -> void:
	var o: ChefOS = p._os
	if o.offen:
		o.nach_hause()
		await p._warte(0.5)
	Einst.setze("menue", {})
	Einst.setze("menue_eigen", {})
	await p._warte(0.3)
	var s: Startseite = o._start
	var m: Schirm = p._haupt.monitor
	var zieh := func(von: Vector2, nach: Vector2, schritte: int, halten := 0.0) -> void:
		m.zeigen(von)
		await p.get_tree().process_frame
		m.zeigen(von + Vector2(1, 0))
		m.druecken(true, von + Vector2(1, 0))
		for i in schritte:
			await p.get_tree().process_frame
			m.zeigen(von.lerp(nach, (i + 1.0) / schritte))
		if halten:
			await p._warte(halten)
		m.druecken(false, nach)
	s.blaettern(0)
	await p._warte(0.6)
	var k: Control = o._icons[s.plan.seiten[0][4]]
	var c := k.get_global_rect().get_center()
	await zieh.call(c, c - Vector2(840, 10), 8)
	p._soll("Wischen: läuft und zeichnet jedes Bild", s.wischer.in_bewegung() and o.bildrate() >= Schirm.FLUSS, [s.wischer.zustand, o.bildrate()])
	await p._warte(0.9)
	p._soll("Wischen: auf einem Symbol begonnen blättert und öffnet nichts", s.seite == 1 and is_equal_approx(s.band.position.x, -s.seiten_feld.size.x) and o.offen == null, [s.seite, s.band.position.x, o.offen])
	p._soll("Wischen: danach ruht das Bild wieder", o.bildrate() < 60.0, o.bildrate())
	await zieh.call(c - Vector2(840, 0), c, 8)
	await p._warte(0.9)
	p._soll("Wischen: zurück auf die erste Seite", s.seite == 0 and s.band.position.x == 0.0, [s.seite, s.band.position.x])
	var w: WidgetLeiste = s.widgets
	if w and w.seiten > 1:
		var mitte := w.get_global_rect().get_center()
		await zieh.call(mitte + Vector2(200, 0), mitte - Vector2(250, 0), 6)
		await p._warte(0.9)
		p._soll("Wischen: Widgets blättern, nichts öffnet sich", w.seite == 1 and o.offen == null and s.seite == 0, [w.seite, s.seite])
		w.blaettern(0)
		await p._warte(0.6)
	await p._klick(o._icons["notizen"])
	await p._warte(0.6)
	p._soll("Wischen: Tippen öffnet weiterhin", o.offen != null and o.offen.info.id == "notizen")
	if o.offen == null:
		return
	var r: Control = o.offen.get_parent()
	var b := o._balken.get_global_rect().get_center()
	await zieh.call(b, b - Vector2(0, 120), 6, 0.2)
	await p._warte(0.6)
	p._soll("Wischen: Balken nur kurz gezogen, die App kommt zurück", o.offen != null and r.scale.is_equal_approx(Vector2.ONE) and r.position.is_zero_approx() and o._rueck.visible and not o._start.visible, [r.scale, r.position])
	await zieh.call(b, b - Vector2(60, 420), 8)
	var klein := r.scale.x
	await p._warte(0.7)
	p._soll("Wischen: vom Balken nach oben geht es auf die Startseite", klein < 0.95 and o.offen == null and o._start.visible and o._start.modulate.a > 0.99 and not r.visible, [klein, o.offen])
	await p._klick(o._icons["notizen"])
	await p._warte(0.6)
	p._soll("Wischen: die App öffnet danach wieder in voller Größe", o.offen != null and r.scale.is_equal_approx(Vector2.ONE) and r.position.is_zero_approx() and r.size.x > 1900, [r.scale, r.position, r.size])
	o.nach_hause()
	await p._warte(0.5)


## Akku lesen, Stufen des Stromsparens (erst Nebel, dann Qualität), Flugmodus mit nachgestelltem nmcli
func _strom() -> void:
	var o := OS.get_cache_dir().path_join("fo-strom-%d" % OS.get_process_id())
	for n in ["BAT0", "controller"]:
		DirAccess.make_dir_recursive_absolute(o.path_join(n))
	var schreib := func(n: String, t: String) -> void:
		var f := FileAccess.open(o.path_join(n), FileAccess.WRITE)
		f.store_string(t + "\n")
		f.close()
	schreib.call("controller/type", "Battery")
	schreib.call("controller/scope", "Device")
	schreib.call("controller/capacity", "7")
	schreib.call("BAT0/type", "Battery\nRest")          # nur die erste Zeile zählt
	schreib.call("BAT0/capacity", "18")
	schreib.call("BAT0/status", "Discharging")
	var vorher := Strom.ordner
	var wahl: String = Einst.hole("strom_sparen")
	var h: Node3D = p.get_tree().current_scene
	Einst.setze("strom_sparen", "auto")
	Strom.ordner = o
	Strom.messen()
	p._soll("Akku: der der Brille, nicht der des Controllers", Strom.prozent == 18 and not Strom.laedt, Strom.prozent)
	p._soll("Stromsparen: von selbst unter 20 Prozent, noch ohne Abstriche am Bild", Strom.stufe == 2 and Strom.qualitaet() == 0, Strom.stufe)
	h.spieler.setzen("chef")
	for i in 60:
		await p._warte(0.1)
		if h.spieler.kamera.far <= 15.51:
			break
	p._soll("Stromsparen: Sicht endet im Nebel", is_equal_approx(h.spieler.kamera.far, 15.5), h.spieler.kamera.far)
	schreib.call("BAT0/capacity", "12")
	Strom.messen()
	p._soll("Stromsparen: bei wenig Akku auch einfacheres Bild", Strom.stufe == 3 and Strom.qualitaet() == 3 and h.leistung.stufe >= 3, [Strom.stufe, h.leistung.stufe])
	schreib.call("BAT0/status", "Charging")
	Strom.messen()
	p._soll("Stromsparen: am Kabel wieder aus", Strom.stufe == 0 and Strom.laedt)
	p._soll("Stromsparen: von Hand auch am Kabel", Strom.stufe_fuer("an", 20, 90, true) == 1 and Strom.stufe_fuer("aus", 20, 3, false) == 0 and Strom.stufe_fuer("auto", 20, -1, false) == 0)
	for i in 80:
		await p._warte(0.1)
		if h.spieler.kamera.far == 200.0:
			break
	p._soll("Stromsparen: Nebel zieht wieder ab", h.spieler.kamera.far == 200.0, h.spieler.kamera.far)
	schreib.call("nmcli", "#!/bin/sh\n[ -n \"$3\" ] && { [ \"$3\" = off ] && echo disabled > %s/funk || echo enabled > %s/funk; }\ncat %s/funk 2>/dev/null || echo enabled" % [o, o, o])
	OS.execute("chmod", ["+x", o.path_join("nmcli")])
	var pfad := OS.get_environment("PATH")
	OS.set_environment("PATH", o + ":" + pfad)
	await Strom.flug_setzen(true)
	var an := Strom.flug and Strom.meldung.is_empty()
	await Strom.flug_setzen(false)
	p._soll("Flugmodus: WLAN aus und wieder an", an and not Strom.flug, [an, Strom.flug, Strom.meldung])
	OS.set_environment("PATH", pfad)
	Einst.setze("strom_sparen", wahl)
	Strom.ordner = vorher
	Strom.messen()


func _alle(d: Dictionary) -> Array:
	var l := []
	for s: Array in d.seiten:
		l.append_array(s.filter(func(x: String) -> bool: return x != "" and not x.begins_with("ordner:")))
	for o: String in d.ordner:
		l.append_array(d.ordner[o].apps)
	l.append_array((d.leiste as Array).filter(func(x: String) -> bool: return not x.begins_with("ordner:")))
	l.append_array(d.aus)
	l.sort()
	return l


## Liegen Bildschirme auf den Linsen, muss der Laser als Ebene davor liegen und genau dort enden, wo er hinzeigt
func _laser(ursprung: Node3D) -> void:
	var hand := {"strahl": MeshInstance3D.new(), "punkt": MeshInstance3D.new()}
	for n: Node3D in hand.values():
		ursprung.add_child(n)
	var von := ursprung.global_position + Vector3(0.2, 1.0, -0.3)
	var nach := ursprung.global_position + Vector3(-0.3, 1.4, -1.6)
	var y := (nach - von).normalized()
	var x := y.cross(Vector3.UP).normalized()
	hand.strahl.global_transform = Transform3D(Basis(x, y * von.distance_to(nach), x.cross(y)), (von + nach) / 2)
	hand.punkt.global_position = nach
	var auge := ursprung.global_position + Vector3(0, 1.6, 0)
	var l := Scharf.Laser.new(ursprung)
	l.folgen(hand, ursprung, auge, true)
	var ende := l.strahl.global_transform * Vector3(0, l.strahl.quad_size.y / 2, 0)
	p._soll("Laser liegt vor den Bildschirmen auf den Linsen", l.strahl.visible and l.punkt.visible and l.strahl.sort_order > 0 and l.punkt.sort_order > l.strahl.sort_order
		and hand.strahl.layers == 0 and hand.punkt.layers == 0)
	p._soll("Laser endet am Ziel und schaut zum Auge", ende.distance_to(nach) < 0.002 and l.punkt.global_position.distance_to(nach) < 0.006
		and l.strahl.global_basis.z.dot(auge - l.strahl.global_position) > 0 and l.punkt.global_basis.z.dot((auge - nach).normalized()) > 0.99, [ende, nach])
	l.folgen(hand, ursprung, auge, false)
	p._soll("Ohne Ebenen zeichnet der Raum den Laser wieder", not l.strahl.visible and not l.punkt.visible and hand.strahl.layers == 1 and hand.punkt.layers == 1)
	for n: Node in hand.values() + [l.strahl.layer_viewport, l.punkt.layer_viewport, l.strahl, l.punkt]:
		n.queue_free()


## UPDATE_ONCE kostet bei Ebenen jedes Mal einen neuen Puffer: Der Bildschirm flackert
func _puffer(ursprung: Node3D) -> void:
	var s := Schirm.new(Vector2i(320, 180), Vector2(1.6, 0.9))
	ursprung.add_child(s)
	s.set_process(false)
	var platz := Scharf.Platz.new(ursprung)
	platz.nehmen(s)
	var folge := func(n: int) -> Array:
		var l := []
		for i in n:
			platz.folgen(ursprung)
			l.append(platz.kopie.render_target_update_mode)
		return l
	const AN := SubViewport.UPDATE_ALWAYS
	const AUS := SubViewport.UPDATE_DISABLED
	var start: Array = folge.call(4)
	s.neu_gezeichnet = true
	var inhalt: Array = folge.call(4)
	s.visible = false
	var weg: Array = folge.call(2)
	s.visible = true
	var zurueck: Array = folge.call(3)
	p._soll("Ebenen behalten ihren Puffer und zeichnen nur bei Bedarf", start == [AN, AN, AUS, AUS] and inhalt == start and weg == [AUS, AUS] and zurueck == [AN, AN, AUS],
		[start, inhalt, weg, zurueck])
	platz.nehmen(null)
	for n: Node in [platz.kopie, platz.flach, platz.rund, s]:
		n.queue_free()


## Schließt man ein Fenster, darf seine scharfe Kopie nicht in der Luft hängen bleiben
func _kopien() -> void:
	var h: Node3D = p.get_tree().current_scene
	var platz := Scharf.Platz.new(h.spieler.ursprung)
	h.scharf._plaetze.append(platz)
	h.os_fenster()
	var s: SchwebeSchirm = h.schwebende[-1]
	platz.nehmen(s)
	platz.folgen(h.spieler.ursprung)
	var da := platz.flach.visible or platz.rund.visible
	h._schweben_weg(s)
	await p._warte(0.3)
	p._soll("Geschlossenes Fenster lässt keine Kopie zurück", da and not platz.flach.visible and not platz.rund.visible and not platz.belegt and platz.flach.layer_viewport == null, [da, platz.flach.visible, platz.rund.visible, platz.belegt])
	_laser(h.spieler.ursprung)
	_puffer(h.spieler.ursprung)
	p._soll("Ebenen auf den Linsen sind ab Werk aus", not Einst.hole("schirm_ebenen"))
	# Unsichtbare Klickziele sind keine Bildschirme: sonst liegt ein schwarzes Viereck auf der Figur
	platz.nehmen(h.helfer.ziel)
	platz.folgen(h.spieler.ursprung)
	p._soll("ChefAI trägt kein schwarzes Fenster", h.helfer.ziel.ebenenmass().is_empty() and not platz.flach.visible and not platz.belegt)


func _daten() -> void:
	var link: GDScript = load("res://skripte/apps/steamlink.gd")
	p._soll("Steam Link: fehlende Bibliotheken werden erkannt", link.fehlende("x\nDer Brille fehlen Bibliotheken für Steam Link: libjpeg.so.62 libavif.so.16 \nende") == PackedStringArray(["libjpeg.so.62", "libavif.so.16"]) and link.fehlende("alles gut").is_empty())
	var ids := Startseite.bekannt()
	var soll := ids.duplicate()
	soll.sort()
	var d := Startseite.normal({}, ids)
	p._soll("Menü: Standard enthält jede App genau einmal", _alle(d) == soll, _alle(d).size())
	p._soll("Menü: Standardleiste", d.leiste == Startseite.LEISTE)
	var kaputt := {"spalten": 99, "zeilen": "x", "seiten": [["claude", "claude", "gibtsnicht", 7, null], "quatsch"], "leiste": ["uhr", "uhr", 3], "ordner": {"ordner:1": {"name": 5, "apps": ["malen", "claude"]}, "x": 1}, "aus": ["wetter", "malen"]}
	d = Startseite.normal(kaputt, ids)
	p._soll("Menü: kaputte Daten werden heil", _alle(d) == soll and d.spalten == 9 and d.zeilen == 3 and d.leiste == ["uhr"] and d.aus == ["wetter"], [d.leiste, d.aus, d.ordner])
	d = Startseite.normal({}, ids)
	var n: int = d.spalten * d.zeilen
	var a: String = d.seiten[0][3]
	var b: String = d.seiten[0][0]
	Startseite.legen(d, a, {"art": "feld", "seite": 0, "platz": 0})
	p._soll("Menü: Einfügen schiebt die anderen weiter", d.seiten[0][0] == a and d.seiten[0][1] == b and _alle(d) == soll, d.seiten[0].slice(0, 5))
	Startseite.legen(d, a, {"art": "feld", "seite": 2, "platz": n - 1})
	d = Startseite.normal(d, ids)
	p._soll("Menü: freies Feld auf neuer Seite bleibt, wo es ist", d.seiten.size() == 3 and d.seiten[2][n - 1] == a and d.seiten[2][0] == "", d.seiten.size())
	Startseite.legen(d, a, {"art": "leiste", "platz": 1})
	p._soll("Menü: in die Leiste", d.leiste[1] == a and _alle(Startseite.normal(d, ids)) == soll)
	Startseite.legen(d, a, {"art": "leiste", "platz": 4})
	p._soll("Menü: in der Leiste verschieben", d.leiste[3] == a, d.leiste)
	Startseite.legen(d, a, {"art": "ordner", "id": b})
	var o: String = d.ordner.keys()[0]
	p._soll("Menü: Ordner aus zwei Apps", d.ordner[o].apps == [b, a] and o in d.seiten[0], d.ordner)
	Startseite.legen(d, "uhr", {"art": "ordner", "id": o})
	d = Startseite.normal(d, ids)
	p._soll("Menü: dritte App in den Ordner", d.ordner[o].apps.size() == 3 and _alle(d) == soll)
	p._soll("Menü: Ordner passt nicht in Ordner", not Startseite.legen(d, o, {"art": "ordner", "id": "wetter"}))
	p._soll("Menü: Einstellungen lassen sich nicht ausblenden", not Startseite.legen(d, "einstellungen", {"art": "aus"}))
	Startseite.legen(d, "wetter", {"art": "aus"})
	d.spalten = 7
	d = Startseite.normal(d, ids)
	p._soll("Menü: anderes Raster behält alles", _alle(d) == soll and d.seiten[0].size() == 7 * d.zeilen and d.aus == ["wetter"] and o in d.ordner)
	var weniger := ids.filter(func(x: String) -> bool: return x != a)
	p._soll("Menü: entfernte Programme verschwinden", a not in _alle(Startseite.normal(d, weniger)))


func _oberflaeche() -> void:
	var o: ChefOS = p._os
	if o.offen:
		o.nach_hause()
		await p._warte(0.4)
	Einst.setze("menue", {})
	Einst.setze("menue_eigen", {})
	await p._warte(0.2)
	var s: Startseite = o._start
	s.blaettern(0)
	s.setze_anordnen(true)
	await p._warte(0.3)
	var erste: String = s.plan.seiten[0][0]
	var ziel: Vector2 = s.feld_rect(7).position + s.feld() * Vector2(0.95, 0.5)
	await _ziehen(s, erste, ziel)
	p._soll("Menü: Ziehen legt das Symbol auf das Feld", o._start.plan.seiten[0][7] == erste and o._start.plan.seiten[0][0] == "", o._start.plan.seiten[0].slice(0, 9))
	await _ziehen(s, erste, s.leiste_rect(0).position + Vector2(4, 40))
	p._soll("Menü: Ziehen in die Leiste", s.plan.leiste[0] == erste, s.plan.leiste)
	var zwei: String = s.plan.seiten[0][1]
	var drei: String = s.plan.seiten[0][2]
	await _ziehen(s, zwei, (o._icons[drei] as Control).get_global_rect().get_center())
	p._soll("Menü: Symbol auf Symbol gibt einen Ordner", s.plan.ordner.size() == 1 and s.plan.ordner.values()[0].apps == [drei, zwei], s.plan.ordner)
	s._rueckgaengig()
	await p._warte(0.2)
	p._soll("Menü: Rückgängig", s.plan.ordner.is_empty() and s.plan.seiten[0][1] == zwei)
	s._rueckgaengig()
	await p._warte(0.2)
	s.setze_anordnen(false)
	for ort in ["oben", "links", "rechts", "aus", "unten"]:
		Startseite.setze(o.kennung, "leiste_ort", ort)
		await p._warte(0.2)
		var gut := true
		for id: String in s.plan.leiste + s.plan.seiten[0].filter(func(x: String) -> bool: return x != ""):
			var r: Rect2 = (o._icons[id] as Control).get_global_rect()
			gut = gut and Rect2(0, 60, 1920, 1000).encloses(r)
			if ort != "aus" and id in s.plan.seiten[0]:
				gut = gut and not s._dock.intersects(r)
			if is_instance_valid(s.widgets) and id in s.plan.seiten[0]:
				gut = gut and not s.widgets.get_global_rect().intersects(r)
		p._soll("Menü: Leiste %s, nichts überlappt" % ort, gut or ort == "aus")
	Startseite.setze(o.kennung, "widgets", "aus")
	await p._warte(0.2)
	p._soll("Menü: ohne Widgets", s.widgets == null and s._flaeche.size.x > 1600)
	o.oeffnen("einstellungen", "menue")
	await p._warte(0.6)
	p._soll("Menü: Bereich in den Einstellungen", o.offen != null and o.offen._bereich == "menue")
	Einst.setze("os_farbe", "20b8c8")
	await p._warte(0.2)
	p._soll("Menü: Akzentfarbe wirkt sofort", UI.AKZENT.is_equal_approx(Color("20b8c8")) and (UI._haupt.normal as StyleBoxFlat).bg_color.g > 0.5)
	Einst.setze("os_farbe", "ff8533")
	Einst.setze("menue_eigen", {o.kennung: {"spalten": 4}})
	await p._warte(0.2)
	Startseite.setze(o.kennung, "zeilen", 4)
	p._soll("Menü: eigenes Menü je Monitor", Startseite.laden(o.kennung).spalten == 4 and Startseite.laden(o.kennung).zeilen == 4 and Startseite.laden("anderer").spalten == 5)
	Einst.setze("menue_eigen", {})
	Einst.setze("menue", {})
	Einst.setze("handmenue_reihe", ["licht", "gibtsnicht"])
	p._soll("Menü: Handmenü folgt der Reihenfolge", HandMenue.reihe()[0] == "licht" and HandMenue.reihe().size() == HandMenue.SCHNELL.size() and HandMenue.SCHNELL.keys().all(func(i: String) -> bool: return i.begins_with("app:") or i.begins_with("ort:") or p._haupt.spieler.menue_tafel._schnelltaste(i).is_valid()))
	Einst.setze("handmenue_reihe", [])
	o.nach_hause()
	await p._warte(0.4)


func _ziehen(s: Startseite, id: String, nach: Vector2) -> void:
	var von: Vector2 = (s.os._icons[id] as Control).get_global_rect().get_center()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = von
	s._ziehen(e)
	for i in 5:
		var m := InputEventMouseMotion.new()
		m.position = von.lerp(nach, (i + 1) / 5.0)
		s._ziehen(m)
		await p.get_tree().process_frame
	e = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = nach
	s._ziehen(e)
	await p._warte(0.25)
