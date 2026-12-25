extends RefCounted
## 閉關：把球員送進山洞，關掉遊戲也會繼續練最弱的一項，最多累積 FULL 小時。
## 閉關中照樣可以上場，沒有代價；想拿滿就過幾個小時回來收。

const Progress := preload("res://scripts/modes/progress.gd")
const HOUR := 3600.0
const FULL := 8.0                # 幾小時就滿了
const PER_HOUR := 6.0            # 每小時幾點修煉點（一輪小遊戲大約 30 點）
const MIN_TIME := 600.0          # 至少十分鐘才能收，免得一直進進出出
const CAVES := [0, 0, 2, 4]      # 每個山洞要到哪個境界才開

var progress: Progress


func _init(p_progress: Progress) -> void:
	progress = p_progress


static func now() -> float:
	return Time.get_unix_time_from_system()


## 第 i 個山洞裡的人：{"id", "key", "since"}，沒有人或存檔壞掉是空的。
func inside(i: int) -> Dictionary:
	var v: Variant = progress.file.get_value("retreat", "cave%d" % i, {})
	if v is Dictionary and v.get("id") is String and v.get("key") in ["bat", "pit"] and (v.get("since") is float or v.get("since") is int):
		return v
	return {}


## 這位球員（打擊或投球那一面）在哪個山洞，沒有是 -1。
func where(id: String, key: String) -> int:
	for i in CAVES.size():
		var who := inside(i)
		if who.get("id") == id and who.get("key") == key:
			return i
	return -1


func enter(i: int, id: String, key: String, at := now()) -> bool:
	if not inside(i).is_empty() or where(id, key) >= 0:
		return false
	progress.file.set_value("retreat", "cave%d" % i, {"id": id, "key": key, "since": at})
	progress.save()
	return true


## 進去幾秒了。手機時間被往回調的話當作剛進去。
func elapsed(i: int, at := now()) -> float:
	var who := inside(i)
	return clampf(at - float(who["since"]), 0.0, FULL * HOUR) if not who.is_empty() else 0.0


func filled(i: int, at := now()) -> float:
	return elapsed(i, at) / (FULL * HOUR)


func can_leave(i: int, at := now()) -> bool:
	return elapsed(i, at) >= MIN_TIME


## 現在出關有幾點。bonus 是境界加成。
func points(i: int, bonus := 1.0, at := now()) -> int:
	return roundi(elapsed(i, at) / HOUR * PER_HOUR * bonus)


func clear(i: int) -> void:
	progress.file.set_value("retreat", "cave%d" % i, {})
