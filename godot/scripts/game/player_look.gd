extends RefCounted
## 每個球員的長相與體型。同一隊同一個背號永遠長一樣，所以打者上壘、換到守備位置還是同一個人。

const Parts := preload("res://scripts/game/player_parts.gd")

const SKINS := [Color("f9dcc6"), Color("f2ccb0"), Color("e4b898"), Color("cb9c7c"), Color("a67c63"), Color("7f5d4b")]
const HAIRS := [Color("1d1a20"), Color("2b2226"), Color("41302c"), Color("5f4030"), Color("8a5c38"), Color("b98a4c")]
const EYES := [Color("4a3024"), Color("5b3a26"), Color("6d4a2c"), Color("3a4658"), Color("46603f"), Color("37598c")]
## 對手球隊裡，除了本來就是長髮的人，再有這個比例是女生（合起來大約四成）。
const MORE_WOMEN := 0.2
const LEATHERS := [Color("9c5a2a"), Color("c08a4e"), Color("2a2422"), Color("7a2b1e"), Color("5a3a22")]


## 這場比賽上場的玩家球員：[隊伍字母, 背號] → 球員卡。main.gd 每次帶隊上場時更新。
static var cast := {}


## 捏的或匯入的人物：照卡片的 look，沒寫到的（身高、袖套、手套⋯⋯）由 id 決定。
static func imported(card: Dictionary) -> Dictionary:
	var out := of(str(card["id"]), int(card["no"]))
	var look: Dictionary = card["look"]
	out["beard"] = 0
	out["eye_black"] = false
	out["brows"] = 0.8
	out["anime"] = true
	out["mood"] = 0
	out["bulk"] = -0.010
	out["gender"] = ""             # 以前捏的人物沒有選過，維持原本的體格
	out["face"] = 1 if int(look["hair"]) in [Parts.Hair.SPIKY, Parts.Hair.CROP] else 0
	out.merge(look, true)
	return out


## 一張球員卡的長相。同一張卡在卡片上、在場上都是這張臉。卡片沒寫 gender 的照髮型決定。
static func of_card(card: Dictionary) -> Dictionary:
	return imported(card) if card.has("look") else of(str(card["id"]), int(card["no"]), 10 if card["league"] == "US" else 7, str(card.get("gender", "")))


## tones：膚色從下面那一排的前幾個裡抽。gender："F"、"M"，"" 是照抽到的髮型，"any" 是對手球隊（再多抽一些女生）。
static func of(team: String, number: int, tones := 10, gender := "any") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(team) * 131 + number * 7919
	for i in 3:
		rng.randf()
	var skin: int = [0, 0, 1, 1, 1, 2, 2, 3, 4, 5][rng.randi() % tones]
	var hair: int = rng.randi() % (3 if skin >= 3 else 6)
	var eyes: int = rng.randi() % (3 if skin >= 3 else 6)
	var cut: int = [Parts.Hair.SPIKY, Parts.Hair.SPIKY, Parts.Hair.SPIKY, Parts.Hair.CROP, Parts.Hair.CROP, Parts.Hair.CROP, Parts.Hair.BOB, Parts.Hair.PONY][rng.randi() % 8]
	var out := {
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
	var long_hair := cut in [Parts.Hair.BOB, Parts.Hair.PONY]
	if gender == "any":
		gender = "F" if long_hair or rng.randf() < MORE_WOMEN else "M"
	elif gender == "":
		gender = "F" if long_hair else "M"
	_shape(out, gender, rng)
	return out


## 男生比較高壯、短髮、臉俐落；女生比較嬌小纖細、頭髮長一點、臉柔和。肩膀、腰和臀的比例在 skinned_character.gd 與 player_body.gdshaderinc。
## 只影響外觀，跟能力無關。
static func _shape(out: Dictionary, gender: String, rng: RandomNumberGenerator) -> void:
	out["gender"] = gender
	if gender == "F":
		out["face"] = 0
		out["height"] = remap(out["height"], 0.955, 1.045, 0.940, 0.980)
		out["bulk"] = remap(out["bulk"], -0.010, 0.006, -0.012, -0.003)
		out["brows"] = 0.8
		if not out["hair"] in [Parts.Hair.BOB, Parts.Hair.PONY]:
			out["hair"] = [Parts.Hair.PONY, Parts.Hair.PONY, Parts.Hair.BOB, Parts.Hair.STRAIGHT, Parts.Hair.TWIN][rng.randi() % 5]
	else:
		out["height"] = remap(out["height"], 0.955, 1.045, 0.980, 1.045)
		out["bulk"] = remap(out["bulk"], -0.010, 0.006, -0.004, 0.012)
		if out["hair"] in [Parts.Hair.BOB, Parts.Hair.PONY]:
			out["hair"] = Parts.Hair.CROP
