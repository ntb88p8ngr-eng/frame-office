class_name Hochladen
extends RefCounted
## Legt Bilder ab, die sich die Poster-App von einer Adresse im Netz holt. Bilder vom Handy kommen über Empfang.

const GROESSTES := 40 * 1024 * 1024


static func ordner() -> String:
	return Einst.ordner("Poster")


## Legt ein Bild im Poster-Ordner ab. Der Name wird gesäubert, die Endung kommt vom Inhalt.
static func sichern(b: PackedByteArray, name_: String) -> String:
	var art := Projekt.bildart(b)
	if art == "":
		return ""
	var n := RegEx.create_from_string("[^\\p{L}\\p{N} _-]").sub(name_.get_file().get_basename(), "", true).strip_edges().left(60)
	if n.is_empty():
		n = "Bild"
	var p := ordner().path_join("%s.%s" % [n, art])
	var i := 2
	while FileAccess.file_exists(p):
		p = ordner().path_join("%s %d.%s" % [n, i, art])
		i += 1
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(b)
	f.close()
	return p
