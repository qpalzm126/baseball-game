extends RefCounted
## 玩家的球隊：收藏、陣容、打序，以及自動編隊與存檔。純邏輯，畫面在 scripts/game/team_screen.gd。

const Rules := preload("res://scripts/cards/card_rules.gd")
const Growth := preload("res://scripts/cards/growth.gd")
const Clubhouse := preload("res://scripts/cards/clubhouse.gd")
const Album := preload("res://scripts/cards/album.gd")
const Imports := preload("res://scripts/cards/imports.gd")
const Staff := preload("res://scripts/cards/staff.gd")
const Guide := preload("res://scripts/cards/guide.gd")

const SAVE_PATH := "user://team.cfg"
## 一開始就有的卡：全部 N 卡，加上這幾張。
const STARTER_EXTRA := ["chen_cf", "altuve", "lin_1b", "chiang", "matsuzaka"]
const OFFERS_WIN := 3
const OFFERS_OTHER := 2
## 比賽後出現的卡：各等級的相對機率。
const OFFER_WEIGHTS := {
	"win": {"SSR": 1.0, "SR": 3.0, "R": 5.0, "N": 1.0},
	"other": {"SSR": 0.0, "SR": 1.0, "R": 6.0, "N": 1.0},
	"first": {"SSR": 3.0, "SR": 3.0, "R": 0.05, "N": 0.05},
}

## 特訓：每升一級五項能力都 +2，cost 不變。花費是升到下一級要的球探幣。
const TRAIN_COSTS := [80, 140, 220, 320, 450]
const TRAIN_POINTS := 2

var owned := {}                 # id → true
var levels := {}                # id → 特訓等級（0 不記）
var custom: Array = []          # 自創球員卡，包含退休的
var growth := Growth.new()      # 修煉點、調子、覺醒、羈絆
var clubhouse := Clubhouse.new(growth)      # 休息室故事、交情、紀念品
var staff := Staff.new()        # 教練團
var played := 0                 # 打完幾場完整的比賽，決定開放哪些系統
var album_claimed: Array = []   # 圖鑑領過的獎勵
var all_open := false           # 自由模式：不管收藏，所有卡都能用
var slots := {}                 # BAT_SLOTS + PIT_SLOTS → 卡片 id（"" = 空）
var order: Array[String] = []   # 打序：九個 BAT_SLOTS


func _init() -> void:
	for c: Dictionary in Rules.Data.CARDS:
		if Rules.rarity_of(c) == "N" or c["id"] in STARTER_EXTRA:
			owned[c["id"]] = true
	clear()


func clear() -> void:
	for s: String in all_slots():
		slots[s] = ""
	order.assign(Rules.BAT_SLOTS)


static func all_slots() -> Array:
	return Rules.BAT_SLOTS + Rules.PIT_SLOTS


func usable(id: String) -> bool:
	if Rules.is_custom(id):
		return owned.has(id)
	return all_open or owned.has(id)


## 內建的卡收藏了幾張（不含自創球員）。
func collected() -> int:
	return owned.keys().filter(func(id: String) -> bool: return not Rules.is_custom(id)).size()


## 還在陣中的自創球員卡（草根傳奇），不含匯入的人物。
func my_cards() -> Array:
	return custom.filter(func(c: Dictionary) -> bool: return not c.get("retired", false) and not Imports.is_import(c))


## 新的自創球員卡要用的 id。
func next_custom_id() -> String:
	var n := custom.filter(func(c: Dictionary) -> bool: return not Imports.is_import(c)).size() + 1
	while custom.any(func(c: Dictionary) -> bool: return c["id"] == "my_%d" % n):     # 壞掉的卡讀檔時會被丟掉，號碼可能不連續
		n += 1
	return "my_%d" % n


func add_custom(c: Dictionary) -> void:
	custom.append(c)
	Rules.set_custom(custom)
	owned[c["id"]] = true


