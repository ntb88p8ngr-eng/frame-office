extends RefCounted
## Selbsttest für die einstellbare Startseite: Anordnung als Daten und Ziehen mit dem Zeiger.

var p: Node


func lauf(wer: Node) -> void:
	p = wer
	_daten()
	await _kopien()
	await _oberflaeche()
	await _strom()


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
	schreib.call("BAT0/type", "Battery")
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
