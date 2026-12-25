extends RefCounted
## 修煉場的規則：六個小遊戲的資料、難度、境界與修為、每日加倍、最佳評價。存在 Progress 的同一個檔案裡，不碰場景。

const Progress := preload("res://scripts/modes/progress.gd")
const Career := preload("res://scripts/modes/career.gd")
const Roster := preload("res://scripts/cards/roster.gd")

## bat／pit：練到的能力索引（BAT_STATS／PIT_STATS）。
const DRILLS := [
	{"id": "chop", "name": "劈柴", "bat": 0, "pit": 0, "color": Color("b45309"), "script": "res://scripts/dojo/drill_chop.gd",
		"text": "指針停在綠色區就劈開，正中金色區最多分。貓坐上來時等牠走。"},
	{"id": "breath", "name": "瀑布打坐", "bat": 1, "pit": 1, "color": Color("0e7490"), "script": "res://scripts/dojo/drill_breath.gd",
		"text": "按住吸氣、放開吐氣，讓氣珠留在光帶裡。小心漂流木打亂呼吸。"},
	{"id": "run", "name": "山路飛奔", "bat": 2, "pit": 3, "color": Color("15803d"), "script": "res://scripts/dojo/drill_run.gd",
		"text": "點一下跳、再點二段跳。撿靈丹，躲石頭、斷崖和烏鴉。"},
	{"id": "flies", "name": "筷子夾蒼蠅", "bat": 3, "pit": 2, "color": Color("a16207"), "script": "res://scripts/dojo/drill_flies.gd",
		"text": "點蒼蠅夾住牠，金蒼蠅分數高。夾到蜜蜂會痛很久。"},
	{"id": "shuriken", "name": "手裏劍", "bat": 4, "pit": 4, "color": Color("6d28d9"), "script": "res://scripts/dojo/drill_shuriken.gd",
		"text": "按住瞄準、放開射出，移動的靶要抓提前量。別射到散步的師父。"},
]
const TRIBULATION := {"id": "tribulation", "name": "渡劫", "color": Color("be123c"), "script": "res://scripts/dojo/drill_tribulation.gd",
	"text": "左右拖動躲開天雷，撐到最後就突破境界。撿三團靈氣補一格護體真氣。"}

## 難度：修煉點倍率、要到哪個境界才開放。
const LEVELS := [
	{"name": "入門", "bonus": 1.0, "realm": 0},
	{"name": "進階", "bonus": 1.25, "realm": 1},
	{"name": "宗師", "bonus": 1.5, "realm": 3},
]

## 境界：need 是突破到下一個境界要累積的修為，reward 是突破時的球探幣。
const REALMS := [
	{"name": "凡人", "need": 120, "reward": 0},
	{"name": "練氣", "need": 220, "reward": 100},
	{"name": "築基", "need": 340, "reward": 150},
	{"name": "金丹", "need": 480, "reward": 220},
	{"name": "元嬰", "need": 650, "reward": 300},
	{"name": "化神", "need": 850, "reward": 400},
	{"name": "大乘", "need": 1100, "reward": 550},
	{"name": "棒球之神", "need": 0, "reward": 800},
]
const REALM_BONUS := 0.05        # 每個境界修煉點多 5%
const DAILY_BONUS := 2.0         # 每個小遊戲每天第一次加倍
const FAIL_LOSS := 0.1           # 渡劫失敗掉一成修為
const GRADES := [[0.9, "S"], [0.7, "A"], [0.45, "B"], [0.0, "C"]]

var progress: Progress
var career: Career
var roster: Roster


func _init(p_progress: Progress, p_career: Career, p_roster: Roster) -> void:
	progress = p_progress
	career = p_career
	roster = p_roster


static func find(id: String) -> Dictionary:
	for d: Dictionary in DRILLS:
		if d["id"] == id:
			return d
	return TRIBULATION if id == "tribulation" else {}


static func grade(score: float) -> String:
	for g: Array in GRADES:
		if score >= g[0]:
			return g[1]
	return "C"


func _get_int(key: String) -> int:
	return maxi(0, int(progress.file.get_value("dojo", key, 0)))


# ---------------------------------------------------------------- 境界

func realm() -> int:
	return clampi(_get_int("realm"), 0, REALMS.size() - 1)


