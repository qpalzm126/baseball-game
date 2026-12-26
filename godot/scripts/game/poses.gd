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


## 投手。s = 1 右投、-1 左投；本地 +X*s 是慣用手那側，-Z 朝本壘。t = RELEASE_TIME 出手。
## release_local 是出手點（本地座標），讓手剛好在物理模擬的出手位置。
## kick：抬腿高度，0 是滑步、1 是一般、1.4 以上膝蓋抬到胸口。
static func pitcher(t: float, s: float, release_local: Vector3, kick := 1.0) -> Dictionary:
	var X := Vector3(s, 1, 1)
	var closed := -PI * 0.5 * s
	var pelvis: Vector3 = sample([
		[0.0, Vector3(0.0, 0.95, 0.04)], [0.3, Vector3(-0.02, 0.95, 0.08)], [0.55, Vector3(-0.02, 0.96, 0.06)], [0.75, Vector3(0.0, 0.86, -0.32)],
		[0.9, Vector3(0.02, 0.79, -0.86)], [RELEASE_TIME, Vector3(0.08, 0.82, -1.20)], [1.25, Vector3(0.03, 0.84, -1.34)],
		[1.6, Vector3(0.04, 0.86, -1.3)], [2.0, Vector3(0.1, 0.84, -1.25)],
	], t)
	# 個子小的投手，出手點在自己的座標裡比較遠也比較高：出手時身體多往前跨、多站直一點，手才跟得上球
	var lunge := smoothstep(0.75, 0.97, t) * smoothstep(1.7, 1.2, t)
	pelvis += Vector3(0.0, clampf(release_local.y - 1.55, 0.0, 0.12) * 0.6, clampf(-1.85 - release_local.z, 0.0, 0.16) * -1.0) * lunge
	var pelvis_yaw: float = sample([
		[0.0, closed * 0.92], [0.5, closed * (1.05 + 0.1 * kick)], [0.75, closed * 0.95], [0.9, closed * 0.42], [RELEASE_TIME, closed * 0.05],
		[1.25, -closed * 0.35], [1.6, -closed * 0.2], [2.0, 0.0],
	], t)
	# 肩膀比髖部晚轉開，出手前一刻才甩出去
	var chest_yaw: float = sample([
		[0.0, closed * 0.92], [0.5, closed * (1.08 + 0.12 * kick)], [0.88, closed * 1.02], [0.95, closed * 0.55], [RELEASE_TIME, -closed * 0.12],
		[1.12, -closed * 0.55], [1.3, -closed * 0.75], [1.65, -closed * 0.35], [2.0, 0.0],
	], t)
	var tilt: float = sample([[0.0, 0.06], [0.5, -0.02], [0.82, -0.04], [0.92, 0.12], [RELEASE_TIME, 0.52], [1.2, 1.05], [1.45, 0.85], [2.0, 0.45]], t)
	var roll: float = sample([[0.0, 0.0], [0.55, 0.05 * s], [0.85, 0.16 * s], [RELEASE_TIME, -0.28 * s], [1.3, -0.1 * s], [2.0, 0.0]], t)
	var lead := "l" if s > 0 else "r"
	var trail := "r" if s > 0 else "l"
	# 抬腿：膝蓋往身體前面抬（側身時是 +X），小腿垂在膝蓋下面
	var up := 0.18 + 0.42 * kick
	var lead_foot: Vector3 = sample([
		[0.0, Vector3(0.0, 0.0, -0.30)], [0.18, Vector3(0.02, 0.05, -0.24)], [0.5, Vector3(0.10 + 0.20 * kick, up, -0.06)],
		[0.62, Vector3(0.12 + 0.12 * kick, up * 0.8, -0.18)], [0.78, Vector3(0.04, 0.16, -0.92)], [0.89, Vector3(0.05, 0.0, -1.42)], [2.0, Vector3(0.05, 0.0, -1.42)],
	], t) * X
	# 收尾：後腳被身體帶著甩起來，跨到前面落地
	var trail_foot: Vector3 = sample([
		[0.0, Vector3(0.0, 0.0, 0.12)], [0.94, Vector3(0.0, 0.0, 0.10)], [1.06, Vector3(0.02, 0.22, -0.25)],
		[1.22, Vector3(0.10, 0.52, -0.62)], [1.42, Vector3(0.36, 0.30, -1.15)], [1.6, Vector3(0.46, 0.0, -1.38)], [2.0, Vector3(0.46, 0.0, -1.38)],
	], t) * X
	var trail_heel: float = sample([[0.0, 0.0], [0.82, 0.0], [0.95, 0.14], [1.2, 0.2], [1.55, 0.0]], t)
	var throw_hand: Vector3 = sample([
		[0.0, Vector3(0.19, 1.25, -0.06)], [0.3, Vector3(0.20, 1.37, 0.03)], [0.52, Vector3(0.21, 1.39, 0.05)], [0.66, Vector3(0.24, 0.95, 0.28)],
		[0.78, Vector3(0.12, 1.12, 0.55)], [0.88, Vector3(0.2, 1.72, 0.12)], [0.945, Vector3(0.52, 1.72, -0.42)],
		[RELEASE_TIME, release_local * X],  # 關鍵影格都用右投座標，最後再乘 X 鏡像
		[1.08, Vector3(0.05, 1.05, -1.95)], [1.2, Vector3(-0.38, 0.55, -1.62)], [1.4, Vector3(-0.42, 0.62, -1.4)], [2.0, Vector3(0.2, 0.78, -1.6)],
	], t) * X
	var glove_hand: Vector3 = sample([
		[0.0, Vector3(0.17, 1.14, -0.10)], [0.3, Vector3(0.21, 1.30, -0.12)], [0.52, Vector3(0.23, 1.32, -0.10)], [0.68, Vector3(0.12, 1.28, -0.75)],
		[0.84, Vector3(0.05, 1.38, -1.36)], [0.93, Vector3(-0.2, 1.22, -1.22)], [RELEASE_TIME, Vector3(-0.27, 1.12, -1.2)], [1.3, Vector3(-0.36, 0.95, -1.2)],
		[2.0, Vector3(-0.16, 0.82, -1.62)],
	], t) * X
	var pose := {
		"tag": "pitch",
		"pelvis": pelvis * X,
		"pelvis_yaw": pelvis_yaw,
		"chest_yaw": chest_yaw,
		"chest_tilt": tilt,
		"chest_roll": roll,
		"head_yaw": chest_yaw * 0.08,
		"head_pitch": -0.05 - maxf(0.0, tilt - 0.5) * 0.35,
		"glove_hand": lead,
	}
	if t < RELEASE_TIME:
		pose["ball_hand"] = trail
	pose["foot_" + lead] = lead_foot
	pose["foot_" + trail] = trail_foot
	pose["heel_" + trail] = trail_heel
	var trail_toe: float = sample([[0.0, closed * 0.95], [0.86, closed * 0.95], [1.05, closed * 0.3], [1.3, 0.0], [2.0, -closed * 0.1]], t)
	var lead_toe: float = sample([[0.0, closed * 0.8], [0.6, closed * 0.95], [0.86, closed * 0.15], [2.0, closed * 0.08]], t)
	pose["toe_" + trail] = Vector3(0, 0, -1).rotated(Vector3.UP, trail_toe)
	pose["toe_" + lead] = Vector3(0, 0, -1).rotated(Vector3.UP, lead_toe)
	pose["hand_" + trail] = throw_hand
	pose["hand_" + lead] = glove_hand
	var shoulder_side := Vector3(s, 0, 0)
	pose["elbow_" + trail] = pelvis * X + Vector3(0, 0.9, 0) + shoulder_side * 0.8 + Vector3(0, 0, 0.4)
	pose["elbow_" + lead] = pelvis * X + Vector3(0, 0.3, 0) - shoulder_side * 0.8
	return pose


