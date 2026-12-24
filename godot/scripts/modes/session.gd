extends RefCounted
## 特殊模式的一場比賽（挑戰關卡、闖關）。main.gd 只透過這個介面詢問：
## 開局長什麼樣子（setup）、比賽中多乘哪些倍率（rules）、什麼時候算結束（update）。

const GameState := preload("res://scripts/sim/game_state.gd")

## 倍率與規則，用到的 key 列在 scripts/modes/rules.gd。
var rules := {}
## 這場累計的數字：pa、ab、hits、hr、k、bb、hbp、pitches、perfect、sb、xbh、dp、bunts、runs、outs。
var counts := {}
var finished := false
var success := false


func opponent() -> int:
	return 0


func innings() -> int:
	return 3


## 開局：回傳 {"balls", "strikes"}，game 直接改。
func setup(_game: GameState) -> Dictionary:
	return {"balls": 0, "strikes": 0}


## 客串球員：打序索引 → 卡片 id；投手用 "pit"。
func guests(_game: GameState) -> Dictionary:
	return {}


func tally(key: String, n := 1) -> void:
	counts[key] = int(counts.get(key, 0)) + n


## 每一球、每個 play 結算之後呼叫，決定 finished / success。
func update(_game: GameState) -> void:
	pass


## 開場的大字與說明。
func intro() -> Array:
	return ["PLAY BALL!", ""]


## 比賽中顯示的目標，空字串 = 不顯示。
func goal_text() -> String:
	return ""
