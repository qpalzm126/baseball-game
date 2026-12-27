extends RefCounted
## 打擊的三個玩法，只做計算：
## 專注力——選球、打到球會集氣，滿了可以讓下一球變慢動作；
## 猜球——投球前先猜球路，猜中那一球更好打、打得更遠，猜錯就比較難打；
## 手感——安打會讓全隊手感升溫，球打得更遠，被三振就冷掉一級。

const SLOW := 0.5              # 專注時的時間倍率
const GAIN := {"ball": 0.2, "foul": 0.12, "hit": 0.3, "hr": 0.45, "out": 0.12, "k": 0.25}

enum Guess { NONE, FAST, BREAKING, CHANGE }
const GUESS_NAMES := ["不猜", "速球", "變化球", "變速球"]
const GROUPS := {"FF": Guess.FAST, "SI": Guess.FAST, "FC": Guess.FAST, "SL": Guess.BREAKING, "CU": Guess.BREAKING, "KN": Guess.BREAKING, "CH": Guess.CHANGE, "FS": Guess.CHANGE}
## 猜中的獎勵 [判定範圍, 擊球初速]：機率 SURE 以上的球路拿 REWARD_MIN，RARE 以下的拿 REWARD_MAX，中間照比例。
const REWARD_MIN := [1.15, 1.02]
const REWARD_MAX := [1.65, 1.13]
const SURE := 0.65
const RARE := 0.15
const WRONG_REACH := 0.85

const HEAT_MAX := 3
const HEAT_POWER := 0.02        # 手感每一級讓擊球初速多這麼多
const HEAT_NAMES := ["", "手感升溫！", "手感火熱！", "全隊燃燒！"]
const HEAT_COLORS := [Color(1.0, 0.93, 0.55, 0.9), Color(1.0, 0.75, 0.3, 0.95), Color(1.0, 0.5, 0.15, 1.0), Color(1.0, 0.25, 0.1, 1.0)]

var heat := 0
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


## 一個打席的結果：安打升一級、三振降一級，其他不變。回傳有沒有改變。
func warm(is_hit: bool) -> bool:
	var before := heat
	heat = clampi(heat + (1 if is_hit else -1), 0, HEAT_MAX)
	return heat != before


func heat_power() -> float:
	return 1.0 + HEAT_POWER * heat


## 按下專注：滿了就預約下一球，再按一次取消。回傳有沒有作用。
func toggle_focus() -> bool:
	if slowing or focus < 1.0:
		return false
	armed = not armed
	return true


func next_guess() -> void:
	guess = (guess + 1) % GUESS_NAMES.size()


## 選一種球路；已經選這一種就取消。
func pick_guess(which: int) -> void:
	guess = Guess.NONE if guess == which else which


## 猜中一個機率 odds 的球路的獎勵：[判定範圍, 擊球初速]。越少見獎勵越大。
static func reward(odds: float) -> Array:
	var t := clampf((SURE - odds) / (SURE - RARE), 0.0, 1.0)
	return [lerpf(REWARD_MIN[0], REWARD_MAX[0], t), lerpf(REWARD_MIN[1], REWARD_MAX[1], t)]


## 球投出來了：結算猜球、用掉專注。回傳 1 猜中、-1 猜錯、0 沒猜。
## odds：各類球路這一球的機率（索引是 Guess）。
func release(pitch_key: String, odds: PackedFloat32Array) -> int:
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
	var got := reward(odds[guess])
	reach = got[0]
	power = got[1]
	return 1


## 這一球結束。
func end_pitch() -> void:
	slowing = false
	reach = 1.0
	power = 1.0
