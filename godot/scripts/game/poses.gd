extends RefCounted
## 打者與投手的程序動作。關鍵影格之間用 Catmull-Rom 曲線插值，手腳位置再交給角色的 IK。

const RELEASE_TIME := 1.0


## keys: [[t, value], ...]，value 可以是 float 或 Vector3。
static func sample(keys: Array, t: float) -> Variant:
	if t <= float(keys[0][0]):
		return keys[0][1]
	var n := keys.size()
	if t >= float(keys[n - 1][0]):
		return keys[n - 1][1]
	var i := 0
	while i < n - 2 and t > float(keys[i + 1][0]):
		i += 1
	var t0: float = keys[i][0]
	var t1: float = keys[i + 1][0]
	var u := (t - t0) / maxf(t1 - t0, 0.0001)
	var p0: Variant = keys[maxi(i - 1, 0)][1]
	var p1: Variant = keys[i][1]
	var p2: Variant = keys[i + 1][1]
	var p3: Variant = keys[mini(i + 2, n - 1)][1]
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)


## 投手。s = 1 右投、-1 左投；本地 +X*s 是慣用手那側，-Z 朝本壘。
## release_local 是出手點（本地座標），讓手剛好在物理模擬的出手位置。
static func pitcher(t: float, s: float, release_local: Vector3) -> Dictionary:
	var X := Vector3(s, 1, 1)
	var closed := -PI * 0.5 * s
	var pelvis: Vector3 = sample([
		[0.0, Vector3(0.0, 0.98, 0.05)], [0.5, Vector3(0.02, 1.02, 0.12)], [0.75, Vector3(0.0, 0.9, -0.35)],
		[RELEASE_TIME, Vector3(0.0, 0.8, -1.05)], [1.25, Vector3(0.0, 0.76, -1.2)], [2.0, Vector3(0.0, 0.94, -1.0)],
	], t)
	var pelvis_yaw: float = sample([
		[0.0, closed * 0.9], [0.55, closed * 1.05], [0.85, closed * 0.8], [RELEASE_TIME, closed * 0.15], [1.25, -closed * 0.25], [2.0, 0.0],
	], t)
	var chest_yaw: float = sample([
		[0.0, closed * 0.9], [0.55, closed * 1.1], [0.88, closed * 0.95], [RELEASE_TIME, -closed * 0.15], [1.25, -closed * 0.45], [2.0, 0.0],
	], t)
	var tilt: float = sample([[0.0, 0.05], [0.5, 0.0], [0.85, 0.1], [RELEASE_TIME, 0.5], [1.25, 0.75], [2.0, 0.15]], t)
	var roll: float = sample([[0.0, 0.0], [0.85, 0.15 * s], [RELEASE_TIME, -0.25 * s], [1.3, -0.1 * s], [2.0, 0.0]], t)
	var lead := "l" if s > 0 else "r"
	var trail := "r" if s > 0 else "l"
	var lead_foot: Vector3 = sample([
		[0.0, Vector3(0.0, 0.0, -0.32)], [0.25, Vector3(-0.05, 0.12, -0.15)], [0.55, Vector3(-0.12, 0.55, 0.0)],
		[0.8, Vector3(-0.05, 0.15, -0.9)], [0.9, Vector3(0.05, 0.0, -1.45)], [2.0, Vector3(0.05, 0.0, -1.45)],
	], t) * X
	var trail_foot: Vector3 = sample([
		[0.0, Vector3(0.0, 0.0, 0.12)], [0.95, Vector3(0.0, 0.0, 0.12)], [1.15, Vector3(0.0, 0.18, -0.4)],
		[1.4, Vector3(0.1, 0.05, -1.0)], [1.7, Vector3(0.35, 0.0, -1.05)], [2.0, Vector3(0.35, 0.0, -1.05)],
	], t) * X
	var trail_heel: float = sample([[0.0, 0.0], [0.85, 0.0], [RELEASE_TIME, 0.12], [1.2, 0.2], [1.5, 0.0]], t)
	var throw_hand: Vector3 = sample([
		[0.0, Vector3(-0.02, 1.28, -0.28)], [0.5, Vector3(-0.04, 1.32, -0.2)], [0.65, Vector3(0.3, 1.0, 0.35)],
		[0.85, Vector3(0.5, 1.72, 0.45)], [0.94, Vector3(0.5, 1.95, -0.3)], [RELEASE_TIME, release_local * X],  # 關鍵影格都用右投座標，最後再乘 X 鏡像
		[1.12, Vector3(-0.25, 1.0, -1.75)], [1.3, Vector3(-0.45, 0.62, -1.3)], [2.0, Vector3(0.3, 0.98, -1.0)],
	], t) * X
	var glove_hand: Vector3 = sample([
		[0.0, Vector3(-0.02, 1.25, -0.3)], [0.5, Vector3(-0.04, 1.3, -0.24)], [0.68, Vector3(-0.35, 1.45, -0.65)],
		[0.9, Vector3(-0.35, 1.45, -1.25)], [RELEASE_TIME, Vector3(-0.32, 1.15, -1.05)], [1.3, Vector3(-0.32, 0.95, -1.0)],
		[2.0, Vector3(-0.3, 1.05, -1.15)],
	], t) * X
	var pose := {
		"pelvis": pelvis * X,
		"pelvis_yaw": pelvis_yaw,
		"chest_yaw": chest_yaw,
		"chest_tilt": tilt,
		"chest_roll": roll,
		"head_yaw": chest_yaw * 0.08,
		"head_pitch": -tilt * 0.4,
		"glove_hand": lead,
	}
	pose["foot_" + lead] = lead_foot
	pose["foot_" + trail] = trail_foot
	pose["heel_" + trail] = trail_heel
	pose["toe_" + trail] = Basis(Vector3.UP, closed * 0.95) * Vector3(0, 0, -1) if t < 0.95 else Vector3(0, 0, -1)
	pose["toe_" + lead] = Basis(Vector3.UP, closed * 0.6) * Vector3(0, 0, -1) if t < 0.85 else Vector3(-0.2 * s, 0, -1)
	pose["hand_" + trail] = throw_hand
	pose["hand_" + lead] = glove_hand
	var shoulder_side := Vector3(s, 0, 0)
	pose["elbow_" + trail] = pelvis * X + Vector3(0, 0.9, 0) + shoulder_side * 0.8 + Vector3(0, 0, 0.4)
	pose["elbow_" + lead] = pelvis * X + Vector3(0, 0.3, 0) - shoulder_side * 0.8
	return pose


