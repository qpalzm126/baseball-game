extends RefCounted
## 球季模式：五隊雙循環（自己打 8 場），前兩名打三戰兩勝的總冠軍賽。整季存在 Progress 裡，隨時可以離開。

const Progress := preload("res://scripts/modes/progress.gd")

const TEAMS := 5
const ME := 4                    # 0–3 是 main.gd 的 OPPONENTS
const ROUNDS := 10               # 雙循環，每隊輪空兩次
const INNINGS := 3
const FINAL_WINS := 2
const MAX_LEVEL := 6
## 後半季到對手的主場比賽：Parks.LIST 的索引，順序同 OPPONENTS。
const HOME_PARKS := [1, 2, 3, 4]
const FINAL_PARK := 1

var progress: Progress
var run := {}                    # 空的 = 沒有進行中的球季


func _init(p_progress: Progress) -> void:
	progress = p_progress
	var saved: Variant = progress.file.get_value("season", "run", {})
	if saved is Dictionary and saved.has_all(["day", "rounds", "table", "power", "guests", "phase", "final", "foe", "stats", "level", "last"]):
		run = saved


func active() -> bool:
	return not run.is_empty()


func titles() -> int:
	return int(progress.file.get_value("season", "titles", 0))


## 拿過幾次冠軍，對手就強幾級。guests：四隊後半季各自補強的明星卡 id。
func start(rng: RandomNumberGenerator, guests: Array) -> void:
	var rounds := []
	for _leg in 2:
		var order := range(TEAMS)
		while not order.is_empty():
			rounds.append(order.pop_at(rng.randi() % order.size()))
	var table := []
	for _t in TEAMS:
		table.append([0, 0, 0, 0, 0])
	run = {"day": 0, "rounds": rounds, "table": table, "power": range(4).map(func(_i: int) -> float: return rng.randf_range(-0.12, 0.12)),
		"guests": guests, "phase": "regular", "final": [0, 0], "foe": -1, "stats": {}, "level": mini(titles(), MAX_LEVEL), "last": []}
	_skip_byes(rng)
	_save()


## 第 r 種對戰組合：編號相加除以 5 餘 r 的兩隊對打，剛好一隊輪空。
static func pairs(r: int) -> Array:
	var out := []
	for a in TEAMS:
		var b := posmod(r - a, TEAMS)
		if a < b:
			out.append([a, b])
	return out


static func foe_in(r: int) -> int:
	return posmod(r - ME, TEAMS)


## 下一場的對手（OPPONENTS 的索引）。
func opponent() -> int:
	return int(run["foe"]) if run["phase"] == "final" else foe_in(int(run["rounds"][int(run["day"])]))


func second_half() -> bool:
	return run["phase"] == "final" or int(run["day"]) >= TEAMS


func guest() -> String:
	return str(run["guests"][opponent()]) if second_half() else ""


func park() -> int:
	if run["phase"] == "final":
		return FINAL_PARK
	return HOME_PARKS[opponent()] if second_half() else 0


## 自己已經打了幾場例行賽。
func played() -> int:
	var row: Array = run["table"][ME]
	return int(row[0]) + int(row[1]) + int(row[2])


func cpu_mods() -> Dictionary:
	return stronger(0.6 * int(run["level"]) + (0.8 if run["phase"] == "final" else 0.0))


## 對手整體變強的倍率（乘在球隊的 mods 上），up 每 1 大約是一個球季等級的 1.7 倍。一般比賽的強敵等級也用這個。
static func stronger(up: float) -> Dictionary:
	return {"eye": 1.0 + 0.03 * up, "contact": 1.0 + 0.012 * up, "power": 1.0 + 0.008 * up, "velo": 1.0 + 0.006 * up, "control": 1.0 / (1.0 + 0.08 * up)}


static func rate(row: Array) -> float:
	var n := int(row[0]) + int(row[1]) + int(row[2])
	return (float(row[0]) + 0.5 * float(row[2])) / n if n > 0 else 0.0


