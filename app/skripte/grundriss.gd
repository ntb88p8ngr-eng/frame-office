class_name Grundriss
extends RefCounted
## Wo man gehen kann, was im Weg steht und welche Orte es gibt. Alles in Metern, x nach Osten, z nach Süden.

## Räume und Durchgänge. Jenseits davon sind Wände.
static var flaechen: Array[Rect2] = [Rect2(-4.75, -3.75, 9.5, 7.5)]
static var hindernisse: Array[Rect2] = [
	Rect2(-1.80, -1.45, 1.15, 2.60), Rect2(-1.78, 1.32, 0.62, 0.44), Rect2(3.35, -2.95, 1.35, 2.75), Rect2(1.70, -3.60, 3.0, 1.15),
	Rect2(2.05, -2.05, 1.0, 1.0), Rect2(-4.85, 3.35, 5.75, 0.6), Rect2(1.35, 3.40, 3.3, 0.5), Rect2(-4.25, -3.95, 3.9, 0.6),
	Rect2(0.75, 0.45, 3.0, 0.95), Rect2(-4.65, -3.05, 0.6, 0.6), Rect2(-4.6, 2.2, 0.65, 0.65), Rect2(4.15, 1.65, 0.6, 0.6),
]
## Ziele im Reisemenü: Name, Standort, Blickrichtung (Gier), im Sitzen
static var orte := {
	"chef": ["Chef-PC", Vector3(-0.42, 0, -0.15), PI / 2, true],
	"studio": ["Studio-Tisch", Vector3(2.25, 0, 1.70), 0.0, true],
	"fenster": ["Fensterblick", Vector3(-3.7, 0, 0.9), PI / 2, false],
}
const RAND := 0.18
const DECKE := 3.3


static func innen(p: Vector2, rand := 0.0) -> bool:
	for f in flaechen:
		if f.grow(-rand).has_point(p):
			return true
	return false


static func frei(p: Vector2, rand := RAND) -> bool:
	if not innen(p):
		return false
	for h in hindernisse:
		if h.grow(rand).has_point(p):
			return false
	return true


## Freie Stelle möglichst nah am Wunsch. INF, wenn es im Umkreis keine gibt.
static func freie_stelle(p: Vector2, umkreis := 0.7) -> Vector2:
	if frei(p):
		return p
	var r := 0.1
	while r <= umkreis:
		for i in 16:
			var q := p + Vector2.from_angle(i * TAU / 16) * r
			if frei(q):
				return q
		r += 0.1
	return Vector2.INF


## Flugbahn vom Controller bis zum Boden. Ergebnis: {"punkte", "ziel" (Vector3 oder null)}
static func bahn(von: Vector3, richtung: Vector3) -> Dictionary:
	var v := richtung.normalized() * 7.2
	var p := von
	var punkte := PackedVector3Array([p])
	for i in 60:
		v.y -= 9.8 * 0.035
		var q := p + v * 0.035
		if q.y > DECKE or not innen(Vector2(q.x, q.z)):
			return {"punkte": punkte, "ziel": null}
		if q.y <= 0.0:
			q = p.lerp(q, p.y / maxf(p.y - q.y, 1e-5))
			punkte.append(q)
			var z := freie_stelle(Vector2(q.x, q.z))
			return {"punkte": punkte, "ziel": null if z == Vector2.INF else Vector3(z.x, 0, z.y)}
		punkte.append(q)
		p = q
	return {"punkte": punkte, "ziel": null}
