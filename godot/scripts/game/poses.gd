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
