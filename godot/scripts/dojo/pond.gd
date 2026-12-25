extends RefCounted
## 靈池：魚的資料、魚簍、圖鑑。釣到的魚可以賣球探幣，稀有以上的可以煮湯讓球員的調子升一級。不碰場景。

const Progress := preload("res://scripts/modes/progress.gd")
const Career := preload("res://scripts/modes/career.gd")
const Roster := preload("res://scripts/cards/roster.gd")

## 稀有度：出現的相對機率、賣價、力氣倍率。
const RANKS := [
	{"name": "普通", "weight": 10.0, "price": 6, "pull": 0.8, "color": Color("94a3b8")},
	{"name": "稀有", "weight": 4.0, "price": 14, "pull": 1.0, "color": Color("60a5fa")},
	{"name": "珍奇", "weight": 1.5, "price": 30, "pull": 1.2, "color": Color("c084fc")},
	{"name": "傳說", "weight": 0.4, "price": 80, "pull": 1.4, "color": Color("fbbf24")},
]
## spot：0 岸邊、1 池心、2 深潭（拋竿的遠近決定）。size：公分的範圍。shape：0 一般、1 長條、2 圓胖、3 蝦、4 章魚。
const FISH := [
	{"id": "bunt", "name": "觸擊蝦虎", "rank": 0, "spot": 0, "size": [6, 14], "shape": 0, "color": Color("a3a36b"), "note": "輕輕碰一下就停在岸邊"},
	{"id": "walk", "name": "保送鯉", "rank": 0, "spot": 0, "size": [25, 60], "shape": 0, "color": Color("9ca3af"), "note": "什麼都不做也會慢慢游過來"},
	{"id": "curve", "name": "曲球蝦", "rank": 0, "spot": 0, "size": [8, 18], "shape": 3, "color": Color("fb7185"), "note": "身體彎的角度就是進壘的角度"},
	{"id": "foul", "name": "界外河豚", "rank": 1, "spot": 0, "size": [12, 30], "shape": 2, "color": Color("fcd34d"), "note": "每次都差一點點游進網子"},
	{"id": "flounder", "name": "雙殺比目魚", "rank": 1, "spot": 0, "size": [25, 55], "shape": 2, "color": Color("b08968"), "note": "眼睛都在同一邊，一次看兩個壘包"},
	{"id": "glove", "name": "金手套龍蝦", "rank": 2, "spot": 0, "size": [25, 45], "shape": 3, "color": Color("f59e0b"), "note": "兩隻手都是金手套"},
	{"id": "seam", "name": "四縫鯖", "rank": 0, "spot": 1, "size": [20, 45], "shape": 0, "color": Color("3b82f6"), "note": "身上剛好四條線，游得很直"},
	{"id": "slider", "name": "滑球鰻", "rank": 0, "spot": 1, "size": [40, 90], "shape": 1, "color": Color("4d7c5a"), "note": "看起來要抓到了，又滑出去"},
	{"id": "fork", "name": "指叉鮭", "rank": 1, "spot": 1, "size": [45, 85], "shape": 0, "color": Color("fb923c"), "note": "游到面前突然往下沉"},
	{"id": "steal", "name": "盜壘飛魚", "rank": 1, "spot": 1, "size": [20, 38], "shape": 0, "color": Color("38bdf8"), "note": "投手一抬腳就飛出去了"},
	{"id": "knuckle", "name": "蝴蝶魚", "rank": 2, "spot": 1, "size": [10, 22], "shape": 2, "color": Color("e879f9"), "note": "連牠自己都不知道要往哪游"},
	{"id": "sinker", "name": "伸卡鯰", "rank": 0, "spot": 2, "size": [40, 110], "shape": 1, "color": Color("6b7280"), "note": "永遠貼著池底"},
	{"id": "sac", "name": "犧牲打章魚", "rank": 1, "spot": 2, "size": [30, 70], "shape": 4, "color": Color("dc2626"), "note": "少一隻腳換一分，很划算"},
	{"id": "homer", "name": "全壘打鯛", "rank": 2, "spot": 2, "size": [40, 90], "shape": 0, "color": Color("f43f5e"), "note": "跳出水面的仰角剛好 28 度"},
	{"id": "tuna", "name": "再見鮪魚", "rank": 2, "spot": 2, "size": [120, 260], "shape": 0, "color": Color("1e40af"), "note": "釣到牠，今天就可以收工了"},
	{"id": "dragon", "name": "完全比賽龍王", "rank": 3, "spot": 2, "size": [180, 420], "shape": 1, "color": Color("fbbf24"), "note": "二十七年才浮上來一次"},
]
const SPOTS := ["岸邊", "池心", "深潭"]
const SOUP_RANK := 1             # 這個稀有度以上才能煮湯
const POWER_PER_FISH := 4        # 每釣到一條加多少修為
const NEW_COINS := 15            # 第一次釣到的品種
## 圖鑑集滿幾種送多少球探幣。
const ALBUM := [[5, 80], [10, 180], [16, 500]]

