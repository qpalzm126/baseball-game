extends RefCounted
## 草根傳奇：從無名小卒開始，24 週把一位自創球員練成球員卡。純邏輯，畫面在 scripts/game/legend_screen.gd。
##
## 一週：選一個行動（五種訓練、休息、出去玩）→ 可能遇到事件 → 下一週。每 8 週有一場考驗，打完三場就畢業。
## 帶三位收藏的球員當學長：他們會隨機出現在某個訓練，一起練效果更好，熟了之後會把特殊能力教給你。

const Data := preload("res://scripts/modes/legend_data.gd")
const Rules := preload("res://scripts/cards/card_rules.gd")

const SAVE_PATH := "user://legend.cfg"
const CHAPTER_WEEKS := 8
const WEEKS := 24
const MENTORS := 3
const MAX_CARDS := 5            # 同時能有幾張自創卡
const DISCOUNT := 2             # 自家人：cost 比同樣能力的卡便宜

const GAIN_MAIN := 4.2
const GAIN_SIDE := 1.6
## 野手的價值集中在力量和接觸，同樣的訓練量會貴很多，所以打折。
const KEY_GAIN := {"bat": 0.78, "pit": 1.08}
const LEVEL_USES := 3           # 同一種訓練每做幾次，效果升一級
const LEVEL_GAIN := 0.1
const MOOD_GAIN := 0.1          # 心情每一級讓訓練效果加減這麼多
const MENTOR_GAIN := 0.25       # 每位一起練的學長
const FRIEND_GAIN := 0.45       # 夠熟的學長，在他的專長項目
const FRIEND_AT := 3            # 一起練幾次算夠熟
const TEACH_AT := 4             # 一起練幾次會教特殊能力
const REST_ENERGY := 45
const PLAY_ENERGY := 12
const FAIL_FROM := 45.0         # 精力低於這個數字，訓練可能受傷
const EVENT_CHANCE := 0.5
const ROUNDS := 3               # 一場考驗有幾個關鍵打席
const PASS := 2
const EXTRA_POS := {"C": "1B", "1B": "LF", "2B": "SS", "3B": "1B", "SS": "2B", "LF": "RF", "CF": "LF", "RF": "LF"}
const NEW_PITCHES := ["SL", "CH", "CU", "FC", "FS", "SI"]

var rng := RandomNumberGenerator.new()
var run := {}                   # 進行中的生涯，空的 = 沒有


func active() -> bool:
	return not run.is_empty()


# ---------------------------------------------------------------- 開始

static func random_name(p_rng: RandomNumberGenerator) -> String:
	return Data.SURNAMES[p_rng.randi() % Data.SURNAMES.size()] + Data.GIVEN[p_rng.randi() % Data.GIVEN.size()]


static func origin(id: String) -> Dictionary:
	for o: Dictionary in Data.ORIGINS:
		if o["id"] == id:
			return o
	return Data.ORIGINS[0]


## 這位學長最擅長的項目（訓練的索引）。
static func specialty(id: String, key: String) -> int:
	var stats: Array = Rules.card(id)[key]
	return stats.find(stats.max())


## def：{"name", "no", "key"（bat／pit）, "origin", "gender"（"M"／"F"，可省略）, "side"（打擊或投球的左右，1／-1）, "pos"（野手）, "pitch"（投手的第一種變化球）}。
func start(def: Dictionary, mentors: Array) -> void:
	var o := origin(def["origin"])
	run = def.duplicate(true)
	run.merge({"week": 1, "phase": "week", "energy": 100, "mood": 0, "stats": o[def["key"]].map(func(v: int) -> float: return float(v)),
		"uses": [0, 0, 0, 0, 0], "mentors": mentors.duplicate(), "friends": {}, "traits": [], "seen": [], "event": "", "exam": {}, "passed": [],
		"pitches": ["FF", def.get("pitch", "SL")] if def["key"] == "pit" else [], "where": {}}, true)
	_place_mentors()


