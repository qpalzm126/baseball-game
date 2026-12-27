extends RefCounted
## 打擊教學的流程，只做判斷：現在在第幾步、投什麼球、什麼時候可以投、這一球算不算過關。

const Extras := preload("res://scripts/game/batting_extras.gd")

enum Step { WATCH, SWING, TAKE, FOCUS, GUESS, DONE }
const SPEED := 0.5             # 教學的球速（職業難度 = 1）
const SWING_NEED := 2          # 「揮棒」要碰到幾球
const TITLES := ["看時機圈", "揮棒", "選球", "專注", "猜球", "學會了！"]

var step: int = Step.WATCH
var hits := 0
var note := ""                 # 上一球的回饋，顯示在說明上面


## 這一步的說明。touch：觸控螢幕；aims：玩家要自己瞄準。
func text(touch: bool, aims: bool) -> String:
	var press := "點一下畫面" if touch and not aims else ("放開手指" if touch else "按左鍵或空白鍵")
	match step:
		Step.WATCH:
			return "先不用揮棒。球飛過來時，白色外圈會往內縮。"
		Step.SWING:
			var where := ("按住畫面，把準星拖到球的附近；" if touch else "把準星移到球的附近，") if aims else ""
			return "%s外圈碰到內圈的瞬間%s！（%d / %d）" % [where, press, hits, SWING_NEED]
		Step.TAKE:
			return "這一球會飛到框框外面，是壞球。忍住不要揮！"
		Step.FOCUS:
			return "選球和打到球會集「專注」。已經幫你集滿了，%s，下一球會變慢。" % ("點右邊的「專注」" if touch else "按 F")
		Step.GUESS:
			return "投手下一球要投變速球。%s，選到「變速球」：猜中會更好打。" % ("點「變速球」按鈕" if touch else "按 V 或點按鈕")
	return "看圈圈、選好球、用專注，就這樣。上場吧！"


## 每一球之前：需要的東西先準備好。
func prepare(x: Extras) -> void:
	if step == Step.FOCUS and not x.armed:
		x.focus = 1.0


## 要等玩家按了按鈕才投。
func ready(x: Extras) -> bool:
	match step:
		Step.FOCUS: return x.armed
		Step.GUESS: return x.guess == Extras.Guess.CHANGE
		Step.DONE: return false
	return true


func can_swing() -> bool:
	return step != Step.WATCH


## 投什麼球：{"key", "target"}。
func pitch() -> Dictionary:
	match step:
		Step.TAKE: return {"key": "FF", "target": Vector2(0.45, 0.8)}
		Step.GUESS: return {"key": "CH", "target": Vector2(0.0, 0.75)}
	return {"key": "FF", "target": Vector2(0.0, 0.8)}


## 一球結束：過關就進下一步。
func pitch_done(swung: bool, contact: bool) -> void:
	note = ""
	match step:
		Step.WATCH:
			step = Step.SWING
		Step.SWING:
			if contact:
				hits += 1
				note = "打到了！"
				if hits >= SWING_NEED:
					step = Step.TAKE
			else:
				note = "沒打到，再試一次" if swung else "這球可以打，試著揮棒"
		Step.TAKE:
			if swung:
				note = "這球太外面了，忍住再看一球"
			else:
				note = "看得好！四個壞球就能上壘"
				step = Step.FOCUS
		Step.FOCUS:
			note = "變慢之後好打多了吧！" if contact else "沒關係，比賽中還能再集"
			step = Step.GUESS
		Step.GUESS:
			note = "猜中又打到，漂亮！" if contact else "猜中了！範圍變大，更容易打到"
			step = Step.DONE
