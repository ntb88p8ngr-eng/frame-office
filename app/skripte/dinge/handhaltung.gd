class_name HandHaltung
extends RefCounted
## Haltungen der Hand in Grad, Aufbau wie in HandModell: je Finger Grund-, Mittel-, Endgelenk, Spreizung; am Ende die Daumendrehung.

const HALTUNGEN := {
	"offen": [22, 32, 18, -2, 27, 38, 22, 0, 32, 42, 24, 1, 35, 43, 24, 2, 5, 16, 18, 6, -12],
	"locker": [16, 25, 14, -3, 27, 38, 22, 0, 32, 42, 24, 1, 35, 43, 24, 2, 5, 16, 18, 6, -12],
	"griff": [42, 50, 30, 0, 52, 62, 36, 0, 58, 64, 36, 0, 60, 60, 34, 0, 7, 4, 5, 18, -24],
	"faust": [82, 100, 62, 0, 84, 102, 62, 0, 86, 102, 62, 0, 84, 96, 60, -2, 32, 50, 51, -25, -32],
	"zeigen": [-2, 6, 4, -2, 78, 96, 60, 0, 82, 98, 60, 0, 80, 92, 58, 0, 17, 34, 42, 3, -38],
	"daumen_hoch": [82, 100, 62, 0, 84, 102, 62, 0, 86, 102, 62, 0, 84, 96, 60, -2, -10, 0, -6, -4, 0],
	"glas": [38, 38, 24, -2, 42, 40, 26, 0, 46, 42, 26, 0, 48, 42, 26, 3, 8, 10, 14, 10, -22],
	"zigarette": [20, 22, 12, 1, 18, 22, 12, -1, 55, 60, 35, 0, 60, 62, 35, 0, 10, 22, 26, 12, -26],
	"flach": [52, 30, 15, -1, 54, 32, 16, 0, 58, 36, 18, 0, 60, 38, 20, 0, 23, 2, 2, 22, -24],
	"abzug": [30, 34, 18, -2, 10, 16, 10, 0, 14, 20, 12, 1, 16, 22, 12, 3, 2, 8, 8, 4, -6],
	"prise": [50, 44, 24, 0, 26, 30, 18, 0, 26, 30, 18, 1, 24, 28, 16, 3, 13, 29, 27, -2, -29],
	"knopf": [10, 14, 8, -3, 8, 10, 6, 0, 10, 12, 8, 1, 12, 14, 8, 3, 0, 6, 6, 2, -4],
	"maus": [14, 20, 10, -3, 13, 21, 11, 1, 24, 34, 18, 4, 30, 38, 20, 6, 4, 14, 16, 4, -14],
	"stift": [46, 42, 22, -2, 50, 48, 26, -1, 58, 60, 34, 0, 62, 60, 34, 0, 16, 22, 19, 10, -29],
}

## Zustand des Controllers in eine Haltung übersetzen. Berührungen: 1 ja, 0 nein, -1 unbekannt (nicht jeder Controller meldet sie).
static func aus(abzug: float, abzug_beruehrt: int, griff: float, daumen: int, griff_beruehrt := false, zeigt := false) -> PackedFloat32Array:
	var h := PackedFloat32Array(HALTUNGEN.offen)
	var g := maxf(griff, 0.16 if griff_beruehrt else 0.0)
	_drei(h, 4, 16, "offen", "griff", "faust", g)
	# Zeigefinger: locker gebeugt, wenn er nicht am Abzug liegt; gestreckt nur beim Zeigen
	var am_abzug := abzug > 0.03 or abzug_beruehrt == 1
	if zeigt or not am_abzug and (abzug_beruehrt == 0 or griff > 0.3):
		_teil(h, 0, 4, "locker" if griff < 0.3 and not zeigt else "zeigen", 1.0)
		if zeigt:
			_teil(h, 4, 16, "zeigen", maxf(griff, 0.75))
	elif am_abzug:
		_teil(h, 0, 4, "abzug", 1.0)
		_teil(h, 0, 4, "faust" if griff > 0.4 else "prise", abzug)
	# Daumen
	if daumen == 0:
		_teil(h, 16, 21, "offen", 1.0)
		_teil(h, 16, 21, "daumen_hoch", smoothstep(0.35, 0.75, griff))
	else:
		var zu := griff if daumen == -1 else maxf(griff, 0.5)
		_drei(h, 16, 21, "offen", "griff", "faust" if am_abzug else "zeigen", zu)
		if am_abzug and griff <= 0.4 and daumen == 1:
			_teil(h, 16, 21, "prise", abzug)
	return h


## Hände am Flipper oder Automaten: flach am Gehäuse, der Zeigefinger drückt den Knopf
static func am_knopf(abzug: float) -> PackedFloat32Array:
	var h := PackedFloat32Array(HALTUNGEN.knopf)
	h[0] += abzug * 12
	h[1] += abzug * 20
	h[2] += abzug * 8
	return h


static func _teil(h: PackedFloat32Array, von: int, bis: int, name: String, w: float) -> void:
	var z: Array = HALTUNGEN[name]
	for i in range(von, bis):
		h[i] = lerpf(h[i], z[i], clampf(w, 0, 1))


static func _drei(h: PackedFloat32Array, von: int, bis: int, a: String, b: String, c: String, t: float) -> void:
	_teil(h, von, bis, a, 1.0)
	_teil(h, von, bis, b, t * 2)
	_teil(h, von, bis, c, t * 2 - 1)


## Fingerwinkel aus den Gelenken des Hand-Trackings (auch vom Controller geschätzte). Daumenwurzel bleibt berechnet.
static func aus_tracker(t: XRHandTracker, h: PackedFloat32Array) -> void:
	var w := t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM)
	if w.origin == Vector3.ZERO:
		return
	var erste: Array[int] = [XRHandTracker.HAND_JOINT_INDEX_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_MIDDLE_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_RING_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_PINKY_FINGER_METACARPAL]
	var quer := w.basis.x.normalized()
	for f in 4:
		var p: Array[Vector3] = []
		for k in 5:
			p.append(t.get_hand_joint_transform(erste[f] + k).origin)
		for g in 3:
			var a := p[g + 1] - p[g]
			var b := p[g + 2] - p[g + 1]
			if a.length_squared() < 1e-6 or b.length_squared() < 1e-6:
				return
			h[f * 4 + g] = clampf(-rad_to_deg(a.signed_angle_to(b, quer)), -12, [95, 112, 75][g])
	var d: Array[Vector3] = []
	for k: int in [XRHandTracker.HAND_JOINT_THUMB_METACARPAL, XRHandTracker.HAND_JOINT_THUMB_PHALANX_PROXIMAL, XRHandTracker.HAND_JOINT_THUMB_PHALANX_DISTAL, XRHandTracker.HAND_JOINT_THUMB_TIP]:
		d.append(t.get_hand_joint_transform(k).origin)
	h[17] = clampf(rad_to_deg((d[1] - d[0]).angle_to(d[2] - d[1])), 0, 60)
	h[18] = clampf(rad_to_deg((d[2] - d[1]).angle_to(d[3] - d[2])), 0, 70)
