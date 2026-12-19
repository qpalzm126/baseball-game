extends RefCounted
## 球棒與球的碰撞：偵測接觸，並用衝量模型算出擊球初速、仰角、方向與旋轉。

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")

const BAT_SPEED := 31.5       # 甜蜜點的揮棒速度（m/s，約 70 mph，大聯盟平均）
const MASS_RATIO := 0.25      # 球質量 / 球棒在擊球點的有效質量
const MAX_SPIN := 520.0       # 約 5000 rpm
const FRICTION := 0.22        # 切線方向速度損失比例（產生旋轉）


## 球棒在擊球點的反彈係數：甜蜜點最好，靠近握把很差。
static func restitution(s: float) -> float:
	return clampf(0.52 - 3.2 * pow(s - BatModel.SWEET_SPOT, 2.0), 0.10, 0.52)


## 檢查這一瞬間球是否碰到球棒。forgive > 1 會放寬上下方向的判定（難度）。
## 回傳空字典代表沒碰到，否則回傳 {s, rho, theta}。
static func check(bat: BatModel, ball_pos: Vector3, forgive: float) -> Dictionary:
	if not bat.can_hit():
		return {}
	var th := bat.theta()
	var d := bat.dir_at(th)
	var rel := ball_pos - bat.hands
	var s := rel.dot(d)
	if s < 0.30 or s > BatModel.LENGTH + 0.01:
		return {}
	var off := rel - d * s
	var fwd := bat.sweep_at(th)
	var up := bat.up_at(th)
	var rr := BallPhysics.RADIUS + BatModel.radius_at(s)
	var df := off.dot(fwd)
	var du := off.dot(up)
	if df < -0.3 * rr:
		return {}   # 球已經在球棒後面了
	var nf := df / rr
	var nu := du / (rr * forgive)
	if nf * nf + nu * nu > 1.0:
		return {}
	return {"s": s, "rho": clampf(nu, -1.0, 1.0), "theta": th}


## 計算擊球後的球速與旋轉。
static func resolve(bat: BatModel, ball_vel: Vector3, hit: Dictionary) -> Dictionary:
	var s: float = hit["s"]
	var rho: float = hit["rho"]
	var th: float = hit["theta"]
	var fwd := bat.sweep_at(th)
	var up := bat.up_at(th)
	# 碰撞法線：從球棒中心指向球心。rho > 0 = 打到球的下半部 → 往上飛
	var n := (fwd * sqrt(maxf(0.0, 1.0 - rho * rho)) + up * rho).normalized()
	var attack := deg_to_rad(bat.attack_deg)
	var speed := BAT_SPEED * bat.power * BatModel.timing_speed_factor(th) * clampf(s / BatModel.SWEET_SPOT, 0.4, 1.15)
	var v_bat := (fwd * cos(attack) + up * sin(attack)) * speed
	var v_rel := ball_vel - v_bat
	var vn := minf(v_rel.dot(n), -0.5)
	var e := restitution(s)
	var dv_n := -(1.0 + e) * vn / (1.0 + MASS_RATIO)
	var v_t := v_rel - n * vn
	var dv_t := -v_t * FRICTION
	var new_vel := ball_vel + n * dv_n + dv_t
	# 切線衝量施加在球表面（接觸點在 -n 方向），產生旋轉：Δω = (r × J) / I
	var new_spin := ((-n).cross(dv_t) / (0.4 * BallPhysics.RADIUS)).limit_length(MAX_SPIN)
	# 擊球品質：甜蜜點 + 擊中球心略下方 → 1
	var sweet := clampf((e - 0.10) / 0.42, 0.0, 1.0)
	var square := clampf(1.0 - absf(rho - 0.2) / 1.0, 0.0, 1.0)
	var quality := sweet * square
	return {"vel": new_vel, "spin": new_spin, "quality": quality, "restitution": e, "s": s, "rho": rho, "theta": th}
