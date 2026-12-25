extends RefCounted
## 打者拿球棒的動作：預備、蓄力、揮棒、收棒時球棒在哪裡，身體怎麼配合。
## 比賽、球員卡和測試都用這裡的算法，所以姿勢只要改一個地方。
##
## 座標都是打者的本地座標（公尺）：-Z 朝本壘板、+Y 朝上，投手在 x = -side 那一側。
## 雙手之間的握把點叫 hands，dir 是從握把指向棒頭的方向。
## 擊球前後（|theta| 小的時候）球棒跟 BatModel 的物理位置完全一樣，球才會真的打在棒子上。

const BatModel := preload("res://scripts/physics/bat_model.gd")
const Poses := preload("res://scripts/game/poses.gd")

const FINISH := -4.75             # 收棒時球棒總共轉到哪個角度：繞過前肩，棒頭在背後
const COAST := -0.55              # 過了這個角度，畫面上的球棒開始慢慢減速
const BOTTOM_HAND := -0.012       # 下手、上手的掌心在球棒上的位置（離握把點，沿著 dir）
const TOP_HAND := 0.078
const CHOKE := 0.12               # 打外角球時手最多往回縮多少
const SPLIT := TOP_HAND - BOTTOM_HAND
const BUNT_HAND := 0.30           # 觸擊時上手往前滑到離下手多遠
const RECOVER_TIME := 0.55        # 揮完回到預備姿勢要多久


## 等球時的球棒：[hands, dir]。load 0–1 蓄力（手往後拉），sway 是等球時輕輕晃動球棒的相位。
static func ready(side: float, load: float, sway: float) -> Array[Vector3]:
	var p := -side
	var hands := Vector3(-p * 0.225, 1.31, -0.215).lerp(Vector3(-p * 0.315, 1.345, -0.175), load)
	var dir := Vector3(-p * 0.50, 0.80, 0.34).lerp(Vector3(-p * 0.30, 0.84, 0.46), load)
	var loose := 1.0 - load
	dir += Vector3(cos(sway) * 0.07, 0.0, sin(sway) * 0.09) * loose
	hands += Vector3(cos(sway + 0.6) * 0.008, sin(sway) * 0.006, 0.0) * loose
	return [hands, dir.normalized()]


## 畫面上球棒轉到的角度。擊球前後照物理模型，之後慢慢減速到收棒位置。
## after：物理模型揮完（finished）之後又過了幾秒。
static func theta(bat: BatModel, after: float) -> float:
	var th := BatModel.THETA_START - bat.angular_speed * (bat.t + after - BatModel.BLEND_TIME)
	if th > COAST:
		return minf(th, BatModel.THETA_START)
	var left := COAST - FINISH
	var time := 2.0 * left / bat.angular_speed
	var u := clampf((COAST - th) / bat.angular_speed / time, 0.0, 1.0)
	return COAST - left * (1.0 - (1.0 - u) * (1.0 - u))


## 揮棒進度：[從起動到擊球 0–1, 擊球後到收棒 0–1]
static func phase(bat: BatModel, after: float) -> Array[float]:
	var contact := BatModel.BLEND_TIME + BatModel.THETA_START / bat.angular_speed
	return [clampf(bat.t / contact, 0.0, 1.0), clampf(theta(bat, after) / FINISH, 0.0, 1.0)]


## 揮棒時的球棒：[hands, dir]。from 是起動時的 [hands, dir]，to_local 把世界座標轉成打者的本地座標。
static func swing(bat: BatModel, after: float, from: Array[Vector3], to_local: Transform3D) -> Array[Vector3]:
	var p := -float(bat.side)
	var th := theta(bat, after)
	var ph := phase(bat, after)
	var contact := to_local * bat.hands
	# 外角球：手伸不到那麼遠，就用球棒更前面的地方打（沿著球棒往回縮，棒子掃過的線不變）
	contact -= (to_local.basis * bat.dir_at(clampf(th, -0.6, 0.6))).normalized() * CHOKE * _far(contact)
	if ph[1] <= 0.0:
		# 手先貼著身體往前帶，棒頭留在後面，最後才甩出去
		var u := smoothstep(0.0, 1.0, minf(ph[0] / 0.82, 1.0))
		var slot := Vector3(-p * 0.13, lerpf(from[0].y, contact.y, 0.8), minf(from[0].z, -0.2))
		var hands := from[0].lerp(slot, u).lerp(slot.lerp(contact, u), u)
		var flat := (to_local.basis * bat.dir_at(th)).normalized()
		return [hands, turn(from[1], flat, smoothstep(0.0, 0.62, ph[0]))]
	# 擊球後：雙手往投手方向伸出去，再繞到前肩上方，球棒掛到背後
	var g := smoothstep(0.0, 1.0, ph[1])
	var reach := Vector3(p * 0.86, 1.27, -0.42).lerp(Vector3(p * 0.56, 1.30, -0.24), _far(contact))
	var finish := Vector3(p * 0.17, 1.47, 0.22)
	var hands := contact.lerp(reach, g).lerp(reach.lerp(finish, g), g)
	var f := ph[1]
	var rise := bat.tilt * (1.0 - f) * (1.0 - f) + 0.55 * sin(PI * f) * f - 0.30 * f * f
	var level := Vector3(bat.side * cos(th), 0.0, sin(th))
	var dir := (to_local.basis * level).normalized() * cos(rise) + Vector3(0, sin(rise), 0)
	return [hands, dir.normalized()]


