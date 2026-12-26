extends SceneTree
## 追球鏡頭的自動測試：各種方向的球都不能讓視角亂轉。執行：godot --headless --path godot -s res://tests/test_camera.gd

const CameraRig := preload("res://scripts/game/camera_rig.gd")
const PlaySim := preload("res://scripts/sim/play_sim.gd")

const PlayFrame := preload("res://scripts/game/play_frame.gd")
const Squad := preload("res://scripts/game/squad.gd")

const Trail := preload("res://scripts/game/ball_trail.gd")

const START := Vector3(0.32, 1.78, 4.1)          # 打擊視角
const START_LOOK := Vector3(0.12, 0.92, -18.44)
const DT := 1.0 / 60.0

var failures := 0


func _init() -> void:
	_test_all_directions()
	_test_uneven_frames()
	_test_cut()
	_test_plays()
	await process_frame
	_test_trail()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _path(mph: float, la: float, spray: float) -> PackedVector3Array:
	var l := deg_to_rad(la)
	var s := deg_to_rad(spray)
	var dir := Vector3(sin(s) * cos(l), sin(l), -cos(s) * cos(l))
	var spin := Vector3(dir.z, 0.0, -dir.x).normalized() * (-220.0 if la > 0.0 else 120.0)
	var path := PlaySim.simulate_path(Vector3(0.1, 0.8, -0.3), dir * mph / 2.23694, spin)
	var samples: PackedVector3Array = path["samples"]
	# 只看到確定界外或飛出牆外之後一小段；再後面球只是自己落地，鏡頭跟不跟得上不重要
	if path["foul"]:
		return samples.slice(0, int(path["foul_index"]) + 72)
	if path["home_run"]:
		return samples.slice(0, int(path["hr_index"]) + 152)
	return samples


## 一整圈的方向 × 滾地到沖天炮 × 強弱：轉速、偏航範圍都有上限，界內球大多留在畫面裡。
func _test_all_directions() -> void:
	print("\n[every direction]")
	var worst_turn := 0.0
	var worst_yaw := 0.0
	var fair_frames := 0
	var fair_seen := 0
	var n := 0
	for mph: float in [40.0, 75.0, 105.0]:
		for la: float in [-15.0, 5.0, 25.0, 50.0, 75.0, 88.0]:
			for spray in range(-180, 180, 15):
				n += 1
				var rig := CameraRig.new()
				rig.snap(START, START_LOOK, 40.0)
				for p in _path(mph, la, float(spray)):
					var before := rig.direction()
					rig.follow(p, DT)
					worst_turn = maxf(worst_turn, before.angle_to(rig.direction()) / DT)
					worst_yaw = maxf(worst_yaw, absf(rig.yaw))
					if absi(spray) <= 45:
						fair_frames += 1
						if rig.direction().angle_to(p - rig.pos) < deg_to_rad(rig.fov * 0.5):
							fair_seen += 1
	print("  %d hits: fastest turn %.0f deg/s, widest yaw %.0f deg, fair balls in view %.1f%%" % [n, rad_to_deg(worst_turn), rad_to_deg(worst_yaw), 100.0 * fair_seen / fair_frames])
	expect(worst_turn < CameraRig.MAX_TURN * 1.05, "the camera never turns faster than its limit")
	expect(worst_yaw < CameraRig.YAW_LIMIT + 0.02, "the camera always faces the field")
	expect(fair_seen > fair_frames * 0.95, "fair balls stay in view")


## 掉幀時（時間步長忽大忽小）也不能超速或發散。
func _test_uneven_frames() -> void:
	print("\n[uneven frames]")
	var path := _path(70.0, 80.0, 170.0)
	var rig := CameraRig.new()
	rig.snap(START, START_LOOK, 40.0)
	var t := 0.0
	var worst := 0.0
	var i := 0
	while t < (path.size() - 1) * PlaySim.DT:
		var dt: float = [0.008, 0.05, 0.016, 0.12][i % 4]
		i += 1
		t += dt
		var before := rig.direction()
		rig.follow(path[mini(int(t / PlaySim.DT), path.size() - 1)], dt)
		worst = maxf(worst, before.angle_to(rig.direction()) / dt)
	print("  fastest turn %.0f deg/s" % rad_to_deg(worst))
	expect(worst < CameraRig.MAX_TURN * 1.05, "dropped frames do not spin the camera")


## 投手視角面向本壘，換到追球鏡頭要轉半圈：直接切。打擊視角本來就朝外野：平滑移過去。
func _test_cut() -> void:
	print("\n[cuts]")
	var ball := Vector3(2.0, 3.0, -15.0)
	var rig := CameraRig.new()
	rig.snap(Vector3(0.75, 2.95, -24.9), Vector3(0.0, 0.95, 0.0), 16.0)
	expect(rig.should_cut(CameraRig.follow_pos(ball), ball), "pitching view cuts to the follow camera")
	rig.snap(START, START_LOOK, 40.0)
	expect(not rig.should_cut(CameraRig.follow_pos(ball), ball), "batting view eases into the follow camera")


## 沒有場景時球在哪裡：飛行路徑，接到之後照傳球走。
func _ball_at(play: Dictionary, t: float) -> Vector3:
	if t < float(play["field_time"]):
		return Squad.ball_on_path(play, t)
	var at: Vector3 = play["field_pos"] + Vector3.UP
	for th in play["throws"]:
		if t < float(th["t0"]):
			break
		at = (th["from"] as Vector3).lerp(th["to"], minf(1.0, (t - float(th["t0"])) / maxf(float(th["t1"]) - float(th["t0"]), 0.001)))
	return at


