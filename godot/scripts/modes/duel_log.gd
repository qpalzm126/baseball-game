extends RefCounted
## 牌桌的戰績：贏過誰、今天領過幾次獎金。Roster 持有一份，跟球隊存在同一個檔案。純邏輯。

const Duel := preload("res://scripts/modes/duel.gd")
const Staff := preload("res://scripts/cards/staff.gd")

const OPEN := 3                  # 一開始就能挑戰幾位，之後每贏過一位新的就多一位
const PAID := 3                  # 每天前幾勝有獎金
const COINS := 15                # 贏第一位的獎金，越後面的對手每位多 3 幣
const COINS_STEP := 3
const FIRST := 40                # 第一次贏過這位再多拿
const DISCOUNT := 0.7            # 贏過的教練，聘請打七折

var wins := {}                   # 教練 id → 贏過幾次
var losses := {}
var day := ""
var paid := 0


func beaten(id: String) -> bool:
	return int(wins.get(id, 0)) > 0


func open(id: String) -> bool:
	return Duel.ladder().find(id) < OPEN + wins.size()


## 聘請這位教練要多少錢。
func price(id: String) -> int:
	var cost := int(Staff.coach(id)["cost"])
	return roundi(cost * DISCOUNT / 5.0) * 5 if beaten(id) else cost


## 今天還有幾勝有獎金。
func paid_left(today: String) -> int:
	return PAID if day != today else maxi(0, PAID - paid)


## 打完一局。回傳 {"coins", "first"（第一次贏過）, "paid"（這一勝有沒有獎金）}，錢由呼叫的人加。
func settle(id: String, result: int, today: String) -> Dictionary:
	var out := {"coins": 0, "first": false, "paid": false}
	if result < 0:
		losses[id] = int(losses.get(id, 0)) + 1
	if result <= 0:
		return out
	out["first"] = not beaten(id)
	wins[id] = int(wins.get(id, 0)) + 1
	if paid_left(today) > 0:
		paid = PAID - paid_left(today) + 1
		day = today
		out["paid"] = true
		out["coins"] = COINS + COINS_STEP * Duel.ladder().find(id)
	if out["first"]:
		out["coins"] += FIRST
	return out


func write(f: ConfigFile) -> void:
	f.set_value("duel", "wins", wins)
	f.set_value("duel", "losses", losses)
	f.set_value("duel", "day", day)
	f.set_value("duel", "paid", paid)


func read(f: ConfigFile) -> void:
	wins = _counts(f.get_value("duel", "wins", {}))
	losses = _counts(f.get_value("duel", "losses", {}))
	var d: Variant = f.get_value("duel", "day", "")
	var n: Variant = f.get_value("duel", "paid", 0)
	day = d if d is String else ""
	paid = clampi(n, 0, PAID) if n is int else 0


static func _counts(from: Variant) -> Dictionary:
	var out := {}
	for id: Variant in from if from is Dictionary else {}:
		if id is String and Duel.TABLES.has(id) and from[id] is int and from[id] > 0:
			out[id] = from[id]
	return out