## 球員卡上的投手：半側身，手套收在胸前，另一隻手拿球。s = 1 右投、-1 左投；style 換一種拿法。
static func pitcher_card(s: float, style: int) -> Dictionary:
	var X := Vector3(s, 1, 1)
	var lead := "l" if s > 0 else "r"
	var trail := "r" if s > 0 else "l"
	var pose := ready(0.0, 0.0)
	pose["tag"] = "card"
	pose["ball_hand"] = trail
	pose["pelvis"] = Vector3(0.0, 0.95, 0.0)
	pose["pelvis_yaw"] = -0.35 * s
	pose["chest_yaw"] = -0.30 * s
	pose["chest_tilt"] = 0.05
	pose["head_yaw"] = 0.10 * s
	pose["glove_hand"] = lead
	pose["hand_" + lead] = Vector3(-0.12, 1.25, -0.36) * X
	pose["elbow_" + lead] = Vector3(-0.65, 0.95, -0.05) * X
	if style == 0:       # 球舉在肩膀旁邊
		pose["hand_" + trail] = Vector3(0.31, 1.50, -0.32) * X
		pose["elbow_" + trail] = Vector3(0.55, 0.90, 0.0) * X
	else:                # 側身多一點，球收在身後，從手套上方看過來
		pose["pelvis_yaw"] = -0.75 * s
		pose["chest_yaw"] = -0.70 * s
		pose["hand_" + lead] = Vector3(-0.02, 1.30, -0.40) * X
		pose["elbow_" + lead] = Vector3(-0.60, 1.0, -0.25) * X
		pose["hand_" + trail] = Vector3(0.36, 0.95, 0.10) * X
		pose["elbow_" + trail] = Vector3(0.70, 1.2, 0.30) * X
	return pose


