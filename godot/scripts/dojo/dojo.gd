extends RefCounted
## 修煉場的規則：小遊戲的資料、難度、境界與修為、每日加倍、最佳評價。存在 Progress 的同一個檔案裡，不碰場景。

const Progress := preload("res://scripts/modes/progress.gd")
const Career := preload("res://scripts/modes/career.gd")
const Pond := preload("res://scripts/dojo/pond.gd")
const Tourney := preload("res://scripts/dojo/tourney.gd")
const Retreat := preload("res://scripts/dojo/retreat.gd")
const Encounter := preload("res://scripts/dojo/encounter.gd")
const Roster := preload("res://scripts/cards/roster.gd")

## how：第一次玩時的三行說明。
## bat／pit：練到的能力索引（BAT_STATS／PIT_STATS），-1 是這位球員目前最弱、還沒到上限的一項。
const DRILLS := [
	{"id": "chop", "name": "劈柴", "bat": 0, "pit": 0, "color": Color("b45309"), "script": "res://scripts/dojo/drill_chop.gd",
		"text": "指針停在綠色區就劈開，正中金色區最多分。貓坐上來時等牠走。",
		"how": ["指針會左右擺", "停在綠色區時點一下，金色最多分", "貓坐上來就先別劈"]},
	{"id": "breath", "name": "瀑布打坐", "bat": 1, "pit": 1, "color": Color("0e7490"), "script": "res://scripts/dojo/drill_breath.gd",
		"text": "按住吸氣、放開吐氣，讓氣珠留在光帶裡。小心漂流木打亂呼吸。",
		"how": ["按住讓氣珠往上，放開往下", "待在光帶裡就一直加分", "漂流木會撞歪氣珠"]},
	{"id": "run", "name": "山路飛奔", "bat": 2, "pit": 3, "color": Color("15803d"), "script": "res://scripts/dojo/drill_run.gd",
		"text": "點一下跳、再點二段跳。撿靈丹，躲石頭、斷崖和烏鴉。",
		"how": ["點一下跳，空中再點一下二段跳", "撿靈丹加分", "躲開石頭、斷崖和烏鴉"]},
	{"id": "flies", "name": "筷子夾蒼蠅", "bat": 3, "pit": 2, "color": Color("a16207"), "script": "res://scripts/dojo/drill_flies.gd",
		"text": "點蒼蠅夾住牠，金蒼蠅分數高。夾到蜜蜂會痛很久。",
		"how": ["直接點蒼蠅夾住牠", "金蒼蠅分數高", "別夾到蜜蜂"]},
	{"id": "shuriken", "name": "手裏劍", "bat": 4, "pit": 4, "color": Color("6d28d9"), "script": "res://scripts/dojo/drill_shuriken.gd",
		"text": "按住瞄準、放開射出，移動的靶要抓提前量。別射到散步的師父。",
		"how": ["按住拖動瞄準，放開射出", "會動的靶要瞄前面一點", "別射到走過去的師父"]},
	{"id": "dummy", "name": "木人樁", "bat": -1, "pit": -1, "color": Color("9f1239"), "script": "res://scripts/dojo/drill_dummy.gd",
		"text": "跟著節奏，圈圈縮到木手上時點那一邊。專練這位球員最弱的一項。",
		"how": ["白圈縮到木手上時點下去", "四隻木手分在左上、右上、左下、右下", "越準分數越高"]},
	{"id": "signs", "name": "師父的暗號", "bat": -1, "pit": -1, "color": Color("a21caf"), "script": "res://scripts/dojo/drill_signs.gd",
		"text": "師父在身上比暗號，看完照順序點回去。紅色的是假動作。",
		"how": ["先看師父摸哪裡，記住順序", "輪到你時照順序點", "紅色那一下是假動作，跳過"]},
	{"id": "lotus", "name": "踏荷輕功", "bat": -1, "pit": -1, "color": Color("0f766e"), "script": "res://scripts/dojo/drill_lotus.gd",
		"text": "按住蓄力、放開跳到下一片荷葉。踩正中央或飛越一片分數高，站太久會沉。",
		"how": ["按住蓄力，白箭頭是落點", "箭頭到荷葉中央時放開", "飛過一片再加分，別站太久"]},
]
const TRIBULATION := {"id": "tribulation", "name": "渡劫", "color": Color("be123c"), "script": "res://scripts/dojo/drill_tribulation.gd",
	"text": "左右拖動躲開天雷，撐到最後就突破境界。撿三團靈氣補一格護體真氣。",
		"how": ["左右拖動，躲開紅色光柱", "撿三團靈氣補一格真氣", "撐到時間結束就突破"]}

