extends RefCounted
## 球員卡的規則：cost 與等級、能力值換算成比賽用的倍率、特殊能力、球隊加成。純邏輯，不碰場景。

const Data := preload("res://scripts/cards/card_data.gd")

const COST_CAP := 75
const AVERAGE := 55.0
const STAT_MAX := 99.0

## 能力值每差 1 分，倍率差多少（AVERAGE 分 = 1.0）。
const PER_POINT := 0.0028          # 等級換算用的尺，也是接觸的斜率
const POWER_PER_POINT := 0.0024
const SPEED_PER_POINT := 0.0016
## 盜壘成功率對腳程很敏感（0.96 約四成、1.04 約九成），所以夾在這個範圍。
const SPEED_RANGE := Vector2(0.955, 1.05)

## 能力值對應的英文等級，由高到低比對。
const GRADES := [[79.5, "S"], [65.5, "A"], [50.5, "B"], [36.5, "C"], [-INF, "D"]]
const GRADE_COLORS := {"S": Color("fbbf24"), "A": Color("f87171"), "B": Color("60a5fa"), "C": Color("a3b1c6"), "D": Color("6b7a90")}

## 卡片等級：cost 達到門檻就是那一級。
const RARITIES := [[14, "SSR"], [10, "SR"], [6, "R"], [0, "N"]]
const RARITY_COLORS := {"SSR": Color("f5b82e"), "SR": Color("a855f7"), "R": Color("3b82f6"), "N": Color("64748b")}

const OUT_OF_POSITION := 25.0
const TWO_WAY_EXTRA := 0.35        # 二刀流：野手 cost 再加上投手 cost 的這個比例

const FIELD_SLOTS := ["C", "1B", "2B", "3B", "SS", "LF", "CF", "RF"]
const BAT_SLOTS := ["C", "1B", "2B", "3B", "SS", "LF", "CF", "RF", "DH"]
const PIT_SLOTS := ["SP", "RP1", "RP2", "RP3"]
const SLOT_NAMES := {"C": "捕手", "1B": "一壘", "2B": "二壘", "3B": "三壘", "SS": "游擊", "LF": "左外野", "CF": "中外野", "RF": "右外野",
	"DH": "指定打擊", "SP": "先發投手", "RP1": "後援一", "RP2": "後援二", "RP3": "後援三"}

const LEAGUE_COMBO := 5
const LEAGUE_COMBO_BIG := 8

static var _by_id := {}


static func card(id: String) -> Dictionary:
	if _by_id.is_empty():
		for c: Dictionary in Data.CARDS:
			_by_id[c["id"]] = c
	return _by_id.get(id, _custom.get(id, {}))


## 自創球員卡（草根傳奇練出來的），由 Roster 讀檔時登記。退休的卡還查得到資料，但不會出現在 all_cards()。
static var _custom := {}

static func set_custom(cards: Array) -> void:
	_custom = {}
	for c: Dictionary in cards:
		_custom[c["id"]] = c


static func is_custom(id: String) -> bool:
	return _custom.has(id)


## 所有能用的卡：內建的加上自創的。
static func all_cards() -> Array:
	return Data.CARDS + _custom.values().filter(func(c: Dictionary) -> bool: return not c.get("retired", false))


static func is_batter(c: Dictionary) -> bool:
	return c.has("bat")


static func is_pitcher(c: Dictionary) -> bool:
	return c.has("pit")


static func fits(c: Dictionary, slot: String) -> bool:
	return is_pitcher(c) if slot in PIT_SLOTS else is_batter(c)


static func grade(v: float) -> String:
	for g in GRADES:
		if v >= float(g[0]):
			return g[1]
	return "D"


static func _weighted(stats: Array, weights: Array) -> float:
	var sum := 0.0
	for i in stats.size():
		sum += float(stats[i]) * float(weights[i])
	return sum


static func bat_overall(c: Dictionary) -> float:
	return _weighted(c["bat"], [0.34, 0.34, 0.12, 0.14, 0.06])


## 後援只投一兩局，體力幾乎不算，整體價值也比先發低。
static func pit_overall(c: Dictionary) -> float:
	if c["role"] == "後援":
		return _weighted(c["pit"], [0.27, 0.27, 0.22, 0.04, 0.20]) - 7.0
	return _weighted(c["pit"], [0.23, 0.23, 0.20, 0.14, 0.20]) - 3.0


## 越強漲得越快：明星很貴，單項突出的角色球員很便宜。
static func _price(overall: float) -> float:
	return 2.0 + 13.0 * pow(maxf(0.0, overall - 46.0) / 36.0, 1.5)


static func cost_of(c: Dictionary) -> int:
	return maxi(2, _full_cost(c) - int(c.get("discount", 0)))


static func _full_cost(c: Dictionary) -> int:
	if is_batter(c) and is_pitcher(c):
		return roundi(_price(bat_overall(c)) + _price(pit_overall(c)) * TWO_WAY_EXTRA)
	return roundi(_price(bat_overall(c) if is_batter(c) else pit_overall(c)))


