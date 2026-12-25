extends RefCounted
## 球員養成：修煉點（上場與修煉小遊戲都給）、潛力上限、調子、覺醒的第二能力、羈絆的深度。純邏輯，不碰場景。
## Roster 持有一份，跟陣容存在同一個檔案；能力加值由 Roster 的 trained() 和 hitters()/pitchers() 套用。

const Rules := preload("res://scripts/cards/card_rules.gd")
const Bonds := preload("res://scripts/cards/bond_data.gd")

## 每一項能力靠修煉最多能加幾點。平民球員的潛力比較大，覺醒之後再提高。
const POTENTIAL := {"N": 10, "R": 8, "SR": 6, "SSR": 4}
const AWAKE_POTENTIAL := 3
## 第 n 次 +1 要 STEP_FIRST + STEP_MORE × (n - 1) 點。
const STEP_FIRST := 40
const STEP_MORE := 10
## 修煉小遊戲滿分一次給幾點。
const DRILL_POINTS := 30

## 上場就會成長：每一筆紀錄給哪一項多少點。{紀錄: [[能力索引, 點數], …]}
const BAT_EVENTS := {"game": [[3, 8], [4, 6]], "pa": [[1, 3]], "hits": [[1, 12]], "xbh": [[0, 12]], "hr": [[0, 20]], "bb": [[1, 6]], "sb": [[2, 24]]}
const PIT_EVENTS := {"game": [[1, 10]], "pa": [[3, 3], [4, 2]], "k": [[0, 8], [2, 8]]}
const WIN_BONUS := 1.5

## 調子：-2（絕不調）到 2（絕好調），能力全部加減這麼多。好的比壞的多，換人是加分而不是懲罰。
const MOODS := ["絕不調", "不調", "普通", "好調", "絕好調"]
const MOOD_BONUS := [-4, -2, 0, 3, 6]
const MOOD_COLORS := [Color("a78bfa"), Color("60a5fa"), Color("94a3b8"), Color("fb923c"), Color("f472b6")]
const TREAT_COST := 30

## 覺醒：修煉加到的點數達到潛力總和的這個比例，花球探幣從三個能力裡挑一個當第二能力。
const AWAKE_SHARE := 0.4
const AWAKE_COST := 300
const AWAKE_BAT := ["clutch", "first", "grit", "comeback", "loaded", "opener", "finale", "patient"]
const AWAKE_PIT := ["whiff", "calm", "warmup", "burst", "closer", "ambush", "wall", "guard"]

## 羈絆等級：一起出賽幾場、相關能力加多少。
const BOND_GAMES := [0, 5, 15]
const BOND_BONUS := [3, 5, 7]

## 個人生涯紀錄：累積哪些數字，以及里程碑。達成時那一項能力多拿 MILESTONE_POINTS 點，稱號會顯示在養成頁。
const CAREER := {"bat": ["game", "ab", "hits", "xbh", "hr", "sb"], "pit": ["game", "pa", "k"]}
const MILESTONE_POINTS := 60
const MILESTONES := {
	"bat": [{"key": "hits", "stat": 1, "text": "安打", "unit": "支", "steps": [[10, "會打球了"], [40, "安打工廠"], [120, "安打之神"]]},
		{"key": "hr", "stat": 0, "text": "全壘打", "unit": "支", "steps": [[3, "開張大吉"], [15, "看台拆除隊"], [50, "人間大砲"]]},
		{"key": "sb", "stat": 2, "text": "盜壘", "unit": "次", "steps": [[3, "手腳很快"], [12, "壘包小偷"], [40, "一陣風"]]},
		{"key": "game", "stat": 3, "text": "出賽", "unit": "場", "steps": [[10, "熟面孔"], [40, "鐵人"], [120, "球隊活招牌"]]}],
	"pit": [{"key": "k", "stat": 2, "text": "三振", "unit": "次", "steps": [[10, "三振入門"], [50, "三振製造機"], [150, "奪三振之王"]]},
		{"key": "pa", "stat": 3, "text": "面對打者", "unit": "次", "steps": [[50, "耐投"], [200, "吃局數怪獸"], [600, "永動機"]]},
		{"key": "game", "stat": 1, "text": "出賽", "unit": "場", "steps": [[10, "熟面孔"], [40, "投手丘房東"], [120, "球隊活招牌"]]}],
}