## 排名：勝率，再比得失分差。
func standings() -> Array:
	var ids := range(TEAMS)
	var table: Array = run["table"]
	ids.sort_custom(func(a: int, b: int) -> bool:
		var ra := rate(table[a])
		var rb := rate(table[b])
		if not is_equal_approx(ra, rb):
			return ra > rb
		var da := int(table[a][3]) - int(table[a][4])
		var db := int(table[b][3]) - int(table[b][4])
		return da > db if da != db else a > b)
	return ids


## 自己這場打完。score = [對手, 我]，lines = [[卡片 id, 本場成績]…]。
## 回傳 {"over", "champion"（自己奪冠）, "winner", "clinched"（剛打進總冠軍賽）, "rank"（例行賽名次）}。
func report(score: Array, lines: Array, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"over": false, "champion": false, "winner": -1, "clinched": false, "rank": 0}
	for l: Array in lines:
		var total: Dictionary = run["stats"].get(l[0], {})
		for k: String in l[1]:
			total[k] = int(total.get(k, 0)) + int(l[1][k])
		run["stats"][l[0]] = total
	run["last"] = [[opponent(), ME, score[0], score[1]]]
	if run["phase"] == "final":
		if score[1] != score[0]:     # 平手重打
			run["final"][1 if score[1] > score[0] else 0] += 1
		if int(run["final"][1]) >= FINAL_WINS or int(run["final"][0]) >= FINAL_WINS:
			out["over"] = true
			out["champion"] = int(run["final"][1]) >= FINAL_WINS
			out["winner"] = ME if out["champion"] else int(run["foe"])
	else:
		_result(opponent(), ME, score[0], score[1])
		_others(int(run["rounds"][int(run["day"])]), rng)
		run["day"] = int(run["day"]) + 1
		_skip_byes(rng)
		if int(run["day"]) >= ROUNDS:
			var top := standings()
			if ME in top.slice(0, 2):
				run["phase"] = "final"
				run["foe"] = top[0] if top[1] == ME else top[1]
				out["clinched"] = true
			else:
				out["over"] = true
				out["winner"] = top[0] if rng.randf() < 0.55 else top[1]
	out["rank"] = standings().find(ME) + 1
	if out["champion"]:
		progress.file.set_value("season", "titles", titles() + 1)
	if out["over"]:
		progress.file.set_value("season", "played", int(progress.file.get_value("season", "played", 0)) + 1)
		run = {}
	_save()
	return out


func abandon() -> void:
	run = {}
	_save()


## 輪到自己輪空就直接跳過，其他隊照打。
func _skip_byes(rng: RandomNumberGenerator) -> void:
	while int(run["day"]) < ROUNDS and foe_in(int(run["rounds"][int(run["day"])])) == ME:
		_others(int(run["rounds"][int(run["day"])]), rng)
		run["day"] = int(run["day"]) + 1


func _others(r: int, rng: RandomNumberGenerator) -> void:
	for p: Array in pairs(r):
		if ME in p:
			continue
		var win_a := rng.randf() < 0.5 + float(run["power"][p[0]]) - float(run["power"][p[1]])
		var low := rng.randi() % 4
		var high := low + 1 + rng.randi() % 3
		_result(p[0], p[1], high if win_a else low, low if win_a else high)
		run["last"].append([p[0], p[1], high if win_a else low, low if win_a else high])


func _result(a: int, b: int, ra: int, rb: int) -> void:
	for s: Array in [[a, ra, rb], [b, rb, ra]]:
		var row: Array = run["table"][s[0]]
		row[0 if s[1] > s[2] else (1 if s[1] < s[2] else 2)] += 1
		row[3] += s[1]
		row[4] += s[2]


## 球季個人成績，最好的排前面：[{"id", "ab", "hits", "hr", "bb"…}]。
static func leaders(stats: Dictionary) -> Array:
	var out := stats.keys().map(func(id: String) -> Dictionary: return {"id": id}.merged(stats[id]))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _worth(a) > _worth(b))
	return out


static func _worth(s: Dictionary) -> float:
	return int(s.get("hits", 0)) * 1.0 + int(s.get("hr", 0)) * 3.0 + int(s.get("bb", 0)) * 0.6 - (int(s.get("ab", 0)) - int(s.get("hits", 0))) * 0.15


func _save() -> void:
	progress.file.set_value("season", "run", run)
	progress.save()