## 完整的守備：接球時人物夠大，球和處理球的人都在畫面裡，鏡頭轉動和變焦都不超過上限。
func _test_plays() -> void:
	for aspect: float in [16.0 / 9.0, 9.0 / 16.0]:
		print("\n[plays, aspect %.2f]" % aspect)
		var worst_pan := 0.0
		var worst_zoom := 0.0
		var frames := 0
		var seen := 0
		var tall: Array[float] = []
		for i in 120:
			var rng := RandomNumberGenerator.new()
			rng.seed = i
			var l := deg_to_rad(rng.randf_range(-15.0, 45.0))
			var s := deg_to_rad(rng.randf_range(-42.0, 42.0))
			var dir := Vector3(sin(s) * cos(l), sin(l), -cos(s) * cos(l))
			var spin := Vector3(dir.z, 0.0, -dir.x).normalized() * (-220.0 if l > 0.0 else 120.0)
			var bases: Array[int] = [7 if i % 3 == 0 else -1, 8 if i % 5 == 0 else -1, -1]
			var play := PlaySim.simulate(Vector3(0.1, 0.8, -0.3), dir * rng.randf_range(60.0, 105.0) / 2.23694, spin, bases, 3, 0, 1, rng)
			if int(play["fielder"]) < 0:
				continue
			var rig := CameraRig.new()
			rig.snap(START, START_LOOK, 40.0)
			var t := 0.0
			var fielded := false
			while t < minf(float(play["end_time"]), 9.0):
				var ball := _ball_at(play, t)
				var before := rig.direction()
				var fov := rig.fov
				rig.frame(PlayFrame.stand(play), ball, PlayFrame.points(play, t), aspect, DT)
				worst_pan = maxf(worst_pan, before.angle_to(rig.direction()) / DT / deg_to_rad(rig.fov))
				worst_zoom = maxf(worst_zoom, absf(log(rig.fov / fov)) / DT)
				var off := CameraRig._angles(rig.pos, ball) - Vector2(rig.yaw, rig.pitch)
				var half := tan(deg_to_rad(rig.fov) * 0.5)
				frames += 1
				if absf(off.y) < atan(half) and absf(off.x) < atan(half * aspect):
					seen += 1
				if not fielded and t >= float(play["field_time"]):
					fielded = true
					tall.append(1.8 / (2.0 * half * rig.pos.distance_to(play["field_pos"])))
				t += DT
		tall.sort()
		var mid := tall[tall.size() / 2]
		print("  %d plays: fastest pan %.2f screens/s, zoom %.2f/s, ball in view %.1f%%, fielder %.1f%% of the screen" % [tall.size(), worst_pan, worst_zoom, 100.0 * seen / frames, 100.0 * mid])
		expect(worst_pan < CameraRig.TURN_PER_FOV, "never pans faster than the ball camera")
		expect(worst_zoom < CameraRig.MAX_ZOOM * 1.05, "zooms smoothly")
		expect(seen > frames * 0.97, "the ball stays in view")
		expect(mid > 0.10, "the fielder is big enough to read")


## 高飛球過最高點時軌跡在畫面上會對折：看得見的部分只能在淡掉的那一下子是折的，上升時整條都要在。
func _test_trail() -> void:
	print("\n[trail]")
	for fps: float in [60.0, 20.0]:
		var folded := [0.0, 0.0]     # 沒開、有開 hide_bend 時，一顆球的軌跡最久有幾秒是對折的（頭尾差超過 90 度）
		var rising := 1.0
		for hide in 2:
			for spray: float in [-20.0, -12.0, 3.0, 15.0]:
				var cam := Camera3D.new()
				root.add_child(cam)
				var trail := Trail.new()
				root.add_child(trail)
				trail.hide_bend = hide == 1
				var rig := CameraRig.new()
				rig.snap(START, START_LOOK, 40.0)
				var path := _path(95.0, 45.0, spray)
				var t := 0.0
				var time := 0.0
				while t < 4.5:
					var ball := path[int(t / PlaySim.DT)]
					rig.follow(ball, 1.0 / fps)
					cam.position = rig.pos
					cam.look_at(rig.pos + rig.direction())
					cam.fov = rig.fov
					trail.add_point(ball)
					trail.rebuild(cam, 1.0 / fps)
					if hide == 1 and t < 1.0:
						rising = minf(rising, trail._shown.min())
					# 頭尾方向差多少（只看還看得見的點）
					var seen: Array[Vector2] = []
					for i in trail._points.size():
						if trail._shown[i] > 0.35 and not cam.is_position_behind(trail._points[i]):
							seen.append(cam.unproject_position(trail._points[i]))
					if seen.size() > 3 and absf((seen[1] - seen[0]).angle_to(seen[-1] - seen[-2])) > PI * 0.5:
						time += 1.0 / fps
					t += 1.0 / fps
				folded[hide] = maxf(folded[hide], time)
				trail.free()
				cam.free()
		print("  %d fps: trail folded over for %.2f s, %.2f s without fading" % [fps, folded[1], folded[0]])
		expect(folded[0] > 0.8 and folded[1] < 0.25, "a fly ball's trail does not fold over at the top")
		expect(rising > 0.95, "the whole trail shows while the ball rises")
