extends SceneTree
## 打擊輔助的自動測試。執行：godot --headless --path godot -s res://tests/test_batting.gd

const BattingAssist := preload("res://scripts/game/batting_assist.gd")
const Extras := preload("res://scripts/game/batting_extras.gd")
const Coach := preload("res://scripts/game/batting_coach.gd")
const Tutorial := preload("res://scripts/game/batting_tutorial.gd")
const PitchLibrary := preload("res://scripts/physics/pitch_library.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")

const TARGET := Vector3(0.1, 0.7, 0.0)
const ZONE := Vector3(0.216, 0.48, 1.07)

const ODDS := [0.0, 0.6, 0.25, 0.15]      # 測試用的球路機率：速球、變化球、變速球
var failures := 0


func _init() -> void:
	_test_press_lead()
	_test_guide()
	_test_timing_aim()
	_test_sync()
	_test_focus()
	_test_guess()
	_test_coach()
	_test_heat()
	_test_tutorial()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


## 時機圈說「現在按」的那一刻揮棒，球到擊球點時球棒要剛好正對投手。
func _test_press_lead() -> void:
	print("\n[press lead]")
	for sc: float in [0.72, 0.86, 1.0]:
		var bat := BatModel.new()
		bat.swing_scale = sc
		bat.start(TARGET, 1)
		bat.advance(BattingAssist.press_lead(sc))
		expect(absf(bat.theta()) < 0.001, "揮棒速度 %.2f：到點時球棒正對投手" % sc)


func _test_guide() -> void:
	print("\n[guide]")
	var raw := Vector3(-0.1, 0.8, 0.0)
	var S := BattingAssist.Style
	expect(BattingAssist.guide(S.MANUAL, raw, TARGET, 1.0, 0, 0.0) == raw, "手動：準星不會自己動")
	expect(BattingAssist.guide(S.LOCK, raw, TARGET, 0.0, 0, 0.0) == raw, "輔助瞄準：剛出手時還沒開始靠")
	expect(BattingAssist.guide(S.TIMING, raw, TARGET, 1.0, 0, 0.0).is_equal_approx(TARGET), "抓時機：揮棒時準星在球上")
	var gap := func(d: int, out: float) -> float:
		return BattingAssist.guide(S.LOCK, raw, TARGET, 1.0, d, out).distance_to(TARGET)
	expect(gap.call(0, 0.0) < gap.call(1, 0.0) and gap.call(1, 0.0) < gap.call(2, 0.0), "輔助瞄準：難度越低靠得越近")
	expect(gap.call(1, 0.1) > gap.call(1, 0.0), "輔助瞄準：壞球幫得比較少")
	var far := TARGET + Vector3(0.6, 0.0, 0.0)
	expect(BattingAssist.guide(S.LOCK, far, TARGET, 1.0, 0, 0.0).is_equal_approx(far), "輔助瞄準：差太遠就不幫")


func _test_timing_aim() -> void:
	print("\n[timing aim]")
	var reach := 0.12
	var at := func(late: float, out: float) -> float:
		return TARGET.y - BattingAssist.timing_aim(TARGET, late, 1, reach, 0.1, 0.68, out, 0.0).y
	expect(at.call(-50.0, 0.0) < 0.0, "早了：球棒在球上面（滾地球）")
	expect(at.call(50.0, 0.0) > at.call(0.0, 0.0), "晚了：球棒更低（高飛球）")
	expect(absf(at.call(120.0, 0.0)) < reach, "好球不會因為高度揮空")
	expect(absf(at.call(0.0, 0.12)) > reach, "追打離好球帶很遠的球會揮空")
	expect(BattingAssist.outside(Vector3(0.0, 0.8, 0.0), ZONE) == 0.0, "好球帶內的距離是 0")
	expect(absf(BattingAssist.outside(Vector3(0.0, 1.07 + 0.0366 + 0.1, 0.0), ZONE) - 0.1) < 0.001, "偏高 10 公分")


func _test_sync() -> void:
	print("\n[timing sync]")
	var a := BattingAssist.new()
	for i in 5:
		a.note_swing(40.0)
	expect(a.sync_ms == 0.0, "揮棒次數太少先不校正")
	for i in 11:
		a.note_swing(40.0 + (5.0 if i % 2 == 0 else -5.0))
	expect(a.sync_ms > 33.0 and a.sync_ms <= 40.0, "固定晚 40 ms 會被校正（%.0f）" % a.sync_ms)
	for i in 16:
		a.note_swing(400.0)
	expect(a.sync_ms > 33.0, "差太多的揮棒不列入")
	var b := BattingAssist.new()
	for i in 16:
		b.note_swing(60.0 if i % 2 == 0 else -50.0)
	expect(b.sync_ms == 0.0, "忽早忽晚的人不亂校正")
	for i in 16:
		b.note_swing(120.0)
	expect(b.sync_ms <= BattingAssist.SYNC_MAX_MS, "校正有上限")


