extends RefCounted
## 闖關模式的魔王「銀河」：電腦隊直接用玩家也收藏得到的球員卡。

const CardRules := preload("res://scripts/cards/card_rules.gd")

const LINEUP := ["ichiro", "witt", "soto", "judge", "ohtani", "murakami", "raleigh", "altuve", "chiang"]


static func make() -> Dictionary:
	var cards := LINEUP.map(CardRules.card)
	return {
		"name": "銀河", "short": "星", "color": Color("ca8a04"),
		"colors": {
			"jersey": Color(0.07, 0.08, 0.16), "pants": Color(0.07, 0.08, 0.16), "socks": Color(0.95, 0.75, 0.2),
			"trim": Color(0.95, 0.75, 0.2), "skin": Color(0.74, 0.55, 0.42), "shoe": Color(0.9, 0.7, 0.2),
			"hat": Color(0.95, 0.75, 0.2), "gloves": Color(0.95, 0.75, 0.2),
		},
		"numbers": cards.map(func(c: Dictionary) -> int: return c["no"]),
		"names": cards.map(func(c: Dictionary) -> String: return c["name"]),
		"style": "全明星", "lineup": cards.map(batter),
		"mods": {"eye": 1.0, "contact": 1.0, "power": 0.98, "steal": 1.0, "velo": 1.04, "control": 0.75, "speed": 1.0},
	}


## 球員卡換算成電腦打線用的倍率。電腦打線的接觸本來就拉得比較開，所以斜率比玩家的大。
static func batter(c: Dictionary) -> Dictionary:
	var m := CardRules.hitter_mults(c["bat"])
	var contact := float(c["bat"][1]) - CardRules.AVERAGE
	return {"side": int(c["side"]) if int(c["side"]) != 0 else -1, "eye": 1.0 + contact * 0.006, "contact": 1.0 + contact * 0.0042, "power": m["power"], "speed": m["speed"]}


## 一般比賽的「明星來襲」：對手請一張球員卡來打第四棒，回傳換過人的隊伍。
const GUEST_SLOT := 3
const GUEST_CHANCE := 0.6

static func with_guest(team: Dictionary, base_lineup: Array, id: String) -> Dictionary:
	var c := CardRules.card(id)
	var out := {"guest": id}
	for change: Array in [["lineup", batter(c), base_lineup], ["names", c["name"], team["names"]], ["numbers", c["no"], team["numbers"]]]:
		var list: Array = (change[2] as Array).duplicate()
		list[GUEST_SLOT] = change[1]
		out[change[0]] = list
	return team.merged(out, true)


## 挑一位客座明星：先找玩家還沒收藏的 SSR、SR 野手（贏了就能挖角），都有了就找沒上場的。沒有人選回傳空字串。
static func pick_guest(owned: Dictionary, fielded: Array, rng: RandomNumberGenerator) -> String:
	var stars := CardRules.Data.CARDS.filter(func(c: Dictionary) -> bool:
		return c.has("bat") and CardRules.rarity_of(c) in ["SSR", "SR"] and not c["id"] in fielded).map(func(c: Dictionary) -> String: return c["id"])
	var fresh := stars.filter(func(id: String) -> bool: return not owned.has(id))
	var pool := fresh if not fresh.is_empty() else stars
	return pool[rng.randi() % pool.size()] if not pool.is_empty() else ""
