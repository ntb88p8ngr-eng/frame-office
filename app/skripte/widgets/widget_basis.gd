class_name WidgetBasis
extends PanelContainer
## Grundlage der Widgets auf der Startseite. Baut sich nur neu, wenn sich seine Daten geändert haben.

const HELL := Color(1, 1, 1, 0.75)

var os: ChefOS
var art := ""
var groesse := "mittel"
var probe := false                 ## Vorschau im Bearbeiten: keine Knöpfe
var _stand := ""


## Einmal beim Einsetzen
func bauen() -> void:
	pass


## Jede Sekunde, solange das Widget zu sehen ist
func takt(_sekunde: int) -> void:
	pass


## App, die beim Antippen aufgeht, dazu optional ein Ziel. Leer, wenn nichts passieren soll.
func oeffnet() -> Array:
	return []


func flaeche(farbe: Color, innen := 26) -> void:
	add_theme_stylebox_override("panel", UI.box(farbe, 36, innen))


## Sichtbar und der Monitor im Blick? Sonst lohnt keine Abfrage.
static func gesehen(k: Control) -> bool:
	if not k.is_visible_in_tree():
		return false
	var s := k.get_viewport().get_parent()
	return s._im_blick() if s is Schirm else true


func klein() -> bool:
	return groesse == "klein"


func gross() -> bool:
	return groesse == "gross"


## true, wenn neu gezeichnet werden muss
func anders(daten: Variant) -> bool:
	var s := var_to_str(daten)
	if s == _stand:
		return false
	_stand = s
	return true


static func zeile_kurz(t: String, groesse_: int, gewicht := 500, farbe := UI.TEXT) -> Label:
	var l := UI.text(t, groesse_, gewicht, farbe)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


static func dehner() -> Control:
	var c := Control.new()
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c