var career := {}        # id → {"bat": {紀錄 → 累積}, "pit": …}
var points := {}        # id → {"bat": 五項累積修煉點, "pit": 五項}
var moods := {}         # id → -2..2（0 不記）
var awake := {}         # id → 第二能力（TRAITS 的 key）
var bonds := {}         # 羈絆 id → 一起出賽幾場
var point_mults := {"bat": [1.0, 1.0, 1.0, 1.0, 1.0], "pit": [1.0, 1.0, 1.0, 1.0, 1.0]}     # 教練團：上場修煉點的倍率
var comfort := 0.0      # 教練團：調子下滑時被攔下來的機率
var pacts: Array = []   # 結拜 [{"a", "b", "style"（Bonds.PACTS）, "name"（Bonds.PACT_NAMES 的索引）}]
var bond_step := 1      # 教練團：一起出賽一場，羈絆算幾場
var loyal := {}         # id → true：交情到死忠，調子不會低於普通（由 clubhouse.gd 設定，不另外存）


# ---------------------------------------------------------------- 修煉點

func potential(id: String) -> int:
	return int(POTENTIAL[Rules.rarity_of(Rules.card(id))]) + (AWAKE_POTENTIAL if awake.has(id) else 0)


static func step_cost(n: int) -> int:
	return STEP_FIRST + STEP_MORE * n


## 累積 total 點、上限 cap 時的狀態：{"up"（加了幾點能力）, "have", "need", "max"}。
static func progress(total: int, cap: int) -> Dictionary:
	var up := 0
	while up < cap and total >= step_cost(up):
		total -= step_cost(up)
		up += 1
	if up >= cap:
		return {"up": cap, "have": 0, "need": 0, "max": true}
	return {"up": up, "have": total, "need": step_cost(up), "max": false}


## 加到 cap 為止總共要幾點。
static func full_cost(cap: int) -> int:
	return cap * STEP_FIRST + STEP_MORE * cap * (cap - 1) / 2


func _points(id: String, key: String) -> Array:
	return points.get(id, {}).get(key, [0, 0, 0, 0, 0])


func stat(id: String, key: String, i: int) -> Dictionary:
	return progress(_points(id, key)[i], potential(id))


## 五項靠修煉加了多少。
func ups(id: String, key: String) -> Array:
	return range(5).map(func(i: int) -> int: return stat(id, key, i)["up"])


## 給一項能力修煉點。回傳 {"gained"（真的加了幾點）, "ups"（能力升了幾點）, "have", "need", "max"}。
func practice(id: String, key: String, i: int, n: int) -> Dictionary:
	var c := Rules.card(id)
	if not c.has(key) or i < 0 or i > 4:
		return {"gained": 0, "ups": 0, "have": 0, "need": 0, "max": true}
	var before := stat(id, key, i)
	var list: Array = _points(id, key).duplicate()
	var was := int(list[i])
	list[i] = clampi(was + maxi(0, n), 0, maxi(was, full_cost(potential(id))))
	if not points.has(id):
		points[id] = {}
	points[id][key] = list
	var now := stat(id, key, i)
	return {"gained": int(list[i]) - was, "ups": int(now["up"]) - int(before["up"]), "have": now["have"], "need": now["need"], "max": now["max"]}


# ---------------------------------------------------------------- 覺醒

static func _keys(c: Dictionary) -> Array:
	return ["bat", "pit"].filter(func(k: String) -> bool: return c.has(k))


## 覺醒的進度：{"have", "need"}，單位是修煉加到的能力點數。
func awake_progress(id: String) -> Dictionary:
	var have := 0
	var c := Rules.card(id)
	for k: String in _keys(c):
		for up: int in ups(id, k):
			have += up
	return {"have": have, "need": ceili(5 * int(POTENTIAL[Rules.rarity_of(c)]) * AWAKE_SHARE)}


func can_awake(id: String) -> bool:
	var p := awake_progress(id)
	return not awake.has(id) and p["have"] >= p["need"]


## 這位球員覺醒時可以挑的三個能力。每個人固定，重開畫面不會變。
func awake_choices(id: String) -> Array:
	var c := Rules.card(id)
	var pool: Array = []
	for k: String in _keys(c):
		pool.append_array(AWAKE_BAT if k == "bat" else AWAKE_PIT)
	pool = pool.filter(func(t: String) -> bool: return t != c.get("trait", ""))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("awake" + id)
	var out := []
	for _i in 3:
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


func awaken(id: String, trait_id: String) -> bool:
	if not can_awake(id) or not trait_id in awake_choices(id):
		return false
	awake[id] = trait_id
	return true