## 投手踩在投手板上等：先彎腰看暗號，再站直把手收到胸前。sign：1 正在看暗號 – 0 準備好了。
static func pitcher_set(clock: float, s: float, release_local: Vector3, sign: float) -> Dictionary:
	var pose := pitcher(0.0, s, release_local)
	pose["tag"] = "set"
	pose["mix"] = 0.45
	var breathe := sin(clock * 1.9)
	pose["pelvis"] += Vector3(0.0, 0.004 * breathe - 0.05 * sign, 0.0)
	pose["chest_tilt"] += 0.012 * breathe
	pose["chest_yaw"] *= lerpf(1.0, 0.55, sign)
	pose["pelvis_yaw"] *= lerpf(1.0, 0.7, sign)
	pose["chest_tilt"] += 0.42 * sign
	pose["head_pitch"] = lerpf(-0.05, 0.05, sign)
	var lead := "l" if s > 0 else "r"
	var trail := "r" if s > 0 else "l"
	pose["hand_" + lead] += Vector3(-0.1 * s, 0.006 * breathe - 0.14, -0.12) * Vector3(sign, 1.0, sign)
	pose["hand_" + trail] = (pose["hand_" + trail] as Vector3).lerp(Vector3(0.3 * s, 0.82, 0.12), sign) + Vector3(0, 0.006 * breathe - 0.14 * (1.0 - sign), 0)
	return pose


## 打者的身體。side = 1 右打、-1 左打。本地座標中投手在 x = -side 方向。雙手由 BatterMotion.grip 放到球棒上。
## load: 0–1 預備動作（跟著投手抬腿），relax: 0–1 沒揮棒之後放鬆回原位，swing: 0–1 起動到擊球，follow: 0–1 擊球到收棒。
## style：打擊姿勢 {open: 前腳往後開多少公尺, crouch: 蹲多低, kick: 前腳抬多高}。
static func batter(side: float, load: float, swing: float, follow: float, clock: float, style := {}, relax := 0.0) -> Dictionary:
	var p := -side      # 朝投手的 X 方向
	var turn := side    # 轉向投手的旋轉方向
	var open: float = style.get("open", 0.0)
	var crouch: float = style.get("crouch", 0.03)
	var kick: float = style.get("kick", 0.12)
	var lift := sin(clampf(load, 0.0, 1.0) * PI) * (1.0 - swing)   # 抬腳只有在預備的時候，放鬆時不再抬一次
	load *= 1.0 - relax
	var still := (1.0 - load) * (1.0 - swing)
	var sway := sin(clock * 1.9) * still                       # 等球時重心前後搖
	var hips := sin(smoothstep(0.0, 1.0, swing) * PI * 0.5)    # 髖部先轉，肩膀和手跟在後面
	var chest := swing * swing * (3.0 - 2.0 * swing)
	var done := smoothstep(0.0, 0.85, follow)
	var coil := load * (1.0 - hips)
	var step := maxf(smoothstep(0.55, 1.0, load), swing)       # 跨步踩下去了沒
	var pelvis := Vector3(0.0, 0.885 - crouch + sin(clock * 3.8) * 0.004 * still, 0.10)
	pelvis.x += p * (0.018 * sway - 0.07 * coil + 0.07 * hips + 0.07 * done)
	pelvis.y += -0.015 * coil + 0.075 * hips
	pelvis.z -= 0.05 * hips
	var front_foot := Vector3(p * 0.31, 0.0, open)
	front_foot += Vector3(-p * (0.08 + 0.4 * kick) * lift, kick * lift, -0.03 * lift)
	front_foot.x += p * 0.17 * step
	front_foot.z = lerpf(front_foot.z, 0.02, step)             # 跨步踩回正面
	var back_foot := Vector3(-p * 0.31, 0.0, 0.02)
	back_foot.x += p * (0.05 * hips + 0.10 * done)
	var lead := "l" if side > 0 else "r"
	var back := "r" if side > 0 else "l"
	# 頭：看投手 → 揮棒時盯著擊球點 → 收棒後抬頭看球飛去哪
	var down := smoothstep(0.1, 0.7, swing) * (1.0 - smoothstep(0.2, 0.7, follow))
	var chest_yaw := turn * (-0.10 + 0.5 * open - 0.30 * load * (1.0 - chest) + 0.92 * chest + 1.08 * done)
	var pose := {
		"tag": "bat",
		"pelvis": pelvis,
		"pelvis_yaw": turn * (-0.05 + 0.9 * open - 0.16 * coil + 1.22 * hips + 0.30 * done),
		"pelvis_pitch": 0.24 * (1.0 - hips),
		"chest_yaw": chest_yaw,
		"chest_tilt": 0.36 + crouch * 1.2 - 0.10 * chest - 0.26 * done,
		"chest_roll": -turn * (0.20 * chest * (1.0 - 0.6 * done) - 0.05 * coil),
		"head_yaw": turn * lerpf(1.25, 0.70, down) + turn * 0.25 * done,
		"head_pitch": lerpf(-0.08, -0.42, down) + 0.16 * done,
	}
	pose["foot_" + lead] = front_foot
	pose["foot_" + back] = back_foot
	pose["heel_" + back] = 0.10 * hips + 0.05 * done
	pose["heel_" + lead] = 0.05 * lift + 0.025 * maxf(0.0, sway)
	pose["toe_" + back] = Vector3(0, 0, -1).rotated(Vector3.UP, turn * (1.15 * hips + 0.25 * done))
	pose["toe_" + lead] = Vector3(0, 0, -1).rotated(Vector3.UP, turn * (0.25 + 0.35 * step * chest + 0.25 * done))
	# 手肘跟著胸口轉。前肘朝下；後肘等球時自然垂在身後，蓄力抬高一點，揮棒時收到肋骨旁邊
	var body := Basis(Vector3.UP, chest_yaw)
	var mid := pelvis + Vector3(0.0, 0.40, 0.0) + body * Vector3(0.0, 0.0, -0.14)
	pose["elbow_" + lead] = mid + body * Vector3(p * 0.45, -0.55, -0.35 - 0.45 * chest).lerp(Vector3(p * 0.75, -0.35, -0.10), done)
	var tuck := Vector3(-p * 0.70, -0.42 + 0.22 * load, 0.30).lerp(Vector3(-p * 0.35, -0.75, -0.15), smoothstep(0.0, 0.7, swing))
	pose["elbow_" + back] = mid + body * tuck.lerp(Vector3(-p * 0.35, -0.45, -0.65), done)
	return pose


