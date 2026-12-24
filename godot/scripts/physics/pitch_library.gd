extends RefCounted
## 球種定義：以「轉速 + 轉軸方向 + 有效轉速比例」描述，位移由 Magnus 力自然算出。
## arm / rise 是位移方向（arm > 0 = 往投手慣用手那側，rise > 0 = 往上）。
## efficiency 是有效轉速比例，其餘是陀螺旋轉（不產生位移，例如滑球）。

const PITCHES := {
	"FF": {"name": "四縫線速球", "mph": 95.0, "rpm": 2350.0, "arm": 0.30, "rise": 0.95, "efficiency": 0.92, "weight": 40, "color": Color("ef4444")},
	"SI": {"name": "伸卡球", "mph": 93.0, "rpm": 2150.0, "arm": 0.85, "rise": 0.45, "efficiency": 0.90, "weight": 12, "color": Color("a855f7")},
	"SL": {"name": "滑球", "mph": 86.0, "rpm": 2450.0, "arm": -0.95, "rise": 0.10, "efficiency": 0.38, "weight": 20, "color": Color("22c55e")},
	"CU": {"name": "曲球", "mph": 79.0, "rpm": 2600.0, "arm": -0.45, "rise": -0.90, "efficiency": 0.80, "weight": 13, "color": Color("3b82f6")},
	"CH": {"name": "變速球", "mph": 86.0, "rpm": 1750.0, "arm": 0.80, "rise": 0.55, "efficiency": 0.88, "weight": 15, "color": Color("f59e0b")},
	# 以下只有球員卡的投手會投（weight 0：電腦投手不會選到）
	"FS": {"name": "指叉球", "mph": 87.0, "rpm": 1250.0, "arm": 0.55, "rise": 0.25, "efficiency": 0.70, "weight": 0, "color": Color("14b8a6")},
	"FC": {"name": "卡特球", "mph": 90.0, "rpm": 2400.0, "arm": -0.45, "rise": 0.75, "efficiency": 0.60, "weight": 0, "color": Color("ec4899")},
	"KN": {"name": "蝴蝶球", "mph": 74.0, "rpm": 950.0, "arm": 0.0, "rise": 1.0, "efficiency": 0.90, "weight": 0, "color": Color("eab308")},
}


static func random_key() -> String:
	var total := 0
	for k in PITCHES:
		total += int(PITCHES[k]["weight"])
	var r := randi() % total
	for k in PITCHES:
		r -= int(PITCHES[k]["weight"])
		if r < 0:
			return k
	return "FF"


## 回傳角速度向量（rad/s）。hand = 1 右投，-1 左投。
## 球往 +Z 飛時，Magnus 力方向 ∝ ω × v = (ω.y, -ω.x, 0)，因此 ω = (-fy, fx, 0)。
static func spin_vector(def: Dictionary, hand: int) -> Vector3:
	var d := Vector2(float(def["arm"]), float(def["rise"])).normalized()
	var fx := -float(hand) * d.x     # 右投的慣用手側是 -X（從捕手看是左邊）
	var fy := d.y
	var w := float(def["rpm"]) * TAU / 60.0
	var eff := float(def["efficiency"])
	var transverse := Vector3(-fy, fx, 0.0) * (w * eff)
	var gyro := Vector3(0.0, 0.0, 1.0) * (w * sqrt(maxf(0.0, 1.0 - eff * eff)))
	return transverse + gyro
