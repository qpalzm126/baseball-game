extends RefCounted
## 一場比賽的狀態：局數、上下半、出局、球數、壘上跑者、比分與逐局比分。
## 玩家固定是主隊（後攻）：上半局投球、下半局打擊。

const AWAY := 0
const HOME := 1

var innings := 3
var inning := 1
var top := true
var outs := 0
var balls := 0
var strikes := 0
## 壘上的跑者：索引 0 = 一壘、1 = 二壘、2 = 三壘；值是跑者在打線中的棒次，-1 = 空壘。
var bases: Array[int] = [-1, -1, -1]
var score: Array[int] = [0, 0]
var hits: Array[int] = [0, 0]
var errors: Array[int] = [0, 0]
var line: Array = [[], []]       # 每局得分
var lineup_pos: Array[int] = [0, 0]
var game_over := false


func _init(p_innings := 3) -> void:
	innings = p_innings
	line = [[0], []]


func batting_team() -> int:
	return AWAY if top else HOME


func fielding_team() -> int:
	return HOME if top else AWAY


func player_batting() -> bool:
	return not top


func current_batter() -> int:
	return lineup_pos[batting_team()]


func runners_on() -> int:
	var n := 0
	for b in bases:
		if b >= 0:
			n += 1
	return n


## 球數進到下一位打者。
func next_batter() -> void:
	var t := batting_team()
	lineup_pos[t] = (lineup_pos[t] + 1) % 9
	balls = 0
	strikes = 0


func add_runs(n: int) -> void:
	if n <= 0:
		return
	var t := batting_team()
	score[t] += n
	while line[t].size() < inning:
		line[t].append(0)
	line[t][inning - 1] += n


## 四壞球或觸身球：只有被迫進壘的跑者往前推。回傳得分數。
func walk() -> int:
	var runs := 0
	var batter := current_batter()
	if bases[0] >= 0:
		if bases[1] >= 0:
			if bases[2] >= 0:
				runs = 1
			bases[2] = bases[1]
		bases[1] = bases[0]
	bases[0] = batter
	add_runs(runs)
	return runs


## 套用一個打進場內的結果。new_bases 是比賽結束後各壘的跑者（棒次），runs 是得分。
func apply_play(new_outs: int, runs: int, new_bases: Array[int], is_hit: bool, is_error: bool) -> void:
	outs += new_outs
	add_runs(runs)
	if outs < 3:
		bases = new_bases.duplicate()
	if is_hit:
		hits[batting_team()] += 1
	if is_error:
		errors[fielding_team()] += 1


## 這個半局是不是已經結束（三出局，或最後一局主隊再見得分）。
func half_over() -> bool:
	return outs >= 3 or walkoff()


func walkoff() -> bool:
	return not top and inning >= innings and score[HOME] > score[AWAY]


## 換局。回傳 false 代表比賽結束（不需要再打下一個半局）。
func end_half() -> bool:
	outs = 0
	balls = 0
	strikes = 0
	bases = [-1, -1, -1]
	if walkoff():
		game_over = true
		return false
	if top:
		# 最後一局上半結束主隊已經領先：下半局不用打
		if inning >= innings and score[HOME] > score[AWAY]:
			game_over = true
			return false
		top = false
		line[HOME].append(0)
		return true
	if inning >= innings and score[HOME] != score[AWAY]:
		game_over = true
		return false
	if inning >= max_innings():
		game_over = true
		return false
	inning += 1
	top = true
	line[AWAY].append(0)
	return true


## 延長賽上限：超過就以和局結束。
func max_innings() -> int:
	return innings + 3


## 比賽結果：1 = 玩家（主隊）贏，-1 = 輸，0 = 和局。
func result() -> int:
	return signi(score[HOME] - score[AWAY])
