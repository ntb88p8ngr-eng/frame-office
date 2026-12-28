class_name Hand
extends RefCounted
## Eine Hand: Controller in VR oder die Maus am Bildschirm. Alle Dinge und Schalter fragen nur diese Klasse.

const PUNKTE := 7

var quelle := {}                   ## Eintrag aus Spieler, leer bei der Maus
var links := false
var maus := false
var da := false
var lage := Transform3D()          ## Griff
var von := Vector3.ZERO            ## Zeigestrahl
var richtung := Vector3.FORWARD
var spitze := Vector3.ZERO         ## Zeigefinger
var abzug := 0.0
var druck := false
var druck_neu := false
var los_neu := false
var greift := false
var stick := Vector2.ZERO
var haelt: Ding
var griff: Object                  ## Hebel, Kolben: packen(h), fuehren(h, dt), lassen(h)
var fuer: Object                   ## Taster, der gerade gedrückt wird
var tempo := Vector3.ZERO
var dreh := Vector3.ZERO
var weite := 0.6                   ## Maus: Abstand vor der Kamera
var neigung := 0.0                 ## Maus: Kippen des gehaltenen Dings
var zum_mund := 0.0                ## Maus: 0 vor der Kamera, 1 am Mund
var tippt := false                 ## Finger ist nah an etwas zum Antippen: Hand zeigt
var auf_maus := false              ## liegt auf der Maus am Schreibtisch
var belegt := false                ## Abzug gehört gerade dem Flipper oder Automaten
var _spur: Array[Array] = []


func lesen(dt: float) -> void:
	if not maus:
		var z: XRController3D = quelle.ziel
		var g: Node3D = quelle.griff
		da = z.get_is_active() and z.get_has_tracking_data()
		von = z.global_position
		richtung = -z.global_basis.z.normalized()
		var m: HandModell = quelle.get("modell")
		spitze = m.spitze() if m else von + richtung * 0.03
		lage = g.global_transform.orthonormalized()
		stick = z.get_vector2("primary")
		_druck(z.get_float("trigger"))
	_messen(dt)


func _druck(a: float) -> void:
	abzug = a
	var an := a > (0.35 if druck else 0.55)
	druck_neu = an and not druck
	los_neu = druck and not an
	druck = an


func _messen(dt: float) -> void:
	_spur.append([dt, lage])
	if _spur.size() > PUNKTE:
		_spur.pop_front()
	var zeit := 0.0
	for i in range(1, _spur.size()):
		zeit += _spur[i][0]
	if zeit <= 0.0001:
		tempo = Vector3.ZERO
		dreh = Vector3.ZERO
		return
	var a: Transform3D = _spur[0][1]
	tempo = (lage.origin - a.origin) / zeit
	var q := (lage.basis.get_rotation_quaternion() * a.basis.get_rotation_quaternion().inverse()).normalized()
	if q.w < 0:
		q = -q
	var w := q.get_angle()
	dreh = q.get_axis() * w / zeit if w > 0.001 else Vector3.ZERO


## Nach dem Versetzen des Spielers: Sprung nicht als Wurf werten
func vergessen() -> void:
	_spur.clear()
	tempo = Vector3.ZERO
	dreh = Vector3.ZERO


func puls(kraft := 0.4, dauer := 0.02) -> void:
	if quelle and quelle.has("ziel"):
		(quelle.ziel as XRController3D).trigger_haptic_pulse("haptic", 0, clampf(kraft, 0, 1), dauer, 0)
