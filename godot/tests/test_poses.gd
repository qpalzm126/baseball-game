extends SceneTree
## 球員動作測試：出手時球在正確的位置、手握得到球棒、腳不會陷進地裡、動作不會突然跳開。
## godot --headless --path godot -s res://tests/test_poses.gd

const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const BatMesh := preload("res://scripts/game/bat_mesh.gd")
const COLORS := {
	"jersey": Color.WHITE, "pants": Color.WHITE, "socks": Color.BLUE, "trim": Color.BLUE, "shoe": Color.BLACK, "hat": Color.BLUE,
}

var fails := 0
var started := false


func _process(_delta: float) -> bool:
	if started:
		return true
	started = true
	_pitcher_release()
	_motions()
	_blending()
	_looks()
	_bat_turn()
	print("\n%s (%d failures)" % ["ALL PASSED" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
	return true


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1


func _make(kind: String, number: int) -> Character:
	var c := Character.new()
	root.add_child(c)
	c.setup(kind, COLORS, str(number))
	return c


func _pitcher_release() -> void:
	var worst := 0.0
	for n in [1, 17, 23, 44, 58]:
		for s: float in [1.0, -1.0]:
			var c := _make("pitcher", n)
			var target := Vector3(0.55 * s, 1.55, -1.85)
			c.apply_pose(Poses.pitcher(Poses.RELEASE_TIME, s, c.to_local(target), float(c.style()["windup"])))
			worst = maxf(worst, (c.hand_pos["r" if s > 0 else "l"] as Vector3).distance_to(target))
			c.free()
	check(worst < 0.08, "投手出手時手離出手點最多 %.1f 公分" % (worst * 100.0))


func _motions() -> void:
	var rel := Vector3(0.55, 1.55, -1.85)
	var motions := {
		"投球": [2.0, func(t: float) -> Dictionary: return Poses.pitcher(t, 1.0, rel, 1.55)],
		"跑步": [1.0, func(t: float) -> Dictionary: return Poses.run(fmod(t * 3.6, 1.0), 1.0)],
		"傳球": [0.65, func(t: float) -> Dictionary: return Poses.throw_ball(t / 0.65)],
		"滑壘": [0.3, func(t: float) -> Dictionary: return Poses.slide(t / 0.24)],
		"飛撲": [0.6, func(t: float) -> Dictionary: return Poses.dive(Vector3(0.1, 0.6, -1.0), t / 0.36, smoothstep(0.38, 0.56, t))],
	}
	for title: String in motions:
		var length: float = motions[title][0]
		var f: Callable = motions[title][1]
		var low := 9.0
		var jump := 0.0
		var last := {}
		var t := 0.0
		while t <= length:
			var pose: Dictionary = f.call(t)
			for k: String in ["foot_l", "foot_r", "pelvis", "hand_l", "hand_r"]:
				var v: Vector3 = pose[k]
				low = minf(low, v.y)
				if not last.is_empty():
					jump = maxf(jump, v.distance_to(last[k]))
			last = pose
			t += 1.0 / 60.0
		check(low > -0.03, "%s：手腳沒有陷進地裡（最低 %.2f 公尺）" % [title, low])
		check(jump < 0.65, "%s：每一格最多移動 %.2f 公尺" % [title, jump])


## 換動作時從前一個姿勢滑過去，不是瞬間切換。
func _blending() -> void:
	var c := _make("pitcher", 5)
	c.apply_pose(Poses.ready(1.0, 0.0))
	var before: Vector3 = c.hand_pos["r"]
	var cheer := Poses.cheer(1, 0.0)
	c.apply_pose(cheer)
	check((c.hand_pos["r"] as Vector3).distance_to(before) < 0.5, "換動作的第一格手沒有跳開")
	c.cut_pose()
	c.set_number("6")
	c.apply_pose(cheer)
	check((c.hand_pos["r"] as Vector3).y > 1.7, "cut_pose 之後直接擺到新動作")
	c.free()


func _looks() -> void:
	var a := _make("batter", 27)
	var b := _make("pitcher", 27)
	check(a.style() == b.style(), "同一個背號打擊和守備長一樣")
	a.soil(0.4)
	b.refresh_dirt()
	check(Character.laundry.size() == 1, "弄髒的球衣跟著背號，不跟著位置")
	Character.laundry.clear()
	a.free()
	b.free()


## 球棒停在固定姿勢（觸擊、三振後垂下）時每一格都會再轉向同一個方向，不能因為太接近就出錯。
func _bat_turn() -> void:
	print("球棒轉向")
	for goal: Vector3 in [Vector3(-0.32, 0.9, 0.42).normalized(), Vector3(0.25, -0.95, -0.2).normalized(), Vector3.UP]:
		var dir := Vector3(0.32, 0.9, 0.42).normalized()
		var unit := true
		for i in 600:
			dir = BatMesh.turn(dir, goal, 0.11)
			unit = unit and dir.is_normalized()
		check(unit and dir.distance_to(goal) < 0.001, "轉到 %s 並停住" % goal)
