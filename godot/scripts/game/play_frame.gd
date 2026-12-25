extends RefCounted
## 球打進場內之後要拍哪裡。整個 play 在擊球瞬間就算好了，所以鏡頭知道球會在哪裡被處理、接著傳到哪個壘：
## 鏡頭只平移一次就停住，再用變焦把「球、要處理球的人、要傳的壘包」框在一起，人物才夠大，也不用追著球甩來甩去。

const PlaySim := preload("res://scripts/sim/play_sim.gd")

const LEAD := 0.3            # 提早這麼多秒框下一個地方，鏡頭才能慢慢移過去
const PERSON := 1.0          # 人的中心離地多高


## 這個時間點畫面裡要有哪些地方：第一個是主角（最後會拉近到這裡），其他的盡量一起框進來。空的代表只追球。
static func points(play: Dictionary, t: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if play.is_empty() or (play["path"]["samples"] as PackedVector3Array).size() < 2:
		return out
	var f: int = play["fielder"]
	if f < 0:
		var path: Dictionary = play["path"]
		if not path["home_run"] and not path["ground_rule"]:
			return out
		var i: int = path["hr_index"] if path["home_run"] else path["stop_index"]
		out.append((path["samples"] as PackedVector3Array)[clampi(i, 0, path["samples"].size() - 1)])
		return out
	var spot := _ground(play["field_pos"])
	var throws: Array = play["throws"]
	# 內野要搶時間，一接到就往要傳的壘包移；外野手多看一下，要出手了才跟過去
	var leave := float(play["field_time"])
	if f >= PlaySim.LF and not throws.is_empty():
		leave = maxf(leave, float(throws[0]["t0"]) - LEAD)
	if t >= leave:
		for th in throws:
			spot = _ground(th["to"])
			if t + LEAD < float(th["t1"]):
				break
	out.append(spot)
	return out


## 整個 play 的鏡頭位置：本壘後上方。球處理的地方越遠越往前，但還要傳回來的壘包都留在鏡頭前面。
static func stand(play: Dictionary) -> Vector3:
	var pts := points(play, 0.0)
	if pts.is_empty():
		return Vector3.INF
	var spot := pts[0]
	var near := Vector2(spot.x, spot.z).length()
	for th in play["throws"]:
		near = minf(near, Vector2(th["to"].x, th["to"].z).length())
	var far := Vector2(spot.x, spot.z).length()
	var ahead := maxf(near - 30.0, 0.0) * 0.55
	return Vector3(spot.x * 0.12 * minf(1.0, 40.0 / maxf(far, 1.0)), 7.0 + far * 0.03, 15.0 - ahead)


static func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, PERSON, p.z)
