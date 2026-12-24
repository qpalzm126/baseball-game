extends SceneTree
## 物理模型的自動測試。執行：godot --headless --path godot -s res://tests/test_physics.gd

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")
const Contact := preload("res://scripts/physics/contact.gd")
const BatterBody := preload("res://scripts/physics/batter_body.gd")

var failures := 0


func _init() -> void:
	_test_pitches()
	_test_carry()
	_test_contact()
	_test_stance()
	_test_hit_by_pitch()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _test_pitches() -> void:
	print("投球")
	var release := Vector3(-0.55, 1.78, -16.6)
	var target := Vector3(0.0, 0.8, 0.0)
	for key in PitchLibrary.PITCHES:
		var def: Dictionary = PitchLibrary.PITCHES[key]
		var speed: float = float(def["mph"]) / 2.237
		var spin := PitchLibrary.spin_vector(def, 1)
		var v := BallPhysics.solve_launch(release, target, speed, spin)
		var r := BallPhysics.simulate_to_plane(release, v, spin, 0.0)
		var nospin := BallPhysics.simulate_to_plane(release, v, Vector3.ZERO, 0.0)
		var p: Vector3 = r["pos"]
		var q: Vector3 = nospin["pos"]
		var brk := (p - q) * 39.37
		print("  %s %s: %.3fs, 位移 水平 %.1f in / 垂直 %.1f in, 誤差 %.1f cm" % [key, def["name"], r["t"], brk.x, brk.y, (p - target).length() * 100.0])
		expect((p - target).length() < 0.01, "%s 能投進目標位置" % key)
	var ff := PitchLibrary.PITCHES["FF"]
	var sp := PitchLibrary.spin_vector(ff, 1)
	var v2 := BallPhysics.solve_launch(release, target, 95.0 / 2.237, sp)
	var r2 := BallPhysics.simulate_to_plane(release, v2, sp, 0.0)
	var n2 := BallPhysics.simulate_to_plane(release, v2, Vector3.ZERO, 0.0)
	var ivb := (Vector3(r2["pos"]).y - Vector3(n2["pos"]).y) * 39.37
	expect(float(r2["t"]) > 0.38 and float(r2["t"]) < 0.45, "95 mph 速球飛行時間接近真實（約 0.40 秒）")
	expect(ivb > 12.0 and ivb < 22.0, "四縫線的上飄位移在 12–22 英吋之間（%.1f）" % ivb)


func _test_carry() -> void:
	print("擊球飛行距離")
	var cases := [[45.0, 28.0, 2300.0, 115.0, 135.0], [40.0, 30.0, 2300.0, 90.0, 112.0], [45.0, 12.0, 1500.0, 60.0, 95.0]]
	for c in cases:
		var ev: float = c[0]
		var la := deg_to_rad(float(c[1]))
		var vel := Vector3(0.0, sin(la), -cos(la)) * ev
		var spin := Vector3(float(c[2]) * TAU / 60.0, 0.0, 0.0)   # 往 -Z 飛時 +X 是逆旋（backspin）
		var r := BallPhysics.simulate_carry(Vector3(0, 0.9, 0), vel, spin)
		var carry: float = r["carry"]
		print("  %.0f mph, %.0f°: %.0f ft, 滯空 %.1fs" % [ev * 2.237, c[1], carry * 3.281, r["hang"]])
		expect(carry > float(c[3]) and carry < float(c[4]), "飛行距離 %.0f m 在 %.0f–%.0f m" % [carry, c[3], c[4]])


func _hit(theta: float, rho: float, aim_x := 0.0) -> Dictionary:
	var bat := BatModel.new()
	bat.start(Vector3(aim_x, 0.8, 0.0), 1)
	bat.t = BatModel.BLEND_TIME + (BatModel.THETA_START - theta) / bat.angular_speed
	var ball_vel := Vector3(0.0, -3.0, 41.0)
	var res := Contact.resolve(bat, ball_vel, {"s": 0.66, "rho": rho, "theta": theta})
	var v: Vector3 = res["vel"]
	var ev := v.length()
	var out := {"ev": ev * 2.237, "la": rad_to_deg(asin(v.y / ev)), "spray": rad_to_deg(atan2(v.x, -v.z)), "rpm": Vector3(res["spin"]).length() * 60.0 / TAU, "quality": res["quality"]}
	var carry := BallPhysics.simulate_carry(Vector3(0, 0.8, -0.3), v, res["spin"])
	out["ft"] = float(carry["carry"]) * 3.281
	print("  theta %.2f rho %.2f → %.1f mph, LA %.1f°, 方向 %.1f°, %.0f rpm, %.0f ft, 品質 %.2f" % [theta, rho, out["ev"], out["la"], out["spray"], out["rpm"], out["ft"], out["quality"]])
	return out


