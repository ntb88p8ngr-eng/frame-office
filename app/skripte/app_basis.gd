class_name AppBasis
extends Control
## Grundlage aller Apps im Chef-OS.

var os: ChefOS
var info: Dictionary
## Bilder pro Sekunde, wenn der Nutzer gerade nichts tut
var rate := 5.0


## Einmal beim ersten Öffnen
func bauen() -> void:
	pass


## Jedes Mal, wenn die App nach vorn kommt; ziel ist optional (z. B. ein Dateipfad)
func gezeigt(_ziel: Variant = null) -> void:
	pass


func verborgen() -> void:
	pass


## Standardaufbau: großer Titel links, rechts Platz für Knöpfe, darunter der Inhalt
func rahmen(titel: String, aktionen: Array = []) -> VBoxContainer:
	var rand := MarginContainer.new()
	rand.set_anchors_preset(PRESET_FULL_RECT)
	for s: Array in [["left", 72], ["right", 72], ["top", 84], ["bottom", 56]]:
		rand.add_theme_constant_override("margin_" + s[0], s[1])
	add_child(rand)
	var v := UI.spalte(26)
	rand.add_child(v)
	var kopf := UI.zeile(18)
	var t := UI.text(titel, 56, 720)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	kopf.add_child(t)
	for a: Control in aktionen:
		a.size_flags_vertical = SIZE_SHRINK_CENTER
		kopf.add_child(a)
	v.add_child(kopf)
	return v


## Zwei oder mehr Teile nebeneinander, auf einem Monitor im Hochformat untereinander
func paar(abstand := 32) -> BoxContainer:
	var b := BoxContainer.new()
	b.vertical = os.hochkant
	b.add_theme_constant_override("separation", abstand)
	return b


## Text, der auf einem Monitor im Hochformat umbricht statt die App breiter zu machen
func umbruch(l: Label, breite := 0.0) -> Label:
	if os.hochkant:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = breite
	return l


## Knopf, der Dateien vom Handy holt. neu wird gerufen, wenn etwas angekommen und die App zu sehen ist.
func handyknopf(neu := Callable(), dateien_ := Callable()) -> Button:
	if SchwebeTastatur.jetzt and neu.is_valid():
		SchwebeTastatur.jetzt.empfang.dateien_da.connect(func(_l: Array) -> void:
			if is_visible_in_tree():
				neu.call())
	return UI.knopf("Vom Handy", func() -> void:
		if SchwebeTastatur.jetzt:
			SchwebeTastatur.jetzt.empfangen(Callable(), dateien_), false, 27)


func leerhinweis(titel: String, zeile: String) -> CenterContainer:
	var c := CenterContainer.new()
	c.size_flags_vertical = SIZE_EXPAND_FILL
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := UI.spalte(10)
	var a := UI.text(titel, 38, 650)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var b := umbruch(UI.text(zeile, 28, 420, UI.LEISE), 820)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	v.add_child(b)
	c.add_child(v)
	return c


static func dateien(ordner: Array, endungen: Array, tiefe := 4, grenze := 600) -> PackedStringArray:
	var erg := PackedStringArray()
	var offen := []
	for o: String in ordner:
		if o.is_absolute_path() and o != "/":
			offen.append([o, 0])
	while offen and erg.size() < grenze:
		var e: Array = offen.pop_front()
		var d := DirAccess.open(e[0])
		if d == null:
			continue
		for f in d.get_files():
			if f.get_extension().to_lower() in endungen:
				erg.append(String(e[0]).path_join(f))
		if e[1] < tiefe:
			for u in d.get_directories():
				if not u.begins_with("."):
					offen.append([String(e[0]).path_join(u), e[1] + 1])
	return erg
