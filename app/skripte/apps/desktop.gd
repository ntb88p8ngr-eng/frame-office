extends AppBasis
## Zeigt den Linux-Desktop der Brille, auf diesem Monitor oder schwebend.

func bauen() -> void:
	var v := rahmen("Linux-Desktop")
	var k := UI.karte(36)
	v.add_child(k)
	var i := UI.spalte(24)
	k.add_child(i)
	var t := UI.text("Startet den Plasma-Desktop von SteamOS in einem eigenen Fenster. Steam und deine übrigen Programme laufen daneben weiter. Der erste Start dauert bis zu einer Minute.", 30, 440)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	i.add_child(t)
	var z := UI.zeile(18)
	i.add_child(z)
	z.add_child(UI.knopf("Hier anzeigen", func() -> void: _los(false), true, 32))
	z.add_child(UI.knopf("Schwebend anzeigen", func() -> void: _los(true), false, 32))
	z.add_child(UI.knopf("Im Taskmanager ansehen", func() -> void: os.oeffnen("aufgaben"), false, 32))


func gezeigt(_ziel: Variant = null) -> void:
	# Läuft er schon, geht es direkt dorthin
	for a in await Aufgaben.liste():
		if a.name == "Desktop" and a.fenster:
			var f: Dictionary = a.fenster.duplicate()
			f["aufgabe"] = a
			if os.offen == self:
				os.oeffnen("fenster", f)
			return


func _los(schwebend: bool) -> void:
	os.programm(Programme.desktop(), schwebend)