## 三振：放下球棒、低頭、肩膀垮下來。把打擊姿勢往這個姿勢帶。
static func dejected(pose: Dictionary, side: float, w: float) -> void:
	pose["pelvis"] = (pose["pelvis"] as Vector3).lerp(Vector3(0.0, 0.95, 0.05), w)
	pose["pelvis_yaw"] = lerpf(pose["pelvis_yaw"], side * 0.35, w)
	pose["chest_yaw"] = lerpf(pose["chest_yaw"], side * 0.3, w)
	pose["chest_tilt"] = lerpf(pose["chest_tilt"], 0.26, w)
	pose["chest_roll"] = lerpf(pose["chest_roll"], 0.0, w)
	pose["head_yaw"] = lerpf(pose["head_yaw"], side * 0.25, w)
	pose["head_pitch"] = lerpf(pose["head_pitch"], -0.62, w)
	var lead := "l" if side > 0 else "r"
	pose["elbow_" + lead] = (pose["elbow_" + lead] as Vector3).lerp(Vector3(-side * 0.75, 0.95, -0.85), w)     # 前肘在肚子前面，不穿進身體
	for s: String in ["l", "r"]:
		pose["heel_" + s] = float(pose.get("heel_" + s, 0.0)) * (1.0 - w)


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
	var y := lerpf(0.95, 0.76, crouch) + bob
	var shift := sin(sway * 0.5) * 0.02
	return {
		"tag": "ready",
		"pelvis": Vector3(shift, y, 0.10 * crouch),
		"chest_tilt": lerpf(0.08, 0.62, crouch),
		"head_pitch": -lerpf(0.0, 0.08, crouch),
		"foot_l": Vector3(-0.22 - 0.13 * crouch, 0.0, -0.04),
		"foot_r": Vector3(0.22 + 0.13 * crouch, 0.0, 0.04),
		"heel_l": 0.02 * crouch,
		"heel_r": 0.02 * crouch,
		"toe_l": Vector3(-0.25, 0, -1),
		"toe_r": Vector3(0.25, 0, -1),
		"hand_l": Vector3(-0.17, lerpf(0.98, 0.56, crouch) + bob, lerpf(-0.28, -0.42, crouch)),
		"hand_r": Vector3(0.15, lerpf(0.96, 0.58, crouch) + bob, lerpf(-0.26, -0.38, crouch)),
		"elbow_l": Vector3(-0.6, 0.85, 0.05),
		"elbow_r": Vector3(0.6, 0.85, 0.05),
		"glove_hand": "l",
	}


## 投手還沒動作時野手的站法。style：0 手撐膝蓋、1 手叉腰、2 垂手站著，其他是半蹲。
static func waiting(style: int, sway: float) -> Dictionary:
	var pose := ready(0.2, sway)
	match style:
		0:
			pose["pelvis"] = Vector3(0.0, 0.86, 0.14)
			pose["chest_tilt"] = 0.82 + sin(sway) * 0.015
			pose["hand_l"] = Vector3(-0.25, 0.60, -0.20)
			pose["hand_r"] = Vector3(0.25, 0.60, -0.20)
			pose["elbow_l"] = Vector3(-0.7, 0.95, 0.0)
			pose["elbow_r"] = Vector3(0.7, 0.95, 0.0)
		1:
			pose["pelvis"] = Vector3(0.03, 0.965, 0.0)
			pose["chest_tilt"] = 0.02
			pose["foot_l"] = Vector3(-0.2, 0.0, -0.08)
			pose["foot_r"] = Vector3(0.2, 0.0, 0.03)
			pose["hand_l"] = Vector3(-0.22, 1.02, -0.07)
			pose["hand_r"] = Vector3(0.22, 1.02, -0.07)
			pose["elbow_l"] = Vector3(-0.7, 1.15, 0.35)
			pose["elbow_r"] = Vector3(0.7, 1.15, 0.35)
		2:
			pose["pelvis"] = Vector3(-0.02, 0.965, 0.0)
			pose["chest_tilt"] = 0.06
			pose["hand_l"] = Vector3(-0.3, 0.84, -0.08)
			pose["hand_r"] = Vector3(0.29, 0.83, -0.05)
	return pose


