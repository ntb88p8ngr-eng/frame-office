extends RefCounted
## Selbsttest für die Durchsicht: Büro weg, Fenster und ChefAI bleiben, Klarbild rechnet mit nachgestellten Kamerabildern, alles kommt zurück.

var p: Node


func lauf(wer: Node) -> void:
	p = wer
	var h: Node3D = p._haupt
	var d: Durchsicht = h.durchsicht
	h.spieler.setzen("chef")
	await p._warte(0.4)
	Einst.setze("durchsicht_bild", "system")
	d._an()
	p._soll("Durchsicht: ohne Unterstützung der Brille bleibt das Büro und es gibt einen Hinweis", not d.an and h.welt.visible and d.hinweis != "", d.hinweis)
	Einst.setze("durchsicht_bild", "klar")
	var fenster: int = h.schwebende.size()
	d._an()
	await p._warte(0.6)
	p._soll("Durchsicht: Büro ist aus, Fenster und ChefAI sind da", d.an and not h.welt.visible and h.helfer.visible and h.schwebende.size() >= maxi(fenster, 1) and p.get_viewport().transparent_bg)
	p._soll("Durchsicht: Stand des Kamerahelfers ist verständlich", d.kamera.stand in Kamerabild.TEXTE and d.kamera.stand != "aus", [d.kamera.stand, d.kamera.genauer])
	if d.kamera.klar and d.kamera.stand != "grafik":
		var g := Vector2i(d.kamera.klar.mass.mass)
		var bild := PackedByteArray()
		bild.resize(g.x * g.y)
		for y in g.y:
			for x in range(0, g.x, 4):
				bild.encode_u32(y * g.x + x, 0xa0a0a0a0 if ((x >> 4) ^ (y >> 4)) & 1 else 0x60606060)
		for i in 5:
			d.kamera.einspeisen(bild, bild, Time.get_ticks_usec(), 0.0)
			await p._warte(0.35)
		p._soll("Durchsicht: Klarbild rechnet und wird gezeigt", d.kamera.klar != null and d.kamera.klar.bereit and d.kamera.klar.fehler == "" and d._netz.visible, [d.kamera.letztes, d._deckung])
		var alt: Klarbild = d.kamera.klar
		Einst.setze("klar_schaerfe", 0.4)
		p._soll("Durchsicht: Regler wirken sofort", d.kamera.klar == alt and is_equal_approx(alt.regler.x, 0.4), alt.regler)
	h.spieler.reisen("kantine")
	await p._warte(1.0)
	p._soll("Durchsicht: Reisen bringt das Büro zurück", not d.an and h.welt.visible and h.welt.raeume.kantine.visible and not p.get_viewport().transparent_bg and d.kamera.stand == "aus" and not d._netz.visible)
	p._soll("Durchsicht: der Helfer ist beendet", d.kamera._rohr.is_empty() and d.kamera._faden == null)
	for n: String in ["durchsicht_bild", "klar_schaerfe"]:
		Einst.setze(n, Einst.STANDARD[n])
	h.spieler.setzen("chef")