## 這位球員的所有特殊能力：天生的，加上覺醒的。
func traits(id: String) -> Array:
	var out := []
	if Rules.card(id).has("trait"):
		out.append(Rules.card(id)["trait"])
	if awake.has(id):
		out.append(awake[id])
	return out


# ---------------------------------------------------------------- 調子

func mood(id: String) -> int:
	return clampi(int(moods.get(id, 0)), -2, 2)


func set_mood(id: String, v: int) -> void:
	v = clampi(v, 0 if loyal.has(id) else -2, 2)
	if v == 0:
		moods.erase(id)
	else:
		moods[id] = v


func mood_bonus(id: String) -> int:
	return MOOD_BONUS[mood(id) + 2]


## 請吃雞排：調子升一級，已經絕好調回傳 false。付錢由呼叫的人處理。
func treat(id: String) -> bool:
	if mood(id) >= 2:
		return false
	set_mood(id, mood(id) + 1)
	return true


## 一場比賽後的調子。表現好的容易上升；上場沒表現的可能下滑；沒上場的慢慢休息回來。
func _roll_mood(id: String, played: bool, good: bool, rng: RandomNumberGenerator) -> void:
	var m := mood(id)
	_shift_mood(id, m, played, good, rng)
	if mood(id) < m and comfort > 0.0 and rng.randf() < comfort:
		set_mood(id, m)


func _shift_mood(id: String, m: int, played: bool, good: bool, rng: RandomNumberGenerator) -> void:
	var r := rng.randf()
	if not played:
		if m < 1 and r < 0.6:
			set_mood(id, m + 1)
		elif m == 2 and r < 0.4:
			set_mood(id, 1)
	elif good:
		if r < 0.55:
			set_mood(id, m + 1)
		elif r > 0.92:
			set_mood(id, m - 1)
	elif r < 0.35:
		set_mood(id, m - 1)
	elif r > 0.85:
		set_mood(id, m + 1)


# ---------------------------------------------------------------- 羈絆

static func bond_level_of(games: int) -> int:
	var lv := 0
	for g: int in BOND_GAMES:
		lv += int(games >= g)
	return lv


## 目前陣容（slot → id）的所有羈絆：{"bond", "have"（在陣容裡的成員）, "need", "on", "level", "games", "next"（下一級要幾場，0 = 滿級）, "bonus"}。
func bond_list(slots: Dictionary) -> Array:
	var used := slots.values()
	return (pacts.map(pact_bond) + Bonds.LIST).map(func(b: Dictionary) -> Dictionary:
		var have: Array = b["members"].filter(func(id: String) -> bool: return id in used)
		var need := int(b.get("need", b["members"].size()))
		var games := int(bonds.get(b["id"], 0))
		var lv := bond_level_of(games)
		return {"bond": b, "have": have, "need": need, "on": have.size() >= need, "level": lv, "games": games,
			"next": BOND_GAMES[lv] if lv < BOND_GAMES.size() else 0, "bonus": BOND_BONUS[lv - 1]})


## 結拜最多幾組；每位球員只能有一位結拜的對象。
const MAX_PACTS := 3


static func pact_id(p: Dictionary) -> String:
	return "pact_%s_%s" % [p["a"], p["b"]]


## 結拜寫成跟 bond_data.gd 一樣的格式，之後就當成一般的羈絆。
static func pact_bond(p: Dictionary) -> Dictionary:
	var style: Dictionary = Bonds.PACTS[p["style"]]
	var called: Array = Bonds.PACT_NAMES[p["name"]]
	return {"id": pact_id(p), "name": called[0], "story": called[1], "members": [p["a"], p["b"]], "bat": style["bat"], "pit": style["pit"], "pact": true}


## 這位球員的結拜，沒有就是空的。
func pact_of(id: String) -> Dictionary:
	for p: Dictionary in pacts:
		if id in [p["a"], p["b"]]:
			return p
	return {}


## 結拜。交情夠不夠由 Roster 檢查。回傳新的羈絆，不行就是空的。
func swear(a: String, b: String, style: String, rng: RandomNumberGenerator) -> Dictionary:
	if a == b or pacts.size() >= MAX_PACTS or not pact_of(a).is_empty() or not pact_of(b).is_empty() or not Bonds.PACTS.has(style):
		return {}
	var free := range(Bonds.PACT_NAMES.size()).filter(func(i: int) -> bool: return pacts.all(func(p: Dictionary) -> bool: return p["name"] != i))
	pacts.append({"a": a, "b": b, "style": style, "name": free[rng.randi() % free.size()]})
	return pact_bond(pacts[-1])


