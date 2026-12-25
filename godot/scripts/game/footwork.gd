extends RefCounted
## 跑者和野手在畫面上怎麼走到位：繞壘走弧線、衝過一壘再慢下來、停下來之前先減速、出局後跑回休息區。
## 只影響畫面。誰先到壘、出不出局照 PlaySim 算好的時間，這裡在到壘的那一刻離壘包不會超過一步。

const PlaySim := preload("res://scripts/sim/play_sim.gd")

const STOP := 0.7            # 停下來花多久（一半在到達之前，一半在之後）
const OVERRUN := 0.9         # 衝過一壘之後多久停住
const BACK_WAIT := 0.2       # 停住之後多久開始走回壘包
const BACK_SPEED := 3.4
const JOG := 3.0             # 出局後跑回休息區的速度
const WIDE_BEFORE := 10.0    # 繞壘時提早這麼遠往外拉開
const WIDE_AFTER := 8.0
const WIDE := 1.5
const FOUL_SIDE := 0.5       # 衝一壘時靠界外側跑，不會撞到一壘手


## 從 from 壘沿壘線跑了 dist 公尺的位置；經過 from 和 to 中間的壘包時往外繞，不走直角。
static func on_path(from: int, to: int, dist: float) -> Vector3:
	var p := PlaySim.base_path_pos(from, dist)
	for k in range(from + 1, to):
		var past := dist - (k - from) * PlaySim.BASE_DIST
		if past > -WIDE_BEFORE and past <= 0.0:
			p += _right(k - 1) * WIDE * _bump(1.0 + past / WIDE_BEFORE)
		elif past > 0.0 and past < WIDE_AFTER:
			p += _right(k) * WIDE * 0.8 * _bump(1.0 - past / WIDE_AFTER)
	return p


## 0 和 1 都是 0，靠近 1（壘包）的那一側比較陡，踩壘時身體已經轉向下一個壘。
static func _bump(u: float) -> float:
	return sin(PI * pow(clampf(u, 0.0, 1.0), 1.6))


static func _along(k: int) -> Vector3:
	return (PlaySim.base_pos(k + 1) - PlaySim.base_pos(k)).normalized()


static func _right(k: int) -> Vector3:
	return _along(k).cross(Vector3.UP)


## 還剩 left 秒到達（負的是已經到了多久）、到達時的速度是 v，減速停下來的話還差幾公尺。
## 剩下的時間大於 STOP / 2 時還沒開始減速，回傳 -1。
static func brake(left: float, v: float) -> float:
	if left > STOP * 0.5:
		return -1.0
	var u := maxf(0.0, left + STOP * 0.5)
	return v * u * u / (2.0 * STOP)


## 衝過頭多遠：0.9 秒內從 v 減到 0，停一下，再走回來。
static func overrun(t: float, v: float) -> float:
	var u := minf(t, OVERRUN)
	var out := v * u - v * u * u / (2.0 * OVERRUN)
	return maxf(0.0, out - maxf(0.0, t - OVERRUN - BACK_WAIT) * BACK_SPEED)


## 從原地起跑、一直跑回休息區走了多遠。
static func jog(t: float) -> float:
	var u := maxf(0.0, t)
	return JOG * (u - 0.4 * (1.0 - exp(-u / 0.4)))


## 休息區入口：side 是 1（一壘側）或 -1（三壘側）。
static func dugout(side: float) -> Vector3:
	return Vector3(side * 17.0, 0.0, -1.0)


## 從 from 走 d 公尺回休息區的位置。三壘側的球隊在一壘出局時先沿著界外走，不會穿過一壘手和投手。
static func go_back(from: Vector3, d: float, side: float) -> Vector3:
	var by := Vector3(5.0, 0.0, 3.0)
	if side > 0.0 or from.x < 8.0:
		return from.move_toward(dugout(side), d)
	var out := PlaySim.base_pos(1) + Vector3(1.8, 0.0, 2.2)      # 先到壘線外側
	for stop: Vector3 in [out, by, dugout(side)]:
		var leg := from.distance_to(stop)
		if d <= leg:
			return from.move_toward(stop, d)
		d -= leg
		from = stop
	return from


## 打者這次衝一壘是直接踩過去，還是（打到外野的安打）繞過去看能不能再跑。
static func rounds_first(play: Dictionary, r: Dictionary) -> bool:
	return play.get("hit", false) and int(play["fielder"]) >= PlaySim.LF and not r["out"]


## 一般跑者（不滑壘、不折返、不是全壘打）在 t 秒的位置。dist 是「跑了幾公尺」的函式。
static func runner(play: Dictionary, r: Dictionary, t: float, dist: Callable, side: float) -> Vector3:
	var from: int = r["from"]
	var to: int = r["to"]
	var total := (to - from) * PlaySim.BASE_DIST
	var arrive: float = r["arrive"]
	var first := from == 0 and to == 1
	var stop := arrive
	# 飛球被接殺之類，還沒跑到就出局了：不用再衝，慢下來
	if r["out"] and float(r["out_time"]) < arrive - 0.6:
		stop = maxf(float(r["out_time"]) + 0.2, float(r["start"]) + 0.3)
	var v := clampf((dist.call(stop) - dist.call(stop - 0.1)) / 0.1, 0.0, 9.5)
	if t <= stop and (first or r["scored"] or r["out"] or brake(stop - t, v) < 0.0):
		return _toward_first(play, r, dist.call(t), total) if first else on_path(from, to, dist.call(t))
	var d: float = dist.call(stop)
	if r["out"]:
		var last := (_toward_first(play, r, d, total) if first else on_path(from, to, d)) + _along(to - 1) * overrun(minf(t - stop, OVERRUN), v)
		return go_back(last, jog(t - stop - OVERRUN), side)
	if r["scored"]:
		return (_along(3) * overrun(minf(t - stop, OVERRUN), v)).move_toward(dugout(side), jog(t - stop - 0.5))
	if first:
		var more := overrun(t - stop, v)
		if rounds_first(play, r):
			return on_path(0, 2, total + more)
		return PlaySim.base_pos(1) + _along(0) * more + _right(0) * minf(FOUL_SIDE, more)
	return on_path(from, to, total - brake(stop - t, v))


static func _toward_first(play: Dictionary, r: Dictionary, d: float, total: float) -> Vector3:
	if rounds_first(play, r):
		return on_path(0, 2, d)
	return PlaySim.base_path_pos(0, d) + _right(0) * FOUL_SIDE * smoothstep(total * 0.4, total * 0.8, d) * (1.0 - smoothstep(total - 2.5, total, d))
