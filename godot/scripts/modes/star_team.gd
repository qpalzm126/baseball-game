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
