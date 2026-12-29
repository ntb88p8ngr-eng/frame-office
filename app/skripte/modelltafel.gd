class_name Modelltafel
extends MitTastatur
## Große Tafel an der Wand der Modellgalerie.


func aufbauen() -> void:
	var r := rand(54, 40)
	var v := UI.spalte(24)
	r.add_child(v)
	var z := UI.zeile(20)
	v.add_child(z)
	z.add_child(UI.dehnen(UI.text("3D-Modelle", 54, 740)))
	z.add_child(UI.knopf("Neue Modelle", func() -> void: ZielEingabe.oeffnen(flaeche, 1240, 33, Callable(), "modell"), true, 28))
	v.add_child(Modellwahl.new(true, flaeche))
