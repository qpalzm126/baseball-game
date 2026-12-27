extends RefCounted
## 玩家投球的控球，只做計算：瞄得越靠邊越散，出手太早球偏高、太晚偏低。
## 長度單位都是公尺。zone 是 Vector3(本壘板半寬, 好球帶下緣, 好球帶上緣)。

const BASE := 0.018
const OFFSPEED := 0.008
const TIRED := 0.05
const LATE_SPREAD := 0.07
## 瞄在好球帶邊線上多出來的散布；再往外照 edge 的平方增加，到 EDGE_CAP 為止。
const EDGE_SPREAD := 0.03
const EDGE_CAP := 1.3
## 時機最差時球被帶偏的距離。
const PULL := 0.10


## 瞄準點離好球帶中心多遠：0 是正中，1 在邊線上，最大 EDGE_CAP。
static func edge(aim: Vector2, zone: Vector3) -> float:
	var mid := (zone.y + zone.z) * 0.5
	return minf(maxf(absf(aim.x) / zone.x, absf(aim.y - mid) / ((zone.z - zone.y) * 0.5)), EDGE_CAP)


## 進壘點在瞄準點周圍的標準差。quality 是出手時機 0–1，tired 是疲勞 0–1。
static func spread(quality: float, tired: float, fastball: bool, aim: Vector2, zone: Vector3) -> float:
	var e := edge(aim, zone)
	return BASE + (0.0 if fastball else OFFSPEED) + TIRED * tired + EDGE_SPREAD * e * e + LATE_SPREAD * _late(quality)


## 出手時機把球帶偏的高度：太早（locked < sweet）是正的，球偏高；太晚是負的。
static func pull(locked: float, sweet: float, quality: float) -> float:
	return signf(sweet - locked) * PULL * _late(quality)


static func _late(quality: float) -> float:
	return pow(1.0 - clampf(quality, 0.0, 1.0), 1.5)