func top_realm() -> bool:
	return realm() == REALMS.size() - 1


func power() -> int:
	return mini(_get_int("power"), REALMS[realm()]["need"])


func ready_to_break() -> bool:
	return not top_realm() and power() >= int(REALMS[realm()]["need"])


# ---------------------------------------------------------------- 修煉

func level_open(level: int) -> bool:
	return realm() >= int(LEVELS[level]["realm"])


func fresh_today(id: String, date := Career.today()) -> bool:
	return str(progress.file.get_value("dojo_day", id, "")) != date


func best(id: String) -> float:
	return clampf(float(progress.file.get_value("dojo_best", id, 0.0)), 0.0, 1.0)


func bonus(id: String, level: int, date := Career.today()) -> float:
	return float(LEVELS[level]["bonus"]) * (1.0 + REALM_BONUS * realm()) * (DAILY_BONUS if fresh_today(id, date) else 1.0)


## 結算一次小遊戲：發修煉點、修為和一點球探幣，並存檔。
## 回傳 {"grade", "record"（新紀錄）, "daily"（有加倍）, "coins", "power"（加了多少修為）, "growth"（roster.drill 的回傳）}。
func finish(drill: Dictionary, level: int, id: String, key: String, score: float, date := Career.today()) -> Dictionary:
	var name: String = drill["id"]
	var daily := fresh_today(name, date)
	var growth := roster.drill(id, key, drill[key], score, bonus(name, level, date))
	var coins := roundi(12.0 * score) + (10 if growth["max"] else 0)
	var gain := 0 if top_realm() else mini(5 + roundi(25.0 * score * float(LEVELS[level]["bonus"])), int(REALMS[realm()]["need"]) - power())
	var record := score > best(name)
	progress.file.set_value("dojo", "power", power() + gain)
	progress.file.set_value("dojo_day", name, date)
	if record:
		progress.file.set_value("dojo_best", name, score)
	career.earn(coins)       # 會一起存檔
	roster.save()
	return {"grade": grade(score), "record": record, "daily": daily, "coins": coins, "power": gain, "growth": growth}


## 渡劫的結果。成功就升一個境界、修為歸零，失敗掉一點修為。回傳 {"passed", "realm", "coins", "lost"}。
func finish_tribulation(passed: bool) -> Dictionary:
	if not ready_to_break():
		return {"passed": false, "realm": realm(), "coins": 0, "lost": 0}
	if passed:
		var next := realm() + 1
		progress.file.set_value("dojo", "realm", next)
		progress.file.set_value("dojo", "power", 0)
		career.earn(REALMS[next]["reward"])
		return {"passed": true, "realm": next, "coins": REALMS[next]["reward"], "lost": 0}
	var lost := roundi(int(REALMS[realm()]["need"]) * FAIL_LOSS)
	progress.file.set_value("dojo", "power", power() - lost)
	progress.save()
	return {"passed": false, "realm": realm(), "coins": 0, "lost": lost}


# ---------------------------------------------------------------- 弟子

## 可以修煉的人：[[卡片 id, "bat" 或 "pit"], …]，陣容裡的排前面。二刀流兩邊都能練。
func disciples() -> Array:
	var used := {}
	for s: String in roster.slots:
		used[roster.slots[s]] = true
	var first := []
	var rest := []
	# 照卡片資料的順序，自創球員這種不在資料檔裡的排在後面
	var ids: Array = Roster.Rules.Data.CARDS.map(func(c: Dictionary) -> String: return c["id"]).filter(func(id: String) -> bool: return roster.owned.has(id))
	ids.append_array(roster.owned.keys().filter(func(id: String) -> bool: return not id in ids))
	for id: String in ids:
		var c := Roster.Rules.card(id)
		for key: String in ["bat", "pit"]:
			if c.has(key):
				(first if used.has(c["id"]) else rest).append([c["id"], key])
	return first + rest


## 上次修煉的人，沒有就用第一個。
func last_disciple() -> Array:
	var all := disciples()
	var v: Variant = progress.file.get_value("dojo", "disciple", [])
	return v if v in all else all[0]


func remember(who: Array) -> void:
	progress.file.set_value("dojo", "disciple", who)
	progress.save()
