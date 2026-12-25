extends RefCounted
## 休息室：比賽之間的球員小故事、每個人的個性和你們的交情、紀念品。純邏輯，畫面在 scripts/game/clubhouse_screen.gd。
## Roster 持有一份，跟陣容存在同一個檔案。

const Rules := preload("res://scripts/cards/card_rules.gd")
const Growth := preload("res://scripts/cards/growth.gd")
const Data := preload("res://scripts/cards/clubhouse_data.gd")

## 比賽後自己發生故事的機率；連續 QUIET_MAX 場沒有，就一定有一則。想聽更多可以自己約人出去。
const STORY_CHANCE := 0.25
const QUIET_MAX := 3
## 打完一場完整的比賽可以約一位球員出去，最多存幾次。
const MAX_INVITES := 3
## 故事接到下一段之前，要隔幾場比賽。
const CHAIN_WAIT := 3
## 最近幾個故事不重複。
const RECENT := 10

## 三種結果加多少交情；調子也跟著變。
const TRUST := {"great": 3, "ok": 1, "bad": 0}
const MOOD := {"great": 1, "ok": 0, "bad": -1}
## 交情等級：門檻、名稱、升級時送最弱的能力多少修煉點。最高級的球員調子不會低於普通。
const LEVELS := [{"need": 3, "name": "點頭之交", "points": 40}, {"need": 7, "name": "麻吉", "points": 90}, {"need": 13, "name": "死忠", "points": 160}]
## 休息室每一件紀念品，讓贏球多拿幾枚球探幣。
const KEEP_COINS := 4

var growth: Growth
var trust := {}                 # id → 交情
var met := {}                   # id → true：聊過了，知道他的個性
var keepsakes: Array = []       # 拿到的紀念品（KEEPSAKES 的 key），依先後
var story := {}                 # 正在等你決定的故事 {"id", "a", "b"}，沒有就是空的
var pending: Array = []         # 之後會接下去的故事 [{"id", "a", "wait"}]
var invites := 0
var extra_invites := 0          # 教練團：每場比賽多幾次邀約
var recent: Array = []
var quiet := 0                  # 連續幾場沒有故事


func _init(p_growth: Growth) -> void:
	growth = p_growth


# ---------------------------------------------------------------- 個性與交情

static func personality(id: String) -> String:
	if Data.PERSONALITY_OF.has(id):
		return Data.PERSONALITY_OF[id]
	var keys := Data.PERSONALITIES.keys()       # 自創球員：由 id 和名字決定，不會變
	return keys[posmod(hash(id + str(Rules.card(id).get("name", ""))), keys.size())]


## 0 = 還不熟，1–3 = LEVELS。
func level(id: String) -> int:
	var lv := 0
	for l: Dictionary in LEVELS:
		lv += int(int(trust.get(id, 0)) >= int(l["need"]))
	return lv


static func level_name(lv: int) -> String:
	return "還不熟" if lv <= 0 else str(LEVELS[lv - 1]["name"])


## 贏球時紀念品多給的球探幣。
func win_coins() -> int:
	return keepsakes.size() * KEEP_COINS


# ---------------------------------------------------------------- 故事

static func story_of(id: String) -> Dictionary:
	for s: Dictionary in Data.STORIES:
		if s["id"] == id:
			return s
	return {}


## 打完一場完整的比賽：多一次邀約，接續的故事倒數，也可能發生新的故事。team：陣容裡的卡片 id。
func after_match(team: Array, won: bool, rng: RandomNumberGenerator) -> void:
	invites = mini(MAX_INVITES, invites + 1 + extra_invites)
	for p: Dictionary in pending:
		p["wait"] = maxi(0, int(p["wait"]) - 1)
	if not story.is_empty():
		return
	for p: Dictionary in pending:
		if int(p["wait"]) == 0 and not team.is_empty():      # 主角不在陣容裡，就由隊友接手
			if _start(p["id"], p["a"] if p["a"] in team else team[rng.randi() % team.size()], team, rng):
				pending.erase(p)
				quiet = 0
				return
	quiet += 1
	if quiet > QUIET_MAX or rng.randf() < STORY_CHANCE:
		if _pick("", team, "won" if won else "lost", rng):
			quiet = 0


## 約一位球員出去，馬上發生一個以他為主角的故事。
func invite(id: String, team: Array, rng: RandomNumberGenerator) -> bool:
	if invites <= 0 or not story.is_empty() or not _pick(id, team, "", rng):
		return false
	invites -= 1
	return true


## 這位球員能不能當這個故事的主角。
func _suits_lead(s: Dictionary, id: String) -> bool:
	var c := Rules.card(id)
	match s.get("who", ""):
		"low":
			return growth.mood(id) < 0
		"high":
			return growth.mood(id) > 0
		"bat":
			return Rules.is_batter(c)
		"pit":
			return Rules.is_pitcher(c)
	return not c.is_empty()


