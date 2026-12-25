extends RefCounted
## 鏡頭的位置與方向。方向用偏航角／俯仰角追，不用「對著一個移動的點 look_at」：
## 球從鏡頭旁邊或頭頂經過時，那個點會掃到鏡頭背後，畫面就會整個轉一圈。
## 這裡保證轉動有速度上限、有加減速，追球時永遠朝外野那一側。

const YAW_LIMIT := deg_to_rad(55.0)       # 追球時左右最多轉多少（0 = 正對中外野）
const PITCH_UP := deg_to_rad(30.0)        # 高飛球也看得到看台當參考，不會整片都是天空
const PITCH_DOWN := deg_to_rad(-35.0)
const MIN_AHEAD := 9.0                    # 算角度時，球至少當作在鏡頭前方這麼遠（公尺）
const MAX_FOV := 62.0                     # 追高飛球時視角最寬放到多少
const BACK_LIMIT := 23.0                  # 本壘後方看台前緣
## 轉速上限跟視角成正比：視角越窄（拉得越近），同樣的轉速在畫面上掃得越快。
const TURN_PER_FOV := 1.3                 # 每秒最多轉過幾個畫面高
const MAX_TURN := deg_to_rad(60.0)
## 框住整個 play 的鏡頭（見 play_frame.gd）
const SPAN := 10.0                        # 拉到最近時畫面有幾公尺高
const SPAN_TALL := 1.5                    # 直拿的手機很窄，拉近時高度要多留這麼多倍
const FRAME_PAD := 1.55                   # 框的外面多留的空間
const BALL_ROOM := 0.38                   # 球離畫面中心最多幾個畫面
const PANEL_SHIFT := 0.07                 # 主角偏離畫面中心多少
const MIN_FOV := 6.0
const WIDE_FOV := 50.0
const WIDE_SIDE := 34.0                   # 為了把左右都框進來，最多拉遠到這個視角；再寬人就太小了
const FRAME_SPEED := 2.6
const FRAME_TURN := 0.35
const FRAME_MOVE := 16.0
const FRAME_PAN := 1.15                  # 每秒最多轉過幾個畫面高
const ZOOM_TIME := 0.5
const MAX_ZOOM := 0.85                    # 每秒最多放大 e 倍
const MAX_MOVE := 32.0                    # 鏡頭平移上限（m/s）
## 換鏡頭時，方向差超過這個角度就直接切過去，不要一路轉過去。
const CUT_ANGLE := deg_to_rad(50.0)

var pos := Vector3.ZERO
var yaw := 0.0          # 0 朝中外野（-Z），正的往右（+X）
var pitch := 0.0
var fov := 50.0
var _pos_v := Vector3.ZERO
var _yaw_v := 0.0
var _pitch_v := 0.0
var _zoom_v := 0.0


static func yaw_of(dir: Vector3) -> float:
	return atan2(dir.x, -dir.z)


static func pitch_of(dir: Vector3) -> float:
	return atan2(dir.y, Vector2(dir.x, dir.z).length())


func direction() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


## 直接就位，不留任何速度。
func snap(p: Vector3, look: Vector3, f: float) -> void:
	pos = p
	yaw = yaw_of(look - p)
	pitch = pitch_of(look - p)
	fov = f
	_pos_v = Vector3.ZERO
	_yaw_v = 0.0
	_pitch_v = 0.0
	_zoom_v = 0.0


## 從現在的方向換到這個鏡頭要轉太多，應該直接切。
func should_cut(p: Vector3, look: Vector3) -> bool:
	return absf(angle_difference(yaw, yaw_of(look - p))) > CUT_ANGLE


## 平滑移到固定鏡頭。speed 越大越快到。
func move_to(p: Vector3, look: Vector3, f: float, speed: float, dt: float) -> void:
	_step(p, yaw_of(look - p), pitch_of(look - p), f, speed, 2.0 / speed, dt)


## 追球鏡頭的位置：本壘後上方，球越遠越往前、越高。
## 高飛球或球往本壘後方飛時往後退，讓球留在鏡頭前面，而不是抬頭轉身去找它。
static func follow_pos(ball: Vector3) -> Vector3:
	var horiz := Vector3(ball.x, 0.0, ball.z)
	var dist := horiz.length()
	var p := Vector3(0.0, 5.5, 11.0) + horiz * 0.42 + Vector3(0.0, dist * 0.12 + ball.y * 0.25, dist * 0.05)
	p.z += maxf(ball.z, 0.0) * 0.6 + ball.y * 0.35 * clampf(1.0 - dist / 60.0, 0.0, 1.0)
	p.z = minf(p.z, BACK_LIMIT)
	return p


static func follow_fov(ball: Vector3) -> float:
	return clampf(50.0 - Vector2(ball.x, ball.z).length() * 0.34, 19.0, 50.0)


## 從 from 看球的偏航角與俯仰角，限制在追球的範圍內。
static func follow_angles(from: Vector3, ball: Vector3) -> Vector2:
	var look := Vector3(ball.x, ball.y * 0.65, ball.z)
	var d := look - from
	var ahead := maxf(-d.z, MIN_AHEAD)
	return Vector2(clampf(atan2(d.x, ahead), -YAW_LIMIT, YAW_LIMIT),
		clampf(atan2(d.y, Vector2(d.x, ahead).length()), PITCH_DOWN, PITCH_UP))


func follow(ball: Vector3, dt: float) -> void:
	var a := follow_angles(pos, ball)
	_step(follow_pos(ball), a.x, a.y, _fov_for(pos, a.y, ball), 2.0, 0.22, dt)


