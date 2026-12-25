extends "res://scripts/modes/session.gd"
## 一個挑戰關卡：半局以內的情境，資料見 challenge_data.gd。

const Data := preload("res://scripts/modes/challenge_data.gd")
const NAMES := {"runs": "得分", "outs": "出局", "hits": "安打", "hr": "全壘打", "k": "三振", "sb": "盜壘", "bunts": "觸擊"}

var def: Dictionary
var _base_runs := 0
var _base_outs := 0


func _init(p_def: Dictionary) -> void:
	def = p_def


func opponent() -> int:
	return def["opp"]


func innings() -> int:
	return def.get("innings", 3)


func setup(game: GameState) -> Dictionary:
	counts = {}
	finished = false
	success = false
	game.inning = def.get("inning", 1)
	game.top = not def["bat"]
	game.outs = def.get("outs", 0)
	game.score.assign(def.get("score", [0, 0]))
	game.line = [_spread(game.score[0], game.inning), _spread(game.score[1], game.inning - (1 if game.top else 0))]
	var team := game.batting_team()
	var start: int = def.get("start", 0)
	game.lineup_pos[team] = start
	# 壘上的人是前面幾棒：越前面的棒次在越前面的壘
	var who := start
	var bases: Array = def.get("bases", [0, 0, 0])
	for b in 3:
		if bases[b]:
			who = posmod(who - 1, 9)
			game.bases[b] = who
	_base_runs = game.score[team]
	_base_outs = game.outs
	return {"balls": 0, "strikes": 0}


## 已經得到的分數攤在前面幾局，記分表才對得起來。
static func _spread(runs: int, innings_played: int) -> Array:
	var out := []
	for i in maxi(innings_played, 0):
		out.append(0)
	if not out.is_empty():
		for i in runs:
			out[(i * 3) % maxi(1, out.size() - 1)] += 1
	return out


func guests(game: GameState) -> Dictionary:
	var out := {}
	var start: int = def.get("start", 0)
	var ids: Array = def.get("guests", [])
	for i in ids.size():
		out[(start + i) % 9] = ids[i]
	if def.has("runner"):
		for b in game.bases:
			if b >= 0:
				out[b] = def["runner"]
	if def.has("pit"):
		out["pit"] = def["pit"]
	return out


func stat(key: String) -> int:
	if key == "reach":
		return stat("hits") + stat("bb") + stat("hbp") + stat("errors")
	return int(counts.get(key, 0))


func update(game: GameState) -> void:
	if finished:
		return
	counts["runs"] = game.score[game.batting_team()] - _base_runs
	counts["outs"] = mini(game.outs, 3) - _base_outs
	var goal: Dictionary = def["goal"]
	var met := goal.keys().all(func(k: String) -> bool: return stat(k) >= int(goal[k]))
	if _any(def.get("fail", {})):
		finished = true
	elif met:
		finished = true
		success = true
	elif _any(def.get("limit", {})) or game.half_over():
		finished = true


func _any(conds: Dictionary) -> bool:
	return conds.keys().any(func(k: String) -> bool: return stat(k) >= int(conds[k]))


## 三個條件各自有沒有達到（第一個是過關）。
func stars() -> Array[bool]:
	var out: Array[bool] = [success]
	for s: Array in def["stars"]:
		var v := stat(s[0])
		out.append(success and (v <= int(s[2]) if s[1] == "<=" else v >= int(s[2])))
	return out


func intro() -> Array:
	return [def["name"], def["desc"]]


func goal_text() -> String:
	var parts: Array[String] = []
	for k: String in def["goal"]:
		parts.append("%s %d / %d" % [NAMES[k], stat(k), int(def["goal"][k])])
	return "目標　" + "　".join(parts)