## 加入或更新一位匯入的人物。改了類型就不能守原本的位置，離開陣容。
func put_import(c: Dictionary) -> void:
	var at := custom.find_custom(func(o: Dictionary) -> bool: return o["id"] == c["id"])
	if at < 0:
		add_custom(c)
		return
	custom[at] = c
	Rules.set_custom(custom)
	for s: String in slots_of(c["id"]):
		if not Rules.fits(c, s):
			slots[s] = ""


## 自創球員退休：離開陣容，資料留著（球季紀錄還會查到他）。
func retire(id: String) -> void:
	for c: Dictionary in custom:
		if c["id"] == id:
			c["retired"] = true
	owned.erase(id)
	clubhouse.forget(id)
	growth.part(id)
	for s: String in slots_of(id):
		slots[s] = ""


func level(id: String) -> int:
	return clampi(int(levels.get(id, 0)), 0, TRAIN_COSTS.size())


## 特訓和修煉之後的能力（不含調子、羈絆這種會變動的加成）。key：bat 或 pit。
func trained(c: Dictionary, key: String) -> Array:
	var up := level(c["id"]) * TRAIN_POINTS
	var ups := growth.ups(c["id"], key)
	return range(5).map(func(i: int) -> float: return minf(float(c[key][i]) + up + int(ups[i]), Rules.STAT_MAX))


## 修煉一項能力：key 是 bat 或 pit，stat 是 BAT_STATS／PIT_STATS 的索引，points 是修煉點。
## 回傳 {"gained"（真的加了幾點）, "ups"（能力升了幾點）, "have", "need"（下一點的進度）, "max"（到潛力上限了）}。存檔由呼叫的人處理。
func practice(id: String, key: String, stat: int, points: int) -> Dictionary:
	return growth.practice(id, key, stat, points)


## 修煉小遊戲用：score 是 0–1 的表現，bonus 是倍率（每日首次、難度……）。回傳同 practice()，多一個 "points"（這次給了幾點）。
func drill(id: String, key: String, stat: int, score: float, bonus := 1.0) -> Dictionary:
	var points := roundi(Growth.DRILL_POINTS * clampf(score, 0.0, 1.0) * maxf(0.0, bonus))
	var out := practice(id, key, stat, points)
	out["points"] = points
	return out


## 升一級，已經滿級回傳 false。付錢由呼叫的人處理。
func train(id: String) -> bool:
	if level(id) >= TRAIN_COSTS.size():
		return false
	levels[id] = level(id) + 1
	return true


## 教練團有變動時，把效果分給成長和休息室。比賽能力、獎金、挑卡是用到的時候才問 staff。
func apply_staff() -> void:
	growth.point_mults = {"bat": staff.point_mults("bat"), "pit": staff.point_mults("pit")}
	growth.comfort = staff.total_chance("comfort")
	growth.bond_step = maxi(1, staff.total("bond"))
	clubhouse.extra_invites = staff.total("invites")


## 請吃雞排的價錢。
func treat_cost() -> int:
	return staff.total("treat") if staff.total("treat") > 0 else Growth.TREAT_COST


func locked_ids() -> Array:
	return Rules.Data.CARDS.map(func(c: Dictionary) -> String: return c["id"]).filter(func(id: String) -> bool: return not owned.has(id))


func cost() -> int:
	return _cost_of(slots)


static func _cost_of(p_slots: Dictionary) -> int:
	var seen := {}
	var sum := 0
	for s in p_slots:
		var id: String = p_slots[s]
		if id != "" and not seen.has(id):
			seen[id] = true
			sum += Rules.cost_of(Rules.card(id))
	return sum


## 不能出賽的原因，可以出賽就回傳空字串。
func problem() -> String:
	var empty := 0
	for s in slots:
		if slots[s] == "":
			empty += 1
		elif not usable(slots[s]):
			return "%s還沒收藏到" % Rules.card(slots[s])["name"]
	if empty > 0:
		return "還有 %d 個位置沒有人" % empty
	if cost() > Rules.COST_CAP:
		return "cost 超過上限 %d" % (cost() - Rules.COST_CAP)
	return ""


## 陣容裡的球員（二刀流只算一次）。
func members() -> Array:
	var out := []
	for id: String in slots.values():
		if id != "" and not id in out:
			out.append(id)
	return out