## 打者。side = 1 右打、-1 左打。本地座標中投手在 x = -side 方向。
## load: 0–1 預備動作（跟著投手抬腿），swing: 0–1 揮棒進度，follow: 0–1 收棒。
## grip_bottom / grip_top：雙手在本地座標的位置（由球棒模型決定）。
static func batter(side: float, load: float, swing: float, follow: float, grip_bottom: Vector3, grip_top: Vector3, clock: float) -> Dictionary:
	var p := -side      # 朝投手的 X 方向
	var turn := side    # 轉向投手的旋轉方向
	var breathe := sin(clock * 1.7) * 0.006
	var pelvis := Vector3(0.0, 0.9 + breathe, 0.05)
	pelvis.x += p * (-0.06 * load + 0.14 * swing)
	pelvis.y -= 0.04 * swing
	var pelvis_yaw := turn * (-0.12 - 0.1 * load + 1.15 * swing + 0.25 * follow)
	var chest_yaw := turn * (-0.15 - 0.3 * load + 1.35 * swing + 0.55 * follow)
	var tilt := 0.32 - 0.08 * swing
	var front_foot := Vector3(p * 0.42, 0.0, 0.0)
	var lift := sin(clampf(load, 0.0, 1.0) * PI) * (1.0 - swing)
	front_foot += Vector3(-p * 0.08 * load * (1.0 - swing), 0.06 * lift, 0.0)
	front_foot.x += p * 0.08 * swing
	var back_foot := Vector3(-p * 0.36, 0.0, 0.02)
	var lead := "l" if side > 0 else "r"
	var back := "r" if side > 0 else "l"
	var pose := {
		"pelvis": pelvis,
		"pelvis_yaw": pelvis_yaw,
		"chest_yaw": chest_yaw,
		"chest_tilt": tilt,
		"chest_roll": -turn * 0.1 * swing,
		"head_yaw": turn * 1.35,
		"head_pitch": -0.1,
	}
	pose["foot_" + lead] = front_foot
	pose["foot_" + back] = back_foot
	pose["heel_" + back] = 0.09 * swing
	pose["toe_" + back] = Vector3(0, 0, -1).rotated(Vector3.UP, turn * 1.1 * swing)
	pose["toe_" + lead] = Vector3(0, 0, -1).rotated(Vector3.UP, turn * 0.35)
	pose["hand_" + lead] = grip_bottom
	pose["hand_" + back] = grip_top
	# 手肘往下、往外
	pose["elbow_" + lead] = pelvis + Vector3(p * 0.6, 0.2, -0.3)
	pose["elbow_" + back] = pelvis + Vector3(-p * 0.6, -0.1, 0.1)
	return pose


