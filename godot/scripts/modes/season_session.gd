extends "res://scripts/modes/session.gd"
## 球季模式裡的一場比賽。

const Season := preload("res://scripts/modes/season.gd")

var season: Season
var result := 0


func _init(p_season: Season) -> void:
	season = p_season


func opponent() -> int:
	return season.opponent()


func innings() -> int:
	return Season.INNINGS


func park() -> int:
	return season.park()


func guest() -> String:
	return season.guest()


func cpu_mods() -> Dictionary:
	return season.cpu_mods()


func setup(game: GameState) -> Dictionary:
	counts = {}
	finished = false
	success = false
	return super(game)


func finish(game: GameState) -> void:
	finished = true
	result = game.result()
	success = result > 0


func intro() -> Array:
	if season.run["phase"] == "final":
		var f: Array = season.run["final"]
		return ["總冠軍賽", "第 %d 戰　系列賽 %d 勝 %d 敗，先拿 %d 勝奪冠" % [int(f[0]) + int(f[1]) + 1, f[1], f[0], Season.FINAL_WINS]]
	return ["例行賽第 %d 場" % (season.played() + 1), "目前排名第 %d" % (season.standings().find(Season.ME) + 1)]


func goal_text() -> String:
	if season.run["phase"] == "final":
		return "總冠軍賽　%d 勝 %d 敗" % [season.run["final"][1], season.run["final"][0]]
	return "球季　第 %d / 8 場" % (season.played() + 1)