func slots_of(id: String) -> Array:
	return slots.keys().filter(func(s: String) -> bool: return slots[s] == id)


## 二刀流可以同時在先發投手和指定打擊，其他組合都不行。
static func _can_share(c: Dictionary, a: String, b: String) -> bool:
	return Rules.is_batter(c) and Rules.is_pitcher(c) and a in ["SP", "DH"] and b in ["SP", "DH"]


## 把卡放進 slot。本來在別的位置就搬過來，原本在 slot 的人能守就換過去。放不進去回傳 false。
func place(slot: String, id: String) -> bool:
	var c := Rules.card(id)
	if c.is_empty() or not usable(id) or not Rules.fits(c, slot):
		return false
	if slots[slot] == id:
		return true
	var old: String = slots[slot]
	for s: String in slots_of(id):
		if _can_share(c, s, slot):
			continue
		slots[s] = ""
		if old != "" and Rules.fits(Rules.card(old), s) and slots_of(old) == [slot]:
			slots[s] = old
	slots[slot] = id
	return true


func remove(slot: String) -> void:
	slots[slot] = ""


## 打序第 i 棒往前（-1）或往後（1）移。
func move_in_order(i: int, dir: int) -> void:
	var j := i + dir
	if j < 0 or j >= order.size():
		return
	var tmp := order[i]
	order[i] = order[j]
	order[j] = tmp


# ---------------------------------------------------------------- 下一步

## 每種提示屬於哪個系統，還沒開放就不提。
const TIP_SYSTEM := {"story": "clubhouse", "invite": "clubhouse", "awaken": "growth", "treat": "growth", "album": "album", "pact": "bond"}
## 交情幾級可以結拜（clubhouse.gd 的 LEVELS）。
const PACT_TRUST := 2


## 可以結拜的球員：交情夠、還沒跟別人結拜。
func pact_ready() -> Array:
	return owned.keys().filter(func(id: String) -> bool: return clubhouse.level(id) >= PACT_TRUST and growth.pact_of(id).is_empty())


func can_swear() -> bool:
	return growth.pacts.size() < Growth.MAX_PACTS and pact_ready().size() >= 2


## 讓兩位球員結拜，回傳新的羈絆，不行就是空的。
func swear(a: String, b: String, style: String, rng: RandomNumberGenerator) -> Dictionary:
	return growth.swear(a, b, style, rng) if a in pact_ready() and b in pact_ready() else {}


## 這個系統開放了沒（Guide.STEPS 的 key）。
func unlocked(key: String) -> bool:
	return Guide.unlocked(key, played)


## 打完一場完整的比賽：休息室開放後才有故事和邀約，剛開放的那一場一定有一則。回傳剛開放的系統（Guide.STEPS 的一項，可能是空的）。
func finish_match(won: bool, rng: RandomNumberGenerator) -> Dictionary:
	played += 1
	var step := Guide.opened_at(played)
	if unlocked("clubhouse"):
		if step.get("key", "") == "clubhouse":
			clubhouse.quiet = Clubhouse.QUIET_MAX
		clubhouse.after_match(members(), won, rng)
	return step


## 現在值得做的事，最重要的排前面：[{"kind"（story、awaken、album、pact、invite、treat）, "id"（球員，可能是空的）, "text"}]。coins：手上的球探幣，付不起的不列。
func tips(coins: int) -> Array:
	return _all_tips(coins).filter(func(t: Dictionary) -> bool: return unlocked(TIP_SYSTEM[t["kind"]]))