func _test_focus() -> void:
	print("\n[focus]")
	var x := Extras.new()
	expect(not x.toggle_focus(), "沒集滿不能用")
	var filled := 0
	for i in 8:
		filled += int(x.gain("ball"))
	expect(x.focus == 1.0 and filled == 1, "集滿只通知一次，不會超過 100%")
	expect(x.toggle_focus() and x.armed, "滿了可以預約")
	x.toggle_focus()
	expect(not x.armed and x.focus == 1.0, "再按一次取消，不扣專注力")
	x.toggle_focus()
	x.release("FF", ODDS)
	expect(x.slowing and x.focus == 0.0 and not x.armed, "出手後慢動作，專注力用掉")
	x.end_pitch()
	expect(not x.slowing, "只有一球")


func _test_guess() -> void:
	print("\n[guess]")
	for key: String in PitchLibrary.PITCHES:
		expect(Extras.GROUPS.has(key), "%s 有分類" % key)
	var x := Extras.new()
	expect(x.release("FF", ODDS) == 0 and x.reach == 1.0, "沒猜就沒有影響")
	x.guess = Extras.Guess.CHANGE
	expect(x.release("CH", ODDS) == 1 and x.reach > 1.0 and x.power > 1.0, "猜中有獎勵")
	var rare := x.reach
	expect(x.release("FF", ODDS) == -1 and x.reach < 1.0 and x.power == 1.0, "猜錯比較難打")
	x.guess = Extras.Guess.FAST
	expect(x.release("FF", ODDS) == 1 and x.reach > 1.0 and x.reach < rare, "常見的球路猜中，獎勵比少見的小")
	x.pick_guess(Extras.Guess.BREAKING)
	expect(x.guess == Extras.Guess.BREAKING, "點另一種就換過去")
	x.pick_guess(Extras.Guess.BREAKING)
	expect(x.guess == Extras.Guess.NONE, "再點一次同一種是取消")
	x.end_pitch()
	expect(x.reach == 1.0, "下一球恢復正常")


func _test_coach() -> void:
	print("\n[coach]")
	var c := Coach.new()
	c.note(true, false)
	c.note(true, false)
	expect(c.note(true, false) == 1 and c.level == Coach.START + 1, "三次打得好就加快")
	var down := 0
	for i in 60:
		down += c.note(false, true)
	expect(c.level == 1 and down == -Coach.START, "一直揮空會放慢，最低等級 1")
	for i in 100:
		c.note(true, false)
	expect(c.level == Coach.LEVELS and is_equal_approx(c.speed(), 1.0), "最高等級是職業球速")
	expect(Coach.advice(-60.0, 0.0, false, false, false).begins_with("太早"), "太早的建議")
	expect(Coach.advice(60.0, 0.0, false, false, false).begins_with("太晚"), "太晚的建議")
	expect(Coach.advice(0.0, 0.1, true, false, false).contains("瞄低") and Coach.advice(0.0, 0.1, false, false, false) == "", "只有自己瞄準才談高低")
	expect(Coach.advice(-60.0, 0.0, false, true, false).contains("壞球"), "追打壞球先提醒選球")
	expect(Coach.advice(-60.0, 0.0, false, false, true) == "", "打得好就不囉唆")


func _test_heat() -> void:
	print("\n[heat]")
	var x := Extras.new()
	expect(not x.warm(false) and x.heat == 0, "冷的時候三振不會變負的")
	for i in 5:
		x.warm(true)
	expect(x.heat == Extras.HEAT_MAX and x.heat_power() > 1.05, "安打升溫，有上限")
	x.warm(false)
	expect(x.heat == Extras.HEAT_MAX - 1, "三振只降一級")


func _test_tutorial() -> void:
	print("\n[tutorial]")
	var t := Tutorial.new()
	var x := Extras.new()
	expect(t.ready(x) and not t.can_swing(), "第一步只看，不能揮棒")
	t.pitch_done(false, false)
	expect(t.step == Tutorial.Step.SWING and t.can_swing(), "看完一球就換揮棒")
	t.pitch_done(true, false)
	expect(t.step == Tutorial.Step.SWING and t.hits == 0, "揮空就再來一次")
	t.pitch_done(true, true)
	t.pitch_done(true, true)
	expect(t.step == Tutorial.Step.TAKE, "打到兩球過關")
	expect(absf(t.pitch()["target"].x) > ZONE.x + 0.04, "選球那一球真的是壞球")
	t.pitch_done(true, true)
	expect(t.step == Tutorial.Step.TAKE, "追打壞球要重來")
	t.pitch_done(false, false)
	t.prepare(x)
	expect(t.step == Tutorial.Step.FOCUS and x.focus == 1.0 and not t.ready(x), "專注：先集滿，等玩家按")
	x.toggle_focus()
	expect(t.ready(x), "按了專注才投")
	t.pitch_done(true, false)
	expect(t.step == Tutorial.Step.GUESS and not t.ready(x), "猜球：等玩家選變速球")
	x.guess = Extras.Guess.CHANGE
	expect(t.ready(x) and Extras.GROUPS[t.pitch()["key"]] == Extras.Guess.CHANGE, "猜變速球，投的就是變速球")
	t.pitch_done(true, true)
	expect(t.step == Tutorial.Step.DONE and not t.ready(x), "學會了就不再投")
	for touch: bool in [true, false]:
		for aims: bool in [true, false]:
			for step in Tutorial.Step.values():
				t.step = step
				expect(t.text(touch, aims) != "", "每一步都有說明")