## 打者的姿勢，手已經放在球棒上。hold 是 [hands, dir]。
static func pose(side: float, load: float, ph: Array[float], hold: Array[Vector3], clock: float, style := {}, relax := 0.0) -> Dictionary:
	var out := Poses.batter(side, load, ph[0], ph[1], clock, style, relax)
	# 低球和外角球：彎腰、蹲低一點去打，不然手伸不到
	var w := smoothstep(0.1, 0.8, ph[0]) * (1.0 - smoothstep(0.12, 0.55, ph[1]))
	var low := clampf((1.0 - hold[0].y) / 0.3, 0.0, 1.0) * w
	var far := _far(hold[0]) * w
	# 站得比較直的打者，揮棒時也要蹲到差不多的高度，每個人的手才都握得到球棒
	var sink := (0.08 - float(style.get("crouch", 0.08))) * smoothstep(0.1, 0.8, ph[0]) * (1.0 - smoothstep(0.45, 0.9, ph[1]))
	out["pelvis"] += Vector3(0.0, -0.13 * low - sink, -0.09 * far)
	out["chest_tilt"] += 0.26 * low + 0.12 * far
	out["chest_yaw"] -= side * (0.35 * far + 0.25 * low)
	grip(out, side, hold)
	return out


## 觸擊：身體轉向投手、蹲低，把球棒橫在本壘板前面。w 是擺好了多少 0–1。
static func square(out: Dictionary, side: float, w: float) -> void:
	var p := -side
	var lead := "l" if side > 0 else "r"
	var back := "r" if side > 0 else "l"
	var goal := {
		"pelvis": Vector3(p * 0.10, 0.78, -0.06), "pelvis_yaw": side * 0.75, "pelvis_pitch": 0.25,
		"chest_yaw": side * 0.80, "chest_tilt": 0.55, "chest_roll": -side * 0.12, "head_yaw": side * 1.35, "head_pitch": -0.10,
		"toe_" + back: Vector3(0, 0, -1).rotated(Vector3.UP, side * 0.9), "toe_" + lead: Vector3(0, 0, -1).rotated(Vector3.UP, side * 0.8),
		"heel_" + back: 0.05, "elbow_" + lead: Vector3(p * 0.6, 0.6, -0.1), "elbow_" + back: Vector3(p * 0.1, 0.4, -0.6),
	}
	out.merge(Poses.blend(out, goal, w), true)


## 讓雙手握在球棒上。split 是上手離下手多遠（觸擊時分開）。
static func grip(out: Dictionary, side: float, hold: Array[Vector3], split := SPLIT) -> void:
	var low := hold[0] + hold[1] * BOTTOM_HAND
	out["hand_l" if side > 0 else "hand_r"] = low
	out["hand_r" if side > 0 else "hand_l"] = low + hold[1] * split
	out["bat_dir"] = hold[1]


## 兩個方向幾乎一樣時 slerp 找不到轉軸，直接混合就好。
static func turn(a: Vector3, b: Vector3, w: float) -> Vector3:
	return a.lerp(b, w).normalized() if a.dot(b) > 0.9999 else a.slerp(b, w).normalized()


## 握把離身體多遠：0 很近 – 1 手快伸直了。
static func _far(hands: Vector3) -> float:
	return clampf((-hands.z - 0.34) / 0.22, 0.0, 1.0)
