extends SceneTree
## 蝴蝶球的飄動和球路取樣。執行：godot --headless --path godot -s res://tests/test_flutter.gd

const BP := preload("res://scripts/physics/ball_physics.gd")
const PL := preload("res://scripts/physics/pitch_library.gd")

const RELEASE := Vector3(-0.55, 1.80, -16.59)
const TARGET := Vector3(0.1, 0.8, 0.0)
const FLUTTER := 9.0

var failures := 0


func _init() -> void:
	var speed := 74.0 / 2.23694
	var spin := PL.spin_vector(PL.PITCHES["FF"], 1)
	var plain_vel := BP.solve_launch(RELEASE, TARGET, speed, Vector3.ZERO)
	var a: Dictionary = BP.simulate_to_plane(RELEASE, plain_vel, spin, 0.0)
	var b: Dictionary = BP.simulate_to_plane(RELEASE, plain_vel, spin, 0.0, BP.STEP, Vector3.ZERO)
	_check((a["pos"] as Vector3) == (b["pos"] as Vector3), "no flutter leaves a pitch unchanged")

	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var biggest := 0.0
	var smallest := 99.0
	for n in 12:
		var fl := Vector3(FLUTTER, rng.randf() * TAU, rng.randf() * TAU)
		var vel := BP.solve_launch(RELEASE, TARGET, speed, Vector3.ZERO, fl)
		var cross: Vector3 = BP.simulate_to_plane(RELEASE, vel, Vector3.ZERO, 0.0, BP.STEP, fl)["pos"]
		_check(cross.distance_to(TARGET) < 0.01, "a fluttering pitch still arrives where it was aimed (%.3f m off)" % cross.distance_to(TARGET))
		# 從半路接著算，要走同一條路線（打者輔助、觸身球都從中途推算）
		var path := BP.trace_to_plane(RELEASE, vel, Vector3.ZERO, 0.0, 0.4, fl)
		_check(path[-1].distance_to(cross) < 0.002 and absf(path[-1].z) < 0.0001, "the traced path ends at the same crossing point")
		var wander := 0.0
		var straight := BP.trace_to_plane(RELEASE, plain_vel, Vector3.ZERO, 0.0, 0.4)
		for i in mini(path.size(), straight.size()):
			wander = maxf(wander, Vector2(path[i].x - straight[i].x, path[i].y - straight[i].y).length())
		biggest = maxf(biggest, wander)
		smallest = minf(smallest, wander)
	_check(smallest > 0.05, "every knuckleball wanders at least 5 cm off a plain pitch (least %.1f cm)" % (smallest * 100.0))
	_check(biggest < 0.30, "none wanders more than 30 cm (most %.1f cm)" % (biggest * 100.0))

	var straight_path := BP.trace_to_plane(RELEASE, plain_vel, spin, 0.0, 0.4)
	_check(straight_path.size() > 30 and straight_path[0] == RELEASE, "a path has a point about every 0.4 m from the release point (%d points)" % straight_path.size())
	_check(BP.flutter_acceleration(-5.0, Vector3.ZERO) == Vector3.ZERO, "zero flutter adds no force")
	print("ALL PASSED (0 failures)" if failures == 0 else "FAILED: %d" % failures)
	quit(1 if failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)