## 跑步。phase 每 1.0 是一個完整的步伐週期（左右腳各一步），amount 0–1 是跑多快（影響步幅與前傾）。
static func run(phase: float, amount: float, glove := true) -> Dictionary:
	var a := TAU * phase
	var f := cos(a)
	var arm := 0.36 * amount
	# 兩腳交替時身體最高（騰空），單腳支撐時最低
	var y := 0.89 - 0.03 * amount + absf(f) * 0.045 * amount
	var pose := {
		"tag": "run",
		"pelvis": Vector3(0.0, y, -0.02 * amount),
		"pelvis_yaw": 0.16 * f * amount,
		"chest_yaw": -0.24 * f * amount,
		"chest_tilt": 0.10 + 0.22 * amount,
		"chest_roll": 0.03 * sin(a) * amount,
		"head_pitch": -0.04 * amount,
		"hand_l": Vector3(-0.24 + 0.10 * maxf(0.0, -f), 1.02 + 0.24 * maxf(0.0, -f) * amount - 0.04 * maxf(0.0, f), f * arm - 0.10),
		"hand_r": Vector3(0.24 - 0.10 * maxf(0.0, f), 1.02 + 0.24 * maxf(0.0, f) * amount - 0.04 * maxf(0.0, -f), -f * arm - 0.10),
		"elbow_l": Vector3(-0.42, 1.0, 0.5),
		"elbow_r": Vector3(0.42, 1.0, 0.5),
	}
	_stride(pose, "l", a, amount, -0.10)
	_stride(pose, "r", a + PI, amount, 0.10)
	if glove:
		pose["glove_hand"] = "l"
	return pose


## 跑步時身體往前（fwd 正）、往後坐（負），或往左（bank 正）、右傾，單位是弧度。腳留在原地，重心移過去。
static func lean(pose: Dictionary, fwd: float, bank: float) -> Dictionary:
	pose["chest_tilt"] = float(pose["chest_tilt"]) + fwd
	pose["chest_roll"] = float(pose["chest_roll"]) - bank
	pose["pelvis"] += Vector3(-bank * 0.55, -absf(fwd) * 0.10 - absf(bank) * 0.08, -fwd * 0.25)
	for s: String in ["hand_l", "hand_r", "elbow_l", "elbow_r"]:
		pose[s] += Vector3(-bank * 0.85, -absf(fwd) * 0.10, -fwd * 0.55)
	pose["head_pitch"] = float(pose["head_pitch"]) - fwd * 0.4
	return pose


## 一條腿的步伐：a = 0 腳在最前面落地，0–PI 踩地往後推，PI–TAU 收腿往前擺（腳跟先往臀部踢，再抬膝）。
static func _stride(pose: Dictionary, s: String, a: float, amount: float, x: float) -> void:
	var f := cos(a)
	var swing := maxf(0.0, -sin(a))
	var behind := maxf(0.0, -f)
	var air := smoothstep(0.75, 1.0, absf(f)) * 0.05
	pose["foot_" + s] = Vector3(x, (0.30 * swing + 0.30 * swing * behind + air) * amount, (-f * 0.5 - 0.05 * swing) * amount)
	pose["heel_" + s] = (behind * 0.13 + swing * behind * 0.08) * amount


## 滑壘：腳往前伸直、另一條腿勾在下面，上半身往後躺。u：0 開始往下坐 – 1 貼地。
static func slide(u: float) -> Dictionary:
	var k := smoothstep(0.0, 1.0, u)
	return {
		"tag": "slide",
		"mix": 0.12,
		"pelvis": Vector3(0.0, lerpf(0.75, 0.17, k), 0.05),
		"pelvis_pitch": lerpf(0.0, -0.75, k),
		"chest_tilt": lerpf(0.1, -0.78, k),
		"chest_roll": 0.08,
		"head_pitch": lerpf(0.0, -0.05, k),
		"foot_r": Vector3(0.10, lerpf(0.25, 0.10, k), lerpf(-0.6, -0.9, k)),
		"foot_l": Vector3(-0.24, 0.03, lerpf(0.0, -0.28, k)),
		"toe_r": Vector3(0, 0, -1),
		"toe_l": Vector3(1.0, 0, -0.4),
		"hand_l": Vector3(-0.5, lerpf(1.1, 0.42, k), 0.35),
		"hand_r": Vector3(0.45, lerpf(1.2, 0.95, k), 0.15),
		"elbow_l": Vector3(-0.9, 0.7, 0.5),
		"elbow_r": Vector3(0.9, 0.7, 0.4),
	}


