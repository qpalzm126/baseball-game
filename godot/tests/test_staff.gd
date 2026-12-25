extends SceneTree
## 教練團規則的測試。執行：godot --headless --path godot -s res://tests/test_staff.gd

const Roster := preload("res://scripts/cards/roster.gd")
const Staff := preload("res://scripts/cards/staff.gd")

var failures := 0


func expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		failures += 1


## 只有這幾位上工的球隊。
func _with(ids: Array) -> Roster:
	var r := Roster.new()
	r.auto_build()
	for id: String in ids:
		r.staff.hire(id)
	r.apply_staff()
	return r


func _init() -> void:
	var known := ["treat", "comfort", "bat", "pit", "bat_points", "pit_points", "bond", "offers", "win_coins", "loss_coins", "invites"]
	expect(Staff.COACHES.all(func(c: Dictionary) -> bool: return c["fx"].keys().all(func(k: String) -> bool: return k in known) and c["won"].size() == 2 and c["lost"].size() == 2), "每位教練的資料都寫對")
	var s := Staff.new()
	expect(s.hire("math") and not s.hire("math") and not s.hire("nobody"), "同一位只能聘一次")
	s.hire("gym")
	s.hire("temple")
	expect(s.hired.size() == 3 and s.active == ["math", "gym"], "最多兩位上工")
	s.toggle("temple")
	expect(s.active == ["gym", "temple"], "換人時最早上工的先休息")
	s.toggle("gym")
	expect(s.active == ["temple"], "再按一次就休息")

	var base := _with([])
	var rng := RandomNumberGenerator.new()
	var points := func(r: Roster) -> Array:
		return r.growth.after_match({"peng": {"pa": 4, "hits": 2, "xbh": 2}}, {}, [], r.slots, false, rng)["players"][0]["points"]
	var plain: Array = points.call(base)
	var math: Array = points.call(_with(["math"]))
	expect(math[1] > plain[1] and math[0] < plain[0] and math[3] == plain[3], "數學老師：接觸練得快、力量練得慢 %s → %s" % [plain, math])
	var gamer := _with(["gamer"])
	expect(gamer.hitters()[0]["stats"][1] == base.hitters()[0]["stats"][1] + 4 and gamer.pitchers()[0]["stats"] == base.pitchers()[0]["stats"], "電競選手：打者接觸 +4，投手不變")
	var chicken := _with(["chicken"])
	expect(chicken.treat_cost() == 10 and base.treat_cost() == 30, "雞排店老闆：雞排便宜")
	var drops := func(r: Roster) -> int:
		var n := 0
		rng.seed = 3
		for _i in 600:
			r.growth.set_mood("peng", 0)
			r.growth.after_match({"peng": {"pa": 3}}, {}, [], {}, false, rng)
			n += int(r.growth.mood("peng") < 0)
		return n
	var a: int = drops.call(base)
	var b: int = drops.call(chicken)
	expect(b < a * 0.65 and b > a * 0.35, "調子下滑少一半（%d → %d）" % [a, b])
	var dance := _with(["dance"])
	dance.growth.after_match({}, {}, [], dance.slots, true, rng)
	expect(dance.growth.bonds.values().all(func(n: int) -> bool: return n == 2) and not dance.growth.bonds.is_empty(), "廣場舞隊長：羈絆一場算兩場")
	rng.seed = 5
	expect(_with(["temple"]).offers("win", rng).size() == 4 and _with(["temple"]).offers("other", rng).size() == 2, "廟公：贏球多一張卡，輸球照舊")
	var store := _with(["listener"])
	store.clubhouse.after_match(store.members(), true, rng)
	expect(store.clubhouse.invites == 2, "便利商店店員：每場兩次邀約")
	expect(is_equal_approx(_with(["temple", "actuary"]).staff.mult("win_coins"), 0.8 * 1.4), "兩位的獎金倍率相乘")
	expect(base.staff.comment(true, rng).is_empty() and store.staff.comment(true, rng)["name"] == "便利商店店員", "賽後教練說一句話")

	store.save("user://staff_test.cfg")
	var again := Roster.new()
	again.load_from("user://staff_test.cfg")
	expect(again.staff.active == ["listener"] and again.clubhouse.extra_invites == 1, "存檔再讀回來，效果還在")
	var f := ConfigFile.new()
	f.load("user://staff_test.cfg")
	f.set_value("staff", "hired", ["math", "x", 3])
	f.set_value("staff", "active", ["gym", "math", "math"])
	f.save("user://staff_test.cfg")
	again = Roster.new()
	again.load_from("user://staff_test.cfg")
	expect(again.staff.hired == ["math"] and again.staff.active == ["math"], "壞掉的資料會被丟掉")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://staff_test.cfg"))
	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
