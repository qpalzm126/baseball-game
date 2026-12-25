extends RefCounted
## 生涯紀錄：累積數字、每日任務、成就與球探幣。存在 Progress 的同一個檔案裡。

const Progress := preload("res://scripts/modes/progress.gd")

## 任務和成就用到的統計：
## hits、hr、xbh、perfect、sb、runs、walks（打擊）；k、dp、special（投球守備）；win、games、stars、tour、derby、title（模式）；drill、fish、duel（修煉場）。
const DAILY := [
	{"stat": "hits", "need": 6, "text": "打出 6 支安打"},
	{"stat": "hr", "need": 2, "text": "轟出 2 支全壘打"},
	{"stat": "xbh", "need": 3, "text": "打出 3 支長打"},
	{"stat": "perfect", "need": 3, "text": "抓到 3 次完美時機"},
	{"stat": "runs", "need": 5, "text": "打下 5 分"},
	{"stat": "sb", "need": 2, "text": "盜壘成功 2 次"},
	{"stat": "k", "need": 6, "text": "三振 6 位打者"},
	{"stat": "dp", "need": 1, "text": "製造 1 次雙殺"},
	{"stat": "special", "need": 2, "text": "投出 2 顆必殺球"},
	{"stat": "win", "need": 1, "text": "贏得 1 場比賽"},
	{"stat": "stars", "need": 3, "text": "在挑戰模式拿 3 顆新的星星"},
	{"stat": "tour", "need": 2, "text": "在闖關模式打贏 2 關"},
	{"stat": "derby", "need": 8, "text": "全壘打大賽累積 8 支全壘打"},
	{"stat": "drill", "need": 3, "text": "在修煉場修煉 3 次"},
	{"stat": "fish", "need": 3, "text": "在靈池釣到 3 條魚"},
]
const DAILY_COUNT := 3
const DAILY_REWARD := 80
const DAILY_ALL := 120           # 三個都完成再多拿

const ACHIEVEMENTS := [
	{"id": "hits", "stat": "hits", "name": "安打製造機", "text": "累積安打", "tiers": [10, 50, 200, 500]},
	{"id": "hr", "stat": "hr", "name": "重砲手", "text": "累積全壘打", "tiers": [5, 25, 100, 300]},
	{"id": "perfect", "stat": "perfect", "name": "時機大師", "text": "累積完美時機", "tiers": [10, 50, 200]},
	{"id": "sb", "stat": "sb", "name": "飛毛腿", "text": "累積盜壘成功", "tiers": [5, 25, 80]},
	{"id": "k", "stat": "k", "name": "三振王", "text": "累積三振對手", "tiers": [10, 60, 250]},
	{"id": "dp", "stat": "dp", "name": "雙殺組合", "text": "累積製造雙殺", "tiers": [3, 15, 50]},
	{"id": "special", "stat": "special", "name": "魔球投手", "text": "累積投出必殺球", "tiers": [5, 30, 100]},
	{"id": "win", "stat": "win", "name": "常勝軍", "text": "累積勝場", "tiers": [3, 15, 50]},
	{"id": "stars", "stat": "stars", "name": "挑戰者", "text": "挑戰模式的星星", "tiers": [10, 30, 54]},
	{"id": "tour", "stat": "tour", "name": "闖關好手", "text": "闖關模式打贏的關卡", "tiers": [5, 20, 60]},
	{"id": "clear", "stat": "clear", "name": "擊敗銀河", "text": "闖關模式通關", "tiers": [1, 5, 15]},
	{"id": "title", "stat": "title", "name": "王朝", "text": "球季總冠軍", "tiers": [1, 3, 10]},
	{"id": "grand", "stat": "grand", "name": "滿貫砲", "text": "打出滿貫全壘打", "tiers": [1, 5]},
	{"id": "drill", "stat": "drill", "name": "勤修苦練", "text": "累積修煉次數", "tiers": [10, 50, 200]},
	{"id": "fish", "stat": "fish", "name": "垂釣宗師", "text": "累積釣到的魚", "tiers": [10, 60, 200]},
	{"id": "duel", "stat": "duel", "name": "武林高手", "text": "武林大會打贏的對手", "tiers": [3, 10, 30]},
	{"id": "far", "stat": "far", "name": "消失在夜空", "text": "最遠的全壘打（英尺）", "tiers": [420, 460, 500]},
]
const TIER_REWARD := [60, 150, 300, 600]
## 這些統計是「最高紀錄」不是累加。
const MAX_STATS := ["far"]

