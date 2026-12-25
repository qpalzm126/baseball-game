extends RefCounted
## 牌桌：用球員卡和教練玩的一分鐘小對決。純邏輯，畫面在 game/duel_screen.gd，戰績存在 Tally。
## 雙方各五張手牌、五道題目。每一題是一項能力，兩邊各出一張，數字大的拿走那一題的分數；平手的話分數留到下一題。

const Rules := preload("res://scripts/cards/card_rules.gd")
const Data := preload("res://scripts/cards/card_data.gd")
const Staff := preload("res://scripts/cards/staff.gd")

const ROUNDS := 5
const HAND := 5
const CHEER := 15                # 喊一次加油加幾分
const BOND := 5                  # 和自己上一張同聯盟：默契
const POINTS := [1, 1, 1, 1, 3]        # 加起來是奇數，平手很少見
## 對手怎麼出牌的失誤機率，從第一位到最後一位。
const SLIP := [0.75, 0.6, 0.5, 0.4, 0.32, 0.25, 0.25, 0.1, 0.0]
## 對手發牌時抽幾次、留數字最好的一手：越後面的牌越好。
const DRAWS := [1, 1, 1, 1, 2, 2, 1, 2, 4]

## 每位教練的牌桌規矩。cheers：你有幾次加油。peek：看得到他最強的一張。reverse：第幾題數字小的贏。
## hi、won、lost：開局、他贏、他輸時說的話。topics：固定出現的題目。bond：默契加幾分。points：每題的分數。lead：每題都由你先出。luck：每題有一邊被抽中加分。thrift：每便宜一塊加幾分。
const TABLES := {
	"chicken": {"rule": "請你吃雞排：加油可以喊兩次", "cheers": 2,
		"hi": "先吃一塊再來，手不要油到牌上。", "won": "贏的人洗鍋子……啊，是輸的人洗。", "lost": "好牌！下一份雞排我請。"},
	"listener": {"rule": "藏不住話：他最強的一張會先翻給你看", "peek": true,
		"hi": "今天沒什麼客人，來一局吧。", "won": "歡迎下次光臨。", "lost": "哎呀，我什麼都寫在臉上。"},
	"math": {"rule": "反過來想：第三題數字小的贏", "reverse": 2,
		"hi": "這局的期望值，我算過了。", "won": "看吧，算式不會騙人。", "lost": "有意思，我漏算了你。"},
	"gym": {"rule": "力量至上：五題裡有三題比力量／球速", "topics": [0, 0, 0],
		"hi": "洗牌也是一種訓練！", "won": "力量，永遠是答案！", "lost": "我的牌……沒有練腿。"},
	"dance": {"rule": "一起跳：同聯盟的默契加 15 分", "bond": 15,
		"hi": "跟著節奏出牌，一二三四！", "won": "全隊到齊，漂亮收尾！", "lost": "你的隊形比我整齊。"},
	"trucker": {"rule": "長途決勝：第四題 2 分，第五題 4 分", "points": [1, 1, 1, 2, 4],
		"hi": "不急，路還長。", "won": "最後一哩路，我最熟。", "lost": "被你超車了，慢走。"},
	"gamer": {"rule": "反應超快：每一題都要你先出", "lead": true,
		"hi": "你先。我看得到。", "won": "好打。", "lost": "我要看重播。"},
	"temple": {"rule": "抽籤：每題有一邊被抽中，加 12 分", "luck": 12,
		"hi": "先抽支籤，看今天誰有福氣。", "won": "神明今天坐我這邊。", "lost": "上上籤，原來是你的。"},
	"actuary": {"rule": "講究成本：卡費每比對方便宜 1 點，加 2 分", "thrift": 2,
		"hi": "每一張牌，都有它的成本。", "won": "損益兩平以上，可以接受。", "lost": "這筆虧損，值得研究。"},
}

