extends RefCounted
## Selbsttest für Poster, Hochladen und die Fensterverwaltung im Handmenü.

var p: Node


func lauf(wer: Node) -> void:
	p = wer
	var h: Node3D = p._haupt
	await _poster(h)
	await _hochladen(h)
	await _fenster(h)


func _poster(h: Node3D) -> void:
	var w: PosterWand = h.poster
	var n := PosterBlatt.normal({"vorlage": "quatsch", "breite": 99, "titel": 7, "format": "hoch", "fremd": 1})
	p._soll("Poster: unbekannte Angaben fallen weg", n.vorlage == "sonne" and n.breite == 5.0 and n.titel == "" and not n.has("fremd"), n)
	var i := Image.create_empty(400, 200, false, Image.FORMAT_RGB8)
	i.fill(Color(0.9, 0.2, 0.1))
	var pfad := Hochladen.sichern(i.save_png_to_buffer(), "../../Mein: Bild?.exe")
	p._soll("Poster: Name gesäubert, Endung vom Inhalt", pfad.get_base_dir() == Hochladen.ordner() and pfad.get_file().begins_with("Mein Bild") and pfad.ends_with(".png"), pfad)
	p._soll("Poster: kein Bild wird abgelehnt", Hochladen.sichern("#!/bin/sh\necho hallo und noch mehr Text".to_utf8_buffer(), "x.png") == "")
	var t := await PosterBlatt.malen({"pfad": pfad, "format": "original", "titel": "Hallo"}, h)
	p._soll("Poster: gemalt im Verhältnis des Bilds", t != null and absf(float(t.get_width()) / t.get_height() - 2.0) < 0.02, t.get_size() if t else null)
	var e := t.get_image().get_pixel(200, 60)
	p._soll("Poster: das Bild ist drauf", e.r > 0.7 and e.g < 0.4, e)
	# Aufhängen: Zeiger auf die Wand
	h.spieler.setzen("statistik")
	await p._warte(1.5)
	var vorher := w.stuecke.size()
	w.neu({"titel": "Probe", "breite": 0.6})
	await p._warte_auf(func() -> bool: return w._setzt != null and w._setzt.has_meta("fertig"), 8.0)
	var tr := Kollision.strahl(h.get_world_3d(), Vector3(-1.0, 1.6, 59.0), Vector3(-1.0, 1.6, 50.0))
	p._soll("Poster: Wand gefunden", not tr.is_empty() and tr.normal.z > 0.9, tr)
	if tr:
		var l := w.lage_auf(tr.position, tr.normal)
		p._soll("Poster: gerade an der Wand", l.basis.y.dot(Vector3.UP) > 0.999 and l.basis.z.dot(tr.normal) > 0.999 and is_equal_approx(l.basis.determinant(), 1.0), l)
		w._setzt.transform = l
		w._setzt.d.lage = l
		w._setzt.d.raum = "statistik"
		var s := w._setzt
		w._setzt = null
		w.speichern()
		w._sicht()
		p._soll("Poster: hängt und ist gespeichert", s.visible and (Einst.hole("poster") as Array).size() == vorher + 1)
		w.waehlen(s)
		await p._warte(0.2)
		p._soll("Poster: Bedienfeld", w.tafel.visible and w.tafel in h.spieler.schirme)
		h.poster_app(w.stuecke.find(s))
		await p._warte(0.8)
		var o: ChefOS = null
		for x: SchwebeSchirm in h.schwebende:
			if x.get_meta("poster", false):
				o = x.inhalt
		p._soll("Poster: Ändern öffnet die App mit diesem Poster", o != null and o.offen != null and o.offen._d.titel == "Probe", o.offen._d.titel if o and o.offen else "")
		if o:
			for r in ["bild", "text", "format", "liste"]:
				o.offen._zeigen(r)
				await p._warte(0.15)
			o.offen._setze({"rahmen": "gold", "titel": "Neu"})
			w.aendern(s, o.offen._d)
			await p._warte(1.0)
			p._soll("Poster: geändert, Platz bleibt", s.d.titel == "Neu" and s.d.rahmen == "gold" and s.d.lage.is_equal_approx(l))
			for x: SchwebeSchirm in h.schwebende.duplicate():
				if x.get_meta("poster", false):
					x.beenden()
		h.spieler.setzen("chef")
		await p._warte(1.5)
		p._soll("Poster: in anderen Räumen ausgeblendet", not s.visible)
		w.abnehmen(s)
	p._soll("Poster: abgenommen", w.stuecke.size() == vorher and (Einst.hole("poster") as Array).size() == vorher)
	DirAccess.remove_absolute(pfad)


