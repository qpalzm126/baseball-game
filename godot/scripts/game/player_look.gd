extends RefCounted
## 每個球員的長相與體型。同一隊同一個背號永遠長一樣，所以打者上壘、換到守備位置還是同一個人。

const Parts := preload("res://scripts/game/player_parts.gd")

const SKINS := [Color("f9dcc6"), Color("f2ccb0"), Color("e4b898"), Color("cb9c7c"), Color("a67c63"), Color("7f5d4b")]
const HAIRS := [Color("1d1a20"), Color("2b2226"), Color("41302c"), Color("5f4030"), Color("8a5c38"), Color("b98a4c")]
const EYES := [Color("4a3024"), Color("5b3a26"), Color("6d4a2c"), Color("3a4658"), Color("46603f"), Color("37598c")]
const LEATHERS := [Color("9c5a2a"), Color("c08a4e"), Color("2a2422"), Color("7a2b1e"), Color("5a3a22")]


## 這場比賽上場的玩家球員：[隊伍字母, 背號] → 球員卡。main.gd 每次帶隊上場時更新。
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
	out["face"] = int(look.get("face", 1 if out["hair"] in [Parts.Hair.SPIKY, Parts.Hair.CROP] else 0))
	out["bulk"] = -0.010
	return out


## 一張球員卡的長相。同一張卡在卡片上、在場上都是這張臉。
static func of_card(card: Dictionary) -> Dictionary:
	return imported(card) if card.has("look") else of(str(card["id"]), int(card["no"]), 10 if card["league"] == "US" else 7)


## tones：膚色從下面那一排的前幾個裡抽。
static func of(team: String, number: int, tones := 10) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(team) * 131 + number * 7919
	for i in 3:
		rng.randf()
	var skin: int = [0, 0, 1, 1, 1, 2, 2, 3, 4, 5][rng.randi() % tones]
	var hair: int = rng.randi() % (3 if skin >= 3 else 6)
	var eyes: int = rng.randi() % (3 if skin >= 3 else 6)
	var cut: int = [Parts.Hair.SPIKY, Parts.Hair.SPIKY, Parts.Hair.SPIKY, Parts.Hair.CROP, Parts.Hair.CROP, Parts.Hair.CROP, Parts.Hair.BOB, Parts.Hair.PONY][rng.randi() % 8]
	return {
		"skin": SKINS[skin],
		"hair_color": HAIRS[hair],
		"hair": cut,
		"eye_color": EYES[eyes],
		"face": 1,
		"anime": true,
		"mood": [0, 0, 0, 0, 1, 1, 1, 2][rng.randi() % 8],          # 拍卡片時的表情
		"beard": 0,
		"eye_black": rng.randf() < 0.35,
		"brows": rng.randf_range(0.8, 1.4),
		"height": rng.randf_range(0.955, 1.045),
		"bulk": rng.randf_range(-0.010, 0.006),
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