var rival := ""                  # 對手的教練 id
var table := {}
var mine: Array = []             # 我的手牌：{"card", "stats"}
var theirs: Array = []
var topics: Array = []           # 每一題比第幾項能力
var luck: Array = []             # 每一題籤王是誰：1 我、-1 對手、0 沒有
var round_no := 0
var carry := 0                   # 平手留下來的分數
var score := [0, 0]              # 我、對手
var cheers := 1
var played: Array = []           # 出過的：{"me", "foe", "my_value", "foe_value", "winner", "points", "cheer"}
var shown := {}                  # 對手先出、已經翻開的那張
var peeked := {}                 # 看得到的那張
var rng: RandomNumberGenerator


## 由便宜到貴，就是挑戰的順序。
static func ladder() -> Array:
	var out := Staff.COACHES.map(func(c: Dictionary) -> String: return c["id"])
	var at := out.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool:
		var x := int(Staff.coach(a)["cost"])
		var y := int(Staff.coach(b)["cost"])
		return x < y or (x == y and at.find(a) < at.find(b)))
	return out


## 一張牌：打者用打擊能力，投手用投球能力。stats 是養成過的數字，不給就用卡片原本的。
static func hold(card: Dictionary, stats := []) -> Dictionary:
	return {"card": card, "stats": stats if not stats.is_empty() else card["bat" if Rules.is_batter(card) else "pit"]}


## 題目的名字：「力量／球速」。
static func topic_name(i: int) -> String:
	return "%s／%s" % [Data.BAT_STATS[i], Data.PIT_STATS[i]]


## 這張牌在第 i 項的名字：打者是力量，投手是球速。
static func stat_name(h: Dictionary, i: int) -> String:
	return (Data.BAT_STATS if Rules.is_batter(h["card"]) else Data.PIT_STATS)[i]


## pool：我能用的牌（hold() 的結果），至少五張。
func _init(p_rival: String, pool: Array, p_rng: RandomNumberGenerator) -> void:
	rival = p_rival
	table = TABLES[rival]
	rng = p_rng
	mine = _deal(pool, 1)
	theirs = _deal(Data.CARDS.map(func(c: Dictionary) -> Dictionary: return hold(c)), DRAWS[rank()])
	topics = table.get("topics", []).duplicate()
	var rest := _shuffled(range(5).filter(func(i: int) -> bool: return not i in topics))
	topics = _shuffled(topics + rest.slice(0, ROUNDS - topics.size()))
	for i in ROUNDS:
		luck.append((1 if rng.randf() < 0.5 else -1) if table.has("luck") else 0)
	cheers = int(table.get("cheers", 1))
	if table.get("peek", false):
		peeked = theirs.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if _sum(a) >= _sum(b) else b)
	_open_round()


func rank() -> int:
	return ladder().find(rival)


func _shuffled(a: Array) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


func _deal(pool: Array, draws: int) -> Array:
	var best: Array = []
	for _i in draws:
		var h := _shuffled(pool).slice(0, HAND)
		if best.is_empty() or h.reduce(func(n: float, c: Dictionary) -> float: return n + _sum(c), 0.0) > best.reduce(func(n: float, c: Dictionary) -> float: return n + _sum(c), 0.0):
			best = h
	return best


static func _sum(h: Dictionary) -> float:
	return h["stats"].reduce(func(a: float, b: float) -> float: return a + b, 0.0)


func over() -> bool:
	return round_no >= ROUNDS


## 1 我贏、-1 對手贏、0 平手。
func result() -> int:
	return signi(int(score[0]) - int(score[1]))


func topic() -> int:
	return topics[round_no]


## 這一題值幾分，包含留下來的。
func stake() -> int:
	return points_of(round_no) + carry


func points_of(i: int) -> int:
	return int(table.get("points", POINTS)[i])


func reverse(i := round_no) -> bool:
	return int(table.get("reverse", -1)) == i


## 這一題是不是我先出。
func i_lead(i := round_no) -> bool:
	return table.get("lead", false) or i % 2 == 1


