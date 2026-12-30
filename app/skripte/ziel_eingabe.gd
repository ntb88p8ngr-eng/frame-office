class_name ZielEingabe
extends RefCounted
## Fenster, in dem der Chef das Ziel setzt oder ändert. Für Zieltafel, Büroleiter und Überwachung.


static func oeffnen(wo: Control, breite: float, schrift := 30, danach := Callable(), art := "", weiter := false) -> void:
	var v := TeamUI.fenster(wo, breite)
	var laeuft: bool = Team.ziel != "" and Team.ziel_stand in ["laeuft", "pause"] and not weiter
	var oben := UI.zeile(10)
	v.add_child(oben)
	oben.add_child(UI.dehnen(UI.text("Ziel ändern" if laeuft else "Neues Ziel", schrift + 10, 720)))
	oben.add_child(UI.text("Büroleitung", schrift - 4, 540))
	oben.add_child(TeamUI.modell_knopf(wo, "leiter", Team.leiter, true))
	if Ki.verfuegbare().is_empty():
		v.add_child(TeamUI.absatz("Dafür fehlt noch ein API-Key. Trag ihn am Chef-PC unter Einstellungen → KI-Zugänge ein.", schrift - 2, 500, UI.ROT.lightened(0.25)))
		return
	v.add_child(TeamUI.absatz("Der Büroleiter plant, stellt Leute ein und verteilt die Arbeit. Höchstens %s für dieses Ziel, danach fragt er dich." % TeamUI.geld(Team.budget_ziel()), schrift - 4, 440, UI.LEISE))
	# Spiel oder Animation: Danach richten sich Arbeitsplatz, Rollen und was am Ende geliefert wird
	var wahl := [art if art else Team.art() if laeuft or Team.art() == "office" else "spiel"]
	var fest := [art != "" or laeuft or wahl[0] == "office"]                       # selbst gewählt; sonst zählt auch, was im Text steht
	var arten := HFlowContainer.new()
	arten.add_theme_constant_override("h_separation", 10)
	v.add_child(arten)
	var satz := TeamUI.absatz("", schrift - 5, 440, UI.LEISE)
	v.add_child(satz)
	var eingabe: Array[TextEingabe] = []
	var zeigen := func() -> void:
		UI.leeren(arten)
		for a: Array in [["spiel", "Spiel"], ["film", "Animation"], ["modell", "3D-Modelle"], ["office", "Frame Office"]]:
			var b := UI.knopf(a[1], Callable(), wahl[0] == a[0], schrift)
			b.set_meta("art", a[0])
			b.custom_minimum_size.x = schrift * 5.0
			b.pressed.connect(func() -> void:
				wahl[0] = a[0]
				fest[0] = true
				arten.get_meta("zeigen").call())
			arten.add_child(b)
		satz.text = {"office": "Das Team entwickelt Frame Office selbst weiter. Verbinde dazu in der Überwachung das passende GitHub-Projekt.", "film": "Das Team arbeitet im Animationsstudio auf Etage 44. Der fertige Film läuft nebenan im Kino.", "modell": "Das Team baut im Animationsstudio nur 3D-Modelle, noch ohne Animation. Du siehst sie dir in der Modellgalerie nebenan als Projektion an."}.get(wahl[0], "Das Team arbeitet in den Teamräumen. Spielbare Fassungen probierst du im Testraum aus.")
		if weiter:
			satz.text += " Die vorhandenen Dateien von „%s“ bleiben und werden weiterverwendet." % Team.projekt.get("name", "")
		if eingabe:
			eingabe[0].beispiel({"office": "Zum Beispiel eine neue App für Chef-OS bauen und testen", "film": "Zum Beispiel: Ein kurzer Trickfilm, in dem ein kleiner Roboter zum ersten Mal Schnee sieht", "modell": "Zum Beispiel: Ein freundlicher Lieferroboter, sein Lastenrad und drei Pakete, bunt und rundlich"}.get(wahl[0], "Zum Beispiel: Ein kleines Jump-and-Run mit drei Levels und eigener Pixelgrafik"))
		TeamUI.neu_zeichnen(wo)
	arten.set_meta("zeigen", zeigen)
	var f := TeamUI.absatz("", schrift - 4, 500, UI.ROT.lightened(0.25))
	eingabe.append(TextEingabe.new("Zum Beispiel: Ein kleines Jump-and-Run mit drei Levels und eigener Pixelgrafik", schrift, func(t: String) -> void:
		if not fest[0]:
			wahl[0] = Team.art_raten(t)
		if weiter:
			Team.projekt_art(wahl[0])
		if Team.ziel_setzen(t, wahl[0]):
			if wo is MitTastatur:
				wo.tastatur(false)
			v.get_meta("fenster").queue_free()
			if danach.is_valid():
				danach.call()
		else:
			f.text = Team.letzter_fehler, "Ziel ändern" if laeuft else "Los geht's", Team.ziel if laeuft else "", schrift * 7))
	v.add_child(eingabe[0])
	zeigen.call()
	v.add_child(f)