## 每週學長會出現在哪個訓練：一半以上的時間在自己的專長。
func _place_mentors() -> void:
	run["where"] = {}
	for id: String in run["mentors"]:
		run["where"][id] = specialty(id, run["key"]) if rng.randf() < 0.55 else rng.randi() % 5


# ---------------------------------------------------------------- 每週行動

func chapter() -> int:
	return mini((int(run["week"]) - 1) / CHAPTER_WEEKS, Data.CHAPTERS.size() - 1)


func weeks_to_exam() -> int:
	return CHAPTER_WEEKS - (int(run["week"]) - 1) % CHAPTER_WEEKS


static func _taper(v: float) -> float:
	return 1.0 if v < 55.0 else (0.7 if v < 68.0 else (0.45 if v < 80.0 else 0.25))


func fail_chance() -> float:
	return clampf((FAIL_FROM - float(run["energy"])) / FAIL_FROM, 0.0, 1.0) * 0.7


## 五種訓練這週的樣子：{"name", "gains"（五項）, "energy", "fail"（受傷機率）, "level", "mentors": [id], "hot"（有夠熟的學長在專長項目）}。
func drills() -> Array:
	var out := []
	var o := origin(run["origin"])
	for i in 5:
		var d: Dictionary = Data.DRILLS[run["key"]][i]
		var here: Array = run["mentors"].filter(func(id: String) -> bool: return int(run["where"].get(id, -1)) == i)
		var level := 1 + int(run["uses"][i]) / LEVEL_USES
		var mul: float = KEY_GAIN[run["key"]] * (1.0 + (level - 1) * LEVEL_GAIN) * (1.0 + int(run["mood"]) * MOOD_GAIN)
		var hot := false
		for id: String in here:
			var friend: bool = int(run["friends"].get(id, 0)) >= FRIEND_AT and specialty(id, run["key"]) == i
			hot = hot or friend
			mul += (FRIEND_GAIN if friend else MENTOR_GAIN) * float(KEY_GAIN[run["key"]])
		var gains := [0, 0, 0, 0, 0]
		for g: Array in [[d["stat"], GAIN_MAIN], [d["side"], GAIN_SIDE]]:
			var s: int = g[0]
			gains[s] = maxi(1, roundi(float(g[1]) * mul * float(o["talent"][s]) * _taper(run["stats"][s])))
		out.append({"name": d["name"], "gains": gains, "energy": d["energy"], "fail": fail_chance(), "level": level, "mentors": here, "hot": hot})
	return out


func _add_stats(gains: Variant) -> Array:
	var out := [0, 0, 0, 0, 0]
	for i in 5:
		var n: int = gains[i] if gains is Array else int(gains.get(i, 0))
		var was: float = run["stats"][i]
		run["stats"][i] = clampf(was + n, 1.0, Rules.STAT_MAX)
		out[i] = roundi(run["stats"][i] - was)
	return out


func _add_energy(n: int) -> int:
	var was := int(run["energy"])
	run["energy"] = clampi(was + n, 0, 100)
	return int(run["energy"]) - was


func _add_mood(n: int) -> int:
	var was := int(run["mood"])
	run["mood"] = clampi(was + n, -2, 2)
	return int(run["mood"]) - was


func _learn(t: String) -> String:
	if t == "" or t in run["traits"]:
		return ""
	run["traits"].append(t)
	return t


static func _result(text: String) -> Dictionary:
	return {"text": text, "stats": [0, 0, 0, 0, 0], "energy": 0, "mood": 0, "trait": "", "good": true}


