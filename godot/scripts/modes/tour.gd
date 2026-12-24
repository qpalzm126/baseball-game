extends RefCounted
## 闖關模式的一趟旅程：六關、兩條命，每過一關挑一個強化。整趟存在 Progress 裡，關掉再開可以接著打。

const Perks := preload("res://scripts/modes/perks.gd")
const Progress := preload("res://scripts/modes/progress.gd")

## 每關的局數，以及對手能力的基本加成。最後一關是明星隊。
const STAGES := [
	{"innings": 1, "up": 0.0}, {"innings": 1, "up": 0.6}, {"innings": 2, "up": 1.0},
	{"innings": 1, "up": 1.6}, {"innings": 2, "up": 2.0}, {"innings": 3, "up": 1.0},
]
const BOSS := 5
const CARD_STAGES := [2, 5]       # 打贏這幾關（0 起算）另外送一張球員卡
const HEARTS := 2
const MAX_LEVEL := 5

## 對手的花招：mods 乘在對手的能力倍率上，runs 是開賽先給他們幾分。
const TWISTS := [
	{"name": "重砲日", "desc": "對手力量 +4%", "mods": {"power": 1.04}},
	{"name": "火球男", "desc": "對手投手球速 +5%", "mods": {"velo": 1.05}},
	{"name": "精準控球", "desc": "對手投手幾乎不會失投", "mods": {"control": 0.55}},
	{"name": "鷹眼打線", "desc": "對手不追壞球，也更會碰球", "mods": {"eye": 1.4, "contact": 1.05}},
	{"name": "飛毛腿", "desc": "對手一上壘就想盜壘", "mods": {"steal": 3.0, "speed": 1.015}},
	{"name": "先聲奪人", "desc": "對手開賽就領先 1 分", "mods": {}, "runs": 1},
]

var progress: Progress
var run := {}                     # 空的 = 沒有進行中的旅程


func _init(p_progress: Progress) -> void:
	progress = p_progress
	var saved: Variant = progress.file.get_value("tour", "run", {})
	run = saved if saved is Dictionary and _valid(saved) else {}


static func _valid(r: Dictionary) -> bool:
	return r.is_empty() or (r.has_all(["stage", "hearts", "perks", "stages", "offers", "level"]) and r["stages"].size() == STAGES.size()
		and int(r["stage"]) < STAGES.size())


func best() -> int:
	return int(progress.file.get_value("tour", "best", 0))


## 通關過的最高難度等級 + 1 = 目前開放的等級。
func unlocked_level() -> int:
	return clampi(int(progress.file.get_value("tour", "level", 0)), 0, MAX_LEVEL)


func active() -> bool:
	return not run.is_empty()


func start(level: int, rng: RandomNumberGenerator, park_count: int) -> void:
	var stages := []
	var opps := [0, 1, 2, 3]
	var last := -1
	for i in STAGES.size():
		var opp := rng.randi() % 4
		if i < 4:
			opp = opps.pop_at(rng.randi() % opps.size())
		while opp == last:
			opp = rng.randi() % 4
		last = opp
		# 第一關固定是標準球場，之後每關都換特殊球場
		stages.append({"opp": opp, "park": 0 if i == 0 else 1 + rng.randi() % (park_count - 1), "twist": -1 if i == 0 or i == BOSS else rng.randi() % TWISTS.size()})
	run = {"stage": 0, "hearts": HEARTS, "perks": {}, "stages": stages, "offers": [], "level": level}
	_save()


func stage() -> Dictionary:
	return run["stages"][int(run["stage"])].merged(STAGES[int(run["stage"])])


func is_boss() -> bool:
	return int(run["stage"]) == BOSS


## 一關打完：result 1 贏、-1 輸、0 平手（重打，不扣命）。回傳 {"over", "cleared", "card"}。
func report(result: int, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"over": false, "cleared": false, "card": false}
	var at := int(run["stage"])
	if result > 0:
		out["card"] = at in CARD_STAGES
		progress.file.set_value("tour", "best", maxi(best(), at + 1))
		if at == STAGES.size() - 1:
			out["over"] = true
			out["cleared"] = true
			progress.file.set_value("tour", "clears", int(progress.file.get_value("tour", "clears", 0)) + 1)
			progress.file.set_value("tour", "level", clampi(maxi(unlocked_level(), int(run["level"]) + 1), 0, MAX_LEVEL))
		else:
			run["stage"] = at + 1
			run["offers"] = Perks.draw(run["perks"], 3 + int(rules().get("choices", 0.0)), 0.2 * at, int(run["hearts"]), rng)
	elif result < 0:
		run["hearts"] = int(run["hearts"]) - 1
		out["over"] = int(run["hearts"]) <= 0
	if out["over"]:
		run = {}
	_save()
	return out


func pick(id: String) -> void:
	run["perks"][id] = int(run["perks"].get(id, 0)) + 1
	if id == "heart":
		run["hearts"] = mini(3, int(run["hearts"]) + 1)
	run["offers"] = []
	_save()


func abandon() -> void:
	run = {}
	_save()


func rules() -> Dictionary:
	return Perks.rules_of(run["perks"]) if active() else {}


## 這一關對手的能力倍率：關卡越後面、難度等級越高越強，再加上花招。
func cpu_mods() -> Dictionary:
	var up := float(stage()["up"]) + 0.8 * int(run["level"])
	var out := {"eye": 1.0 + 0.03 * up, "contact": 1.0 + 0.012 * up, "power": 1.0 + 0.008 * up, "velo": 1.0 + 0.006 * up, "control": 1.0 / (1.0 + 0.08 * up)}
	var t := twist()
	for k: String in t.get("mods", {}):
		out[k] = float(out.get(k, 1.0)) * float(t["mods"][k])
	return out


func twist() -> Dictionary:
	var i := int(stage()["twist"])
	return TWISTS[i] if i >= 0 and i < TWISTS.size() else {}


func _save() -> void:
	progress.file.set_value("tour", "run", run)
	progress.save()
