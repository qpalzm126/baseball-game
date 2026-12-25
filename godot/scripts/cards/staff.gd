extends RefCounted
## 教練團：花球探幣聘請教練，最多同時兩位上工，隨時可以換。每位有好處也有代價，所以要看球隊需要什麼。純邏輯。
## Roster 持有一份，效果由 Roster 的 apply_staff() 分給成長、休息室和比賽能力。

const MAX_ACTIVE := 2

## fx 的 key：
## bat_points／pit_points：五項修煉點倍率。bat／pit：全隊能力加減。win_coins／loss_coins：比賽球探幣倍率。
## treat：請吃雞排的價錢。comfort：賽後調子下滑時有多少機率被攔下來。offers：贏球時多幾張卡可以挑。bond：羈絆一場算幾場。invites：每場比賽多幾次邀約。
const COACHES := [
	{"id": "chicken", "name": "雞排店老闆", "face": "雞", "color": Color("f59e0b"), "cost": 150, "good": "請吃雞排只要 10 幣，賽後調子下滑有一半會被攔下來", "bad": "全隊腳程 -2，大家都吃太飽",
		"fx": {"treat": 10, "comfort": 0.5, "bat": [0, 0, -2, 0, 0]}, "won": ["今天的油，香！", "贏球的雞排，不用加胡椒。"], "lost": ["來，先吃再說。", "輸球不可怕，涼掉的雞排才可怕。"]},
	{"id": "math", "name": "退休數學老師", "face": "數", "color": Color("60a5fa"), "cost": 250, "good": "接觸、控球、變化的修煉點 1.6 倍", "bad": "力量、球速的修煉點只有 0.7 倍",
		"fx": {"bat_points": [0.7, 1.6, 1.0, 1.0, 1.0], "pit_points": [0.7, 1.6, 1.6, 1.0, 1.0]}, "won": ["機率站在算過的人這邊。", "這題，全班答對。"], "lost": ["回家把這場寫三遍。", "錯在第幾步，自己圈出來。"]},
	{"id": "gym", "name": "健身房老闆", "face": "壯", "color": Color("ef4444"), "cost": 250, "good": "力量、球速、球質的修煉點 1.6 倍", "bad": "接觸、控球的修煉點只有 0.7 倍",
		"fx": {"bat_points": [1.6, 0.7, 1.0, 1.0, 1.0], "pit_points": [1.6, 0.7, 1.0, 1.0, 1.6]}, "won": ["再一下！最後一下！再一下！", "這就是深蹲的力量！"], "lost": ["輸了？加練腿！", "肌肉不會背叛你，比分會。"]},
	{"id": "dance", "name": "廣場舞隊長", "face": "舞", "color": Color("f472b6"), "cost": 300, "good": "羈絆加深的速度變兩倍，全隊守備 +2", "bad": "全隊力量 -2，手都舉痠了",
		"fx": {"bond": 2, "bat": [-2, 0, 0, 2, 0]}, "won": ["一二三四，左邊的跟上！", "默契就是一起跳出來的！"], "lost": ["拍子亂了，重來一次。", "明天早上六點，公園集合。"]},
	{"id": "gamer", "name": "電競選手", "face": "電", "color": Color("a78bfa"), "cost": 350, "good": "全隊接觸 +4", "bad": "全隊腳程、傳球 -3，平常只動手指",
		"fx": {"bat": [0, 4, -3, 0, -3]}, "won": ["好打，下一場。", "反應時間，零點一五秒。"], "lost": ["剛剛網路有點卡。", "這版本球棒太弱。"]},
	{"id": "trucker", "name": "長途貨車司機", "face": "車", "color": Color("22c55e"), "cost": 300, "good": "投手體力 +8、球質 +2", "bad": "投手球速 -2，安全駕駛最重要",
		"fx": {"pit": [-2, 0, 0, 8, 2]}, "won": ["順順開，就到了。", "這趟沒有塞車。"], "lost": ["前面有事故，繞路就好。", "累了就停休息站，不要硬撐。"]},
	{"id": "temple", "name": "廟公", "face": "籤", "color": Color("fbbf24"), "cost": 400, "good": "贏球時多一張球員卡可以挑", "bad": "贏球的球探幣少 20%，要添香油錢",
		"fx": {"offers": 1, "win_coins": 0.8}, "won": ["上上籤，我早就說了。", "記得來還願。"], "lost": ["這支籤，我們再抽一次。", "神明說，要先練打擊。"]},
	{"id": "listener", "name": "便利商店店員", "face": "店", "color": Color("5eead4"), "cost": 200, "good": "每場比賽多一次邀約，球員最愛找他聊天", "bad": "輸球的球探幣少一半，都拿去買飲料了",
		"fx": {"invites": 1, "loss_coins": 0.5}, "won": ["第二件六折，要慶祝嗎？", "歡迎光臨，冠軍隊伍。"], "lost": ["需要加熱嗎？我是說心情。", "要不要坐一下，外面在下雨。"]},
	{"id": "actuary", "name": "精算師", "face": "算", "color": Color("94a3b8"), "cost": 450, "good": "贏球的球探幣多 40%", "bad": "所有修煉點少 15%，訓練經費被砍了",
		"fx": {"win_coins": 1.4, "bat_points": [0.85, 0.85, 0.85, 0.85, 0.85], "pit_points": [0.85, 0.85, 0.85, 0.85, 0.85]}, "won": ["本季獲利，符合預期。", "這場勝利的投資報酬率很好。"], "lost": ["虧損在可控範圍內。", "建議減少出局數。"]},
]

