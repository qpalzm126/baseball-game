extends SceneTree
## 投打心理戰的測試。執行：godot --headless --path godot -s res://tests/test_mind_game.gd

const MindGame := preload("res://scripts/sim/mind_game.gd")
const Extras := preload("res://scripts/game/batting_extras.gd")
const G := Extras.Guess

var failures := 0


func _init() -> void:
	_test_odds()
	_test_adapt()
	_test_sit()
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


func _odds(balls: int, strikes: int, recent := [], wary := {}) -> PackedFloat32Array:
	return MindGame.family_odds(MindGame.cpu_weights(balls, strikes, recent, wary))


func _test_odds() -> void:
	print("投手的配球機率")
	var even := _odds(0, 0)
	expect(is_equal_approx(even[G.FAST] + even[G.BREAKING] + even[G.CHANGE], 1.0) and even[G.NONE] == 0.0, "三類加起來是 100%")
	expect(_odds(3, 0)[G.FAST] > even[G.FAST], "球數落後多投速球")
	expect(_odds(0, 2)[G.FAST] < even[G.FAST], "兩好球少投速球")
	expect(_odds(0, 0, ["FF"])[G.CHANGE] > even[G.CHANGE], "投完速球多配變速球")
	var weights := MindGame.cpu_weights(1, 1, ["SL", "SL"])
	expect(weights["SL"] < MindGame.cpu_weights(1, 1, ["SL"])["SL"] * 0.2, "同一種球不太會連投三顆")
	var counts := {G.FAST: 0, G.BREAKING: 0, G.CHANGE: 0}
	var w := MindGame.cpu_weights(0, 2, [])
	for i in 4000:
		counts[Extras.GROUPS[MindGame.pick(w, (i + 0.5) / 4000.0)]] += 1
	var shown := MindGame.family_odds(w)
	var honest := true
	for f: int in counts:
		honest = honest and absf(counts[f] / 4000.0 - shown[f]) < 0.01
	expect(honest, "實際投出來的比例跟顯示的機率一樣")
	expect(MindGame.pick({"a": 0.0, "b": 1.0}, 0.0) == "b" and MindGame.pick({"a": 1.0, "b": 0.0}, 0.9999) == "a", "比重是 0 的不會被抽到")


func _test_adapt() -> void:
	print("投手會調整")
	var wary := {}
	MindGame.adapt(wary, G.NONE, G.FAST)
	expect(wary.is_empty(), "沒猜，投手不變")
	var before := _odds(0, 0)
	MindGame.adapt(wary, G.FAST, G.FAST)
	var after := _odds(0, 0, [], wary)
	expect(after[G.FAST] < before[G.FAST] and after[G.BREAKING] > before[G.BREAKING], "速球被猜中，下一球少投速球")
	for i in 20:
		MindGame.adapt(wary, G.FAST, G.FAST)
	expect(is_equal_approx(wary[G.FAST], MindGame.WARY_MIN) and _odds(0, 0, [], wary)[G.FAST] > 0.1, "一直被猜中也不會完全不投")
	wary = {}
	MindGame.adapt(wary, G.FAST, G.BREAKING)
	expect(_odds(0, 0, [], wary)[G.BREAKING] > before[G.BREAKING], "用變化球騙到人，下一球多投變化球")
	for i in 20:
		MindGame.adapt(wary, G.FAST, G.BREAKING)
	expect(is_equal_approx(wary[G.BREAKING], MindGame.WARY_MAX), "多投有上限")
	expect(Extras.reward(0.15)[0] > Extras.reward(0.4)[0] and Extras.reward(0.4)[0] > Extras.reward(0.7)[0], "越少見的球路猜中獎勵越大")
	expect(Extras.reward(0.0) == Extras.reward(0.1) and Extras.reward(0.9) == Extras.reward(1.0), "獎勵有上下限")