## 挑一個故事和主角。lead 有指定就用他。when 是 "won"／"lost"，空字串代表不是剛打完比賽。
func _pick(lead: String, team: Array, when: String, rng: RandomNumberGenerator) -> bool:
	var pool := Data.STORIES.filter(func(s: Dictionary) -> bool:
		if s.get("chain", false) or (s.has("when") and s["when"] != when):
			return false
		return not _leads(s, lead, team).is_empty() and not _told(s))
	if pool.is_empty():
		return false
	var fresh := pool.filter(func(s: Dictionary) -> bool: return not s["id"] in recent)
	if fresh.is_empty():            # 都講過了：挑最久以前的
		pool.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return recent.find(x["id"]) < recent.find(y["id"]))
		fresh = [pool[0]]
	var s: Dictionary = fresh[rng.randi() % fresh.size()]
	var leads := _leads(s, lead, team)
	return _start(s["id"], leads[rng.randi() % leads.size()], team, rng)


func _leads(s: Dictionary, lead: String, team: Array) -> Array:
	return ([lead] if lead != "" else team).filter(func(id: String) -> bool: return _suits_lead(s, id))


## 會拿到紀念品的故事線只走一次，而且一次只走一條：已經拿到，或有後續還在等，就不出現。
func _told(s: Dictionary) -> bool:
	for o: Dictionary in s["options"]:
		var fx: Dictionary = o.get("fx", {})
		if fx.has("keep") and (fx["keep"] in keepsakes or not pending.is_empty()):
			return true
		if fx.has("next"):
			if _told(story_of(fx["next"])):
				return true
	return false


func _start(id: String, a: String, team: Array, rng: RandomNumberGenerator) -> bool:
	var b := ""
	if story_of(id).get("two", false):
		var others := team.filter(func(t: String) -> bool: return t != a)
		if others.is_empty():
			return false
		b = others[rng.randi() % others.size()]
	story = {"id": id, "a": a, "b": b}
	recent.erase(id)
	recent.append(id)
	if recent.size() > RECENT:
		recent.pop_front()
	return true


## 把故事文字裡的 {a}、{b} 換成名字。
func text(raw: String) -> String:
	return raw.format({"a": Rules.card(story.get("a", "")).get("name", ""), "b": Rules.card(story.get("b", "")).get("name", "")})


## 這個選項對主角來說是 great、ok 還是 bad。
static func grade(option: Dictionary, id: String) -> String:
	var p := personality(id)
	return "great" if p in option.get("suits", []) else ("bad" if p in option.get("hates", []) else "ok")


## 選第 i 個選項，套用效果並結束這個故事。費用由呼叫的人先付。team 用來挑一起開心的隊友。
## fx 的 key：mood（主角調子）、mood_b（另一位的調子）、team（幾位隊友調子上升）、points（主角最弱一項的修煉點）、coins、keep（紀念品）、next（接續的故事）。
## 回傳 {"grade", "text", "a", "b", "moods": {id: [前, 後]}, "points": [{"id", "name", "gained", "ups"}], "coins", "keep", "trust": [前, 後], "level"（剛升到的交情等級，0 = 沒升）, "level_b"（另一位的，同上）, "learned"（剛知道他的個性）, "more"（故事還有後續）}。
func choose(i: int, team: Array, rng: RandomNumberGenerator) -> Dictionary:
	var o: Dictionary = story_of(story["id"])["options"][i]
	var a: String = story["a"]
	var b: String = story["b"]
	var g := grade(o, a)
	var fx: Dictionary = o.get("fx", {})
	var good := g != "bad"
	var out := {"grade": g, "text": text(o[g]), "a": a, "b": b, "moods": {}, "points": [], "coins": 0, "keep": "", "level": 0, "level_b": 0, "learned": not met.has(a), "more": false}
	var before := {}
	for id: String in team + [a, b]:
		before[id] = growth.mood(id)
	growth.set_mood(a, growth.mood(a) + int(MOOD[g]) + (int(fx.get("mood", 0)) if good else 0))
	if good and b != "":
		growth.set_mood(b, growth.mood(b) + int(fx.get("mood_b", 0)))
		out["level_b"] = _befriend(b, 1, out)
	if good and fx.has("team"):
		var down := team.filter(func(id: String) -> bool: return id != a and id != b and growth.mood(id) < 1)
		for _n in 2 * int(fx["team"]):
			if not down.is_empty():
				var id: String = down.pop_at(rng.randi() % down.size())
				growth.set_mood(id, growth.mood(id) + 1)
	if good and fx.has("points"):
		out["points"].append(_practice(a, int(fx["points"])))
	if good:
		out["coins"] = int(fx.get("coins", 0))
	if fx.has("keep") and not fx["keep"] in keepsakes:
		keepsakes.append(fx["keep"])
		out["keep"] = fx["keep"]
	if fx.has("next"):
		pending.append({"id": fx["next"], "a": a, "wait": CHAIN_WAIT})
		out["more"] = true
	met[a] = true
	var was := int(trust.get(a, 0))
	out["level"] = _befriend(a, int(TRUST[g]), out)
	out["trust"] = [was, trust[a]]
	_sync_loyal()
	for id: String in before:
		if id != "" and growth.mood(id) != int(before[id]):
			out["moods"][id] = [before[id], growth.mood(id)]
	story = {}
	return out