## 飛撲：整個人往手套的方向騰空伸直，落地後趴著。glove 是接球點（本地座標），
## u：0 起跳 – 1 手套碰到球；down：0 還在空中 – 1 完全趴在地上。
static func dive(glove: Vector3, u: float, down: float) -> Dictionary:
	var flat := Vector3(glove.x, 0.0, glove.z)
	var dir := flat.normalized() if flat.length() > 0.25 else Vector3(0, 0, -1)
	var yaw := atan2(-dir.x, -dir.z)
	var k := smoothstep(0.0, 1.0, u)
	var reach := glove.lerp(Vector3(glove.x, 0.10, glove.z) + dir * 0.25, down)
	var body := flat - dir * 0.98 + dir * 0.25 * down
	var y := lerpf(0.62, clampf(glove.y * 0.75, 0.22, 0.85), k) + 0.10 * sin(k * PI)
	y = lerpf(y, 0.15, down)
	var pelvis := Vector3(0, 0.8, 0).lerp(body, k)
	pelvis.y = y
	var side := dir.cross(Vector3.UP)
	return {
		"tag": "dive",
		"mix": 0.14,
		"pelvis": pelvis,
		"pelvis_yaw": yaw,
		"pelvis_pitch": lerpf(0.5, 1.42, k) + 0.1 * down,
		"chest_yaw": yaw,
		"chest_tilt": lerpf(0.7, 1.22, k),
		"head_yaw": yaw,
		"head_pitch": lerpf(0.0, 0.25, k) - 0.15 * down,
		"foot_l": pelvis - dir * 0.80 - side * 0.12 + Vector3(0, lerpf(0.05, 0.0, down) - 0.02, 0),
		"foot_r": pelvis - dir * lerpf(0.72, 0.62, k) + side * 0.16 + Vector3(0, lerpf(0.22, 0.28, down) * k, 0),
		"toe_l": -dir,
		"toe_r": -dir,
		"hand_l": Vector3(-0.2, 0.9, -0.4).lerp(reach, k),
		"hand_r": pelvis + dir * lerpf(0.5, 0.62, k) + side * 0.34 + Vector3(0, lerpf(0.0, -0.08, down), 0),
		"elbow_l": pelvis + dir * 0.6 - side * 0.7,
		"elbow_r": pelvis + dir * 0.2 + side * 0.8,
		"glove_hand": "l",
	}


## 慶祝：style 0 握拳往下拉、1 雙手高舉跳起來、2 單手指天。t 是開始之後的秒數。
static func cheer(style: int, t: float) -> Dictionary:
	var pose := ready(0.0, t * 3.0)
	pose["tag"] = "cheer%d" % style
	match style:
		0:
			var pump := absf(sin(clampf(t, 0.0, 1.5) * PI * 2.0)) * smoothstep(1.6, 1.2, t)
			pose["hand_r"] = Vector3(0.26, 1.22 - 0.26 * pump, -0.34)
			pose["elbow_r"] = Vector3(0.5, 0.7, 0.35)
			pose["chest_tilt"] = 0.05 + 0.22 * pump
			pose["pelvis"] = Vector3(0, 0.95 - 0.07 * pump, 0)
		1:
			var hop := absf(sin(t * 5.2))
			pose["pelvis"] = Vector3(0, 0.88 + 0.30 * hop, 0)
			pose["foot_l"] = Vector3(-0.18, 0.27 * hop, 0.05 * hop)
			pose["foot_r"] = Vector3(0.18, 0.27 * hop, 0.12 * hop)
			pose["hand_l"] = Vector3(-0.34, 2.02 + 0.28 * hop, -0.12)
			pose["hand_r"] = Vector3(0.34, 2.05 + 0.28 * hop, -0.12)
			pose["elbow_l"] = Vector3(-0.8, 1.6, 0.1)
			pose["elbow_r"] = Vector3(0.8, 1.6, 0.1)
			pose["head_pitch"] = 0.25
			pose["chest_tilt"] = -0.05
		2:
			pose["hand_r"] = Vector3(0.24, 2.12 + 0.02 * sin(t * 6.0), -0.2)
			pose["elbow_r"] = Vector3(0.7, 1.6, 0.0)
			pose["head_pitch"] = 0.35
			pose["chest_tilt"] = -0.06
	return pose


## 失望：手叉腰、低頭搖一搖。
static func slump(t: float) -> Dictionary:
	var pose := waiting(1, t)
	pose["tag"] = "slump"
	pose["mix"] = 0.4
	pose["chest_tilt"] = 0.16
	pose["head_pitch"] = -0.45
	pose["head_yaw"] = sin(t * 2.4) * 0.3 * smoothstep(2.6, 0.6, t)
	return pose


## 接球：手套伸向 glove（本地座標）。低於膝蓋就蹲下去接滾地球，高過頭就跳起來。
static func catch_ball(glove: Vector3, amount: float) -> Dictionary:
	var low := clampf((0.7 - glove.y) / 0.6, 0.0, 1.0)
	var high := clampf((glove.y - 1.9) / 0.6, 0.0, 1.0)
	var base := ready(low, 0.0)
	var p: Dictionary = base.duplicate()
	p["tag"] = "catch"
	p["pelvis"] = (base["pelvis"] as Vector3) + Vector3(clampf(glove.x * 0.4, -0.25, 0.25), -0.18 * low * amount + 0.25 * high * amount, -0.08 * low)
	p["chest_tilt"] = lerpf(float(base["chest_tilt"]), 0.85 * low + 0.05, amount)
	p["head_pitch"] = lerpf(0.0, -0.6 * low + 0.4 * high, amount)
	var lifted := 0.22 * high * amount
	p["foot_l"] = (base["foot_l"] as Vector3) + Vector3(0, lifted, 0)
	p["foot_r"] = (base["foot_r"] as Vector3) + Vector3(0, lifted, 0)
	p["hand_l"] = (base["hand_l"] as Vector3).lerp(glove, amount)
	p["hand_r"] = (base["hand_r"] as Vector3).lerp(glove + Vector3(0.12, 0.05, 0.05), amount * 0.8)
	p["elbow_l"] = Vector3(-0.6, glove.y - 0.2, 0.2)
	p["glove_turn"] = amount
	p["glove_up"] = _glove_up(glove.y)
	return p


