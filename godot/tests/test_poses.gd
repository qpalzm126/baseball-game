extends SceneTree
## 球員動作測試：出手時球在正確的位置、手握得到球棒、腳不會陷進地裡、動作不會突然跳開。
## godot --headless --path godot -s res://tests/test_poses.gd

const Character := preload("res://scripts/game/skinned_character.gd")
const Poses := preload("res://scripts/game/poses.gd")
const BatMesh := preload("res://scripts/game/bat_mesh.gd")
const BatterMotion := preload("res://scripts/game/batter_motion.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")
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
	_batting()
	_blending()
	_looks()
	_bat_turn()
	_hands()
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


## 握球時手指碰得到球、但不會穿過去；接球時手套的球窩朝著球來的方向；球在手套裡。
func _hands() -> void:
	for side: float in [1.0, -1.0]:
		var c := _make("pitcher", 17)
		c.apply_pose(Poses.pitcher_card(side, 0))
		var s := "r" if side > 0 else "l"
		var ball: Vector3 = c.to_local(c.ball_pos[s])
		var near := 1.0
		var tips := 0.0
		for f: String in Character.FINGERS + ["thumb"]:
			for j in [2, 3, 4]:
				var name := "%s_0%d_%s" % [f, j, s] if j < 4 else "%s_04_leaf_%s" % [f, s]
				var d := c._to_char(c._pos(name)).distance_to(ball)
				near = minf(near, d)
				if j == 4 and f in ["index", "middle", "thumb"]:
					tips = maxf(tips, d)
		check(near > Character.BALL + 0.003, "%s手握球：指節離球心最近 %.1f 公分，沒有穿過球" % ["右" if side > 0 else "左", near * 100.0])
		check(tips < Character.BALL + 0.025, "指尖都扣在球上（最遠 %.1f 公分）" % (tips * 100.0))
		c.free()
	var c := _make("catcher", 5)
	for y: float in [0.3, 0.6, 1.0]:
		c.cut_pose()
		c.apply_pose(Poses.squat(Vector3(-0.1, y, -0.5)))
		var hand: int = c._bone["hand_l"]      # 靜止時手心朝下
		var face: Vector3 = (c._kb * c._g[hand].basis * (c._rg[hand].basis as Basis).inverse() * Vector3.DOWN).normalized()
		check(face.z < -0.9, "捕手手套高度 %.1f：球窩朝著投手" % y)
		check((c.ball_pos["l"] as Vector3).distance_to(c.hand_pos["l"]) < 0.16, "接到的球在手套裡")
	c.free()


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


## 打者從預備、蓄力、揮棒到收棒：兩隻手都包住握把、手腕沒有折斷、球棒不穿過頭、擊球時跟物理模型一致。
func _batting() -> void:
	var off := 0.0       # 掌心離握把多遠
	var bend := 0.0      # 手跟前臂的夾角
	var head := 9.0      # 球棒離頭中心最近多少
	var jump := 0.0      # 1/240 秒內手移動最多多少
	var miss := 0.0      # 擊球前後畫面上的棒頭離物理位置多遠
	var low := 9.0
	for n in [1, 21, 27, 44, 58]:
		for side: float in [1.0, -1.0]:
			for aim: Vector3 in [Vector3(0, 0.8, 0), Vector3(0.22, 0.5, 0), Vector3(-0.22, 1.05, 0), Vector3(0.22, 1.05, 0), Vector3(-0.22, 0.5, 0)]:
				var c := _make("batter", n)
				c.position = Vector3(BatModel.body_x_for(int(side), Vector2.ZERO), 0.0, 0.05)
				c.rotation.y = -side * PI * 0.5
				var to_local := c.global_transform.affine_inverse()
				var bat := BatModel.new()
				var after := 0.0
				var last := Vector3.ZERO
				for k in 400:
					var load := minf(k / 100.0, 1.0)
					var ph: Array[float] = [0.0, 0.0]
					var hold := BatterMotion.ready(side, load, 0.0)
					if k == 120:
						bat.start(aim, int(side))
					if k >= 120:
						if bat.finished:
							after += 1.0 / 240.0
						bat.advance(1.0 / 240.0)
						ph = BatterMotion.phase(bat, after)
						hold = BatterMotion.swing(bat, after, hold, to_local)
						if absf(bat.theta()) < 0.4:
							var spot := bat.hands + bat.dir_at(bat.theta()) * BatModel.SWEET_SPOT
							var knob := c.to_global(hold[0])
							miss = maxf(miss, spot.distance_to(Geometry3D.get_closest_point_to_segment(spot, knob, knob + (c.global_basis * hold[1]).normalized() * 0.85)))
					var pose := BatterMotion.pose(side, load, ph, hold, 0.0, c.style())
					c.apply_pose(pose)
					low = minf(low, minf(pose["foot_l"].y, pose["foot_r"].y))
					for s: String in ["l", "r"]:
						off = maxf(off, (c.hand_pos[s] as Vector3).distance_to(c.to_global(pose["hand_" + s])))
						bend = maxf(bend, c.wrist_bend(s))
					var skull := c.head_center()
					var grip := c.to_global(hold[0])
					var tip := grip + (c.global_basis * hold[1]).normalized() * 0.85
					head = minf(head, Geometry3D.get_closest_point_to_segment(skull, grip, tip).distance_to(skull))
					if k > 0:
						jump = maxf(jump, hold[0].distance_to(last))
					last = hold[0]
				c.free()
	check(off < 0.05, "打者雙手都握在握把上（最多差 %.1f 公分）" % (off * 100.0))
	check(bend < 90.0, "打者手腕最多彎 %.0f 度" % bend)
	check(head > 0.15, "球棒離頭中心至少 %.0f 公分" % (head * 100.0))
	check(jump < 0.06, "揮棒時手沒有跳開（1/240 秒最多 %.1f 公分）" % (jump * 100.0))
	check(miss < 0.10, "擊球前後畫面上的球棒跟物理模型最多差 %.1f 公分" % (miss * 100.0))
	check(low > -0.001, "打者的腳沒有陷進地裡")
