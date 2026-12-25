extends RefCounted
## 每個球員的長相與體型。同一隊同一個背號永遠長一樣，所以打者上壘、換到守備位置還是同一個人。

const Parts := preload("res://scripts/game/player_parts.gd")

const SKINS := [Color("f0c8a4"), Color("e3b088"), Color("d39a70"), Color("b97a50"), Color("8f5a3a"), Color("68402a")]
const HAIRS := [Color("15110f"), Color("1f1713"), Color("33231a"), Color("5a3a22"), Color("9a6a30")]
const LEATHERS := [Color("9c5a2a"), Color("c08a4e"), Color("2a2422"), Color("7a2b1e"), Color("5a3a22")]


## 這場比賽上場的匯入人物：[隊伍字母, 背號] → 球員卡。main.gd 每次帶隊上場時更新。
static var cast := {}


## 匯入的人物：體型由 id 決定，臉、髮型和顏色照卡片的 look。
static func imported(card: Dictionary) -> Dictionary:
	var out := of(str(card["id"]), int(card["no"]))
	var look: Dictionary = card["look"]
	out["beard"] = 0
	out["eye_black"] = false
	out["brows"] = 0.8
	out["skin"] = look["skin"]
	out["hair_color"] = look["hair_color"]
	out["eye_color"] = look["eye_color"]
	out["hair"] = int(look["hair"])
	out["face"] = int(look.get("face", 1 if out["hair"] == Parts.Hair.SPIKY else 0))
	out["anime"] = true
	out["bulk"] = -0.010
	return out


static func of(team: String, number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(team) * 131 + number * 7919
	for i in 3:
		rng.randf()
	var skin: int = [0, 0, 1, 1, 1, 2, 2, 3, 4, 5][rng.randi() % 10]
	var hair: int = rng.randi() % (3 if skin >= 3 else 5)
	return {
		"skin": SKINS[skin],
		"hair_color": HAIRS[hair],
		"hair": [Parts.Hair.SHORT, Parts.Hair.SHORT, Parts.Hair.MEDIUM, Parts.Hair.MEDIUM, Parts.Hair.LONG, Parts.Hair.CURLY, Parts.Hair.NONE][rng.randi() % 7],
		"beard": [0, 0, 0, 0, 1, 1, 2, 3][rng.randi() % 8],
		"eye_black": rng.randf() < 0.35,
		"brows": rng.randf_range(0.8, 1.4),
		"height": rng.randf_range(0.955, 1.045),
		"bulk": rng.randf_range(-0.006, 0.022),
		"sleeves": [Vector2.ZERO, Vector2.ZERO, Vector2.ONE, Vector2(1, 0), Vector2(0, 1)][rng.randi() % 5],
		"long_pants": rng.randf() < 0.45,
		"leather": LEATHERS[rng.randi() % LEATHERS.size()],
		"blink": rng.randf(),
		# 打擊姿勢：前腳開多少、蹲多低、前腳抬多高；投球抬腿高度
		"open": rng.randf_range(-0.05, 0.16),
		"crouch": rng.randf_range(0.0, 0.08),
		"kick": [0.04, 0.12, 0.12, 0.2, 0.32][rng.randi() % 5],
		"windup": [0.8, 1.0, 1.0, 1.25, 1.55][rng.randi() % 5],
	}
