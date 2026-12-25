extends Node3D
## 三名裁判：主審站在捕手後面判好壞球，一、三壘審在界外區判出局與安全上壘。
## 只有動作，不影響比賽；判決由 squad（跑壘）和 main（好壞球）通知。

const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")

enum { PLATE, FIRST, THIRD }
const SPOTS: Array[Vector3] = [Vector3(-0.22, 0.0, 2.15), Vector3(22.6, 0.0, -20.6), Vector3(-22.6, 0.0, -20.6)]
const COLORS := {
	"word": -1, "jersey": Color(0.10, 0.11, 0.14), "pants": Color(0.42, 0.43, 0.46), "socks": Color(0.1, 0.1, 0.12),
	"trim": Color(0.10, 0.11, 0.14), "shoe": Color(0.06, 0.06, 0.07), "hat": Color(0.08, 0.09, 0.12),
}
## 每個手勢做多久（秒）。
const HOLD := {"strike": 0.95, "strikeout": 1.5, "out": 1.3, "safe": 1.2, "foul": 1.2, "homer": 2.4}

var _low := 0.0
var _men: Array[Character] = []
var _call: Array[Dictionary] = [{}, {}, {}]


func build(plate_layer: int) -> void:
	for i in 3:
		var c := Character.new()
		add_child(c)
		c.setup("umpire", COLORS, str(70 + i))
		c.position = SPOTS[i]
		_men.append(c)
	_men[PLATE].set_layers(1 << (plate_layer - 1))


## base：在哪個壘判決（0 或 4 是本壘）。
func signal_call(kind: String, base := 0) -> void:
	var who := PLATE
	if base == 1 or base == 2:
		who = FIRST
	elif base == 3:
		who = THIRD
	_call[who] = {"kind": kind, "t": 0.0}


func quiet() -> void:
	_call = [{}, {}, {}]


## look：大家在看的地方（球）；low：0 站著 – 1 主審蹲到捕手肩膀後面看球進壘。
func update(delta: float, clock: float, look: Vector3, low: float) -> void:
	_low = move_toward(_low, low, 2.5 * delta)
	for i in 3:
		var c := _men[i]
		var face := look - c.position
		face.y = 0.0
		var yaw := atan2(-face.x, -face.z) if face.length() > 1.0 else 0.0
		if i == PLATE and (_low > 0.0 or not _call[i].is_empty()):
			yaw = 0.0
		c.rotation.y = rotate_toward(c.rotation.y, yaw, 5.0 * delta)
		c.watch = look
		var call: Dictionary = _call[i]
		if not call.is_empty():
			call["t"] += delta
			if float(call["t"]) < float(HOLD[call["kind"]]):
				c.apply_pose(Poses.umpire_call(call["kind"], float(call["t"]) / float(HOLD[call["kind"]])))
				continue
			_call[i] = {}
		var pose := Poses.waiting(0 if i != PLATE else 2, clock * 1.1 + i)
		if i == PLATE:
			pose = Poses.blend(pose, Poses.umpire_crouch(), _low)
			pose["tag"] = "ump"
		c.apply_pose(pose)