## 訓練第 i 種。
func train(i: int) -> Dictionary:
	var d: Dictionary = drills()[i]
	var out := _result("")
	if rng.randf() < float(d["fail"]):
		out["text"] = "太累了，%s到一半扭到腳。該休息了。" % d["name"]
		out["good"] = false
		var hurt := [0, 0, 0, 0, 0]
		hurt[i] = -3
		out["stats"] = _add_stats(hurt)
		out["energy"] = _add_energy(-10)
		out["mood"] = _add_mood(-1)
	else:
		out["text"] = "%s，結束的時候衣服可以擰出水。" % d["name"]
		out["stats"] = _add_stats(d["gains"])
		out["energy"] = _add_energy(-int(d["energy"]))
		run["uses"][i] = int(run["uses"][i]) + 1
		for id: String in d["mentors"]:
			var n := int(run["friends"].get(id, 0)) + 1
			run["friends"][id] = n
			var c := Rules.card(id)
			if n == FRIEND_AT:
				out["text"] += "%s跟你變熟了！" % c["name"]
			elif n >= TEACH_AT and out["trait"] == "" and _fits_trait(c.get("trait", "")):
				out["trait"] = _learn(c["trait"])
				if out["trait"] != "":
					out["text"] += "%s把壓箱寶教給你了！" % c["name"]
	_after_action()
	return out


## 二刀流不能教；二刀流學長的其他能力只教對應的那一邊。
static func _fits_trait(t: String) -> bool:
	return t != "" and t != "two_way"


func rest() -> Dictionary:
	var out := _result("睡到中午，連鬧鐘都放棄叫你。")
	out["energy"] = _add_energy(REST_ENERGY + int(origin(run["origin"])["rest"]))
	_after_action()
	return out


func hang_out() -> Dictionary:
	var out := _result("去海邊吹風、吃冰、看夕陽，棒球的事明天再說。")
	out["energy"] = _add_energy(PLAY_ENERGY)
	out["mood"] = _add_mood(1 if rng.randf() < 0.65 else 2)
	_after_action()
	return out


func _after_action() -> void:
	var pool := Data.EVENTS.filter(func(e: Dictionary) -> bool: return not e["id"] in run["seen"] and e.get("only", run["key"]) == run["key"])
	if not pool.is_empty() and rng.randf() < EVENT_CHANCE:
		run["event"] = pool[rng.randi() % pool.size()]["id"]
		run["seen"].append(run["event"])
		run["phase"] = "event"
	else:
		_end_week()


func _end_week() -> void:
	run["event"] = ""
	if int(run["week"]) % CHAPTER_WEEKS == 0:
		run["phase"] = "exam"
		run["exam"] = {"round": 0, "wins": 0, "used": []}
	else:
		_next_week()


func _next_week() -> void:
	run["week"] = int(run["week"]) + 1
	run["phase"] = "week"
	_place_mentors()


# ---------------------------------------------------------------- 事件

func event() -> Dictionary:
	for e: Dictionary in Data.EVENTS:
		if e["id"] == run["event"]:
			return e
	return {}


func choose(i: int) -> Dictionary:
	var o: Dictionary = event()["options"][i]
	var ok := rng.randf() < float(o.get("chance", 1.0))
	var r: Dictionary = o["win"] if ok else o["lose"]
	var out := _result(r["text"])
	out["good"] = ok
	out["stats"] = _add_stats(r.get("stats", {}))
	out["energy"] = _add_energy(int(r.get("energy", 0)))
	out["mood"] = _add_mood(int(r.get("mood", 0)))
	out["trait"] = _learn(r.get("trait", {}).get(run["key"], ""))
	_end_week()
	return out


# ---------------------------------------------------------------- 考驗

## 這一輪的三種打法：{"name", "stat", "chance"}。同一招用第二次會被看穿。
func plays() -> Array:
	var need := float(Data.CHAPTERS[chapter()]["need"])
	return range(3).map(func(i: int) -> Dictionary:
		var p: Dictionary = Data.PLAYS[run["key"]][i]
		var repeat: int = run["exam"]["used"].count(i)
		var chance := 0.55 + (float(run["stats"][p["stat"]]) - need) / 45.0 + int(run["mood"]) * 0.04 - repeat * 0.18
		return {"name": p["name"], "stat": p["stat"], "chance": clampf(chance, 0.05, 0.95), "repeat": repeat})