## 被球打到：身體往後縮、轉開。amount：0 沒動 – 1 縮到底。
static func flinch(pose: Dictionary, side: float, amount: float) -> void:
	pose["pelvis"] += Vector3(0.0, -0.04, 0.1) * amount
	pose["chest_yaw"] -= side * 0.35 * amount
	pose["chest_tilt"] += 0.15 * amount
	pose["head_pitch"] -= 0.3 * amount


# ---------------------------------------------------------------- 守備與跑壘
# 以下姿勢的座標都是角色本地座標（-Z 朝前、+X 是右手邊），手套戴在左手。

## 野手的準備姿勢。crouch：0 站直 – 1 壓低；sway：原地小幅晃動的相位。
static func ready(crouch: float, sway: float) -> Dictionary:
	var bob := sin(sway) * 0.01
	var y := lerpf(0.95, 0.78, crouch) + bob
	return {
		"pelvis": Vector3(0.0, y, 0.04 * crouch),
		"chest_tilt": lerpf(0.08, 0.5, crouch),
		"head_pitch": -lerpf(0.0, 0.35, crouch),
		"foot_l": Vector3(-0.24 - 0.08 * crouch, 0.0, -0.04),
		"foot_r": Vector3(0.24 + 0.08 * crouch, 0.0, 0.04),
		"toe_l": Vector3(-0.2, 0, -1),
		"toe_r": Vector3(0.2, 0, -1),
		"hand_l": Vector3(-0.14, lerpf(0.95, 0.62, crouch), -0.32),
		"hand_r": Vector3(0.12, lerpf(0.95, 0.64, crouch), -0.3),
		"elbow_l": Vector3(-0.5, 0.9, 0.0),
		"elbow_r": Vector3(0.5, 0.9, 0.0),
		"glove_hand": "l",
	}


## 跑步。phase 每 1.0 是一個完整的步伐週期（左右腳各一步），amount 0–1 是跑多快（影響步幅與前傾）。
static func run(phase: float, amount: float, glove := true) -> Dictionary:
	var a := TAU * phase
	var f := cos(a)
	var stride := 0.5 * amount
	var lift := 0.28 * amount
	var arm := 0.3 * amount
	var y := 0.9 - 0.05 * amount + absf(sin(a)) * 0.04 * amount
	var pose := {
		"pelvis": Vector3(0.0, y, -0.04 * amount),
		"pelvis_yaw": 0.12 * f * amount,
		"chest_yaw": -0.18 * f * amount,
		"chest_tilt": 0.12 + 0.2 * amount,
		"head_pitch": -0.1 * amount,
		"foot_l": Vector3(-0.11, maxf(0.0, -sin(a)) * lift, -f * stride),
		"foot_r": Vector3(0.11, maxf(0.0, sin(a)) * lift, f * stride),
		"heel_l": maxf(0.0, f) * 0.06 * amount,
		"heel_r": maxf(0.0, -f) * 0.06 * amount,
		"hand_l": Vector3(-0.22, 1.0 + 0.08 * maxf(0.0, -f), f * arm - 0.08),
		"hand_r": Vector3(0.22, 1.0 + 0.08 * maxf(0.0, f), -f * arm - 0.08),
		"elbow_l": Vector3(-0.35, 1.1, 0.45),
		"elbow_r": Vector3(0.35, 1.1, 0.45),
	}
	if glove:
		pose["glove_hand"] = "l"
	return pose


