extends "res://scripts/modes/session.gd"
## 闖關模式裡的一場比賽：把 Tour 的強化和對手花招變成 main.gd 看得懂的規則。

const Tour := preload("res://scripts/modes/tour.gd")
const StarTeam := preload("res://scripts/modes/star_team.gd")

var tour: Tour
var result := 0
var _streak := 0          # 連續安打


func _init(p_tour: Tour) -> void:
	tour = p_tour
	rules = tour.rules()


func opponent() -> int:
	return tour.stage()["opp"]


func innings() -> int:
	return tour.stage()["innings"]


func park() -> int:
	return tour.stage()["park"]


func team() -> Dictionary:
	return StarTeam.make() if tour.is_boss() else {}


func cpu_mods() -> Dictionary:
	var m := tour.cpu_mods()
	m["velo"] = float(m["velo"]) * float(rules.get("cpu_velo", 1.0))
	return m


func setup(game: GameState) -> Dictionary:
	counts = {}
	finished = false
	success = false
	_streak = 0
	game.score = [int(tour.twist().get("runs", 0)), int(rules.get("head_start", 0.0))]
	# 開賽前的分數記在第一局，兩隊的逐局比分才會跟總分一樣
	game.line = [[game.score[0]], []]
	return super(game)


func start_half(game: GameState) -> void:
	if game.top:
		return
	if game.inning == 1:
		game.line[GameState.HOME][0] += int(rules.get("head_start", 0.0))
	var ghost := mini(int(rules.get("ghost", 0.0)), 2)
	if ghost > 0:
		game.bases[ghost - 1] = posmod(game.current_batter() - 1, 9)
	_streak = 0


func tally(key: String, n := 1) -> void:
	super(key, n)


func batting_result(is_hit: bool) -> void:
	_streak = _streak + 1 if is_hit else 0


func hitter_boost(game: GameState) -> Dictionary:
	var out := {"power": 1.0 + float(rules.get("rally", 0.0)) * _streak, "contact": 1.0}
	if game.score[GameState.HOME] < game.score[GameState.AWAY]:
		var b := float(rules.get("behind", 0.0))
		out["power"] *= 1.0 + 0.04 * b
		out["contact"] *= 1.0 + 0.15 * b
	return out


func finish(game: GameState) -> void:
	finished = true
	result = game.result()
	success = result > 0


func intro() -> Array:
	var t := tour.twist()
	var name := "第 %d 關" % (int(tour.run["stage"]) + 1)
	if tour.is_boss():
		return ["魔王關", "九位明星球員卡組成的銀河隊，%d 局決勝！" % innings()]
	return [name, "%d 局決勝%s" % [innings(), "　對手花招：%s" % t["name"] if not t.is_empty() else ""]]


func goal_text() -> String:
	return "闖關 %d / %d　%s" % [int(tour.run["stage"]) + 1, Tour.STAGES.size(), "♥".repeat(int(tour.run["hearts"]))]