## 把球和 spots 都框在一起，框不下時以球為準，往 spots 那邊偏。aspect 是畫面的寬除以高。
func frame(from: Vector3, ball: Vector3, spots: PackedVector3Array, aspect: float, dt: float) -> void:
	var v := frame_view(pos, ball, spots, aspect, fov)
	if dt <= 0.0:
		return
	# 變焦也有加減速和速度上限，在對數上算，拉近拉遠的感覺才一樣快
	var z := _spring(Vector3(log(fov / v.z), 0.0, 0.0), Vector3(_zoom_v, 0.0, 0.0), ZOOM_TIME, MAX_ZOOM, dt)
	fov = v.z * exp(z[0].x)
	_zoom_v = z[1].x
	_step(from, v.x, v.y, fov, FRAME_SPEED, FRAME_TURN, dt, FRAME_MOVE, FRAME_PAN)


func snap_frame(from: Vector3, ball: Vector3, spots: PackedVector3Array, aspect: float) -> void:
	var v := frame_view(from, ball, spots, aspect)
	snap(from, from + Vector3(sin(v.x) * cos(v.y), sin(v.y), -cos(v.x) * cos(v.y)), v.z)


## 從 from 看，框住球和 spots 的 [偏航, 俯仰, 視角]。
static func frame_view(from: Vector3, ball: Vector3, spots: PackedVector3Array, aspect: float, fov_now := WIDE_FOV) -> Vector3:
	var b := _angles(from, ball)
	var lo := b
	var hi := b
	var least := 0.0
	for s in spots:
		var a := _angles(from, s)
		lo = lo.min(a)
		hi = hi.max(a)
		least = maxf(least, 2.0 * atan(SPAN * 0.5 * (1.0 if aspect >= 1.0 else SPAN_TALL) / from.distance_to(s)))
	var size := (hi - lo) * FRAME_PAD
	var want := maxf(least, maxf(size.y, minf(size.x / aspect, deg_to_rad(WIDE_SIDE))))
	var fov_rad := clampf(want, deg_to_rad(MIN_FOV), deg_to_rad(WIDE_FOV))
	var mid := (lo + hi) * 0.5
	# 框不下、或還沒拉遠到框得下的時候，球離畫面中心最多這麼遠
	var room := Vector2(aspect, 1.0) * minf(fov_rad, deg_to_rad(fov_now)) * (BALL_ROOM - PANEL_SHIFT)
	mid = mid.clamp(b - room, b + room)
	# 擊球數據的面板在右邊（直拿時在上面），還有空間的話主角往另一邊讓一點
	var spare := Vector2(aspect, 1.0) * fov_rad * 0.42 - (hi - lo) * 0.5
	if aspect >= 1.0:
		mid.x += clampf(spare.x, 0.0, PANEL_SHIFT * aspect * fov_rad)
	else:
		mid.y += clampf(spare.y, 0.0, PANEL_SHIFT * fov_rad)
	return Vector3(clampf(mid.x, -YAW_LIMIT, YAW_LIMIT), clampf(mid.y, PITCH_DOWN, PITCH_UP), rad_to_deg(fov_rad))


static func _angles(from: Vector3, p: Vector3) -> Vector2:
	var d := p - from
	var ahead := maxf(-d.z, MIN_AHEAD)
	return Vector2(atan2(d.x, ahead), atan2(d.y, Vector2(d.x, ahead).length()))


func snap_follow(ball: Vector3) -> void:
	var p := follow_pos(ball)
	var a := follow_angles(p, ball)
	snap(p, p + Vector3(sin(a.x) * cos(a.y), sin(a.y), -cos(a.x) * cos(a.y)), _fov_for(p, a.y, ball))


## 球飛得很高時把視角放寬，讓球留在畫面上緣以內，不必把鏡頭抬得更高。
static func _fov_for(from: Vector3, aim_pitch: float, ball: Vector3) -> float:
	var over := rad_to_deg(pitch_of(ball - from) - aim_pitch)
	return maxf(follow_fov(ball), minf(over * 2.0 + 10.0, MAX_FOV))


func _step(p: Vector3, target_yaw: float, target_pitch: float, f: float, speed: float, turn_time: float, dt: float, max_move := MAX_MOVE, pan := TURN_PER_FOV) -> void:
	if dt <= 0.0:
		return
	fov = lerpf(fov, f, 1.0 - exp(-speed * dt))
	# 位置：臨界阻尼彈簧，有速度上限
	var s := _spring(pos - p, _pos_v, 1.6 / speed, max_move, dt)
	pos = p + s[0]
	_pos_v = s[1]
	# 方向：偏航與俯仰當成一個向量一起限速
	var limit := minf(deg_to_rad(fov) * pan, MAX_TURN)
	var off := Vector3(-angle_difference(yaw, target_yaw), pitch - target_pitch, 0.0)
	var r := _spring(off, Vector3(_yaw_v, _pitch_v, 0.0), turn_time, limit, dt)
	yaw = wrapf(target_yaw + r[0].x, -PI, PI)
	pitch = target_pitch + r[0].y
	_yaw_v = r[1].x
	_pitch_v = r[1].y


## 臨界阻尼彈簧往 0 收斂：回傳 [新的偏移, 新的速度]。偏移先截短，所以速度不會超過 max_speed。
static func _spring(offset: Vector3, vel: Vector3, time: float, max_speed: float, dt: float) -> Array[Vector3]:
	var omega := 2.0 / time
	var near := offset.limit_length(max_speed * time)
	var decay := exp(-omega * dt)
	var temp := (vel + near * omega) * dt
	return [offset - near + (near + temp) * decay, (vel - temp * omega) * decay]