var progress: Progress
var career: Career
var roster: Roster


func _init(p_progress: Progress, p_career: Career, p_roster: Roster) -> void:
	progress = p_progress
	career = p_career
	roster = p_roster


static func fish(id: String) -> Dictionary:
	for f: Dictionary in FISH:
		if f["id"] == id:
			return f
	return {}


static func price(f: Dictionary) -> int:
	return RANKS[f["rank"]]["price"]


## 在這個位置抽一條：{"id", "size"}。luck 越高越容易出珍奇以上。
static func draw(spot: int, luck: float, rng: RandomNumberGenerator) -> Dictionary:
	var pool := FISH.filter(func(f: Dictionary) -> bool: return f["spot"] == spot)
	var weights := pool.map(func(f: Dictionary) -> float: return float(RANKS[f["rank"]]["weight"]) * (1.0 + luck * int(f["rank"])))
	var r: float = rng.randf() * weights.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var i := 0
	while i < pool.size() - 1 and r >= weights[i]:
		r -= weights[i]
		i += 1
	# 兩個亂數平均，特別大和特別小的比較少見
	var s: Array = pool[i]["size"]
	return {"id": pool[i]["id"], "size": roundi(lerpf(s[0], s[1], (rng.randf() + rng.randf()) * 0.5))}


func _dict(key: String) -> Dictionary:
	var v: Variant = progress.file.get_value("pond", key, {})
	return v.duplicate() if v is Dictionary else {}


## 魚簍裡這種魚有幾條。
func count(id: String) -> int:
	return maxi(0, int(_dict("basket").get(id, 0)))


## 釣過最大的幾公分，0 = 沒釣過。
func best(id: String) -> int:
	return maxi(0, int(_dict("best").get(id, 0)))


func kinds() -> int:
	return FISH.filter(func(f: Dictionary) -> bool: return best(f["id"]) > 0).size()


func basket_value() -> int:
	var sum := 0
	for f: Dictionary in FISH:
		sum += count(f["id"]) * price(f)
	return sum


## 把這次釣到的放進魚簍。回傳 {"new"（新品種的 id）, "records"（破紀錄的 id）, "coins"（圖鑑獎勵）}。修為由 Dojo 給。
func keep(caught: Array) -> Dictionary:
	var out := {"new": [], "records": [], "coins": 0}
	var before := kinds()
	var basket := _dict("basket")
	var top := _dict("best")
	for c: Dictionary in caught:
		var id: String = c["id"]
		basket[id] = int(basket.get(id, 0)) + 1
		if int(top.get(id, 0)) == 0:
			out["new"].append(id)
			out["coins"] += NEW_COINS
		elif int(c["size"]) > int(top[id]) and not id in out["new"]:
			out["records"].append(id)
		top[id] = maxi(int(top.get(id, 0)), int(c["size"]))
	progress.file.set_value("pond", "basket", basket)
	progress.file.set_value("pond", "best", top)
	for a: Array in ALBUM:
		if before < a[0] and kinds() >= a[0]:
			out["coins"] += a[1]
	career.earn(out["coins"])
	return out


func _take(id: String, n: int) -> bool:
	if count(id) < n or n <= 0:
		return false
	var basket := _dict("basket")
	basket[id] = count(id) - n
	progress.file.set_value("pond", "basket", basket)
	return true


## 賣掉這種魚的全部，回傳拿到多少球探幣。
func sell(id: String) -> int:
	var n := count(id)
	if not _take(id, n):
		return 0
	var got := n * price(fish(id))
	career.earn(got)
	return got


func can_cook(id: String) -> bool:
	return count(id) > 0 and int(fish(id)["rank"]) >= SOUP_RANK


## 煮一條給球員吃，調子升一級。已經絕好調就不煮，回傳 false。
func cook(id: String, player: String) -> bool:
	if not can_cook(id) or not roster.growth.treat(player):
		return false
	_take(id, 1)
	progress.save()
	roster.save()
	return true