static func rarity_of(c: Dictionary) -> String:
	var cost := _full_cost(c)
	for r in RARITIES:
		if cost >= int(r[0]):
			return r[1]
	return "N"


# ---------------------------------------------------------------- 球隊加成

## 依陣容（slot → 卡片 id）算出所有加成的進度：
## {"name", "desc", "have", "need", "on", "bat": 五項加值, "pit": 五項加值}。
static func combos(slots: Dictionary) -> Array:
	var used := {}
	for s in slots:
		if slots[s] != "":
			used[slots[s]] = card(slots[s])
	var league := {"US": 0, "JP": 0, "TW": 0}
	var max_cost := 0
	for id in used:
		league[used[id]["league"]] += 1
		max_cost = maxi(max_cost, cost_of(used[id]))
	var sluggers := 0
	var runners := 0
	var left := 0
	var right := 0
	for s: String in BAT_SLOTS:
		var c := card(slots.get(s, ""))
		if c.is_empty():
			continue
		sluggers += int(int(c["bat"][0]) >= 75)
		runners += int(int(c["bat"][2]) >= 70)
		left += int(int(c["side"]) <= 0)
		right += int(int(c["side"]) >= 0)
	var middle := 0
	for s: String in ["C", "2B", "SS", "CF"]:
		var c := card(slots.get(s, ""))
		if not c.is_empty() and s in c["pos"] and int(c["bat"][3]) >= 65:
			middle += 1
	var out := []
	for l: String in ["TW", "JP", "US"]:
		var n: int = league[l]
		var big := n >= LEAGUE_COMBO_BIG
		var v := 7 if big else 4
		out.append(_combo(Data.LEAGUES[l]["name"] + "魂" + ("・極" if big else ""), "同聯盟 %d 人：接觸、控球 +4（%d 人 +7）" % [LEAGUE_COMBO, LEAGUE_COMBO_BIG],
			n, LEAGUE_COMBO if n < LEAGUE_COMBO else LEAGUE_COMBO_BIG, n >= LEAGUE_COMBO, [0, v, 0, 0, 0], [0, v, 0, 0, 0]))
	out.append(_combo("環太平洋聯軍", "三個聯盟各 4 人：全能力 +2", mini(4, league["TW"]) + mini(4, league["JP"]) + mini(4, league["US"]), 12, false, [2, 2, 2, 2, 2], [2, 2, 2, 2, 2]))
	out.append(_combo("重砲打線", "先發打者有 4 人力量 75 以上：力量 +5", sluggers, 4, false, [5, 0, 0, 0, 0], [0, 0, 0, 0, 0]))
	out.append(_combo("飛毛腿軍團", "先發打者有 4 人腳程 70 以上：腳程 +6、接觸 +3", runners, 4, false, [0, 3, 6, 0, 0], [0, 0, 0, 0, 0]))
	out.append(_combo("中線鐵壁", "捕手、二壘、游擊、中外野都在本職且守備 65 以上：守備 +8、球質 +5", middle, 4, false, [0, 0, 0, 8, 0], [0, 0, 0, 0, 5]))
	out.append(_combo("左右逢源", "左打、右打都有 4 人：接觸 +3", mini(4, left) + mini(4, right), 8, false, [0, 3, 0, 0, 0], [0, 0, 0, 0, 0]))
	var filled := 0
	for s: String in BAT_SLOTS + PIT_SLOTS:
		filled += int(slots.get(s, "") != "")
	var humble := filled == BAT_SLOTS.size() + PIT_SLOTS.size() and max_cost <= 9
	out.append(_combo("平民奇蹟", "全隊沒有人的 cost 超過 9：全能力 +5", int(humble), 1, humble, [5, 5, 5, 5, 5], [5, 5, 5, 5, 5]))
	return out


static func _combo(name: String, desc: String, have: int, need: int, on: bool, bat: Array, pit: Array) -> Dictionary:
	return {"name": name, "desc": desc, "have": have, "need": need, "on": on or have >= need, "bat": bat, "pit": pit}


## 生效的加成加總：{"bat": 五項, "pit": 五項}。
static func combo_bonus(slots: Dictionary) -> Dictionary:
	var sum := {"bat": [0, 0, 0, 0, 0], "pit": [0, 0, 0, 0, 0]}
	for c: Dictionary in combos(slots):
		if c["on"]:
			for k: String in sum:
				for i in 5:
					sum[k][i] += int(c[k][i])
	return sum


## 加上加成之後的能力值，夾在 1–99。不在本職的守位，守備要扣分。
static func stats_with(base: Array, bonus: Array, slot := "", c := {}) -> Array:
	var out := []
	for i in 5:
		var v := float(base[i]) + float(bonus[i])
		if i == 3 and slot in FIELD_SLOTS and not slot in c.get("pos", []):
			v -= OUT_OF_POSITION
		out.append(clampf(v, 1.0, STAT_MAX))
	return out


# ---------------------------------------------------------------- 換算成比賽倍率

