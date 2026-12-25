extends RefCounted
## 球員圖鑑：每張卡三個印章（收藏到、一起打過球、成為麻吉），印章越多圖鑑等級越高；湊齊一組卡有獎金。純邏輯。
## 印章都是從 Roster 現有的資料算出來的，只有「領過哪些獎勵」要存。

const Rules := preload("res://scripts/cards/card_rules.gd")

const STAMPS := ["收藏", "出賽", "麻吉"]
const STAMP_GAMES := 5           # 出賽幾場蓋第二個章
const STAMP_TRUST := 2           # 交情幾級蓋第三個章（clubhouse.gd 的 LEVELS）
## 圖鑑等級：要幾個印章、獎金。每一級讓上場拿的修煉點多 RANK_BONUS。
const RANKS := [[22, 100], [34, 150], [48, 250], [62, 400], [78, 600], [96, 1000]]
const RANK_BONUS := 0.05

## 主題組合：收藏到全部的卡就能領獎金。
const SETS := [
	{"id": "tw", "name": "寶島全員到齊", "league": "TW", "coins": 300},
	{"id": "jp", "name": "東瀛全員到齊", "league": "JP", "coins": 300},
	{"id": "us", "name": "美洲全員到齊", "league": "US", "coins": 300},
	{"id": "ssr", "name": "夢幻三巨頭", "rarity": "SSR", "coins": 400},
	{"id": "power", "name": "把球打不見的人", "key": "bat", "stat": 0, "min": 86, "coins": 250},
	{"id": "speed", "name": "超速罰單收集者", "key": "bat", "stat": 2, "min": 72, "coins": 200},
	{"id": "glove", "name": "手套會自己動", "key": "bat", "stat": 3, "min": 82, "coins": 200},
	{"id": "heat", "name": "測速槍冒煙", "key": "pit", "stat": 0, "min": 90, "coins": 250},
	{"id": "control", "name": "投到蚊子身上", "key": "pit", "stat": 1, "min": 80, "coins": 200},
]


static func set_cards(s: Dictionary) -> Array:
	return Rules.Data.CARDS.filter(func(c: Dictionary) -> bool:
		if s.has("league"):
			return c["league"] == s["league"]
		if s.has("rarity"):
			return Rules.rarity_of(c) == s["rarity"]
		return c.has(s["key"]) and int(c[s["key"]][s["stat"]]) >= int(s["min"])).map(func(c: Dictionary) -> String: return c["id"])


## roster 是 Roster（互相 preload 會循環，所以不寫型別）。
static func games(roster: RefCounted, id: String) -> int:
	return maxi(int(roster.growth.career_of(id, "bat").get("game", 0)), int(roster.growth.career_of(id, "pit").get("game", 0)))


## 三個印章蓋了沒。沒收藏到的卡（自由模式借用的）都不算。
static func stamps(roster: RefCounted, id: String) -> Array:
	var own: bool = roster.owned.has(id)
	return [own, own and games(roster, id) >= STAMP_GAMES, own and roster.clubhouse.level(id) >= STAMP_TRUST]


static func total(roster: RefCounted) -> int:
	var n := 0
	for c: Dictionary in Rules.Data.CARDS:
		n += stamps(roster, c["id"]).count(true)
	return n


static func rank(roster: RefCounted) -> int:
	var n := total(roster)
	return RANKS.filter(func(r: Array) -> bool: return n >= int(r[0])).size()


## 上場拿的修煉點倍率。
static func practice_mult(roster: RefCounted) -> float:
	return 1.0 + RANK_BONUS * rank(roster)


## 可以領的獎勵（"rank1"… 和 "set_xx"），還沒領過的。
static func claimable(roster: RefCounted) -> Array:
	var out := []
	for i in rank(roster):
		out.append("rank%d" % (i + 1))
	for s: Dictionary in SETS:
		if set_cards(s).all(func(id: String) -> bool: return roster.owned.has(id)):
			out.append("set_" + str(s["id"]))
	return out.filter(func(k: String) -> bool: return not k in roster.album_claimed)


## 領一個獎勵，回傳球探幣（不能領就是 0）。存檔和給錢由呼叫的人處理。
static func claim(roster: RefCounted, key: String) -> int:
	if not key in claimable(roster):
		return 0
	roster.album_claimed.append(key)
	return reward(key)


static func reward(key: String) -> int:
	for i in RANKS.size():
		if key == "rank%d" % (i + 1):
			return RANKS[i][1]
	for s: Dictionary in SETS:
		if key == "set_" + str(s["id"]):
			return s["coins"]
	return 0
