class_name ZielEingabe
extends RefCounted
## Fenster, in dem der Chef das Ziel setzt oder ändert. Für Zieltafel, Büroleiter und Überwachung.


static func oeffnen(wo: Control, breite: float, schrift := 30, danach := Callable()) -> void:
	var v := TeamUI.fenster(wo, breite)
	var laeuft: bool = Team.ziel != "" and Team.ziel_stand in ["laeuft", "pause"]
	v.add_child(UI.text("Ziel ändern" if laeuft else "Neues Ziel", schrift + 10, 720))
	if Ki.verfuegbare().is_empty():
		v.add_child(TeamUI.absatz("Dafür fehlt noch ein API-Key. Trag ihn am Chef-PC unter Einstellungen → KI-Zugänge ein.", schrift - 2, 500, UI.ROT.lightened(0.25)))
		return
	v.add_child(TeamUI.absatz("Der Büroleiter plant, stellt Leute ein und verteilt die Arbeit. Höchstens %s für dieses Ziel, danach fragt er dich." % TeamUI.geld(Team.budget_ziel()), schrift - 4, 440, UI.LEISE))
	var f := TeamUI.absatz("", schrift - 4, 500, UI.ROT.lightened(0.25))
	v.add_child(TextEingabe.new("Zum Beispiel: Ein kleines Jump-and-Run mit drei Levels und eigener Pixelgrafik", schrift, func(t: String) -> void:
		if Team.ziel_setzen(t):
			if wo is MitTastatur:
				wo.tastatur(false)
			v.get_meta("fenster").queue_free()
			if danach.is_valid():
				danach.call()
		else:
			f.text = Team.letzter_fehler, "Ziel ändern" if laeuft else "Los geht's", Team.ziel if laeuft else "", schrift * 7))
	v.add_child(f)