## 打者倍率：力量乘在擊球初速、接觸乘在擊球判定寬度、腳程乘在跑壘極速。
static func hitter_mults(stats: Array) -> Dictionary:
	return {
		"power": 1.0 + (float(stats[0]) - AVERAGE) * POWER_PER_POINT,
		"contact": 1.0 + (float(stats[1]) - AVERAGE) * PER_POINT,
		"speed": clampf(1.0 + (float(stats[2]) - AVERAGE) * SPEED_PER_POINT, SPEED_RANGE.x, SPEED_RANGE.y),
	}


## 野手倍率：range 乘在極速、react 乘在反應時間與出手時間、arm 乘在傳球速度、dive 加在飛撲接到的機率。
static func fielder_mults(stats: Array) -> Dictionary:
	var d := float(stats[3]) - AVERAGE
	return {"range": 1.0 + d * 0.0016, "react": 1.0 - d * 0.003, "arm": 1.0 + (float(stats[4]) - AVERAGE) * 0.003, "dive": d * 0.003}


## 投手倍率：velo 乘在球速、miss 乘在控球誤差、spin 乘在轉速（位移）、stamina 乘在體力、ev 乘在被擊球的初速，
## late 乘在電腦打者的時機誤差（球越快越難抓）、fool 乘在他的瞄準誤差（變化越大越難咬中）。
static func pitcher_mults(stats: Array) -> Dictionary:
	return {
		"velo": 1.0 + (float(stats[0]) - AVERAGE) * 0.0012,
		"miss": 1.0 - (float(stats[1]) - AVERAGE) * 0.009,
		"spin": 1.0 + (float(stats[2]) - AVERAGE) * 0.005,
		"stamina": 1.0 + (float(stats[3]) - AVERAGE) * 0.012,
		"ev": 1.0 - (float(stats[4]) - AVERAGE) * 0.0009,
		"late": 1.0 + (float(stats[0]) - AVERAGE) * 0.008,
		"fool": 1.0 + (float(stats[2]) - AVERAGE) * 0.008,
	}


## 倍率換回能力值，電腦球員（用倍率定義）也能用同一把尺評等級、畫雷達圖。腳程用自己的斜率。
static func rating_from_mult(mult: float, per_point := PER_POINT) -> float:
	return clampf(AVERAGE + (mult - 1.0) / per_point, 1.0, STAT_MAX)


# ---------------------------------------------------------------- 特殊能力

## 好幾個特殊能力在目前局面的加值總和。key：bat 或 pit。
static func boosts(key: String, traits: Array, ctx: Dictionary) -> Array:
	var sum := [0, 0, 0, 0, 0]
	for t: String in traits:
		var b := hitter_boost(t, ctx) if key == "bat" else pitcher_boost(t, ctx)
		for i in 5:
			sum[i] += int(b[i])
	return sum


## 打者特殊能力在目前局面的加值（五項）。
## ctx：risp（得點圈有人）、balls、strikes、behind（落後）、loaded（滿壘）、first_inning、last（最後一局以後）。
static func hitter_boost(trait_id: String, ctx: Dictionary) -> Array:
	match trait_id:
		"clutch":
			if ctx["risp"]:
				return [12, 12, 0, 0, 0]
		"first":
			if int(ctx["balls"]) + int(ctx["strikes"]) == 0:
				return [12, 12, 0, 0, 0]
		"grit":
			if int(ctx["strikes"]) == 2:
				return [0, 18, 0, 0, 0]
		"comeback":
			if ctx["behind"]:
				return [10, 10, 0, 0, 0]
		"loaded":
			if ctx.get("loaded", false):
				return [20, 20, 0, 0, 0]
		"opener":
			if ctx.get("first_inning", false):
				return [10, 10, 0, 0, 0]
		"finale":
			if ctx.get("last", false):
				return [12, 12, 0, 0, 0]
		"patient":
			if int(ctx["balls"]) > int(ctx["strikes"]):
				return [12, 0, 0, 0, 0]
	return [0, 0, 0, 0, 0]


## 投手特殊能力在目前局面的加值（五項）。ctx：on（壘上有人）、strikes、last（最後一局以後）、pitches（上場後投了幾球）、
## balls、risp（得點圈有人）、ahead（領先）。
static func pitcher_boost(trait_id: String, ctx: Dictionary) -> Array:
	match trait_id:
		"whiff":
			if int(ctx["strikes"]) == 2:
				return [0, 0, 20, 0, 0]
		"calm":
			if ctx["on"]:
				return [0, 15, 0, 0, 0]
		"warmup":
			if int(ctx["pitches"]) >= 15:
				return [10, 0, 0, 0, 10]
		"closer":
			if ctx["last"]:
				return [12, 12, 0, 0, 0]
		"burst":
			if int(ctx["pitches"]) < 15:
				return [12, 0, 0, 0, 0]
		"ambush":
			if int(ctx.get("balls", 0)) + int(ctx["strikes"]) == 0:
				return [12, 12, 0, 0, 0]
		"wall":
			if ctx.get("risp", false):
				return [12, 0, 0, 0, 12]
		"guard":
			if ctx.get("ahead", false):
				return [0, 10, 10, 0, 0]
	return [0, 0, 0, 0, 0]