## 補壘的人伸展接傳球：右腳踩著後面的壘包，左腳往球來的方向跨出去，手套伸到最前面。
static func stretch(amount: float) -> Dictionary:
	var p := ready(0.1, 0.0)
	var goal := {
		"pelvis": Vector3(0.0, 0.70, -0.20), "chest_tilt": 0.42, "chest_yaw": -0.45, "pelvis_yaw": -0.35, "head_pitch": 0.10,
		"foot_l": Vector3(-0.10, 0.0, -0.86), "foot_r": Vector3(0.10, 0.08, 0.40), "heel_r": 0.10,
		"toe_l": Vector3(-0.1, 0, -1), "toe_r": Vector3(0.9, 0, -0.6),
		"hand_l": Vector3(-0.12, 1.24, -1.02), "hand_r": Vector3(0.34, 1.02, -0.12),
		"elbow_l": Vector3(-0.5, 1.0, -0.4), "elbow_r": Vector3(0.7, 0.9, 0.2),
		"glove_turn": 1.0, "glove_up": Vector3(-0.5, 0.85, 0.0),
	}
	p = blend(p, goal.merged(p), amount)
	p["tag"] = "stretch"
	return p


## 傳球：u 從 0（墊步、手往後拉）到 1（出手後收尾）。面向傳球方向，大約 u = 0.6 出手。
static func throw_ball(u: float) -> Dictionary:
	var k := clampf(u, 0.0, 1.0)
	var hand: Vector3 = sample([
		[0.0, Vector3(0.12, 1.15, -0.2)], [0.22, Vector3(0.45, 1.15, 0.35)], [0.42, Vector3(0.5, 1.66, 0.25)],
		[0.6, Vector3(0.24, 1.78, -0.62)], [0.76, Vector3(-0.1, 1.1, -0.95)], [1.0, Vector3(-0.3, 0.72, -0.62)],
	], k)
	var hips: float = sample([[0.0, -0.9], [0.3, -1.1], [0.5, -0.3], [0.65, 0.15], [1.0, 0.4]], k)
	var twist: float = sample([[0.0, -0.9], [0.35, -1.25], [0.5, -0.8], [0.62, 0.25], [0.8, 0.7], [1.0, 0.75]], k)
	var step := smoothstep(0.15, 0.5, k)
	var pull := smoothstep(0.62, 1.0, k)
	return {
		"tag": "throw",
		"mix": 0.12,
		"pelvis": Vector3(0.0, 0.92 - 0.10 * step, 0.08 - 0.42 * step - 0.10 * pull),
		"pelvis_yaw": hips,
		"chest_yaw": twist,
		"chest_tilt": sample([[0.0, 0.05], [0.4, -0.06], [0.6, 0.3], [0.85, 0.72], [1.0, 0.6]], k),
		"chest_roll": sample([[0.0, 0.0], [0.42, 0.14], [0.6, -0.22], [1.0, -0.05]], k),
		"head_yaw": 0.0,
		"head_pitch": -0.05,
		"foot_l": Vector3(-0.08, 0.16 * sin(step * PI), 0.0).lerp(Vector3(-0.08, 0.0, -0.78), step) + Vector3(0, 0.12 * sin(step * PI), 0),
		"foot_r": Vector3(0.12, 0.0, 0.22).lerp(Vector3(0.22, 0.10, -0.12), pull) + Vector3(0, 0.16 * sin(pull * PI), 0),
		"heel_r": 0.12 * smoothstep(0.45, 0.62, k),
		"toe_l": Vector3(0.1, 0, -1),
		"toe_r": Vector3(0.9 * (1.0 - pull), 0, -1).normalized(),
		"hand_r": hand,
		"hand_l": sample([[0.0, Vector3(-0.05, 1.18, -0.28)], [0.35, Vector3(-0.12, 1.42, -0.75)], [0.6, Vector3(-0.32, 1.12, -0.55)], [1.0, Vector3(-0.36, 0.95, -0.25)]], k),
		"elbow_r": Vector3(0.8, 1.4, 0.35),
		"elbow_l": Vector3(-0.8, 1.0, 0.0),
		"glove_hand": "l",
		"ball_hand": "r" if k < 0.6 else "",
	}


## 接球時手套的指尖朝哪裡：高的球朝上，腰部的球橫著，滾地球朝下。
static func _glove_up(y: float) -> Vector3:
	return Vector3.UP.rotated(Vector3.BACK, smoothstep(1.15, 0.35, y) * 2.7)


