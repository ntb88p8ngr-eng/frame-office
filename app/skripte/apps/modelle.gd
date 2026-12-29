extends AppBasis
## Modelle: alle 3D-Modelle aus dem Studio mit Angaben und Rückmeldung. Groß ansehen kann man sie in der Modellgalerie auf Etage 44.

const ZIELE := [["alle", "Alle Modelle"]]

var _wahl: Modellwahl


func bauen() -> void:
	rate = 2.0
	var v := rahmen("Modelle", [handyknopf(), UI.knopf("Neue Modelle", func() -> void: ZielEingabe.oeffnen(self, 1200, 31, Callable(), "modell"), true, 27)])
	_wahl = Modellwahl.new(false, self)
	v.add_child(_wahl)


func gezeigt(ziel: Variant = null) -> void:
	if ziel is String and ziel and ziel != "alle":
		var e := Galerie.eintrag(ziel)
		if e:
			_wahl.waehlen(e)