var progress: Progress


func _init(p_progress: Progress) -> void:
	progress = p_progress


func coins() -> int:
	return maxi(0, int(progress.file.get_value("career", "coins", 0)))


func earn(n: int) -> void:
	progress.file.set_value("career", "coins", coins() + n)
	progress.save()


func pay(n: int) -> bool:
	if coins() < n:
		return false
	earn(-n)
	return true


func total(stat: String) -> int:
	return int(progress.file.get_value("totals", stat, 0))


## 記一筆。回傳這一筆剛好完成的每日任務說明（沒有就是空的），給比賽畫面跳提示。
func add(stat: String, n := 1) -> Array[String]:
	var done: Array[String] = []
	if n <= 0:
		return done
	for m: Dictionary in daily():
		if m["stat"] == stat and m["have"] < m["need"] and m["have"] + n >= m["need"]:
			done.append(m["text"])
	progress.file.set_value("totals", stat, maxi(total(stat), n) if stat in MAX_STATS else total(stat) + n)
	return done


# ---------------------------------------------------------------- 每日任務

static func today() -> String:
	return Time.get_date_string_from_system()


## 今天的三個任務：{"text", "stat", "have", "need", "claimed"}。換日就重抽，同一天每次打開都一樣。
func daily(date := today()) -> Array:
	var f := progress.file
	if str(f.get_value("daily", "date", "")) != date:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("daily" + date)
		var pool := range(DAILY.size())
		var picks := []
		var start := {}
		for _i in DAILY_COUNT:
			picks.append(pool.pop_at(rng.randi() % pool.size()))
			var stat: String = DAILY[picks[-1]]["stat"]
			start[stat] = total(stat)
		f.set_value("daily", "date", date)
		f.set_value("daily", "picks", picks)
		f.set_value("daily", "start", start)
		f.set_value("daily", "claimed", [])
		progress.save()
	var out := []
	var claimed: Array = f.get_value("daily", "claimed", [])
	for i: int in f.get_value("daily", "picks", []):
		var d: Dictionary = DAILY[clampi(i, 0, DAILY.size() - 1)]
		var have := total(d["stat"]) - int(f.get_value("daily", "start", {}).get(d["stat"], 0))
		out.append({"index": i, "text": d["text"], "stat": d["stat"], "have": mini(have, d["need"]), "need": d["need"], "claimed": i in claimed})
	return out


## 領一個完成的每日任務，回傳拿到多少球探幣。
func claim_daily(index: int) -> int:
	var tasks := daily()
	for m: Dictionary in tasks:
		if m["index"] == index and m["have"] >= m["need"] and not m["claimed"]:
			var claimed: Array = progress.file.get_value("daily", "claimed", []).duplicate()
			claimed.append(index)
			progress.file.set_value("daily", "claimed", claimed)
			var got := DAILY_REWARD + (DAILY_ALL if claimed.size() == tasks.size() else 0)
			earn(got)
			return got
	return 0


# ---------------------------------------------------------------- 成就

## 一個成就目前的狀態：{"have", "need", "tier"（已領幾階）, "done"（可以領）, "max"（全部領完）, "reward"}。
func achievement(a: Dictionary) -> Dictionary:
	var tier := int(progress.file.get_value("achievements", a["id"], 0))
	var tiers: Array = a["tiers"]
	var have := total(a["stat"])
	if tier >= tiers.size():
		return {"have": have, "need": tiers[-1], "tier": tier, "done": false, "max": true, "reward": 0}
	return {"have": have, "need": tiers[tier], "tier": tier, "done": have >= int(tiers[tier]), "max": false, "reward": TIER_REWARD[tier]}


func claim_achievement(a: Dictionary) -> int:
	var s := achievement(a)
	if not s["done"]:
		return 0
	progress.file.set_value("achievements", a["id"], int(s["tier"]) + 1)
	earn(s["reward"])
	return s["reward"]


## 有幾個獎勵可以領（主選單的提示數字）。
func claimable() -> int:
	return daily().filter(func(m: Dictionary) -> bool: return m["have"] >= m["need"] and not m["claimed"]).size() \
		+ ACHIEVEMENTS.filter(func(a: Dictionary) -> bool: return achievement(a)["done"]).size()