func _all_tips(coins: int) -> Array:
	var out := []
	if not clubhouse.story.is_empty():
		out.append({"kind": "story", "id": clubhouse.story["a"], "text": "%s在休息室等你" % Rules.card(clubhouse.story["a"])["name"]})
	if coins >= Growth.AWAKE_COST:
		for id: String in members():
			if growth.can_awake(id):
				out.append({"kind": "awaken", "id": id, "text": "%s可以覺醒，學會新的特殊能力" % Rules.card(id)["name"]})
	if not Album.claimable(self).is_empty():
		out.append({"kind": "album", "id": "", "text": "圖鑑有 %d 份獎金可以領" % Album.claimable(self).size()})
	if can_swear():
		out.append({"kind": "pact", "id": "", "text": "有兩位麻吉可以結拜"})
	if clubhouse.invites > 0 and clubhouse.story.is_empty():
		out.append({"kind": "invite", "id": "", "text": "可以約 %d 位球員出去聊聊" % clubhouse.invites})
	if coins >= treat_cost():
		for id: String in members():
			if growth.mood(id) <= -2:
				out.append({"kind": "treat", "id": id, "text": "%s絕不調，請他吃塊雞排吧" % Rules.card(id)["name"]})
	return out


# ---------------------------------------------------------------- 自動編隊

## 這張卡放在這個位置的價值。
static func _value(id: String, slot: String) -> float:
	var c := Rules.card(id)
	if slot in Rules.PIT_SLOTS:
		if slot == "SP":
			return Rules.pit_overall(c) * 1.6 - (40.0 if c["role"] == "後援" else 0.0)
		return Rules.pit_overall(c) * 0.55 + (8.0 if c["role"] == "後援" else 0.0)
	var v := Rules.bat_overall(c)
	if slot == "DH":
		return v - float(c["bat"][3]) * 0.14 + 7.0    # 指定打擊不守備，只看打擊
	if not slot in c["pos"]:
		v -= Rules.OUT_OF_POSITION * 0.6
	return v


## 特訓、修煉和調子在這個位置多值多少。
func _growth_value(id: String, slot: String) -> float:
	var ups := growth.ups(id, "pit" if slot in Rules.PIT_SLOTS else "bat")
	var sum := 0.0
	for u: int in ups:
		sum += u
	return (level(id) * TRAIN_POINTS + sum / 5.0 + growth.mood_bonus(id)) * (0.55 if slot.begins_with("RP") else 1.0)


## 在 cost 上限內組出整體最強的陣容。把「每 1 點 cost 值多少」當成價格 λ：λ 固定時逐步替換到不能再好，
## 再用二分法找出剛好不超過上限的 λ，最後把剩下的 cost 用掉。
func auto_build() -> void:
	var ids: Array = Rules.all_cards().map(func(c: Dictionary) -> String: return c["id"]).filter(usable)
	var costs := {}
	var values := {}                # id → {slot → 價值}，只列放得進去的位置
	for id: String in ids:
		var c := Rules.card(id)
		costs[id] = Rules.cost_of(c)
		values[id] = {}
		for s: String in all_slots():
			if Rules.fits(c, s):
				values[id][s] = _value(id, s) + _growth_value(id, s)
	ids.sort_custom(func(a: String, b: String) -> bool: return costs[a] < costs[b])
	var cheapest := {}
	for s: String in all_slots():
		cheapest[s] = ""
	for primary: bool in [true, false]:      # 先找本職，再找誰都可以
		for s: String in ["C", "SS", "CF", "2B", "3B", "RF", "LF", "1B", "SP", "RP1", "RP2", "RP3", "DH"]:
			for id: String in ids:
				if cheapest[s] == "" and not id in cheapest.values() and values[id].has(s) \
						and (not primary or s in Rules.PIT_SLOTS or s in Rules.card(id)["pos"]):
					cheapest[s] = id
	var best := cheapest
	var low := 0.0
	var high := 12.0
	for _i in 9:
		var price := (low + high) * 0.5
		var team := _climb(cheapest, ids, values, costs, price, 999)
		if _cost_of(team) <= Rules.COST_CAP:
			high = price
			best = team
		else:
			low = price
	slots = _climb(best, ids, values, costs, 0.0, Rules.COST_CAP)
	auto_order()


