extends RefCounted
## 特殊模式的進度存檔：挑戰關卡拿到的星星、已經領過的星星獎勵。

const Challenges := preload("res://scripts/modes/challenge_data.gd")
const SAVE_PATH := "user://progress.cfg"

var path := SAVE_PATH
var file := ConfigFile.new()


func load_from(p_path := SAVE_PATH) -> void:
	path = p_path
	file.load(path)


func save() -> void:
	file.save(path)


## 這一關拿過的星星，三個條件各自記（可以分好幾次拿滿）。
func stars(id: String) -> Array:
	var v: Variant = file.get_value("stars", id, [])
	return v if v is Array and v.size() == 3 else [false, false, false]


func star_count(id: String) -> int:
	return stars(id).count(true)


func total_stars() -> int:
	var n := 0
	for c: Dictionary in Challenges.LIST:
		n += star_count(c["id"])
	return n


## 記下這次的結果，回傳新拿到幾顆星。
func add_stars(id: String, got: Array) -> int:
	var old := stars(id)
	var gained := 0
	for i in 3:
		if got[i] and not old[i]:
			old[i] = true
			gained += 1
	file.set_value("stars", id, old)
	save()
	return gained


## 還沒領的星星獎勵有幾個；claim_milestone 領掉一個。
func milestones_due() -> int:
	var reached := Challenges.MILESTONES.filter(func(n: int) -> bool: return total_stars() >= n).size()
	return maxi(0, reached - int(file.get_value("rewards", "milestones", 0)))


func claim_milestone() -> void:
	file.set_value("rewards", "milestones", int(file.get_value("rewards", "milestones", 0)) + 1)
	save()


## 下一個星星獎勵需要幾顆，全部拿完回傳 0。
func next_milestone() -> int:
	for n: int in Challenges.MILESTONES:
		if n > total_stars():
			return n
	return 0
