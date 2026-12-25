extends TextureRect
## 圓形的球員頭像，用在清單的列上。照片還沒拍好時先顯示色圈。

const CardRules := preload("res://scripts/cards/card_rules.gd")
const Portraits := preload("res://scripts/game/portraits.gd")
const SHADER := preload("res://shaders/player_badge.gdshader")

static var _material: ShaderMaterial
static var _blank: Texture2D

var card := {}


func _init(p_card := {}, side := 56.0) -> void:
	card = p_card
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		_blank = ImageTexture.create_from_image(img)
	material = _material
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_SCALE
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	self_modulate = CardRules.RARITY_COLORS[CardRules.rarity_of(card)]
	texture = _blank
	_refresh(card["id"])


func _refresh(id: String) -> void:
	if id != card["id"]:
		return
	var photo := Portraits.photo(card)
	if photo:
		texture = photo
		return
	var s := Portraits.studio()
	if s and not s.ready_for.is_connected(_refresh):
		s.ready_for.connect(_refresh)