## 反覆做「價值 − price × cost」進步最多的一次替換（含兩人對調），直到沒有進步。cost 不超過 cap。
static func _climb(start: Dictionary, ids: Array, values: Dictionary, costs: Dictionary, price: float, cap: int) -> Dictionary:
	var team := start.duplicate()
	while true:
		var total := _cost_of(team)
		var best := {}
		var top := 0.001
		for s: String in team:
			var old: String = team[s]
			var old_shared: bool = team.values().count(old) > 1
			for id: String in ids:
				if id == old or not values[id].has(s):
					continue
				var from := ""          # 這張卡現在在哪（二刀流另一邊的位置不算）
				var shared := false
				for t: String in team:
					if team[t] == id:
						if _can_share(Rules.card(id), t, s):
							shared = true
						else:
							from = t
				var gain: float = values[id][s] - values[old][s]
				var extra := 0
				if from != "":
					if shared or old_shared or not values[old].has(from):
						continue
					gain += values[old][from] - values[id][from]
				else:
					extra = (0 if shared else int(costs[id])) - (0 if old_shared else int(costs[old]))
				if total + extra <= cap and gain - price * extra > top:
					top = gain - price * extra
					best = {s: id}
					if from != "":
						best[from] = old
		if best.is_empty():
			return team
		team.merge(best, true)
	return team


## 照能力排打序：快腿又會打的開路，最會打的放三四棒。
func auto_order() -> void:
	var left: Array = Rules.BAT_SLOTS.duplicate()
	var stat := func(s: String, w: Array) -> float:
		var c := Rules.card(slots[s])
		return -1.0 if c.is_empty() else Rules._weighted(c["bat"], w)
	var picks := {}
	for step: Array in [[3, [0.6, 0.4, 0.0, 0, 0]], [2, [0.5, 0.5, 0.05, 0, 0]], [0, [0.0, 0.55, 0.45, 0, 0]], [1, [0.15, 0.6, 0.25, 0, 0]],
			[4, [0.7, 0.3, 0, 0, 0]], [5, [0.5, 0.5, 0, 0, 0]], [6, [0.45, 0.55, 0, 0, 0]], [7, [0.4, 0.6, 0, 0, 0]], [8, [0.0, 0.5, 0.5, 0, 0]]]:
		var best: String = left[0]
		for s: String in left:
			if stat.call(s, step[1]) > stat.call(best, step[1]):
				best = s
		picks[step[0]] = best
		left.erase(best)
	order.clear()
	for i in 9:
		order.append(picks[i])


# ---------------------------------------------------------------- 比賽用的資料

## 依打序的九位打者：{"card", "slot", "stats", "traits"}（stats 已含球隊加成、羈絆與調子）。
func hitters() -> Array:
	return _lineup(order, "bat")


## 先發加三位後援，格式同 hitters()。
func pitchers() -> Array:
	return _lineup(Rules.PIT_SLOTS, "pit")


func _lineup(where: Array, key: String) -> Array:
	var team: Array = Rules.combo_bonus(slots)[key]
	var bonds := growth.bond_bonus(slots)
	var coached := staff.bonus(key)
	return where.map(func(s: String) -> Dictionary:
		var c := Rules.card(slots[s])
		var mood := growth.mood_bonus(slots[s])
		var bond: Array = bonds.get(slots[s], {}).get(key, [0, 0, 0, 0, 0])
		var bonus := range(5).map(func(i: int) -> int: return int(team[i]) + mood + int(bond[i]) + int(coached[i]))
		return {"card": c, "slot": s, "stats": Rules.stats_with(trained(c, key), bonus, s, c), "traits": growth.traits(slots[s])})


# ---------------------------------------------------------------- 收藏獎勵

## 贏球時有幾張卡可以挑。
func offers_win() -> int:
	return OFFERS_WIN + staff.total("offers")


## 比賽後可以挑的卡（都是還沒有的）。kind：OFFER_WEIGHTS 的 key。
func offers(kind: String, rng: RandomNumberGenerator) -> Array:
	var pool := locked_ids()
	var out := []
	var n := OFFERS_OTHER if kind == "other" else offers_win()
	while out.size() < n and not pool.is_empty():
		var weights := pool.map(func(id: String) -> float: return OFFER_WEIGHTS[kind][Rules.rarity_of(Rules.card(id))])
		var total: float = weights.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
		var pick := 0
		if total <= 0.0:
			pick = rng.randi() % pool.size()
		else:
			var r := rng.randf() * total
			while pick < pool.size() - 1 and (r >= weights[pick] or weights[pick] <= 0.0):
				r -= weights[pick]
				pick += 1
		out.append(pool[pick])
		pool.remove_at(pick)
	return out


