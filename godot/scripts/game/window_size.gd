extends RefCounted
## 桌面版的視窗大小：依螢幕可用範圍的比例放一個 16:9 的視窗，或全螢幕。
## 專案設定的 1600×900 是像素，在 Retina 螢幕上只有一半大，所以開遊戲時一律照螢幕重新算。

const NAMES := ["小", "中", "大", "全螢幕"]
const FULLSCREEN := 3
const DEFAULT := 1
const SCREEN_SHARE := [0.6, 0.8, 0.95]
const ASPECT := 16.0 / 9.0


## 網頁版、手機和 headless 的視窗不歸遊戲管。
static func adjustable() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"


## 螢幕可用範圍 area 裡，佔 share 比例的 16:9 視窗要多大。
static func fit(area: Vector2i, share: float) -> Vector2i:
	var w := minf(area.x * share, area.y * share * ASPECT)
	return Vector2i(roundi(w), roundi(w / ASPECT))


static func apply(choice: int) -> void:
	if not adjustable():
		return
	if choice == FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var size := fit(area.size, SCREEN_SHARE[choice])
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(area.position + (area.size - size) / 2)
