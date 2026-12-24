extends SceneTree
## 特殊模式（挑戰關卡等）的規則測試。執行：godot --headless --path godot -s res://tests/test_modes.gd

const GameState := preload("res://scripts/sim/game_state.gd")
const Rules := preload("res://scripts/cards/card_rules.gd")
const Challenge := preload("res://scripts/modes/challenge.gd")
const Progress := preload("res://scripts/modes/progress.gd")

var failures := 0


func _init() -> void:
	_test_challenge_data()
	_test_challenge_rules()
	_test_progress()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _begin(id: String) -> Array:
	var c := Challenge.new(Challenge.Data.LIST[Challenge.Data.find(id)])
	var g := GameState.new(c.innings())
	c.setup(g)
	return [c, g]


func _test_challenge_data() -> void:
	print("挑戰關卡資料")
	var ids := {}
	var bad: Array[String] = []
	for def: Dictionary in Challenge.Data.LIST:
		ids[def["id"]] = true
		var ok: bool = def["stars"].size() == 2 and not def["goal"].is_empty()
		for k: String in def["goal"]:
			ok = ok and Challenge.NAMES.has(k)
		for id: String in def.get("guests", []):
			ok = ok and Rules.is_batter(Rules.card(id))
		if def.has("pit"):
			ok = ok and Rules.is_pitcher(Rules.card(def["pit"]))
		var both := _begin(def["id"])
		var c: Challenge = both[0]
		var g: GameState = both[1]
		c.update(g)
		var line_sum := func(a: Array) -> int: return a.reduce(func(x: int, y: int) -> int: return x + y, 0)
		ok = ok and not c.finished and g.player_batting() == def["bat"] and line_sum.call(g.line[0]) == g.score[0] and line_sum.call(g.line[1]) == g.score[1]
		var on := g.bases.filter(func(b: int) -> bool: return b >= 0)
		ok = ok and not g.current_batter() in on and on.size() == def.get("bases", []).count(1)
		if not ok:
			bad.append(def["id"])
	expect(ids.size() == Challenge.Data.LIST.size(), "id 沒有重複")
	expect(bad.is_empty(), "每一關都能開局、開局時還沒分出勝負 %s" % [bad])
	expect(Challenge.Data.MILESTONES[-1] <= Challenge.Data.LIST.size() * 3, "星星獎勵拿得到")


func _test_challenge_rules() -> void:
	print("挑戰關卡判定")
	var a := _begin("walkoff")
	var c: Challenge = a[0]
	var g: GameState = a[1]
	c.tally("pa")
	g.apply_play(0, 2, [-1, -1, -1] as Array[int], true, false)
	c.update(g)
	expect(c.finished and c.success and c.stars() == ([true, true, false] as Array[bool]), "再見安打過關，拿到兩顆星")
	a = _begin("walkoff")
	g = a[1]
	g.apply_play(1, 0, g.bases, false, false)
	a[0].update(g)
	expect(a[0].finished and not a[0].success, "三出局沒得分就失敗")
	a = _begin("save")
	g = a[1]
	g.apply_play(2, 0, g.bases, false, false)
	a[0].update(g)
	expect(not a[0].finished, "守住兩個出局還沒結束")
	g.apply_play(1, 0, g.bases, false, false)
	a[0].update(g)
	expect(a[0].success, "三個出局不失分就過關")
	a = _begin("save")
	g = a[1]
	g.apply_play(0, 1, [-1, -1, -1] as Array[int], true, false)
	a[0].update(g)
	expect(a[0].finished and not a[0].success, "被追平就失敗")
	a = _begin("small_ball")
	a[0].tally("pa")
	a[0].update(a[1])
	expect(a[0].finished and not a[0].success, "只有一個打席，沒點成功就失敗")


func _test_progress() -> void:
	print("進度")
	var path := "user://test_progress.cfg"
	DirAccess.remove_absolute(path)
	var p := Progress.new()
	p.load_from(path)
	expect(p.total_stars() == 0 and p.milestones_due() == 0, "一開始沒有星星")
	expect(p.add_stars("walkoff", [true, true, false]) == 2 and p.add_stars("walkoff", [true, false, true]) == 1, "星星分次累積，不重複算")
	p.add_stars("save", [true, false, false])
	expect(p.total_stars() == 4 and p.milestones_due() == 1, "4 顆星有一個獎勵")
	p.claim_milestone()
	var q := Progress.new()
	q.load_from(path)
	expect(q.total_stars() == 4 and q.milestones_due() == 0 and q.next_milestone() == 9, "存檔讀回來一樣")
	DirAccess.remove_absolute(path)