func unlock(id: String) -> void:
	owned[id] = true


# ---------------------------------------------------------------- 存檔

func save(path := SAVE_PATH) -> void:
	var f := ConfigFile.new()
	f.set_value("team", "owned", owned.keys())
	f.set_value("team", "levels", levels)
	f.set_value("team", "custom", custom)
	f.set_value("team", "played", played)
	f.set_value("team", "all_open", all_open)
	f.set_value("team", "slots", slots)
	f.set_value("team", "order", order)
	growth.write(f)
	clubhouse.write(f)
	staff.write(f)
	f.set_value("album", "claimed", album_claimed)
	f.save(path)


## 存檔裡的自創球員卡格式對不對。
static func _valid_custom(c: Variant) -> bool:
	if not c is Dictionary or not c.has_all(["id", "name", "no", "league", "note"]) or not Rules.Data.LEAGUES.has(c["league"]):
		return false
	if Imports.is_import(c) and not Imports.valid(c):
		return false
	if c.has("trait") and not Rules.Data.TRAITS.has(c["trait"]):
		return false
	var five := func(v: Variant) -> bool: return v is Array and v.size() == 5
	if c.has("bat"):
		return five.call(c["bat"]) and c.get("pos") is Array and not c["pos"].is_empty() and c.has("side")
	return five.call(c.get("pit")) and c.get("pitches") is Array and not c["pitches"].is_empty() and c.has("hand") and c.has("role")


## 讀檔，沒有存檔就用現有的卡自動組一隊。存檔裡不認得的卡（改版拿掉的）會變成空位。
func load_from(path := SAVE_PATH) -> void:
	var f := ConfigFile.new()
	var err := f.load(path)
	if err != OK:
		if err != ERR_FILE_NOT_FOUND:
			DirAccess.copy_absolute(path, path + ".bak")    # 檔案壞了：先留一份，之後存檔會蓋掉原本的
		auto_build()
		return
	var saved_custom: Variant = f.get_value("team", "custom", [])
	custom = (saved_custom if saved_custom is Array else []).filter(_valid_custom)
	Rules.set_custom(custom)
	var saved_owned: Variant = f.get_value("team", "owned", [])
	for id in saved_owned if saved_owned is Array else []:
		if not Rules.card(str(id)).is_empty():
			owned[str(id)] = true
	var saved_levels: Variant = f.get_value("team", "levels", {})
	levels = {}
	for id in saved_levels if saved_levels is Dictionary else {}:
		if not Rules.card(str(id)).is_empty() and (saved_levels[id] is int or saved_levels[id] is float):
			levels[str(id)] = int(saved_levels[id])
	growth.read(f)
	var games: Variant = f.get_value("team", "played", Guide.VETERAN)
	played = maxi(0, games) if games is int else Guide.VETERAN
	clubhouse.read(f)
	staff.read(f)
	apply_staff()
	var got: Variant = f.get_value("album", "claimed", [])
	album_claimed = (got if got is Array else []).filter(func(k: Variant) -> bool: return k is String and Album.reward(k) > 0)
	var open_all: Variant = f.get_value("team", "all_open", false)
	all_open = open_all is bool and open_all
	var saved: Variant = f.get_value("team", "slots", {})
	if not saved is Dictionary:
		auto_build()
		return
	clear()
	for s: String in all_slots():
		var id := str(saved.get(s, ""))
		var c := Rules.card(id)
		if c.is_empty() or not Rules.fits(c, s):
			continue
		if slots_of(id).all(func(other: String) -> bool: return _can_share(c, other, s)):
			slots[s] = id
	var o: Variant = f.get_value("team", "order", [])
	if not o is Array:
		return
	var sorted: Array = o.duplicate()
	sorted.sort()
	var want: Array = Rules.BAT_SLOTS.duplicate()
	want.sort()
	if sorted == want:
		order.assign(o)
