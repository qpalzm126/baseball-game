extends RefCounted
## 贏球禮物：球員卡全部收藏完之後，原本挑卡的地方改成從幾份禮物裡挑一份。純邏輯，畫面在 scripts/game/gift_screen.gd。
## roster 是 Roster（互相 preload 會循環，所以不寫型別）。

const Rules := preload("res://scripts/cards/card_rules.gd")

## 每一種的內容和份量。need：要先開放的系統（guide.gd 的 key）。
const KINDS := [
	{"kind": "drill", "face": "練", "color": Color("fbbf24"), "name": "特別指導", "n": 70, "need": "growth"},
	{"kind": "notes", "face": "書", "color": Color("60a5fa"), "name": "前輩的筆記", "n": 22, "need": "growth"},
	{"kind": "feast", "face": "鍋", "color": Color("fb923c"), "name": "慶功火鍋", "n": 4, "need": "growth"},
	{"kind": "trust", "face": "友", "color": Color("fb7185"), "name": "一起搭車回家", "n": 2, "need": "clubhouse"},
	{"kind": "bond", "face": "羈", "color": Color("4ade80"), "name": "團隊合宿", "n": 2, "need": "bond"},
	{"kind": "coins", "face": "幣", "color": Color("fde047"), "name": "紅包", "n": 50, "need": ""},
]
## 贏球、輸球、重要的勝利（首次擊敗對手、闖關、冠軍、星星）各有幾份可以挑、份量幾倍。
const SIZE := {"win": [3, 1.0], "other": [2, 0.5], "first": [3, 2.0]}


## 抽幾份不同種類的禮物：[{"kind", "face", "color", "name", "id"（給哪位球員，可能是空的）, "stat", "n", "text"}]。
static func offers(roster: RefCounted, size: String, rng: RandomNumberGenerator) -> Array:
	var pool := []
	for k: Dictionary in KINDS:
		if k["need"] != "" and not roster.unlocked(k["need"]):
			continue
		var g := _fill(roster, k, maxi(1, roundi(int(k["n"]) * float(SIZE[size][1]))), rng)
		if not g.is_empty():
			pool.append(g)
	var out := []
	while out.size() < int(SIZE[size][0]) and not pool.is_empty():
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


## 決定給誰、寫好說明；給了也沒用（全部練滿、大家都好調……）就回傳空的。
static func _fill(roster: RefCounted, k: Dictionary, n: int, rng: RandomNumberGenerator) -> Dictionary:
	var g := {"kind": k["kind"], "face": k["face"], "color": k["color"], "name": k["name"], "id": "", "stat": -1, "n": n, "text": ""}
	var who: Array = roster.members()
	match k["kind"]:
		"drill", "notes":
			who = who.filter(func(id: String) -> bool: return not _open_stats(roster, id).is_empty())
		"trust":
			who = who.filter(func(id: String) -> bool: return roster.clubhouse.level(id) < roster.clubhouse.LEVELS.size())
		"feast":
			g["text"] = "%d 位調子最差的球員，調子上升一級" % n
			return g if not _down(roster).is_empty() else {}
		"bond":
			g["text"] = "陣容裡生效的羈絆，都多算一起出賽 %d 場" % n
			return g if not _live_bonds(roster).is_empty() else {}
		"coins":
			g["text"] = "球探幣 +%d" % n
			return g
	if who.is_empty():
		return {}
	g["id"] = who[rng.randi() % who.size()]
	var name: String = Rules.card(g["id"])["name"]
	if k["kind"] == "trust":
		g["text"] = "和%s的交情 +%d" % [name, n]
	elif k["kind"] == "notes":
		g["text"] = "%s每一項能力的修煉點 +%d" % [name, n]
	else:
		var open := _open_stats(roster, g["id"])
		g["stat"] = open[rng.randi() % open.size()]
		g["text"] = "%s的%s修煉點 +%d" % [name, _stat_name(g["id"], g["stat"]), n]
	return g


static func _key(id: String) -> String:
	return "bat" if Rules.is_batter(Rules.card(id)) else "pit"


static func _stat_name(id: String, i: int) -> String:
	return (Rules.Data.BAT_STATS if _key(id) == "bat" else Rules.Data.PIT_STATS)[i]


## 還沒練到上限的能力。
static func _open_stats(roster: RefCounted, id: String) -> Array:
	return range(5).filter(func(i: int) -> bool: return not roster.growth.stat(id, _key(id), i)["max"])


## 陣容裡調子還能上升的球員，最差的排前面。
static func _down(roster: RefCounted) -> Array:
	var ids: Array = roster.members().filter(func(id: String) -> bool: return roster.growth.mood(id) < 2)
	ids.sort_custom(func(a: String, b: String) -> bool: return roster.growth.mood(a) < roster.growth.mood(b))
	return ids


static func _live_bonds(roster: RefCounted) -> Array:
	return roster.growth.bond_list(roster.slots).filter(func(b: Dictionary) -> bool: return b["on"] and int(b["next"]) > 0)


## 收下禮物。回傳 {"lines"（發生了什麼，一行一句）, "coins"（要給的球探幣）}。存檔和給錢由呼叫的人處理。
static func apply(roster: RefCounted, g: Dictionary) -> Dictionary:
	var out := {"lines": [], "coins": 0}
	var id: String = g["id"]
	var name: String = Rules.card(id).get("name", "")
	match g["kind"]:
		"drill", "notes":
			for i: int in ([g["stat"]] if g["kind"] == "drill" else _open_stats(roster, id)):
				var got: Dictionary = roster.growth.practice(id, _key(id), i, g["n"])
				var next := "已到上限" if got["max"] else "%d / %d" % [got["have"], got["need"]]
				out["lines"].append("%s　%s%s" % [name, _stat_name(id, i), " +%d！" % got["ups"] if int(got["ups"]) > 0 else "　" + next])
		"trust":
			var r: Dictionary = roster.clubhouse.gift(id, g["n"])
			out["lines"].append("和%s的交情 +%d" % [name, g["n"]])
			if int(r["level"]) > 0:
				out["lines"].append("你和%s成為「%s」了！" % [name, roster.clubhouse.level_name(r["level"])])
		"feast":
			for who: String in _down(roster).slice(0, g["n"]):
				roster.growth.set_mood(who, roster.growth.mood(who) + 1)
				out["lines"].append("%s　%s" % [Rules.card(who)["name"], roster.growth.MOODS[roster.growth.mood(who) + 2]])
		"bond":
			for b: Dictionary in _live_bonds(roster):
				roster.growth.bonds[b["bond"]["id"]] = int(b["games"]) + int(g["n"])
				var up: bool = roster.growth.bond_level_of(int(b["games"]) + int(g["n"])) > int(b["level"])
				out["lines"].append("羈絆「%s」%s" % [b["bond"]["name"], "升級了！" if up else "更深了"])
		"coins":
			out["coins"] = g["n"]
			out["lines"].append("球探幣 +%d" % g["n"])
	return out