## 捕手蹲捕，手套對準 glove（本地座標）。
static func squat(glove: Vector3) -> Dictionary:
	return {
		"tag": "squat",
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
		"glove_turn": 1.0,
		"glove_up": Vector3.UP.rotated(Vector3.BACK, 0.25 + 0.9 * smoothstep(0.6, 0.25, glove.y)),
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


# ---------------------------------------------------------------- 裁判

## 主審蹲在捕手肩膀後面。
static func umpire_crouch() -> Dictionary:
	return {
		"tag": "ump",
		"pelvis": Vector3(0.0, 0.72, 0.14),
		"chest_tilt": 0.55,
		"head_pitch": -0.05,
		"foot_l": Vector3(-0.34, 0.0, -0.10),
		"foot_r": Vector3(0.34, 0.0, 0.10),
		"toe_l": Vector3(-0.25, 0, -1),
		"toe_r": Vector3(0.3, 0, -1),
		"hand_l": Vector3(-0.06, 0.86, -0.36),
		"hand_r": Vector3(0.30, 0.60, -0.16),
		"elbow_l": Vector3(-0.6, 0.8, 0.0),
		"elbow_r": Vector3(0.7, 0.9, 0.1),
	}


## 裁判手勢。u 從 0 到 1 走完整個動作。
static func umpire_call(kind: String, u: float) -> Dictionary:
	var pose := waiting(2, 0.0)
	pose["tag"] = "call_" + kind
	pose["mix"] = 0.1
	var rest_l: Vector3 = pose["hand_l"]
	var rest_r: Vector3 = pose["hand_r"]
	match kind:
		"strike", "out":       # 右手舉起握拳往前敲
			pose["hand_r"] = sample([[0.0, rest_r], [0.22, Vector3(0.36, 1.95, -0.18)], [0.36, Vector3(0.30, 1.56, -0.46)], [0.75, Vector3(0.30, 1.56, -0.46)], [1.0, rest_r]], u)
			pose["elbow_r"] = Vector3(0.75, 1.35, 0.1)
			pose["chest_yaw"] = sample([[0.0, 0.0], [0.22, -0.3], [0.36, 0.22], [0.75, 0.2], [1.0, 0.0]], u)
			pose["chest_tilt"] = sample([[0.0, 0.06], [0.22, -0.05], [0.36, 0.22], [1.0, 0.06]], u)
		"strikeout":           # 側身拉弓，誇張的三振手勢
			var pull: float = sample([[0.0, 0.0], [0.2, 0.0], [0.42, 1.0], [0.75, 1.0], [1.0, 0.0]], u)
			var aim: float = sample([[0.0, 0.0], [0.18, 1.0], [0.75, 1.0], [1.0, 0.0]], u)
			pose["pelvis"] = Vector3(0.0, 0.95 - 0.14 * pull, 0.0)
			pose["pelvis_yaw"] = -0.9 * aim
			pose["chest_yaw"] = -1.2 * aim - 0.25 * pull
			pose["foot_l"] = Vector3(-0.2, 0.0, -0.05 - 0.38 * aim)
			pose["foot_r"] = Vector3(0.22, 0.0, 0.05 + 0.22 * pull)
			pose["hand_l"] = rest_l.lerp(Vector3(-0.05, 1.45, -0.62), aim)
			pose["hand_r"] = rest_r.lerp(Vector3(0.05, 1.42, -0.5).lerp(Vector3(0.38, 1.42, 0.26), pull), aim)
			pose["elbow_r"] = Vector3(0.55, 1.45, 0.75)
		"safe":                # 兩手往外一劃
			var open: float = sample([[0.0, 0.0], [0.16, -0.5], [0.34, 1.0], [0.75, 1.0], [1.0, 0.0]], u)
			var up: float = sample([[0.0, 0.0], [0.16, 1.0], [0.75, 1.0], [1.0, 0.0]], u)
			pose["pelvis"] = Vector3(0.0, 0.95 - 0.12 * up, 0.0)
			pose["chest_tilt"] = 0.06 + 0.22 * up
			for s: String in ["l", "r"]:
				var sgn := -1.0 if s == "l" else 1.0
				pose["hand_" + s] = (rest_l if s == "l" else rest_r).lerp(Vector3(sgn * (0.36 + 0.42 * open), 1.24, -0.34 + 0.14 * open), up)
				pose["elbow_" + s] = Vector3(sgn * 0.9, 1.1, 0.0)
				pose["foot_" + s] = Vector3(sgn * (0.2 + 0.12 * up), 0.0, 0.0)
		"foul":                # 雙手舉高
			var up2: float = sample([[0.0, 0.0], [0.22, 1.0], [0.75, 1.0], [1.0, 0.0]], u)
			for s: String in ["l", "r"]:
				var sgn := -1.0 if s == "l" else 1.0
				pose["hand_" + s] = (rest_l if s == "l" else rest_r).lerp(Vector3(sgn * 0.42, 1.98, -0.12), up2)
				pose["elbow_" + s] = Vector3(sgn * 0.9, 1.5, 0.0)
		"homer":               # 右手指天繞圈
			var up3: float = sample([[0.0, 0.0], [0.12, 1.0], [0.88, 1.0], [1.0, 0.0]], u)
			var a := u * TAU * 4.0
			pose["hand_r"] = rest_r.lerp(Vector3(0.28 + 0.09 * cos(a), 2.08, -0.16 + 0.09 * sin(a)), up3)
			pose["elbow_r"] = Vector3(0.8, 1.6, 0.0)
	return pose
