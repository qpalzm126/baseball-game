extends RefCounted
## 打擊的兩個策略玩法，只做計算：
## 專注力——選球、打到球會集氣，滿了可以讓下一球變慢動作；
## 猜球——投球前先猜球路，猜中那一球更好打、打得更遠，猜錯就比較難打。

const SLOW := 0.5              # 專注時的時間倍率
const GAIN := {"ball": 0.2, "foul": 0.12, "hit": 0.3, "hr": 0.45, "out": 0.12, "k": 0.25}

enum Guess { NONE, FAST, BREAKING, CHANGE }
const GUESS_NAMES := ["不猜", "速球", "變化球", "變速球"]
const GROUPS := {"FF": Guess.FAST, "SI": Guess.FAST, "FC": Guess.FAST, "SL": Guess.BREAKING, "CU": Guess.BREAKING, "KN": Guess.BREAKING, "CH": Guess.CHANGE, "FS": Guess.CHANGE}
## 越少見的球路猜中的獎勵越大：[判定範圍, 擊球初速]。
const REWARD := [[1.0, 1.0], [1.2, 1.03], [1.35, 1.07], [1.6, 1.12]]
const WRONG_REACH := 0.85

var focus := 0.0
var armed := false             # 下一球要用專注
var slowing := false           # 這一球正在慢動作
var guess: int = Guess.NONE
var reach := 1.0               # 這一球的判定範圍倍率
var power := 1.0               # 這一球的擊球初速倍率


## 集氣。回傳是不是剛好集滿。
func gain(what: String) -> bool:
	var before := focus
	focus = minf(1.0, focus + float(GAIN[what]))
	return before < 1.0 and focus >= 1.0


## 按下專注：滿了就預約下一球，再按一次取消。回傳有沒有作用。
func toggle_focus() -> bool:
	if slowing or focus < 1.0:
		return false
	armed = not armed
	return true


func next_guess() -> void:
	guess = (guess + 1) % GUESS_NAMES.size()


## 球投出來了：結算猜球、用掉專注。回傳 1 猜中、-1 猜錯、0 沒猜。
func release(pitch_key: String) -> int:
	if armed:
		armed = false
		slowing = true
		focus = 0.0
	reach = 1.0
	power = 1.0
	if guess == Guess.NONE:
		return 0
	if GROUPS[pitch_key] != guess:
		reach = WRONG_REACH
		return -1
	reach = REWARD[guess][0]
	power = REWARD[guess][1]
	return 1


## 這一球結束。
func end_pitch() -> void:
	slowing = false
	reach = 1.0
	power = 1.0