## 解散有這位球員的結拜，一起累積的場數也沒了。
func part(id: String) -> void:
	var p := pact_of(id)
	if not p.is_empty():
		bonds.erase(pact_id(p))
		pacts.erase(p)


## 每位球員從羈絆拿到的加值：id → {"bat": 五項, "pit": 五項}。同一項有好幾個羈絆時只算最高的。
func bond_bonus(slots: Dictionary) -> Dictionary:
	var out := {}
	for s: Dictionary in bond_list(slots):
		if not s["on"]:
			continue
		for id: String in s["have"]:
			if not out.has(id):
				out[id] = {"bat": [0, 0, 0, 0, 0], "pit": [0, 0, 0, 0, 0]}
			for k: String in ["bat", "pit"]:
				for i in 5:
					out[id][k][i] = maxi(out[id][k][i], int(s["bond"][k][i]) * int(s["bonus"]))
	return out


# ---------------------------------------------------------------- 生涯紀錄

func career_of(id: String, key: String) -> Dictionary:
	return career.get(id, {}).get(key, {})


## 目前拿到的稱號（每一種只列最高的）。
func titles(id: String) -> Array:
	var out := []
	for k: String in ["bat", "pit"]:
		for m: Dictionary in MILESTONES[k]:
			var best := ""
			for s: Array in m["steps"]:
				if int(career_of(id, k).get(m["key"], 0)) >= int(s[0]):
					best = s[1]
			if best != "":
				out.append(best)
	return out


## 記一場的成績，達成里程碑就給修煉點。回傳這場達成的：{"id", "name", "text", "stat", "key"}。
func _record(id: String, key: String, log: Dictionary) -> Array:
	var out := []
	var sum := career_of(id, key).duplicate()
	for m: Dictionary in MILESTONES[key]:
		var was := int(sum.get(m["key"], 0))
		for s: Array in m["steps"]:
			if was < int(s[0]) and was + int(log.get(m["key"], 0)) >= int(s[0]):
				out.append({"id": id, "name": s[1], "text": "生涯第 %d %s%s" % [s[0], m["unit"], m["text"]], "stat": m["stat"], "key": key})
	for k: String in CAREER[key]:
		if int(log.get(k, 0)) > 0:
			sum[k] = int(sum.get(k, 0)) + int(log[k])
	if not career.has(id):
		career[id] = {}
	career[id][key] = sum
	return out


# ---------------------------------------------------------------- 賽後

## 比賽結束：發修煉點、更新調子、加深羈絆。
## 贏球的修煉點是 WIN_BONUS 倍，再乘上 bonus（強敵等級）。bat／pit：id → 這場的紀錄（BAT_EVENTS／PIT_EVENTS 的 key → 次數），有上場的人才在裡面。bench：沒上場的收藏。
## full：完整的一場。false 只依紀錄給修煉點，沒有出賽獎勵，調子和羈絆也不變。
## 回傳報告：{"players": [{"id", "key", "ups": 五項升了幾點, "points": 五項給了幾點, "mood": [前, 後], "ready"（剛好可以覺醒）}], "bonds": [升級的羈絆 {"bond", "level"}], "milestones": [見 _record]}。
func after_match(bat: Dictionary, pit: Dictionary, bench: Array, slots: Dictionary, won: bool, rng: RandomNumberGenerator, full := true, bonus := 1.0) -> Dictionary:
	var out := {"players": [], "bonds": [], "milestones": []}
	var before := {}
	for id: String in bat.keys() + pit.keys() + bench:
		before[id] = {"mood": mood(id), "ready": can_awake(id)}
	var lines := []
	for side: Array in [["bat", bat, BAT_EVENTS], ["pit", pit, PIT_EVENTS]]:
		for id: String in side[1]:
			var line := {"id": id, "key": side[0], "ups": [0, 0, 0, 0, 0], "points": [0, 0, 0, 0, 0]}
			var log: Dictionary = side[1][id].duplicate()
			log["game"] = int(full)
			for e: String in log:
				for g: Array in side[2].get(e, []):
					var got := practice(id, side[0], g[0], roundi(int(g[1]) * int(log[e]) * (WIN_BONUS if won else 1.0) * bonus * float(point_mults[side[0]][g[0]])))
					line["ups"][g[0]] += got["ups"]
					line["points"][g[0]] += got["gained"]
			for m: Dictionary in _record(id, side[0], log):
				var got := practice(id, side[0], m["stat"], MILESTONE_POINTS)
				line["ups"][m["stat"]] += got["ups"]
				line["points"][m["stat"]] += got["gained"]
				out["milestones"].append(m)
			lines.append(line)
	for id: String in before if full else {}:
		var b: Dictionary = bat.get(id, {})
		var p: Dictionary = pit.get(id, {})
		var good := int(b.get("hits", 0)) >= 2 or int(b.get("hr", 0)) > 0 or int(p.get("k", 0)) >= 3 or (won and int(b.get("hits", 0)) + int(p.get("k", 0)) > 0)
		_roll_mood(id, bat.has(id) or pit.has(id), good, rng)
	for line: Dictionary in lines:
		var id: String = line["id"]
		line["mood"] = [before[id]["mood"], mood(id)]
		line["ready"] = can_awake(id) and not before[id]["ready"]
	out["players"] = lines
	for s: Dictionary in bond_list(slots):
		if s["on"] and full:
			bonds[s["bond"]["id"]] = int(s["games"]) + bond_step
			var now := bond_level_of(int(s["games"]) + bond_step)
			if now > int(s["level"]):
				out["bonds"].append({"bond": s["bond"], "level": now})
	return out


