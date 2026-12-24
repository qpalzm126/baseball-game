extends RefCounted
## 必殺球：投手的氣勢集滿之後，下一球可以投出必殺球。每位投手會哪一種看他最強的能力。
##
## mph：球速加多少；timing、aim：乘在電腦打者的時機與瞄準誤差；chase：追打壞球的機率加多少；ev：被打到時的初速倍率。

const FULL := 100.0
const TYPES := {
	"fire": {"name": "火焰球", "desc": "球速暴增，打者幾乎跟不上", "mph": 7.0, "timing": 2.6, "aim": 1.3, "chase": 0.15, "ev": 0.92, "color": Color("fb923c")},
	"laser": {"name": "消失球", "desc": "飛到一半突然看不見", "mph": 0.0, "timing": 1.6, "aim": 3.0, "chase": 0.1, "ev": 0.9, "color": Color("a5f3fc")},
	"snake": {"name": "蛇形魔球", "desc": "左右亂竄，壞球也會追著打", "mph": 0.0, "timing": 1.4, "aim": 2.6, "chase": 0.45, "ev": 0.9, "color": Color("a3e635")},
	"heavy": {"name": "千斤重球", "desc": "就算打到也飛不遠", "mph": 0.0, "timing": 1.5, "aim": 1.6, "chase": 0.1, "ev": 0.62, "color": Color("c084fc")},
}
## 能力順序跟 CardData.PIT_STATS 一樣：球速、控球、變化、體力、球質。
const BY_STAT := ["fire", "laser", "snake", "heavy", "heavy"]
## 各種表現加多少氣勢。
const GAINS := {"perfect": 9.0, "strike": 5.0, "whiff": 9.0, "k": 22.0, "out": 9.0, "dp": 18.0, "hits": -8.0, "hr": -12.0}

var value := 0.0
var armed := false


static func type_of(pit: Array) -> String:
	var best := 0
	for i in pit.size():
		if float(pit[i]) > float(pit[best]):
			best = i
	return BY_STAT[best]


func reset(start: float) -> void:
	value = start
	armed = false


func full() -> bool:
	return value >= FULL


func gain(key: String, scale := 1.0) -> void:
	var g: float = GAINS[key]
	value = clampf(value + (g * scale if g > 0.0 else g), 0.0, FULL)
	if not full():
		armed = false


func toggle() -> void:
	armed = full() and not armed


## 投出去了：回傳這一球是不是必殺球，是的話氣勢歸零。
func spend() -> bool:
	if not armed:
		return false
	value = 0.0
	armed = false
	return true


## 畫面上的球偏離真正軌跡多少：蛇形球左右擺動，到本壘板前收回來。k 是飛行進度 0–1。
static func wobble(type: String, k: float) -> Vector3:
	if type != "snake":
		return Vector3.ZERO
	var size := sin(PI * clampf(k, 0.0, 1.0)) * 0.42
	return Vector3(sin(k * TAU * 3.0) * size, cos(k * TAU * 2.0) * size * 0.35, 0.0)


## 消失球在飛行中段看不見。
static func hidden(type: String, k: float) -> bool:
	return type == "laser" and k > 0.32 and k < 0.86
