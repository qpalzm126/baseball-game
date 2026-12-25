extends RefCounted
## 賽前約定：每場完整的比賽，有一位先發球員跟你約定一個小目標。做到了，交情、調子和修煉點都上升；沒做到不扣。純資料與規則。
## 什麼時候說、怎麼記錄由 main.gd 決定。

const Rules := preload("res://scripts/cards/card_rules.gd")
const Clubhouse := preload("res://scripts/cards/clubhouse.gd")

## keys：本場紀錄裡哪幾項加起來。need：要幾次。stat、min：這項能力夠好的人才會許這個願（-1 = 誰都可以）。trust、points：做到時的獎勵。
const GOALS := {
	"bat": [
		{"id": "on", "name": "上壘一次", "keys": ["hits", "bb", "hbp"], "need": 1, "stat": -1, "min": 0, "trust": 1, "points": 40},
		{"id": "hits", "name": "敲一支安打", "keys": ["hits"], "need": 1, "stat": 1, "min": 45, "trust": 1, "points": 40},
		{"id": "xbh", "name": "打一支長打", "keys": ["xbh"], "need": 1, "stat": 0, "min": 62, "trust": 2, "points": 70},
		{"id": "hr", "name": "轟一支全壘打", "keys": ["hr"], "need": 1, "stat": 0, "min": 78, "trust": 2, "points": 90},
		{"id": "sb", "name": "盜一個壘", "keys": ["sb"], "need": 1, "stat": 2, "min": 68, "trust": 2, "points": 70},
	],
	"pit": [
		{"id": "k1", "name": "三振一個人", "keys": ["k"], "need": 1, "stat": -1, "min": 0, "trust": 1, "points": 40},
		{"id": "k2", "name": "三振兩個人", "keys": ["k"], "need": 2, "stat": 2, "min": 60, "trust": 2, "points": 80},
	],
}
## 先發投手許願的機率，其餘是打者。
const PITCHER_CHANCE := 0.25

## 依個性說出約定（%s 是目標）和做到時的反應。
const ASK := {
	"hot": "今天我要%s，看我燃燒！", "cool": "我算過了，今天可以%s。", "food": "要是我%s，請我吃宵夜！",
	"luck": "籤上說，今天我會%s。", "joke": "今天我%s，你就學狗叫！", "shy": "那個……我今天想%s。",
}
const DONE := {
	"hot": "看到沒！說到做到！", "cool": "跟計算的一樣。", "food": "宵夜！你答應的喔！",
	"luck": "那張籤果然沒騙人！", "joke": "來，叫一聲汪！", "shy": "我……真的做到了。",
}


## 挑一位許願的人和目標。hitters：打序裡可以許願的卡片 id，starter：先發投手（空字串 = 沒有）。
## 回傳 {"id", "key"（bat／pit）, "goal"（GOALS 的一項）, "told"（說過了沒）, "done"}，沒有人選就是空的。
static func pick(hitters: Array, starter: String, rng: RandomNumberGenerator) -> Dictionary:
	var pitching := starter != "" and (hitters.is_empty() or rng.randf() < PITCHER_CHANCE)
	if not pitching and hitters.is_empty():
		return {}
	var key := "pit" if pitching else "bat"
	var id: String = starter if pitching else hitters[rng.randi() % hitters.size()]
	var stats: Array = Rules.card(id)[key]
	var fit: Array = GOALS[key].filter(func(g: Dictionary) -> bool: return int(g["stat"]) < 0 or float(stats[g["stat"]]) >= float(g["min"]))
	return {"id": id, "key": key, "goal": fit[rng.randi() % fit.size()], "told": false, "done": false}


static func ask(w: Dictionary) -> String:
	return ASK[Clubhouse.personality(w["id"])] % w["goal"]["name"]


static func thanks(w: Dictionary) -> String:
	return DONE[Clubhouse.personality(w["id"])]


## line：這位球員的本場紀錄。
static func count(w: Dictionary, line: Dictionary) -> int:
	return w["goal"]["keys"].reduce(func(n: int, k: String) -> int: return n + int(line.get(k, 0)), 0)


static func reached(w: Dictionary, line: Dictionary) -> bool:
	return count(w, line) >= int(w["goal"]["need"])


## 賽後結算，做到了就發獎勵。roster 是 Roster（互相 preload 會循環，所以不寫型別）。
## 回傳報告用的 {"id", "name"（目標）, "done", "trust", "level"（剛升到的交情等級）, "points": [{"name", "gained", "ups"}]}。
static func settle(roster: RefCounted, w: Dictionary) -> Dictionary:
	var out := {"id": w["id"], "name": w["goal"]["name"], "done": w["done"], "trust": 0, "level": 0, "points": []}
	if w["done"]:
		var r: Dictionary = roster.clubhouse.gift(w["id"], int(w["goal"]["trust"]), int(w["goal"]["points"]))
		out.merge({"trust": w["goal"]["trust"], "level": r["level"], "points": r["points"]}, true)
		roster.growth.set_mood(w["id"], roster.growth.mood(w["id"]) + 1)
	return out