func _test_contact() -> void:
	print("擊球")
	var perfect := _hit(0.0, 0.25)
	expect(perfect["ev"] > 98.0 and perfect["ev"] < 112.0, "完美擊球初速約 100–110 mph")
	expect(perfect["la"] > 18.0 and perfect["la"] < 38.0, "略打球下緣 → 理想仰角")
	expect(absf(perfect["spray"]) < 12.0, "準時 → 往中外野")
	expect(perfect["ft"] > 370.0, "完美擊球可以打出全壘打距離")
	expect(perfect["rpm"] > 1200.0 and perfect["rpm"] < 3500.0, "擊球逆旋轉速合理")
	var early := _hit(-0.6, 0.25)
	expect(early["spray"] < -15.0, "提早出棒 → 右打者拉向左外野")
	var late := _hit(0.5, 0.25)
	expect(late["spray"] > 15.0, "太晚出棒 → 推向右外野")
	var top := _hit(0.0, -0.5)
	expect(top["la"] < 5.0, "打到球的上半部 → 滾地球")
	var under := _hit(0.0, 0.8)
	expect(under["la"] > 45.0, "打到球的下緣太多 → 高飛球")
	# 碰撞偵測：把球放在甜蜜點前方，應該要判定接觸
	var bat := BatModel.new()
	bat.start(Vector3(0.0, 0.8, 0.0), 1)
	bat.t = BatModel.BLEND_TIME + BatModel.THETA_START / bat.angular_speed
	var p := bat.hands + bat.dir_at(0.0) * 0.66 + Vector3(0, 0, -0.05)
	expect(not Contact.check(bat, p, 1.0).is_empty(), "球在甜蜜點前方時偵測到接觸")
	expect(Contact.check(bat, p + Vector3(0, 0.2, 0), 1.0).is_empty(), "球高出 20 cm 時揮空")


## 打者站位：站近本壘板才能用甜蜜點打外角，站前面擊球點就往投手方向移。
func _test_stance() -> void:
	print("站位")
	var outside := Vector3(0.30, 0.8, 0.0)
	var base := BatModel.new()
	base.start(outside, 1)
	var close := BatModel.new()
	close.start(outside, 1, Vector2(-0.15, 0.0))
	var far := BatModel.new()
	far.start(outside, 1, Vector2(0.25, 0.0))
	var sweet := func(b) -> float: return b.hands.x + BatModel.SWEET_SPOT
	expect(sweet.call(close) >= outside.x - 0.01, "站近本壘板 → 甜蜜點碰得到外角球")
	expect(sweet.call(far) < sweet.call(base) - 0.1, "站遠 → 外角球只能用前端碰到")
	var inside := Vector3(-0.20, 0.8, 0.0)
	var jam := BatModel.new()
	jam.start(inside, 1, Vector2(-0.15, 0.0))
	expect(sweet.call(jam) > inside.x + 0.15, "站近本壘板 → 內角球容易被塞到")
	var up := BatModel.new()
	up.start(Vector3(0.0, 0.8, 0.0), 1, Vector2(0.0, -0.4))
	expect(is_equal_approx(up.hands.z, BatModel.HANDS_Z - 0.4), "站前面 → 擊球點往前 40 cm")
	var lefty := BatModel.new()
	lefty.start(Vector3(-0.30, 0.8, 0.0), -1, Vector2(-0.15, 0.0))
	expect(lefty.hands.x - BatModel.SWEET_SPOT <= -0.29, "左打者站近本壘板也碰得到外角")


## 投一球到本壘板平面的 (x, y)，照遊戲的步長飛到捕手，回傳第一次碰到打者的結果。
func _pitch_at_body(x: float, y: float, side: int, st := Vector2.ZERO, key := "FF") -> Dictionary:
	var def: Dictionary = PitchLibrary.PITCHES[key]
	var release := Vector3(-0.55, 1.8, -16.59)
	var b := BallPhysics.Ball.new()
	b.pos = release
	b.spin = PitchLibrary.spin_vector(def, 1)
	b.vel = BallPhysics.solve_launch(release, Vector3(x, y, 0.0), float(def["mph"]) / 2.237, b.spin)
	while b.pos.z < 0.95:
		var prev := b.pos
		BallPhysics.integrate(b, 1.0 / 960.0)
		BallPhysics.ground(b)
		var hit := BatterBody.check(prev, b.pos, side, st)
		if not hit.is_empty():
			hit["vel"] = BatterBody.deflect(b.vel, hit["normal"])
			return hit
	return {}


func _test_hit_by_pitch() -> void:
	print("觸身球")
	for side in [1, -1]:
		var who := "右打" if side > 0 else "左打"
		var hit := _pitch_at_body(-0.85 * side, 1.0, side)
		expect(hit.get("part", "") == "身體", "%s：往身體投 → 打到身體" % who)
		expect(not hit.is_empty() and (hit["vel"] as Vector3).length() < 15.0, "%s：打到之後球速大減" % who)
		expect(_pitch_at_body(-0.85 * side, 0.5, side).get("part", "") == "腿部", "%s：低的內角失投 → 打到腿" % who)
		expect(_pitch_at_body(0.85 * side, 1.0, side).is_empty(), "%s：外角大壞球碰不到人" % who)
		expect(_pitch_at_body(-0.42 * side, 0.8, side).is_empty(), "%s：預設站位，一般的內角壞球不會打到" % who)
		expect(not _pitch_at_body(-0.55 * side, 0.55, side, Vector2(-0.2, 0.0)).is_empty(), "%s：站到最靠近本壘板，內角球會打到" % who)
	var in_zone_hits := 0
	for key in PitchLibrary.PITCHES:
		for ix in 11:
			for iy in 7:
				for st: Vector2 in [Vector2(-0.2, -0.5), Vector2(-0.2, 0.4), Vector2.ZERO]:
					for side in [1, -1]:
						if not _pitch_at_body(-0.25 + 0.05 * ix, 0.45 + 0.1 * iy, side, st, key).is_empty():
							in_zone_hits += 1
	expect(in_zone_hits == 0, "好球帶內的球怎麼站都不會打到人 (%d)" % in_zone_hits)
