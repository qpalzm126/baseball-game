extends RefCounted
## 投球的攻略：打者的冷熱區，以及前面幾球替這一球鋪的路（配球）。
## 只做計算；main.gd 拿同一份結果去畫提示和決定電腦打者的揮棒，畫面上看到的就是實際生效的。

const HOT := 1
const COLD := -1
## 熱區／冷區：電腦出棒機率加多少、瞄準與時機誤差乘多少、揮棒力量乘多少。
const HEAT_SWING := {HOT: 0.10, COLD: -0.06}
const HEAT_MISS := {HOT: 0.72, COLD: 1.45}
const HEAT_POWER := {HOT: 1.04, COLD: 0.96}

## 最近 memory 球裡同一球種的比例超過 READ_FREE 才開始被看穿，全都是同一種時看穿 READ_MAX。
const READ_FREE := 0.2
const READ_MAX := 0.8
const READ_SHOWN := 0.2          # 看穿到這個程度才在畫面上警告
const SPEED_GAP_SHOWN := 6.0     # 跟上一球差這麼多 mph 才標示速差
## 位置：跟上一球的進壘點距離（公尺）。SAME 以內打者已經盯著那裡，誤差乘 SAME_MISS；
## 從 SHIFT_FROM 到 SHIFT_FULL 視線被拉開，誤差最多乘 SHIFT_MISS。
const SAME := 0.10
const SAME_MISS := 0.82
const SHIFT_FROM := 0.22
const SHIFT_FULL := 0.50
const SHIFT_MISS := 1.4


## 一位打者的九宮格，兩格熱兩格冷，同一個 key 永遠是同一組。
## 索引 = 列 * 3 + 行：列 0 是最高的一排，行 0 是世界座標 x 最小的那一行。
static func zones(key: String) -> PackedInt32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var cells := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])
	var hot := rng.randi_range(0, 8)
	var hot2 := _pick(rng, _neighbours(hot))
	cells[hot] = HOT
	cells[hot2] = HOT
	var far: Array[int] = []
	var reach := 0
	for c in 9:
		var d := mini(_apart(c, hot), _apart(c, hot2))
		if d > reach:
			reach = d
			far.clear()
		if d == reach:
			far.append(c)
	var cold := _pick(rng, far)
	cells[cold] = COLD
	cells[_pick(rng, _neighbours(cold).filter(func(c: int) -> bool: return cells[c] == 0))] = COLD
	return cells


static func _neighbours(c: int) -> Array[int]:
	var out: Array[int] = []
	for o in 9:
		if absi(o / 3 - c / 3) + absi(o % 3 - c % 3) == 1:
			out.append(o)
	return out


static func _apart(a: int, b: int) -> int:
	return absi(a / 3 - b / 3) + absi(a % 3 - b % 3)


static func _pick(rng: RandomNumberGenerator, from: Array[int]) -> int:
	return from[rng.randi_range(0, from.size() - 1)]


## 進壘點落在哪一格；好球帶外是 -1。zone：x = 半寬，y = 下緣，z = 上緣（球心）。
static func cell_at(p: Vector2, zone: Vector3) -> int:
	if absf(p.x) > zone.x or p.y < zone.y or p.y > zone.z:
		return -1
	var col := mini(2, int((p.x + zone.x) / (zone.x * 2.0) * 3.0))
	var row := mini(2, int((zone.z - p.y) / (zone.z - zone.y) * 3.0))
	return row * 3 + col


## 好球帶外沒有冷熱之分，回傳 0。
static func heat_at(cells: PackedInt32Array, p: Vector2, zone: Vector3) -> int:
	var c := cell_at(p, zone)
	return 0 if c < 0 or cells.is_empty() else cells[c]


## 打者有多看穿這個球種（0–READ_MAX）。recent：這一球之前投過的球種，最多看 memory 球。
static func read(recent: Array, key: String, memory: int) -> float:
	return clampf((float(recent.count(key)) / memory - READ_FREE) / (1.0 - READ_FREE), 0.0, 1.0) * READ_MAX


## 跟上一球的位置關係讓打者的瞄準誤差乘多少。prev：上一球的進壘點，沒有上一球傳 Vector2.INF。
static func location_miss(prev: Vector2, p: Vector2) -> float:
	if prev == Vector2.INF:
		return 1.0
	var d := prev.distance_to(p)
	if d <= SAME:
		return SAME_MISS
	return lerpf(1.0, SHIFT_MISS, smoothstep(SHIFT_FROM, SHIFT_FULL, d))


## 球種這一側給玩家看的提示：1 = 有速差，-1 = 被看穿，0 = 沒什麼。prev_mph <= 0 代表沒有上一球。
static func pitch_note(recent: Array, key: String, memory: int, mph: float, prev_mph: float) -> int:
	if read(recent, key, memory) >= READ_SHOWN:
		return -1
	if prev_mph > 0.0 and absf(mph - prev_mph) >= SPEED_GAP_SHOWN:
		return 1
	return 0


## 位置這一側的提示：1 = 拉開了，-1 = 跟上一球同一個位置，0 = 沒什麼。
static func location_note(prev: Vector2, p: Vector2) -> int:
	var miss := location_miss(prev, p)
	if miss < 1.0:
		return -1
	return 1 if miss >= lerpf(1.0, SHIFT_MISS, 0.5) else 0