var hired: Array = []            # 聘過的教練 id
var active: Array = []           # 正在上工的，最多 MAX_ACTIVE 位


static func coach(id: String) -> Dictionary:
	for c: Dictionary in COACHES:
		if c["id"] == id:
			return c
	return {}


## 聘請：有空位就馬上上工。付錢由呼叫的人處理。
func hire(id: String) -> bool:
	if coach(id).is_empty() or id in hired:
		return false
	hired.append(id)
	if active.size() < MAX_ACTIVE:
		active.append(id)
	return true


## 上工或休息。名額滿了就換掉比較早上工的那一位。
func toggle(id: String) -> void:
	if id in active:
		active.erase(id)
	elif id in hired:
		if active.size() >= MAX_ACTIVE:
			active.pop_front()
		active.append(id)


func _all(key: String) -> Array:
	return active.map(func(id: String) -> Dictionary: return coach(id)["fx"]).filter(func(fx: Dictionary) -> bool: return fx.has(key)).map(func(fx: Dictionary) -> Variant: return fx[key])


## 能力加減或邀約這種「加起來」的效果。
func total(key: String) -> int:
	return _all(key).reduce(func(a: int, b: int) -> int: return a + b, 0)


## 機率：兩位都有時取比較高的。
func total_chance(key: String) -> float:
	return _all(key).reduce(func(a: float, b: float) -> float: return maxf(a, b), 0.0)


## 倍率這種「乘起來」的效果。
func mult(key: String) -> float:
	return _all(key).reduce(func(a: float, b: float) -> float: return a * b, 1.0)


## 全隊能力加減，key 是 bat 或 pit。
func bonus(key: String) -> Array:
	return range(5).map(func(i: int) -> int: return _all(key).reduce(func(a: int, b: Array) -> int: return a + int(b[i]), 0))


## 五項修煉點倍率，key 是 bat 或 pit。
func point_mults(key: String) -> Array:
	return range(5).map(func(i: int) -> float: return _all(key + "_points").reduce(func(a: float, b: Array) -> float: return a * float(b[i]), 1.0))


## 賽後的一句話：{"name", "text", "color"}，沒有教練上工就是空的。
func comment(won: bool, rng: RandomNumberGenerator) -> Dictionary:
	if active.is_empty():
		return {}
	var c := coach(active[rng.randi() % active.size()])
	var lines: Array = c["won" if won else "lost"]
	return {"name": c["name"], "text": lines[rng.randi() % lines.size()], "color": c["color"]}


func write(f: ConfigFile) -> void:
	f.set_value("staff", "hired", hired)
	f.set_value("staff", "active", active)


func read(f: ConfigFile) -> void:
	var h: Variant = f.get_value("staff", "hired", [])
	var a: Variant = f.get_value("staff", "active", [])
	hired = []
	active = []
	for id: Variant in h if h is Array else []:
		if id is String and not coach(id).is_empty() and not id in hired:
			hired.append(id)
	for id: Variant in a if a is Array else []:
		if id in hired and not id in active and active.size() < MAX_ACTIVE:
			active.append(id)