## 打一個關鍵打席。打完三個就結算：回傳的 "over" 是 true，"passed" 是有沒有過關。
func play(i: int) -> Dictionary:
	var p: Dictionary = Data.PLAYS[run["key"]][i]
	var ok := rng.randf() < float(plays()[i]["chance"])
	var e: Dictionary = run["exam"]
	e["used"].append(i)
	e["round"] = int(e["round"]) + 1
	e["wins"] = int(e["wins"]) + int(ok)
	var out := _result(p["win"] if ok else p["lose"])
	out["good"] = ok
	out["over"] = int(e["round"]) >= ROUNDS
	if out["over"]:
		out["passed"] = int(e["wins"]) >= PASS
		run["passed"].append(int(e["wins"]))
		var up := 3 if int(e["wins"]) == ROUNDS else (2 if out["passed"] else 0)
		out["stats"] = _add_stats([up, up, up, up, up])
		out["mood"] = _add_mood(1 if out["passed"] else -1)
		out["energy"] = _add_energy(40)
		if run["key"] == "pit" and out["passed"]:
			var fresh := NEW_PITCHES.filter(func(k: String) -> bool: return not k in run["pitches"])
			if run["pitches"].size() < 5:
				out["pitch"] = fresh[rng.randi() % fresh.size()]
				run["pitches"].append(out["pitch"])
		if int(run["week"]) >= WEEKS:
			run["phase"] = "done"
		else:
			_next_week()
	return out


# ---------------------------------------------------------------- 畢業

## 現在的能力做成卡片會是什麼樣子。trait_id：從學到的特殊能力挑一個，空字串 = 沒有。
func card(id: String, trait_id := "") -> Dictionary:
	var stats: Array = run["stats"].map(func(v: float) -> int: return clampi(roundi(v), 1, 99))
	var stars := 0
	for w: int in run["passed"]:
		stars += int(w >= PASS)
	var c := {"id": id, "name": run["name"], "no": int(run["no"]), "league": "TW", "discount": DISCOUNT, run["key"]: stats,
		"note": "%s，%s" % [origin(run["origin"])["tag"], ["一路跌跌撞撞，還是站上了球場", "靠著不認輸走到今天", "差一點就是傳奇", "三場考驗全部過關的草根傳奇"][stars]]}
	if run.get("gender") in ["M", "F"]:        # 舊的存檔沒有
		c["gender"] = run["gender"]
	if run["key"] == "bat":
		c["side"] = int(run["side"])
		c["pos"] = [run["pos"]]
		if stats[3] >= 60:
			c["pos"].append(EXTRA_POS[run["pos"]])
	else:
		c["hand"] = int(run["side"])
		c["role"] = "先發" if stats[3] >= 45 else "後援"
		c["pitches"] = run["pitches"].duplicate()
	if trait_id != "":
		c["trait"] = trait_id
	return c


func finish() -> void:
	run = {}


# ---------------------------------------------------------------- 存檔

func save(path := SAVE_PATH) -> void:
	var f := ConfigFile.new()
	f.set_value("legend", "run", run)
	f.save(path)


func load_from(path := SAVE_PATH) -> void:
	run = {}
	var f := ConfigFile.new()
	if f.load(path) != OK:
		return
	var r: Variant = f.get_value("legend", "run", {})
	if r is Dictionary and r.get("key") in ["bat", "pit"] and r.get("stats") is Array and r["stats"].size() == 5 \
		and r.has_all(["week", "phase", "energy", "mood", "uses", "mentors", "friends", "traits", "seen", "event", "exam", "passed", "pitches", "where", "name", "no", "origin", "side"]) \
		and r["mentors"].all(func(id: Variant) -> bool: return Rules.card(str(id)).has(r["key"])):
		run = r
