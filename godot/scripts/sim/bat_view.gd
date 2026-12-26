extends RefCounted
## 打擊視角：幾個預設位置，加上玩家自己的微調。
## 鏡頭怎麼移，好球帶都留在畫面上原本的位置（看的方向跟著補回來），變的是遠近、高低和投手在畫面上的位置。

## shift：鏡頭從標準位置移多少（x 往打者對面那一側、y 往上、z 往本壘後方，公尺）。
## zoom：視角乘上多少（小於 1 是拉近）。tilt：再往下看幾度，好球帶會往畫面中間靠。
## 順序要跟 menu.gd 的 VIEW_NAMES 一樣。
const PRESETS := [
	{"shift": Vector3.ZERO, "zoom": 1.0, "tilt": 0.0},
	{"shift": Vector3(-0.32, -0.45, -1.2), "zoom": 1.0, "tilt": 5.0},
	{"shift": Vector3.ZERO, "zoom": 0.72, "tilt": 4.0},
	{"shift": Vector3(-0.12, 1.0, 0.4), "zoom": 0.9, "tilt": 3.0},
]
const NUDGE_MIN := Vector3(-1.0, -0.9, -2.0)
const NUDGE_MAX := Vector3(1.0, 2.0, 4.0)
const NUDGE_SPEED := 1.2          # 按住微調鍵每秒移幾公尺
const LOOK_AHEAD := 20.0
const MIN_HEIGHT := 0.7           # 再低、再近就鑽進地面或捕手的位置
const MIN_BACK := 1.8


static func clamp_nudge(nudge: Vector3) -> Vector3:
	return nudge.clamp(NUDGE_MIN, NUDGE_MAX)


## 回傳 [位置, 看的點, 視角]。base 是標準視角的 [位置, 看的點, 視角]，zone 是好球帶中心，
## nudge 是玩家的微調（跟 shift 同一個座標）。
static func view(base: Array, zone: Vector3, preset: int, nudge: Vector3) -> Array:
	var p: Dictionary = PRESETS[preset]
	var from: Vector3 = base[0]
	var pos: Vector3 = from + p["shift"] + clamp_nudge(nudge)
	pos.y = maxf(pos.y, MIN_HEIGHT)
	pos.z = maxf(pos.z, MIN_BACK)
	var offset := _angles(base[1] - from) - _angles(zone - from)
	var a := _angles(zone - pos) + offset - Vector2(0.0, deg_to_rad(float(p["tilt"])))
	var dir := Vector3(sin(a.x) * cos(a.y), sin(a.y), -cos(a.x) * cos(a.y))
	return [pos, pos + dir * LOOK_AHEAD, float(base[2]) * float(p["zoom"])]


## 方向的 (偏航角, 俯仰角)；偏航 0 朝投手（-Z），跟 camera_rig.gd 一樣。
static func _angles(dir: Vector3) -> Vector2:
	return Vector2(atan2(dir.x, -dir.z), atan2(dir.y, Vector2(dir.x, dir.z).length()))
