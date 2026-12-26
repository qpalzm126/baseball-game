extends RefCounted
## 棒球飛行模型，全部使用真實單位（公尺、秒、公斤、弧度/秒）。
## 座標系：+X 往一壘方向（從捕手看向投手的右手邊），+Y 向上，+Z 朝向捕手。
## 本壘板中心在原點，投手板在 z = -18.44。

const GRAVITY := Vector3(0.0, -9.81, 0.0)
const MASS := 0.145
const RADIUS := 0.0366
const AREA := PI * RADIUS * RADIUS
const AIR_DENSITY := 1.20
const LIFT_SCALE := 0.85
const DRAG_COEFF := 0.36
const STEP := 1.0 / 480.0          # 預測路線用的時間步
const SPIN_DECAY := 0.03          # 每秒轉速衰減比例
const GROUND_RESTITUTION := 0.42  # 草地垂直反彈係數
const GROUND_FRICTION := 0.72     # 落地時水平速度保留比例
const ROLL_DECEL := 3.2           # 滾動時的減速度（m/s²）

const WIND_FROM := 2.5            # 這個高度以下幾乎沒風（投球不受影響），往上 6 m 內逐漸變成全速

## 球場條件（scripts/modes/parks.gd 設定）：重力、空氣密度、落地反彈、滾動減速的倍率，以及風（m/s）。
static var gravity_scale := 1.0
static var air_scale := 1.0
static var bounce_scale := 1.0
static var roll_scale := 1.0
static var wind := Vector3.ZERO


class Ball:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO   # 角速度向量（rad/s），方向依右手定則
	var flutter := Vector3.ZERO   # 蝴蝶球的飄動：(強度 m/s², 左右的相位, 上下的相位)；零 = 不飄
	var on_ground := false


## 合力加速度：重力 + 阻力 + Magnus 升力。
static func acceleration(vel: Vector3, spin: Vector3) -> Vector3:
	var acc := GRAVITY * gravity_scale
	var speed := vel.length()
	if speed < 0.01:
		return acc
	var k := 0.5 * AIR_DENSITY * air_scale * AREA / MASS
	acc -= vel * (k * DRAG_COEFF * speed)
	var v_dir := vel / speed
	var spin_perp := spin - v_dir * spin.dot(v_dir)
	var w := spin_perp.length()
	if w > 0.01:
		var s := RADIUS * w / speed                 # 轉速因子
		var cl := LIFT_SCALE / (2.32 + 0.4 / s)     # Sawicki/Nathan 升力係數近似
		var lift_dir := spin_perp.cross(vel).normalized()
		acc += lift_dir * (k * cl * speed * speed)
	return acc


## 蝴蝶球幾乎不轉，縫線的位置慢慢變，受力方向跟著來回換。
## 寫成位置的函數而不是時間的，同一顆球從中途開始算也是同一條路線。
const FLUTTER_WAVE := Vector2(15.0, 21.0)     # 左右、上下各飛多遠（公尺）晃一個來回
const FLUTTER_VERTICAL := 0.7


static func flutter_acceleration(z: float, flutter: Vector3) -> Vector3:
	if flutter.x == 0.0:
		return Vector3.ZERO
	return Vector3(sin(z * TAU / FLUTTER_WAVE.x + flutter.y), FLUTTER_VERTICAL * sin(z * TAU / FLUTTER_WAVE.y + flutter.z), 0.0) * flutter.x


## 以中點法前進一個時間步（只處理空中飛行）。
static func integrate(b: Ball, dt: float) -> void:
	if b.on_ground:
		_roll(b, dt)
		return
	# 阻力和升力看的是相對空氣的速度
	var air := wind * clampf((b.pos.y - WIND_FROM) / 6.0, 0.0, 1.0)
	var a1 := acceleration(b.vel - air, b.spin) + flutter_acceleration(b.pos.z, b.flutter)
	var v_mid := b.vel + a1 * (dt * 0.5)
	var a2 := acceleration(v_mid - air, b.spin) + flutter_acceleration(b.pos.z + v_mid.z * dt * 0.5, b.flutter)
	b.pos += v_mid * dt
	b.vel += a2 * dt
	b.spin *= 1.0 - SPIN_DECAY * dt