# ---------------------------------------------------------------- 存檔

func write(f: ConfigFile) -> void:
	for k: String in ["points", "moods", "awake", "bonds", "career", "pacts"]:
		f.set_value("growth", k, get(k))


## 只收認得的、格式正確的資料，其餘丟掉。
func read(f: ConfigFile) -> void:
	points = {}
	moods = {}
	awake = {}
	bonds = {}
	career = {}
	var saved := func(k: String) -> Dictionary:
		var v: Variant = f.get_value("growth", k, {})
		return v if v is Dictionary else {}
	var p: Dictionary = saved.call("points")
	for id: Variant in p:
		var c := Rules.card(str(id))
		if c.is_empty() or not p[id] is Dictionary:
			continue
		for k: String in _keys(c):
			var list: Variant = p[id].get(k)
			if list is Array and list.size() == 5 and list.all(func(v: Variant) -> bool: return v is int or v is float):
				if not points.has(str(id)):
					points[str(id)] = {}
				points[str(id)][k] = list.map(func(v: Variant) -> int: return maxi(0, int(v)))
	var m: Dictionary = saved.call("moods")
	for id: Variant in m:
		if not Rules.card(str(id)).is_empty() and (m[id] is int or m[id] is float):
			set_mood(str(id), int(m[id]))
	var a: Dictionary = saved.call("awake")
	for id: Variant in a:
		if not Rules.card(str(id)).is_empty() and Rules.Data.TRAITS.has(a[id]):
			awake[str(id)] = str(a[id])
	var r: Dictionary = saved.call("career")
	for id: Variant in r:
		var c := Rules.card(str(id))
		for k: String in _keys(c):
			if r[id] is Dictionary and r[id].get(k) is Dictionary:
				var sum := {}
				for e: String in CAREER[k]:
					if r[id][k].get(e) is int:
						sum[e] = maxi(0, r[id][k][e])
				if not career.has(str(id)):
					career[str(id)] = {}
				career[str(id)][k] = sum
	var b: Dictionary = saved.call("bonds")
	pacts = []
	var sworn: Variant = f.get_value("growth", "pacts", [])
	for q: Variant in sworn if sworn is Array else []:
		if q is Dictionary and q.get("a") is String and q.get("b") is String and q["a"] != q["b"] and q.get("name") is int \
				and Bonds.PACTS.has(q.get("style")) and q["name"] >= 0 and q["name"] < Bonds.PACT_NAMES.size() \
				and not Rules.card(q["a"]).is_empty() and not Rules.card(q["b"]).is_empty() \
				and pacts.size() < MAX_PACTS and pact_of(q["a"]).is_empty() and pact_of(q["b"]).is_empty():
			pacts.append({"a": q["a"], "b": q["b"], "style": q["style"], "name": q["name"]})
	for bond: Dictionary in pacts.map(pact_bond) + Bonds.LIST:
		if b.get(bond["id"]) is int:
			bonds[bond["id"]] = maxi(0, b[bond["id"]])
