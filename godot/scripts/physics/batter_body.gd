extends RefCounted
## 打者身體的碰撞範圍，用來判斷觸身球。
## 以幾段膠囊近似 Poses.batter 的預備姿勢（投手出手到球進壘時的樣子），改打者姿勢時要一起調整。

const BallPhysics := preload("res://scripts/physics/ball_physics.gd")
const BatModel := preload("res://scripts/physics/bat_model.gd")

## [名稱, 一端, 另一端, 半徑]：右打者座標，x = 往本壘板方向離身體中心多遠，z = 相對打擊區正中間。
const PARTS := [
	["頭部", Vector3(0.09, 1.55, 0.13), Vector3(0.10, 1.63, 0.13), 0.14],
	["肩膀", Vector3(0.05, 1.30, -0.02), Vector3(-0.02, 1.30, 0.28), 0.11],
	["身體", Vector3(-0.04, 0.85, 0.11), Vector3(0.04, 1.28, 0.13), 0.16],
	["手臂", Vector3(0.10, 1.33, -0.07), Vector3(0.28, 1.20, 0.03), 0.05],
	["手臂", Vector3(0.28, 1.20, 0.03), Vector3(0.18, 1.33, 0.21), 0.045],
	["手臂", Vector3(-0.09, 1.33, 0.32), Vector3(0.07, 1.20, 0.46), 0.05],
	["手臂", Vector3(0.07, 1.20, 0.46), Vector3(0.10, 1.39, 0.32), 0.045],
	["腿部", Vector3(-0.03, 0.84, 0.00), Vector3(0.17, 0.48, -0.13), 0.085],
	["腿部", Vector3(0.17, 0.48, -0.13), Vector3(0.00, 0.09, -0.29), 0.055],
	["腿部", Vector3(-0.07, 0.84, 0.22), Vector3(0.15, 0.51, 0.39), 0.085],
	["腿部", Vector3(0.15, 0.51, 0.39), Vector3(-0.02, 0.09, 0.41), 0.055],
]
const Z_REACH := 0.75    # 身體前後最遠到哪裡，球還沒進這個範圍就不用細算


## 球從 prev 飛到 cur 這一步有沒有碰到打者。沒碰到回傳空字典，
## 碰到回傳 {part: 部位, pos: 球心位置, normal: 從身體指向球的方向}。
static func check(prev: Vector3, cur: Vector3, batter_side: int, st := Vector2.ZERO) -> Dictionary:
	if cur.z < st.y - Z_REACH or prev.z > st.y + Z_REACH:
		return {}
	var center := Vector3(BatModel.body_x_for(batter_side, st), 0.0, st.y)
	var mirror := Vector3(batter_side, 1.0, 1.0)
	var best := {}
	var best_travel := INF
	for part in PARTS:
		var a: Vector3 = center + (part[1] as Vector3) * mirror
		var b: Vector3 = center + (part[2] as Vector3) * mirror
		var near := Geometry3D.get_closest_points_between_segments(prev, cur, a, b)
		var off := near[0] - near[1]
		if off.length() > BallPhysics.RADIUS + float(part[3]):
			continue
		var travel := prev.distance_to(near[0])
		if travel < best_travel:
			best_travel = travel
			var normal := off.normalized() if off.length() > 0.001 else (prev - cur).normalized()
			best = {"part": part[0], "pos": near[0], "normal": normal}
	return best


## 打到身體之後彈開的速度：大部分的力道被身體吸收，球掉在附近。
static func deflect(vel: Vector3, normal: Vector3) -> Vector3:
	var into := minf(vel.dot(normal), 0.0)
	return (vel - normal * into) * 0.2 - normal * into * 0.12
