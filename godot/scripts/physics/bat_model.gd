extends RefCounted
## 球棒的運動學模型。揮棒時球棒以握把（手）為支點，在一個平面上繞垂直軸旋轉。
## theta = 0 代表球棒垂直於投球方向（橫跨本壘板），是「剛好」的擊球時機；
## theta < 0 代表球棒已經轉到前面（提早 → 拉打），theta > 0 代表還沒轉到（太晚 → 推打）。

const LENGTH := 0.84          # 球棒全長（m）
const SWEET_SPOT := 0.66      # 甜蜜點離握把的距離
const HANDLE_RADIUS := 0.013
const BARREL_RADIUS := 0.033
const THETA_START := 1.45     # 進入揮棒平面時的角度
const THETA_END := -2.4       # 收棒角度
const TIME_TO_CONTACT := 0.15 # 從按下到 theta = 0 的時間（秒）
const BLEND_TIME := 0.045     # 從預備姿勢進入揮棒平面的時間
const HANDS_Z := -0.12        # 理想擊球點在本壘板前緣附近（站在打擊區正中間時）
const BODY_X := 0.95          # 打者身體中心離本壘板中線的距離（預設站位）

var side := 1                 # 1 = 右打，-1 = 左打
var active := false
var finished := false
var t := 0.0
var hands := Vector3.ZERO
var tilt := 0.0               # 球棒前端往下的角度（打低球時）
var attack_deg := 8.0         # 揮棒仰角（上揚）
var aim := Vector3.ZERO
## 打者在打擊區內的站位：x = 離本壘板的距離偏移（正 = 站遠），y = 前後偏移（負 = 往投手方向）。
var stance := Vector2.ZERO

var swing_scale := 1.0       # 難度：< 1 揮棒轉得慢一點，時機容錯變大
var power := 1.0             # 打者力量：乘在揮棒速度上（只影響擊球初速，不影響時機）

var angular_speed: float:
	get:
		return THETA_START / (TIME_TO_CONTACT - BLEND_TIME) * swing_scale


func reset() -> void:
	active = false
	finished = false
	t = 0.0


## 站位對應的身體中心 x 座標。
static func body_x_for(batter_side: int, st: Vector2) -> float:
	return -(BODY_X + st.x) * batter_side


## 站位對應的擊球點深度（z）：站前面就在球還沒完全變化前打到。
static func contact_z_for(st: Vector2) -> float:
	return HANDS_Z + st.y


## 依瞄準點設定揮棒平面。st 是打者站位，會改變手能伸到的範圍與擊球點的深度。
func start(aim_point: Vector3, batter_side: int, st := Vector2.ZERO) -> void:
	side = batter_side
	aim = aim_point
	stance = st
	var body_x := body_x_for(side, st)
	var hx := aim_point.x - SWEET_SPOT * side
	# 手不能離身體太遠或太近：內角球會被「塞到」，需要提早出棒
	if side > 0:
		hx = clampf(hx, body_x + 0.24, body_x + 0.62)
	else:
		hx = clampf(hx, body_x - 0.62, body_x - 0.24)
	var hy := clampf(aim_point.y + 0.10, 0.70, 1.25)
	hands = Vector3(hx, hy, contact_z_for(st))
	tilt = asin(clampf((aim_point.y - hy) / SWEET_SPOT, -0.95, 0.95))
	var lowness := clampf((0.85 - aim_point.y) / 0.40, -0.5, 1.0)
	attack_deg = 8.0 + 8.0 * lowness
	t = 0.0
	active = true
	finished = false


func advance(dt: float) -> void:
	if not active:
		return
	t += dt
	if theta() <= THETA_END:
		active = false
		finished = true


func theta() -> float:
	if t < BLEND_TIME:
		return THETA_START
	return THETA_START - angular_speed * (t - BLEND_TIME)


func can_hit() -> bool:
	return active and t >= BLEND_TIME


## 球棒方向（從握把指向棒頭）。
func dir_at(th: float) -> Vector3:
	var c := cos(tilt)
	return Vector3(side * cos(th) * c, sin(tilt), sin(th) * c)


## 揮棒前進的水平方向（垂直於球棒）。
func sweep_at(th: float) -> Vector3:
	return Vector3(side * sin(th), 0.0, -cos(th))


## 垂直於球棒與揮棒方向、朝上的軸，用來判斷擊中球的上半部或下半部。
func up_at(th: float) -> Vector3:
	var u := sweep_at(th).cross(dir_at(th)).normalized()
	return u if u.y >= 0.0 else -u


static func radius_at(s: float) -> float:
	if s <= 0.45:
		return HANDLE_RADIUS
	if s >= 0.60:
		return BARREL_RADIUS
	return lerpf(HANDLE_RADIUS, BARREL_RADIUS, (s - 0.45) / 0.15)


## 時機造成的揮棒速度係數：在甜蜜區間內是全速，太早或太晚會變慢。
static func timing_speed_factor(th: float) -> float:
	var off := absf(th + 0.05) - 0.65
	return clampf(1.0 - maxf(0.0, off) * 0.6, 0.5, 1.0)