const FISHING := {"id": "fishing", "name": "靈池釣魚", "color": Color("0369a1"), "script": "res://scripts/dojo/drill_fishing.gd",
	"text": "拋竿、等浮標沉下去提竿，按住收線，魚衝刺時放開。",
		"how": ["點一下拋竿", "浮標沉下去時馬上再點", "按住收線，魚衝刺時放開"]}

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

## 功法：第 n 個在第 n + 1 個境界學會，一次帶一個進一般比賽和球季。mul／add 的 key 跟 perks.gd 一樣，由 main.gd 的 _rule() 使用。
const SKILLS := [
	{"id": "breath", "name": "吐納法", "desc": "控球誤差 -15%", "mul": {"pitch_miss": 0.85}},
	{"id": "iron", "name": "鐵布衫", "desc": "對手的擊球初速 -2%", "mul": {"pitch_ev": 0.98}},
	{"id": "light", "name": "水上飄", "desc": "全隊跑壘速度 +2%", "mul": {"run_speed": 1.02}},
	{"id": "dragon", "name": "降龍棒法", "desc": "擊球初速 +2.5%", "mul": {"bat_power": 1.025}},
	{"id": "eye", "name": "天眼通", "desc": "碰得到球的範圍 +15%", "mul": {"bat_contact": 1.15}},
	{"id": "step", "name": "凌波微步", "desc": "野手跑得更快，飛撲接到的機率 +15%", "mul": {"field_range": 1.03}, "add": {"field_dive": 0.15}},
	{"id": "thunder", "name": "雷霆萬鈞", "desc": "打到球時有兩成機率爆擊：初速 +10%", "add": {"crit": 0.2}},
]
const REALM_BONUS := 0.05        # 每個境界修煉點多 5%
const DAILY_BONUS := 2.0         # 每個小遊戲每天第一次加倍
const FAIL_LOSS := 0.1           # 渡劫失敗掉一成修為

## 師父的考驗：每天一個小遊戲加一條特殊規則，評價到 TRIAL_PASS 就過關，一天領一次獎。
const TWISTS := [
	{"id": "fast", "name": "快轉", "text": "所有東西都變快三成五"},
	{"id": "fog", "name": "濃霧", "text": "霧會飄過來擋住視線"},
	{"id": "lives", "name": "五條命", "text": "失誤五次就結束"},
	{"id": "rush", "name": "一炷香", "text": "只有 20 秒，目標也跟著縮短"},
]
const TRIAL_PASS := 0.45         # 跟 GRADES 的 B 一致
const TRIAL_COINS := 70
const TRIAL_POWER := 30
const GRADES := [[0.9, "S"], [0.7, "A"], [0.45, "B"], [0.0, "C"]]

var progress: Progress
var career: Career
var roster: Roster
var pond: Pond
var tourney: Tourney
var retreat: Retreat
var encounter: Encounter


func _init(p_progress: Progress, p_career: Career, p_roster: Roster) -> void:
	progress = p_progress
	career = p_career
	roster = p_roster
	pond = Pond.new(progress, career, roster)
	tourney = Tourney.new(progress, career)
	retreat = Retreat.new(progress)
	encounter = Encounter.new(progress)


static func find(id: String) -> Dictionary:
	for d: Dictionary in DRILLS:
		if d["id"] == id:
			return d
	for d: Dictionary in [TRIBULATION, FISHING]:
		if d["id"] == id:
			return d
	return {}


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


## 加修為，最多到這個境界的上限。回傳真的加了多少。
func _gain_power(n: int) -> int:
	if top_realm():
		return 0
	var gain := mini(n, int(REALMS[realm()]["need"]) - power())
	progress.file.set_value("dojo", "power", power() + gain)
	return gain


# ---------------------------------------------------------------- 修煉

func level_open(level: int) -> bool:
	return realm() >= int(LEVELS[level]["realm"])


func fresh_today(id: String, date := Career.today()) -> bool:
	return str(progress.file.get_value("dojo_day", id, "")) != date


## 第一次玩這個小遊戲：開始前先看說明。
func first_time(id: String) -> bool:
	return not bool(progress.file.get_value("dojo_seen", id, best(id) > 0.0))