## side：1 我、-1 對手。不含加油和卡費差。
func parts(h: Dictionary, side: int, i := round_no) -> Dictionary:
	var out := {"base": roundi(float(h["stats"][topics[i]])), "bond": 0, "luck": 0}
	if i > 0 and i <= played.size():
		var last: Dictionary = played[i - 1]["me" if side > 0 else "foe"]
		if last["card"]["league"] == h["card"]["league"]:
			out["bond"] = int(table.get("bond", BOND))
	if luck[i] == side:
		out["luck"] = int(table["luck"])
	return out


func value(h: Dictionary, side: int) -> int:
	var p := parts(h, side)
	return int(p["base"]) + int(p["bond"]) + int(p["luck"])


## 兩張比一比，回傳 [我的數字, 對手的數字, 誰贏]。
func compare(me: Dictionary, foe: Dictionary, cheer: bool) -> Array:
	var a := value(me, 1) + (CHEER if cheer else 0) * (-1 if reverse() else 1)
	var b := value(foe, -1)
	if table.has("thrift"):
		var gap := Rules.cost_of(foe["card"]) - Rules.cost_of(me["card"])
		a += maxi(0, gap) * int(table["thrift"])
		b += maxi(0, -gap) * int(table["thrift"])
	return [a, b, signi(b - a if reverse() else a - b)]


## 我出第 i 張。回傳這一題的紀錄。
func play(i: int, cheer := false) -> Dictionary:
	if over() or i < 0 or i >= mine.size():
		return {}
	var use := cheer and cheers > 0
	var me: Dictionary = mine[i]
	var foe: Dictionary = shown if not shown.is_empty() else _answer(me, use)
	var c := compare(me, foe, use)
	var pts := stake()
	var out := {"me": me, "foe": foe, "my_value": c[0], "foe_value": c[1], "winner": c[2], "points": pts, "cheer": use}
	mine.remove_at(i)
	theirs.erase(foe)
	if use:
		cheers -= 1
	carry = 0
	match int(c[2]):
		1: score[0] += pts
		-1: score[1] += pts
		_: carry = pts
	played.append(out)
	round_no += 1
	_open_round()
	return out


func _open_round() -> void:
	shown = {}
	if not over() and not i_lead():
		shown = _lead()


## 這一局立功的牌：拿下最多分的那張，一樣多就看贏了多少。沒贏過就是空的。
func mvp() -> Dictionary:
	var best := {}
	for p: Dictionary in played:
		if p["winner"] > 0 and (best.is_empty() or [p["points"], absi(p["my_value"] - p["foe_value"])] > [best["points"], absi(best["my_value"] - best["foe_value"])]):
			best = p
	return best.get("me", {}).get("card", {})


# ---------------------------------------------------------------- 對手怎麼出牌

## 這張牌留到後面還有多少用處：後面的題目裡最好的一項，乘上那題的分數。
func _later(h: Dictionary) -> float:
	var best := 0.0
	for i in range(round_no + 1, ROUNDS):
		var v := float(h["stats"][topics[i]])
		best = maxf(best, (100.0 - v if reverse(i) else v) * (0.8 + 0.2 * points_of(i)))
	return best


## 對手先出：這一題強、留著又沒那麼有用的先出。
func _lead() -> Dictionary:
	if rng.randf() < SLIP[rank()]:
		return theirs[rng.randi() % theirs.size()]
	var best := {}
	var top := -INF
	for h: Dictionary in theirs:
		var v := float(value(h, -1))
		var worth := (100.0 - v if reverse() else v) * (0.8 + 0.2 * stake()) - _later(h) * 0.6
		if worth > top:
			top = worth
			best = h
	return best


## 對手後出：贏得了就用最不可惜的一張贏，贏不了就丟最沒用的。
func _answer(me: Dictionary, cheer: bool) -> Dictionary:
	if rng.randf() < SLIP[rank()]:
		return theirs[rng.randi() % theirs.size()]
	var wins := theirs.filter(func(h: Dictionary) -> bool: return compare(me, h, cheer)[2] < 0)
	var from: Array = wins if not wins.is_empty() else theirs
	return from.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if _later(a) <= _later(b) else b)
