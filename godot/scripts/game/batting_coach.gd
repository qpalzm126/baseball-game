extends RefCounted
## 打擊練習的教練：打得好就把球速調快、一直揮空就調慢，並用一句話說下一球要怎麼改。

const LEVELS := 10
const START := 3
const SLOWEST := 0.55          # 等級 1 的球速（職業難度 = 1）
const STEP := 3                # 淨好球（或揮空）幾次換一級
const GOOD_EV := 33.0          # 擊球初速超過這個（m/s，約 74 mph）才算打得好

var level := START
var _score := 0


func speed() -> float:
	return lerpf(SLOWEST, 1.0, float(level - 1) / float(LEVELS - 1))


## 記錄一次揮棒：good 是打得紮實的界內球，miss 是揮空，其他（界外、弱擊球）不算。回傳等級變化 -1 / 0 / 1。
func note(good: bool, miss: bool) -> int:
	_score += int(good) - int(miss)
	if absi(_score) < STEP:
		return 0
	var before := level
	level = clampi(level + signi(_score), 1, LEVELS)
	_score = 0
	return level - before


## 下一球的建議，打得好就是空字串。late_ms：比理想晚幾毫秒（負的是早）；
## high：球棒比球高多少公尺；aims：玩家要自己瞄準；chased：揮了壞球；good：這球打得好。
static func advice(late_ms: float, high: float, aims: bool, chased: bool, good: bool) -> String:
	if good:
		return ""
	if chased:
		return "這球是壞球，可以不揮"
	if late_ms < -30.0:
		return "太早了，等外圈碰到內圈再按"
	if late_ms > 30.0:
		return "太晚了，外圈快到時就要按"
	if aims and absf(high) > 0.06:
		return "時機對了，瞄低一點" if high > 0.0 else "時機對了，瞄高一點"
	return ""