func mark_seen(id: String) -> void:
	progress.file.set_value("dojo_seen", id, true)
	progress.save()


func best(id: String) -> float:
	return clampf(float(progress.file.get_value("dojo_best", id, 0.0)), 0.0, 1.0)


func bonus(id: String, level: int, date := Career.today()) -> float:
	return float(LEVELS[level]["bonus"]) * (1.0 + REALM_BONUS * realm()) * (DAILY_BONUS if fresh_today(id, date) else 1.0)


## 結算一次小遊戲：發修煉點、修為和一點球探幣，並存檔。
## 回傳 {"grade", "record"（新紀錄）, "daily"（有加倍）, "coins", "power"（加了多少修為）, "growth"（roster.drill 的回傳）, "stat"（練到哪一項）}。
func finish(drill: Dictionary, level: int, id: String, key: String, score: float, date := Career.today()) -> Dictionary:
	var name: String = drill["id"]
	var daily := fresh_today(name, date)
	var stat := stat_for(drill, id, key)
	var growth := roster.drill(id, key, stat, score, bonus(name, level, date))
	var coins := roundi(12.0 * score) + (10 if growth["max"] else 0)
	var gain := _gain_power(5 + roundi(25.0 * score * float(LEVELS[level]["bonus"])))
	var record := score > best(name)
	progress.file.set_value("dojo_day", name, date)
	if record:
		progress.file.set_value("dojo_best", name, score)
	career.add("drill")
	career.earn(coins)       # 會一起存檔
	roster.save()
	return {"grade": grade(score), "record": record, "daily": daily, "coins": coins, "power": gain, "growth": growth, "stat": stat}


## 渡劫的結果。成功就升一個境界、修為歸零，失敗掉一點修為。回傳 {"passed", "realm", "coins", "lost"}。
func finish_tribulation(passed: bool) -> Dictionary:
	if not ready_to_break():
		return {"passed": false, "realm": realm(), "coins": 0, "lost": 0}
	if passed:
		var next := realm() + 1
		progress.file.set_value("dojo", "realm", next)
		progress.file.set_value("dojo", "power", 0)
		if skill().is_empty():
			equip(next - 1)      # 還沒帶功法時，學會的那一招直接帶上
		career.earn(REALMS[next]["reward"])
		return {"passed": true, "realm": next, "coins": REALMS[next]["reward"], "lost": 0}
	var lost := roundi(int(REALMS[realm()]["need"]) * FAIL_LOSS)
	progress.file.set_value("dojo", "power", power() - lost)
	progress.save()
	return {"passed": false, "realm": realm(), "coins": 0, "lost": lost}


# ---------------------------------------------------------------- 師父的考驗

## 今天的考驗：{"drill", "twist"}。同一天每次打開都一樣。
func trial(date := Career.today()) -> Dictionary:
	var pick := RandomNumberGenerator.new()
	pick.seed = hash("trial" + date)
	return {"drill": DRILLS[pick.randi() % DRILLS.size()], "twist": TWISTS[pick.randi() % TWISTS.size()]}


func trial_done(date := Career.today()) -> bool:
	return str(progress.file.get_value("dojo", "trial", "")) == date


## 考驗的額外獎勵。沒過或今天領過就是 0。
func finish_trial(score: float, date := Career.today()) -> Dictionary:
	var passed := score >= TRIAL_PASS
	if not passed or trial_done(date):
		return {"passed": passed, "coins": 0, "power": 0}
	var gain := _gain_power(TRIAL_POWER)
	progress.file.set_value("dojo", "trial", date)
	career.earn(TRIAL_COINS)
	return {"passed": true, "coins": TRIAL_COINS, "power": gain}


## 山洞開了沒。
func cave_open(i: int) -> bool:
	return realm() >= int(Retreat.CAVES[i])


## 球員不在了（例如刪掉的自創球員）就把山洞清空。
func tidy_caves() -> void:
	for i in Retreat.CAVES.size():
		var who := retreat.inside(i)
		if not who.is_empty() and not [who["id"], who["key"]] in disciples():
			retreat.clear(i)


