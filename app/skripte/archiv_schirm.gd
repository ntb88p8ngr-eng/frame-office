class_name ArchivSchirm
extends MitTastatur
## PC im Archiv, 1280x720: Projekte ansehen und auf die Leinwand schicken.

signal vorfuehren(projekt_id: String)

var liste: ArchivListe


func aufbauen() -> void:
	var v := UI.spalte(16)
	rand(30, 26).add_child(v)
	v.add_child(UI.text("Archiv", 40, 720))
	liste = ArchivListe.new(25, flaeche)
	v.add_child(liste)
	liste.vorfuehren.connect(func(id: String) -> void: _zeigen(id, false))
	liste.erklaeren.connect(func(id: String) -> void: _zeigen(id, true))


func _zeigen(id: String, mit_erklaerung: bool) -> void:
	vorfuehren.emit(id)
	Team.vorfuehrung_gewuenscht.emit(id, mit_erklaerung)