func _hochladen(h: Node3D) -> void:
	var u := Hochladen.new()
	h.add_child(u)
	var da := []
	u.angekommen.connect(func(x: String) -> void: da.append(x))
	p._soll("Hochladen: startet", u.starten() and u.port >= 8420 and u.zahl.length() == 4, u.port)
	var i := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	var b := i.save_png_to_buffer()
	for a: Array in [["GET", "/", PackedStringArray(), PackedByteArray(), 200], ["POST", "/bild?name=a.png", PackedStringArray(["X-Zahl: 99999"]), b, 403], ["POST", "/bild?name=Urlaub%202026.png", PackedStringArray(["X-Zahl: " + u.zahl]), b, 200], ["POST", "/bild?name=a.png", PackedStringArray(["X-Zahl: " + u.zahl]), "kein Bild, nur Text, aber lang genug".to_utf8_buffer(), 415], ["GET", "/etc/passwd", PackedStringArray(), PackedByteArray(), 404]]:
		var r := HTTPRequest.new()
		h.add_child(r)
		r.timeout = 10
		r.request_raw("http://127.0.0.1:%d%s" % [u.port, a[1]], a[2], HTTPClient.METHOD_GET if a[0] == "GET" else HTTPClient.METHOD_POST, a[3])
		var e: Array = await r.request_completed
		p._soll("Hochladen: %s %s gibt %d" % [a[0], a[1], a[4]], e[1] == a[4], e[1])
		r.queue_free()
	p._soll("Hochladen: Bild liegt im Ordner", da.size() == 1 and FileAccess.file_exists(da[0]) and "Urlaub 2026" in da[0], da)
	for x: String in da:
		DirAccess.remove_absolute(x)
	u.stoppen()
	p._soll("Hochladen: danach zu", u.port == 0)
	u.queue_free()


func _fenster(h: Node3D) -> void:
	h.spieler.setzen("chef")
	var war: Array = Einst.hole("fenster_neu")
	Einst.setze("fenster_neu", [0.8, 0.25, 1.0])
	var n: int = h.schwebende.size()
	h.fenster_neu("uhr")
	h.fenster_neu("rechner")
	await p._warte(0.8)
	var s: SchwebeSchirm = h.schwebende[-1]
	p._soll("Fenster: zwei neue mit eigener App", h.schwebende.size() == n + 2 and (s.inhalt as ChefOS).offen.info.id == "rechner")
	p._soll("Fenster: gewünschte Größe und Wölbung", is_equal_approx(s.breite, 0.8) and is_equal_approx(s.woelbung, 0.25), [s.breite, s.woelbung])
	p._soll("Fenster: liegen nicht übereinander", s.global_position.distance_to(h.schwebende[-2].global_position) > 0.2)
	p._soll("Fenster: Ecke zum Aufziehen", s.ecke in h.spieler.schirme)
	var m: HandMenue = h.spieler.menue_tafel
	m.umschalten(null)
	m._zeigen("fenster")
	await p._warte(0.3)
	p._soll("Fenster: Handmenü zeigt offene und neue", m._inhalt.get_child_count() > 8)
	m.visible = false
	s.setze(2.0)
	p._soll("Fenster: Größe ändern", is_equal_approx(s.mass.x, 2.0))
	for x: SchwebeSchirm in h.schwebende.slice(n):
		x.beenden()
	await p._warte(0.2)
	p._soll("Fenster: geschlossen", h.schwebende.size() == n)
	Einst.setze("fenster_neu", war)