static func _roll(b: Ball, dt: float) -> void:
	var h := Vector3(b.vel.x, 0.0, b.vel.z)
	var sp := h.length()
	if sp < 0.05:
		b.vel = Vector3.ZERO
		return
	var new_sp := maxf(0.0, sp - ROLL_DECEL * roll_scale * dt)
	b.vel = h / sp * new_sp
	b.pos += b.vel * dt
	b.pos.y = RADIUS


## 地面碰撞。回傳 true 代表這一步發生了落地反彈。
static func ground(b: Ball) -> bool:
	if b.on_ground or b.pos.y > RADIUS or b.vel.y >= 0.0:
		return false
	b.pos.y = RADIUS
	var vy := -b.vel.y * GROUND_RESTITUTION * bounce_scale
	b.vel.x *= GROUND_FRICTION
	b.vel.z *= GROUND_FRICTION
	b.spin *= 0.4
	if vy < 0.9:
		b.vel.y = 0.0
		b.on_ground = true
	else:
		b.vel.y = vy
	return true


## 模擬到球通過 z = plane_z 為止，回傳 {pos, t}。用於投球瞄準與落點預測。
static func simulate_to_plane(pos: Vector3, vel: Vector3, spin: Vector3, plane_z: float, dt: float = STEP, flutter := Vector3.ZERO) -> Dictionary:
	var b := Ball.new()
	b.pos = pos
	b.vel = vel
	b.spin = spin
	b.flutter = flutter
	var t := 0.0
	while t < 3.0:
		var prev := b.pos
		integrate(b, dt)
		t += dt
		if prev.z < plane_z and b.pos.z >= plane_z:
			var f := (plane_z - prev.z) / (b.pos.z - prev.z)
			return {"pos": prev.lerp(b.pos, f), "t": t - dt * (1.0 - f)}
	return {"pos": b.pos, "t": t}


## 從 pos 飛到 z = plane_z 的路線，大約每 spacing 公尺一個點，最後一點剛好在平面上。
static func trace_to_plane(pos: Vector3, vel: Vector3, spin: Vector3, plane_z: float, spacing: float, flutter := Vector3.ZERO, dt: float = STEP) -> PackedVector3Array:
	var b := Ball.new()
	b.pos = pos
	b.vel = vel
	b.spin = spin
	b.flutter = flutter
	var points := PackedVector3Array([pos])
	var t := 0.0
	while t < 3.0:
		var prev := b.pos
		integrate(b, dt)
		t += dt
		if prev.z < plane_z and b.pos.z >= plane_z:
			points.append(prev.lerp(b.pos, (plane_z - prev.z) / (b.pos.z - prev.z)))
			break
		if b.pos.distance_to(points[-1]) >= spacing:
			points.append(b.pos)
	return points


## 找出讓球（含旋轉造成的位移）通過指定位置的初速度。
static func solve_launch(release: Vector3, target: Vector3, speed: float, spin: Vector3, flutter := Vector3.ZERO) -> Vector3:
	var vel := (target - release).normalized() * speed
	for i in 8:
		var r := simulate_to_plane(release, vel, spin, target.z, STEP, flutter)
		var p: Vector3 = r["pos"]
		var t: float = r["t"]
		var err := Vector2(target.x - p.x, target.y - p.y)
		if err.length() < 0.002:
			break
		vel.x += err.x / t
		vel.y += err.y / t
	return vel


## 模擬整個擊球飛行直到第一次落地，回傳 {carry, hang, apex, land}。用於測試。
static func simulate_carry(pos: Vector3, vel: Vector3, spin: Vector3, dt: float = STEP) -> Dictionary:
	var b := Ball.new()
	b.pos = pos
	b.vel = vel
	b.spin = spin
	var t := 0.0
	var apex := pos.y
	while t < 15.0:
		integrate(b, dt)
		t += dt
		apex = maxf(apex, b.pos.y)
		if b.pos.y <= RADIUS and b.vel.y < 0.0:
			return {"carry": Vector2(b.pos.x, b.pos.z).length(), "hang": t, "apex": apex, "land": b.pos}
	return {"carry": Vector2(b.pos.x, b.pos.z).length(), "hang": t, "apex": apex, "land": b.pos}