## 不經過故事直接加交情（贏球禮物、賽前約定），也可以順便給最弱的能力 points 點修煉點。回傳 {"level"（剛升到的等級，0 = 沒升）, "points"}。
func gift(id: String, n: int, points := 0) -> Dictionary:
	var out := {"points": []}
	if points > 0:
		out["points"].append(_practice(id, points))
	out["level"] = _befriend(id, n, out)
	_sync_loyal()
	return out


## 加交情，升級就送修煉點（記在 out["points"]）。回傳剛升到的等級，沒升是 0。
func _befriend(id: String, n: int, out: Dictionary) -> int:
	var lv := level(id)
	trust[id] = int(trust.get(id, 0)) + n
	if level(id) == lv:
		return 0
	out["points"].append(_practice(id, int(LEVELS[level(id) - 1]["points"])))
	return level(id)


## 練最弱、還沒到上限的一項能力。
func _practice(id: String, n: int) -> Dictionary:
	var c := Rules.card(id)
	var key := "bat" if Rules.is_batter(c) else "pit"
	var best := -1
	for i in 5:
		if not growth.stat(id, key, i)["max"] and (best < 0 or float(c[key][i]) < float(c[key][best])):
			best = i
	if best < 0:
		return {"id": id, "name": "", "gained": 0, "ups": 0}
	var got := growth.practice(id, key, best, n)
	return {"id": id, "name": (Rules.Data.BAT_STATS if key == "bat" else Rules.Data.PIT_STATS)[best], "gained": got["gained"], "ups": got["ups"]}


## 死忠的球員調子不會低於普通。
func _sync_loyal() -> void:
	growth.loyal = {}
	for id: String in trust:
		if level(id) >= LEVELS.size():
			growth.loyal[id] = true
			growth.set_mood(id, growth.mood(id))


## 球員離隊：正在等的故事有他就取消，之後的故事由隊友接手。
func forget(id: String) -> void:
	if id in story.values():
		story = {}


# ---------------------------------------------------------------- 存檔

func write(f: ConfigFile) -> void:
	for k: String in ["trust", "met", "keepsakes", "story", "pending", "invites", "recent", "quiet"]:
		f.set_value("clubhouse", k, get(k))


## 只收認得的、格式正確的資料，其餘丟掉。要在 growth.read() 之後呼叫。
func read(f: ConfigFile) -> void:
	var saved := func(k: String, fallback: Variant) -> Variant:
		var v: Variant = f.get_value("clubhouse", k, fallback)
		return v if typeof(v) == typeof(fallback) else fallback
	var known := func(id: Variant) -> bool: return id is String and not Rules.card(id).is_empty()
	trust = {}
	met = {}
	var t: Dictionary = saved.call("trust", {})
	for id: Variant in t:
		if known.call(id) and t[id] is int:
			trust[id] = maxi(0, t[id])
	for id: Variant in saved.call("met", {}):
		if known.call(id):
			met[id] = true
	keepsakes = []
	for k: Variant in saved.call("keepsakes", []):
		if Data.KEEPSAKES.has(k) and not k in keepsakes:
			keepsakes.append(k)
	recent = saved.call("recent", []).filter(func(id: Variant) -> bool: return id is String)
	invites = clampi(saved.call("invites", 0), 0, MAX_INVITES)
	quiet = maxi(0, saved.call("quiet", 0))
	story = {}
	var s: Dictionary = saved.call("story", {})
	if s.get("id") is String and s.get("b") is String and known.call(s.get("a")):
		var def := story_of(s["id"])
		if not def.is_empty() and (known.call(s["b"]) or not def.get("two", false)):
			story = {"id": s["id"], "a": s["a"], "b": s["b"]}
	pending = []
	for p: Variant in saved.call("pending", []):
		if p is Dictionary and p.get("id") is String and not story_of(p["id"]).is_empty() and known.call(p.get("a")) and p.get("wait") is int:
			pending.append({"id": p["id"], "a": p["a"], "wait": p["wait"]})
	_sync_loyal()