## 接球：手套伸向 glove（本地座標）。低於膝蓋就蹲下去接滾地球，高過頭就跳起來。
static func catch_ball(glove: Vector3, amount: float) -> Dictionary:
	var low := clampf((0.7 - glove.y) / 0.6, 0.0, 1.0)
	var high := clampf((glove.y - 1.9) / 0.6, 0.0, 1.0)
	var base := ready(low, 0.0)
	var p: Dictionary = base.duplicate()
	p["pelvis"] = (base["pelvis"] as Vector3) + Vector3(clampf(glove.x * 0.4, -0.25, 0.25), -0.18 * low * amount + 0.25 * high * amount, -0.08 * low)
	p["chest_tilt"] = lerpf(float(base["chest_tilt"]), 0.85 * low + 0.05, amount)
	p["head_pitch"] = lerpf(0.0, -0.6 * low + 0.4 * high, amount)
	var lifted := 0.22 * high * amount
	p["foot_l"] = (base["foot_l"] as Vector3) + Vector3(0, lifted, 0)
	p["foot_r"] = (base["foot_r"] as Vector3) + Vector3(0, lifted, 0)
	p["hand_l"] = (base["hand_l"] as Vector3).lerp(glove, amount)
	p["hand_r"] = (base["hand_r"] as Vector3).lerp(glove + Vector3(0.12, 0.05, 0.05), amount * 0.8)
	p["elbow_l"] = Vector3(-0.6, glove.y - 0.2, 0.2)
	return p


## 傳球：u 從 0（手往後拉）到 1（出手後收尾）。面向傳球方向。
static func throw_ball(u: float) -> Dictionary:
	var k := clampf(u, 0.0, 1.0)
	var back := Vector3(0.42, 1.55, 0.35)
	var rel := Vector3(0.18, 1.6, -0.45)
	var finish := Vector3(-0.2, 0.95, -0.55)
	var hand: Vector3 = back.lerp(rel, smoothstep(0.0, 0.55, k)).lerp(finish, smoothstep(0.55, 1.0, k))
	var twist := lerpf(0.9, -0.5, smoothstep(0.1, 0.8, k))
	return {
		"pelvis": Vector3(0.0, 0.9 - 0.06 * k, -0.15 * k),
		"pelvis_yaw": twist * 0.6,
		"chest_yaw": twist,
		"chest_tilt": 0.1 + 0.35 * k,
		"foot_l": Vector3(-0.15, 0.0, -0.45),
		"foot_r": Vector3(0.2, 0.06 * k, 0.25),
		"heel_r": 0.1 * k,
		"toe_l": Vector3(-0.1, 0, -1),
		"toe_r": Vector3(0.6, 0, -1),
		"hand_r": hand,
		"hand_l": Vector3(-0.32, 1.2 - 0.3 * k, -0.35 + 0.4 * k),
		"elbow_r": Vector3(0.75, 1.5, 0.2),
		"elbow_l": Vector3(-0.6, 1.0, 0.0),
		"glove_hand": "l",
	}


## 捕手蹲捕，手套對準 glove（本地座標）。
static func squat(glove: Vector3) -> Dictionary:
	return {
		"pelvis": Vector3(0.0, 0.52, 0.08),
		"chest_tilt": 0.32,
		"head_pitch": 0.15,
		"foot_l": Vector3(-0.34, 0.0, 0.05),
		"foot_r": Vector3(0.34, 0.0, 0.05),
		"heel_l": 0.06,
		"heel_r": 0.06,
		"toe_l": Vector3(-0.35, 0, -1),
		"toe_r": Vector3(0.35, 0, -1),
		"hand_l": glove,
		"hand_r": Vector3(0.22, 0.55, -0.1),
		"elbow_l": Vector3(-0.6, 0.6, -0.2),
		"elbow_r": Vector3(0.5, 0.5, 0.2),
		"glove_hand": "l",
	}


## 兩個姿勢之間內插（位置用 lerp、角度用線性內插），w = 0 是 a、1 是 b。
static func blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var out := a.duplicate()
	for k in b:
		var vb: Variant = b[k]
		if not a.has(k):
			out[k] = vb
			continue
		var va: Variant = a[k]
		if va is Vector3 and vb is Vector3:
			out[k] = (va as Vector3).lerp(vb, w)
		elif (va is float or va is int) and (vb is float or vb is int):
			out[k] = lerpf(float(va), float(vb), w)
		else:
			out[k] = vb if w > 0.5 else va
	return out
