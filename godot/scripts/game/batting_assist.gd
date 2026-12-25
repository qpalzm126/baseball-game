extends RefCounted
## 打擊輔助：三種打擊方式的瞄準、該按下去的時間點，以及自動校正玩家（和螢幕）固定的時間差。
## 只做計算，不碰場景；main.gd 每幀問它準星要放哪裡。

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")

## TIMING：只抓時機，準星自己跟球。LOCK：自己瞄準，球進來時準星會往球靠。MANUAL：完全自己瞄準。
enum Style { TIMING, LOCK, MANUAL }
const STYLE_NAMES := ["抓時機", "輔助瞄準", "手動"]

## 幫得越多，球飛得越不遠：擊球初速的倍率，依打擊方式。
const STYLE_POWER := [0.94, 0.97, 1.0]

## 以下陣列都依難度（輕鬆／標準／職業）。
const LOCK_PULL := [0.9, 0.75, 0.4]          # 揮棒前準星最多往球靠多少（1 = 完全對準）
const LOCK_RADIUS := 0.55                    # 準星離球超過這個距離（公尺）就完全不幫忙
const CHASE_PULL := 0.5                      # 壞球只幫一半
## 抓時機：最理想的擊中位置（rho，見 contact.gd），以及時間差、隨機誤差、追打壞球各讓它偏多少。
const TIMING_IDEAL := 0.17
const TIMING_TILT := [0.003, 0.0045, 0.012]   # 每毫秒：早了打到球的上半部（滾地），晚了打到下緣（高飛）
const TIMING_SPREAD := [0.1, 0.17, 0.38]
const TIMING_CHASE := 1.1                    # 球離好球帶每一公尺，揮棒高度就差這麼多公尺

const SYNC_SAMPLES := 16
const SYNC_MIN := 6
const SYNC_MAX_MS := 45.0
const SYNC_IGNORE_MS := 130.0                # 差這麼多是看錯球，不是固定的時間差

var sync_ms := 0.0                           # 正的 = 玩家固定晚按，揮棒要偷跑這麼多毫秒
var _late: Array[float] = []


## 從按下去到球棒正對投手要幾秒。
static func press_lead(swing_scale: float) -> float:
	return BatModel.BLEND_TIME + (BatModel.TIME_TO_CONTACT - BatModel.BLEND_TIME) / swing_scale


## 球（中心）離好球帶多遠，在裡面是 0。zone：x = 半寬，y = 下緣，z = 上緣。
static func outside(p: Vector3, zone: Vector3) -> float:
	var r := BallPhysics.RADIUS
	return Vector2(maxf(0.0, absf(p.x) - zone.x - r), maxf(0.0, maxf(zone.y - r - p.y, p.y - zone.z - r))).length()


## 準星目前的位置。raw：玩家指的位置；target：球會通過的位置；
## progress：投手出手到該揮棒的時間走了多少（0–1）；out：outside() 的結果。
static func guide(style: int, raw: Vector3, target: Vector3, progress: float, difficulty: int, out: float) -> Vector3:
	var ramp := smoothstep(0.1, 0.8, progress)
	if style == Style.TIMING:
		return raw.lerp(target, ramp)
	if style == Style.LOCK:
		var pull: float = LOCK_PULL[difficulty] * ramp
		pull *= 1.0 - smoothstep(LOCK_RADIUS * 0.6, LOCK_RADIUS, raw.distance_to(target))
		if out > 0.0:
			pull *= CHASE_PULL
		return raw.lerp(target, pull)
	return raw


## 抓時機模式真正的揮棒位置：時機越準越接近理想的擊中點。
## late_ms：晚了幾毫秒（負的是早）；reach：判定範圍的半高（公尺）；lift、square 見 main.gd 的 DIFFICULTIES；
## luck：標準常態亂數。
static func timing_aim(target: Vector3, late_ms: float, difficulty: int, reach: float, lift: float, square: float, out: float, luck: float) -> Vector3:
	var rho: float = TIMING_IDEAL + late_ms * TIMING_TILT[difficulty] + luck * TIMING_SPREAD[difficulty]
	# 好球只要時間對就碰得到；離球太遠只會是因為追打壞球
	var under := clampf((rho - lift) / square, -0.9, 0.9) * reach
	under += out * TIMING_CHASE * (1.0 if under >= 0.0 else -1.0)
	return target - Vector3(0.0, under, 0.0)


## 記錄一次揮棒比理想時間晚了幾毫秒（還沒校正的），更新 sync_ms。
func note_swing(late_ms: float) -> void:
	if absf(late_ms) > SYNC_IGNORE_MS:
		return
	_late.append(late_ms)
	if _late.size() > SYNC_SAMPLES:
		_late.pop_front()
	if _late.size() < SYNC_MIN:
		return
	var sorted := _late.duplicate()
	sorted.sort()
	var n := sorted.size()
	var median: float = (sorted[(n - 1) / 2] + sorted[n / 2]) * 0.5
	# 時機忽早忽晚的人中位數本來就會飄，扣掉可能是運氣的部分（中位數的標準誤）才校正
	var spread := 0.0
	for v: float in sorted:
		spread += absf(v - median) / n
	var doubt := 1.57 * spread / sqrt(n)
	sync_ms = clampf(signf(median) * maxf(0.0, absf(median) - doubt), -SYNC_MAX_MS, SYNC_MAX_MS)