func _test_sit() -> void:
	print("電腦打者等球")
	var all := MindGame.families_of(["FF", "SL", "CH", "SI"])
	expect(all == [G.FAST, G.BREAKING, G.CHANGE], "投手有哪幾類球")
	expect(MindGame.sit(-1, all, [], G.NONE, 0, 0.5, 0.0, 0.5, 0.5) == G.NONE, "有時候不等球")
	expect(MindGame.sit(-1, MindGame.families_of(["FF", "SI"]), ["FF"], G.NONE, 0, 0.5, 0.9, 0.5, 0.5) == G.NONE, "投手只有一類球就沒得等")
	var fresh := _sit_share(all, [])
	expect(absf(fresh[G.FAST] - fresh[G.CHANGE]) < 0.02, "還沒看過球時每一類一樣可能")
	var heavy := _sit_share(all, ["FF", "FF", "SI", "FF", "SL"])
	expect(heavy[G.FAST] > heavy[G.BREAKING] and heavy[G.BREAKING] > heavy[G.CHANGE], "常投的那一類他比較會等")
	expect(not MindGame.sit_weights([G.FAST, G.BREAKING], ["CH"]).has(G.CHANGE), "不會等投手沒有的球")

	print("線索：他會不會換")
	expect(MindGame.sit(G.FAST, all, [], G.CHANGE, 1, 0.7, 0.9, 0.69, 0.5) == G.FAST, "固執的時候，被騙了還是等原本的")
	expect(MindGame.sit(G.FAST, all, [], G.CHANGE, 1, 0.7, 0.9, 0.71, 0.5) == G.CHANGE, "不固執的時候，改等剛剛騙到他的")
	expect(MindGame.sit(G.NONE, all, [], G.NONE, 1, 0.7, 0.9, 0.1, 0.5) == G.NONE, "沒在等的人也可能繼續不等")
	expect(MindGame.sit(G.FAST, all, [], G.NONE, 2, 0.7, 0.4, 0.1, 0.5) == G.NONE and MindGame.sit(G.FAST, all, [], G.NONE, 2, 0.7, 0.6, 0.1, 0.5) == G.FAST, "兩好球有一半的機會改成護好球帶")
	var a := MindGame.stubborn("鯨魚/3")
	expect(a == MindGame.stubborn("鯨魚/3") and a >= MindGame.STUBBORN_MIN and a <= MindGame.STUBBORN_MAX, "同一位打者的固執程度每次都一樣")
	var spread := {}
	for i in 30:
		spread[snappedf(MindGame.stubborn("隊/%d" % i), 0.1)] = true
	expect(spread.size() >= 4, "不同打者固執程度不一樣")

	print("線索：出棒時機")
	expect(MindGame.off_timing(G.FAST, G.CHANGE) > 0.0 and MindGame.off_timing(G.FAST, G.BREAKING) > 0.0, "等速球遇到慢的球會太早")
	expect(MindGame.off_timing(G.CHANGE, G.FAST) < 0.0 and MindGame.off_timing(G.BREAKING, G.FAST) < 0.0, "等慢的球遇到速球會太晚")
	expect(MindGame.off_timing(G.FAST, G.FAST) == 0.0 and MindGame.off_timing(G.NONE, G.FAST) == 0.0 and MindGame.off_timing(G.BREAKING, G.CHANGE) == 0.0, "等對、沒在等、兩種慢球之間不偏")
	expect(MindGame.TELL[1] == 0.0 and MindGame.TELL[2] == 0.0, "標準和職業不直接顯示他在等什麼")


## 打席第一球各類被鎖定的比例（不算不等球的時候）。
func _sit_share(families: Array, recent: Array) -> Dictionary:
	var n := {G.FAST: 0.0, G.BREAKING: 0.0, G.CHANGE: 0.0}
	for i in 2000:
		n[MindGame.sit(-1, families, recent, G.NONE, 0, 0.5, 0.99, 0.5, (i + 0.5) / 2000.0)] += 1.0 / 2000.0
	return n