## 出關：練最弱的一項，再加一點修為。還不能出關、或這張卡已經不在了，回傳空的。
## 回傳 {"id", "stat", "power", "growth"（roster.practice 的回傳）, "points"}。
func leave_cave(i: int, at := Retreat.now()) -> Dictionary:
	var who := retreat.inside(i)
	if who.is_empty() or not retreat.can_leave(i, at):
		return {}
	var points := retreat.points(i, 1.0 + REALM_BONUS * realm(), at)
	var full := retreat.filled(i, at)
	retreat.clear(i)
	if not roster.owned.has(who["id"]) or not Roster.Rules.card(who["id"]).has(who["key"]):
		progress.save()
		return {}
	var stat := stat_for({"bat": -1, "pit": -1}, who["id"], who["key"])
	var growth := roster.practice(who["id"], who["key"], stat, points)
	var gain := _gain_power(roundi(10.0 * full))
	progress.save()
	roster.save()
	return {"id": who["id"], "stat": stat, "key": who["key"], "power": gain, "growth": growth, "points": points}


## 幾個山洞有人、幾個練滿了。
func cave_status(at := Retreat.now()) -> Array[int]:
	var busy := 0
	var full := 0
	for i in Retreat.CAVES.size():
		if not retreat.inside(i).is_empty():
			busy += 1
			full += int(retreat.filled(i, at) >= 1.0)
	return [busy, full]


## 收竿：魚進魚簍、加修為。回傳 pond.keep() 的結果，多一個 "power"。
func finish_fishing(caught: Array) -> Dictionary:
	var gain := _gain_power(Pond.POWER_PER_FISH * caught.size())
	career.add("fish", caught.size())
	var out := pond.keep(caught)
	out["power"] = gain
	return out


# ---------------------------------------------------------------- 奇遇

## 付不付得起這個選項。
func can_choose(option: Dictionary) -> bool:
	return career.coins() >= int(option.get("cost", 0))


## 選了一個做法。who：跟著去的弟子 [卡片 id, "bat" / "pit"]，修煉點給他最弱的一項。
## 回傳 {"good", "text", "coins", "power", "growth"（有修煉點才有）, "stat", "album"（集滿獎勵）}；付不起回傳空的。
func choose(e: Dictionary, i: int, who: Array, rng: RandomNumberGenerator) -> Dictionary:
	var option: Dictionary = e["options"][i]
	if not can_choose(option):
		return {}
	var good := rng.randf() < float(option["odds"])
	var gain: Dictionary = option["win"] if good else option["lose"]
	var out := {"good": good, "text": option["good" if good else "bad"], "album": encounter.mark(e["id"])}
	# 要付錢的選項：成功時也要付，失敗時的損失就是付掉的錢
	var coins := int(gain.get("coins", 0)) - (int(option.get("cost", 0)) if good else 0)
	out["coins"] = maxi(coins, -career.coins())
	if out["coins"] < 0:
		career.pay(-out["coins"])
	else:
		career.earn(out["coins"])
	career.earn(out["album"])
	var n := int(gain.get("power", 0))
	if n >= 0:
		out["power"] = _gain_power(n)
	else:
		out["power"] = maxi(n, -power())
		progress.file.set_value("dojo", "power", power() + out["power"])
	if gain.has("points"):
		out["stat"] = stat_for({"bat": -1, "pit": -1}, who[0], who[1])
		out["growth"] = roster.practice(who[0], who[1], out["stat"], gain["points"])
		roster.save()
	progress.save()
	return out


# ---------------------------------------------------------------- 功法

func skill_open(i: int) -> bool:
	return realm() > i


## 現在帶的功法，沒有就回傳空的。
func skill() -> Dictionary:
	var id: Variant = progress.file.get_value("dojo", "skill", "")
	for i in SKILLS.size():
		if SKILLS[i]["id"] == id and skill_open(i):
			return SKILLS[i]
	return {}


## 帶上第 i 個功法，-1 是不帶。
func equip(i: int) -> void:
	if i < 0 or skill_open(i):
		progress.file.set_value("dojo", "skill", "" if i < 0 else SKILLS[i]["id"])
		progress.save()


# ---------------------------------------------------------------- 弟子

## 這個小遊戲會練到這位弟子的哪一項能力（索引）。
func stat_for(drill: Dictionary, id: String, key: String) -> int:
	if int(drill[key]) >= 0:
		return drill[key]
	var now := roster.trained(Roster.Rules.card(id), key)
	var best := -1
	for i in 5:
		if not roster.growth.stat(id, key, i)["max"] and (best < 0 or now[i] < now[best]):
			best = i
	return maxi(best, 0)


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
