extends SceneTree
## 把 VRoid 官方範例模型的臉和頭髮，烤成匯入人物用的動漫頭 assets/characters/anime/。
## 來源是 VRoid Project 早期（β 版）放出的三個 CC0 範例模型，授權 CC0 也寫在模型檔裡（見 anime/LICENSE.txt）：
## HairSample_Female（f）、HairSample_Male（m）、AvatarSample_D_Darkness（d）。
## 現在 VRoid Studio 附的 AvatarSample_A、B、C 條款不同，不能拿來做捏角色的功能，不要換成那幾個。
## 原始檔每個 10 MB 以上，不放進 repo，下載位置寫在 LICENSE.txt。
##
## 重跑：godot --headless --path godot -s res://tools/bake_anime.gd -- HairSample_Female.vrm HairSample_Male.vrm AvatarSample_D_Darkness.vrm
##
## 顏色全部改成灰階或相對值，髮色、瞳色、膚色由 anime_head.gdshader 上色。頭髮依帽子的形狀先壓好、
## 藏在帽子裡的部分刪掉，所以每種髮型 × 每種帽子各一個網格。座標跟 player_parts.gd 一樣：-Z 是臉的方向。

const Avatar := preload("res://scripts/game/avatar.gd")
const Parts := preload("res://scripts/game/player_parts.gd")
const OUT := "res://assets/characters/anime/"

## 模型（公尺，原點在 Head 骨頭）→ 遊戲的頭。
const SCALE := {"f": 1.0, "m": 1.05, "d": 1.11}
const LIFT := {"f": -0.060, "m": -0.055, "d": -0.060}

const FACE_SIZE := 1024
## 貼圖在臉部圖集裡的位置：材質關鍵字 → [原圖取哪一塊（比例）, 放在哪裡（像素）, 部位編號]。
const FACE_PARTS := {
	"_Face_": [Rect2(0, 0, 1, 1), Rect2i(0, 0, 704, 704), 0],
	"EyeIris": [Rect2(0.08, 0.14, 0.84, 0.70), Rect2i(712, 4, 308, 280), 1],
	"EyeWhite": [Rect2(0, 0, 1, 1), Rect2i(712, 292, 308, 160), 2],
	"FaceMouth": [Rect2(0, 0, 1, 1), Rect2i(712, 460, 240, 240), 3],
	"FaceEyeline": [Rect2(0, 0, 1, 1), Rect2i(4, 712, 632, 304), 4],
	"FaceEyelash": [Rect2(0, 0, 1, 1), Rect2i(644, 712, 376, 144), 4],
	"FaceBrow": [Rect2(0, 0, 1, 1), Rect2i(644, 864, 376, 152), 5],
}
## 表情，順序跟 skinned_character.gd 的 FACES 一樣。
const FACES := ["ALL_Fun", "ALL_Angry", "ALL_Joy", "ALL_Sorrow", "EYE_Close"]
const PART_HAIR := 6

## 頭髮貼圖：[哪個模型, 材質名字的結尾]，在 Texture2DArray 裡的順序就是 UV2.y。
const HAIR_LAYERS := [["f", "HAIR_01"], ["m", "HAIR"], ["d", "HAIR_01"]]
const HAIR_TRIS := 3600
const HATS := {"cap": Parts.Hat.CAP, "helmet": Parts.Hat.HELMET, "catcher": Parts.Hat.CATCHER}

var _models := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in 3:
		_models["fmd"[i]] = _open(args[i])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_bake_face("f", "a")
	_bake_face("m", "c")
	_bake_hair_textures()
	var strands := {
		"bob": _bob(),
		"spiky": _strands("m", func(_box: AABB) -> bool: return true),
		"crop": _crop(),
		"straight": _long(),
		"twin": _crown() + _tails(false),
		"pony": _crown() + _tails(true),
	}
	for style: String in strands:
		for hat: String in HATS:
			_bake_hair(style, hat, strands[style])
	quit()


func _open(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	var a := Avatar.parse(bytes)
	assert(not a.has("error"), str(a.get("error")))
	var root: Node = (a["scene"] as PackedScene).instantiate()
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	a["root"] = root
	a["head"] = ((a["norm"] as Transform3D) * sk.get_bone_global_rest(sk.find_bone(a["bones"]["Head"]))).origin
	a["faces"] = Avatar._json_of(bytes)["meshes"][0]["primitives"][0]["extras"]["targetNames"]    # Godot 不保留表情的名字
	return a


## 網格的座標 → 頭的座標。
func _to_head(k: String, m: MeshInstance3D) -> Transform3D:
	var turn := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * (SCALE[k] as float)), Vector3(0, LIFT[k], 0))
	return turn * Transform3D(Basis(), -(_models[k]["head"] as Vector3)) * (_models[k]["place"] as Transform3D) * m.transform


func _mesh(k: String, name: String) -> MeshInstance3D:
	return (_models[k]["root"] as Node).find_children(name + "*", "MeshInstance3D", true, false)[0]


func _image(mat: Material) -> Image:
	var img := (mat as BaseMaterial3D).albedo_texture.get_image()
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	return img


# ---------------------------------------------------------------- 臉

func _bake_face(k: String, name_out: String) -> void:
	var m := _mesh(k, "Face")
	var to := _to_head(k, m)
	var nb := to.basis.inverse().transposed()
	var atlas := Image.create_empty(FACE_SIZE, FACE_SIZE, false, Image.FORMAT_RGBA8)
	var shine: Image
	for s in m.mesh.get_surface_count():
		if m.mesh.surface_get_material(s).resource_name.contains("EyeHighlight"):
			shine = _image(m.mesh.surface_get_material(s))
	var names: Array = _models[k]["faces"]
	var shapes := FACES.map(func(f: String) -> int:
		for i in names.size():
			if str(names[i]).ends_with("Fcl_" + f):
				return i
		return -1)
	assert(not shapes.has(-1))

	var out := _arrays()
	var blend: Array[Array] = []
	for f in FACES:
		blend.append([PackedVector3Array(), PackedVector3Array()])
	var painted := {}
	for s in m.mesh.get_surface_count():
		var name := m.mesh.surface_get_material(s).resource_name
		for key: String in FACE_PARTS:
			if not name.contains(key):
				continue
			var spec: Array = FACE_PARTS[key]
			if not painted.has(key):
				painted[key] = true
				_paint(atlas, _image(m.mesh.surface_get_material(s)), spec, shine)
			var arr := m.mesh.surface_get_arrays(s)
			var forms := m.mesh.surface_get_blend_shape_arrays(s)
			var at := Rect2(spec[1])
			at = Rect2(at.position / FACE_SIZE, at.size / FACE_SIZE)
			var from: Rect2 = spec[0]
			var remap := {}
			for i: int in arr[Mesh.ARRAY_INDEX]:
				if not remap.has(i):
					remap[i] = out[Mesh.ARRAY_VERTEX].size()
					out[Mesh.ARRAY_VERTEX].append(_tuck(to * arr[Mesh.ARRAY_VERTEX][i], Parts.Hat.CAP, 0.94))
					out[Mesh.ARRAY_NORMAL].append((nb * arr[Mesh.ARRAY_NORMAL][i]).normalized())
					var uv: Vector2 = (arr[Mesh.ARRAY_TEX_UV][i] - from.position) / from.size
					out[Mesh.ARRAY_TEX_UV].append(at.position + uv.clamp(Vector2.ZERO, Vector2.ONE) * at.size)
					out[Mesh.ARRAY_TEX_UV2].append(Vector2(spec[2], 0))
					for f in FACES.size():
						blend[f][0].append(_tuck(to * forms[shapes[f]][Mesh.ARRAY_VERTEX][i], Parts.Hat.CAP, 0.94))
						blend[f][1].append((nb * forms[shapes[f]][Mesh.ARRAY_NORMAL][i]).normalized())
				out[Mesh.ARRAY_INDEX].append(remap[i])
			break
	_neck(out, blend)
	var im := ImporterMesh.new()
	for f: String in FACES:
		im.add_blend_shape(f)
	im.set_blend_shape_mode(Mesh.BLEND_SHAPE_MODE_NORMALIZED)
	var full: Array[Array] = []
	for b: Array in blend:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b[0]
		a[Mesh.ARRAY_NORMAL] = b[1]
		full.append(a)
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, full)
	im.generate_lods(60.0, 0.0, [])
	_report("face_" + name_out, im)
	ResourceSaver.save(im.get_mesh(), OUT + "face_%s.res" % name_out, ResourceSaver.FLAG_COMPRESS)
	atlas.save_png(OUT + "face_%s.png" % name_out)


## 下巴底下接一小段脖子，轉頭時才不會看到身體的脖子開口。
func _neck(out: Array, blend: Array[Array]) -> void:
	var base: int = out[Mesh.ARRAY_VERTEX].size()
	var cols := 14
	for r in 4:
		var v := r / 3.0
		for c in cols + 1:
			var a := TAU * c / cols
			var d := Vector3(sin(a), 0, -cos(a))
			var p := Vector3(0, lerpf(-0.03, -0.125, v), lerpf(0.018, 0.022, v)) + d * lerpf(0.045, 0.037, v)
			out[Mesh.ARRAY_VERTEX].append(p)
			out[Mesh.ARRAY_NORMAL].append(d)
			out[Mesh.ARRAY_TEX_UV].append(Vector2(0.5, 0.72) * 704.0 / FACE_SIZE)
			out[Mesh.ARRAY_TEX_UV2].append(Vector2.ZERO)
			for b: Array in blend:
				b[0].append(p)
				b[1].append(d)
	for r in 3:
		for c in cols:
			var a := base + r * (cols + 1) + c
			var b := a + cols + 1
			for i in [a, b, b + 1, a, b + 1, a + 1]:
				out[Mesh.ARRAY_INDEX].append(i)


func _paint(atlas: Image, img: Image, spec: Array, shine: Image) -> void:
	var size := img.get_size()
	var part: int = spec[2]
	var ref := img.get_pixel(size.x / 2, int(size.y * 0.70))        # 嘴巴上方的膚色，全臉最亮的地方
	if part == 0:
		img = _skin(img, ref)
	elif part == 1:                                                 # 虹膜：R 明暗、G 高光、B 花紋的彩度
		for y in size.y:
			for x in size.x:
				var c := img.get_pixel(x, y)
				var h := shine.get_pixel(x * shine.get_width() / size.x, y * shine.get_height() / size.y)
				img.set_pixel(x, y, Color(c.get_luminance(), h.a * clampf(h.get_luminance() * 1.2, 0, 1), 0, c.a))
	elif part == 5:
		for y in size.y:
			for x in size.x:
				img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
	if part in [4, 5]:
		img.fix_alpha_edges()
	var src := Rect2i(Vector2i((spec[0] as Rect2).position * Vector2(size)), Vector2i((spec[0] as Rect2).size * Vector2(size)))
	var piece := img.get_region(src)
	var at: Rect2i = spec[1]
	piece.resize(at.size.x, at.size.y, Image.INTERPOLATE_LANCZOS)
	# 邊緣往外多塗幾個像素，縮小時才不會吃到隔壁
	for g: Vector2i in [Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -4), Vector2i(0, 4)]:
		if part != 0:
			atlas.blit_rect(piece, Rect2i(Vector2i.ZERO, at.size), at.position + g)
	atlas.blit_rect(piece, Rect2i(Vector2i.ZERO, at.size), at.position)


## 皮膚存成「跟基準膚色的比例」，畫在臉上的頭皮改成 alpha 0（著色器塗髮色）。
func _skin(img: Image, ref: Color) -> Image:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var scalp := 1.0 - smoothstep(0.30, 0.45, c.get_luminance()) if y < img.get_height() * 0.7 else 0.0
			var r := Color(c.r / ref.r, c.g / ref.g, c.b / ref.b)
			if scalp > 0.5:
				r = Color.WHITE
			# 膚色的大片漸層淡一點，腮紅和鼻影留著
			r = Color(1, 1, 1).lerp(r, 0.7)
			img.set_pixel(x, y, Color(minf(r.r, 1.0), minf(r.g, 1.0), minf(r.b, 1.0), 1.0 - scalp))
	return img


# ---------------------------------------------------------------- 頭髮

func _bake_hair_textures() -> void:
	var layers: Array[Image] = []
	for spec: Array in HAIR_LAYERS:
		var m := _mesh(spec[0], "Hair")
		for s in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(s)
			if mat.resource_name.ends_with(spec[1]):
				var img := _image(mat)
				img.resize(256, 512, Image.INTERPOLATE_LANCZOS)
				# 亮度除以平均，髮色才會準
				var sum := 0.0
				var n := 0.0
				for y in 512:
					for x in 256:
						var c := img.get_pixel(x, y)
						sum += c.get_luminance() * c.a
						n += c.a
				var mean := sum / n
				var grey := Image.create_empty(256, 512, false, Image.FORMAT_LA8)
				for y in 512:
					for x in 256:
						var c := img.get_pixel(x, y)
						grey.set_pixel(x, y, Color(Color.WHITE * clampf(c.get_luminance() / mean * 0.4, 0.0, 1.0), c.a))
				layers.append(grey)
				break
	assert(layers.size() == HAIR_LAYERS.size())
	# 橫排成一張圖，匯入設定（hair.png.import）切成 Texture2DArray
	var strip := Image.create_empty(256 * layers.size(), 512, false, Image.FORMAT_LA8)
	for i in layers.size():
		strip.blit_rect(layers[i], Rect2i(0, 0, 256, 512), Vector2i(256 * i, 0))
	strip.save_png(OUT + "hair.png")


## VRoid 的頭髮一束就是一個表面。keep(範圍) 決定要不要，不是頭髮貼圖的（髮夾、耳朵內側）一律不要。回傳 [{points, normals, uvs, index, layer}]。
func _strands(k: String, keep: Callable) -> Array:
	var m := _mesh(k, "Hair")
	var to := _to_head(k, m)
	var nb := to.basis.inverse().transposed()
	var layer := "fmd".find(k)
	var out := []
	for s in m.mesh.get_surface_count():
		if not m.mesh.surface_get_material(s).resource_name.ends_with(HAIR_LAYERS[layer][1]):
			continue
		var arr := m.mesh.surface_get_arrays(s)
		var remap := {}
		var one := {"points": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "index": PackedInt32Array(), "layer": layer}
		var box := AABB()
		for i: int in arr[Mesh.ARRAY_INDEX]:
			if not remap.has(i):
				remap[i] = remap.size()
				var p: Vector3 = to * arr[Mesh.ARRAY_VERTEX][i]
				box = AABB(p, Vector3.ZERO) if remap.size() == 1 else box.expand(p)
				one["points"].append(p)
				one["normals"].append((nb * arr[Mesh.ARRAY_NORMAL][i]).normalized())
				one["uvs"].append(arr[Mesh.ARRAY_TEX_UV][i])
			one["index"].append(remap[i])
		if not keep.call(box):
			continue
		one["box"] = box
		out.append(one)
	return out


## 齊瀏海的短髮，長度到下巴。
func _bob() -> Array:
	return _strands("d", func(_box: AABB) -> bool: return true)


## 同一頂短髮，後面的髮尾拉長到背部中間。
func _long() -> Array:
	var out := _bob()
	for one: Dictionary in out:
		var pts: PackedVector3Array = one["points"]
		for i in pts.size():
			var p := pts[i]
			var back := smoothstep(-0.02, 0.03, p.z)
			var down := maxf(0.0, 0.03 - p.y) * back
			var pull := smoothstep(0.0, 0.10, down)
			p.y -= down * 2.6
			p.x *= lerpf(1.0, 0.62, pull)
			p.z = lerpf(p.z, p.z * 0.7 + 0.018, pull)
			pts[i] = p
		one["points"] = pts
	return out


## 刺蝟頭剪短：瀏海離開眼睛，兩側停在耳朵上緣。
func _crop() -> Array:
	var out := _strands("m", func(_box: AABB) -> bool: return true)
	for one: Dictionary in out:
		var pts: PackedVector3Array = one["points"]
		for i in pts.size():
			var p := pts[i]
			var from := lerpf(0.045, 0.02, smoothstep(-0.03, 0.06, p.z))
			p.y = maxf(p.y, from) + minf(p.y - from, 0.0) * 0.55
			pts[i] = p
		one["points"] = pts
	return out


## 雙馬尾模型的瀏海、鬢角和頭頂。貓耳朵最高、馬尾最寬，都不要。
func _crown() -> Array:
	return _strands("f", func(box: AABB) -> bool: return box.end.y < 0.24 + LIFT["f"] and _reach(box) < 0.125)


static func _reach(box: AABB) -> float:
	return maxf(absf(box.position.x), absf(box.end.x))


## 兩側的馬尾，移到帽子外面。behind = 兩束都接到後腦勺，變成單馬尾。
func _tails(behind: bool) -> Array:
	var out := _strands("f", func(box: AABB) -> bool: return box.end.y < 0.24 + LIFT["f"] and _reach(box) >= 0.125)
	for one: Dictionary in out:
		var side := signf((one["box"] as AABB).get_center().x)
		var root := Vector3(side * 0.075, 0.175 + LIFT["f"], 0.03)
		var to := Transform3D(Basis(), Vector3(side * 0.098, 0.03, 0.045))
		if behind:
			to = Transform3D(Basis(Vector3.UP, -side * PI * 0.40), Vector3(side * 0.006, 0.05, 0.108))
		var pts: PackedVector3Array = one["points"]
		var ns: PackedVector3Array = one["normals"]
		for i in pts.size():
			pts[i] = to * (pts[i] - root)
			ns[i] = (to.basis * ns[i]).normalized()
		one["points"] = pts
		one["normals"] = ns
		one["free"] = true
	return out


func _bake_hair(style: String, hat: String, strands: Array) -> void:
	var kind: int = HATS[hat]
	var out := _arrays()
	_scalp(out)
	for one: Dictionary in strands:
		var base: int = out[Mesh.ARRAY_VERTEX].size()
		var pts: PackedVector3Array = one["points"]
		var hidden := PackedByteArray()
		for i in pts.size():
			var p := pts[i]
			hidden.append(0 if one.has("free") else int(_above(p, kind) > 0.12))
			if not one.has("free"):
				p = _tuck(p, kind, 0.965)
			out[Mesh.ARRAY_VERTEX].append(p)
			# 每一束自己的法線太碎，混一點從頭中心往外的方向，陰影才會是一整塊
			var round := (p - Vector3(0, -0.01, 0.0)).normalized()
			out[Mesh.ARRAY_NORMAL].append((one["normals"][i] as Vector3).lerp(round, 0.6).normalized())
			out[Mesh.ARRAY_TEX_UV].append(one["uvs"][i])
			out[Mesh.ARRAY_TEX_UV2].append(Vector2(PART_HAIR, one["layer"]))
		var ix: PackedInt32Array = one["index"]
		for t in range(0, ix.size(), 3):
			if hidden[ix[t]] and hidden[ix[t + 1]] and hidden[ix[t + 2]]:
				continue
			for j in 3:
				out[Mesh.ARRAY_INDEX].append(base + ix[t + j])
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, _compact(out, out[Mesh.ARRAY_INDEX]))
	im.generate_lods(60.0, 0.0, [])
	# 最細的一層超過預算就從下一層開始
	for l in im.get_surface_lod_count(0):
		var arr := im.get_surface_arrays(0)
		if (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 <= HAIR_TRIS:
			break
		if (im.get_surface_lod_indices(0, l) as PackedInt32Array).size() / 3 <= HAIR_TRIS or l == im.get_surface_lod_count(0) - 1:
			var lean := ImporterMesh.new()
			lean.add_surface(Mesh.PRIMITIVE_TRIANGLES, _compact(arr, im.get_surface_lod_indices(0, l)))
			lean.generate_lods(60.0, 0.0, [])
			im = lean
			break
	_report("hair_%s_%s" % [style, hat], im)
	ResourceSaver.save(im.get_mesh(), OUT + "hair_%s_%s.res" % [style, hat], ResourceSaver.FLAG_COMPRESS)


## 後腦勺：貼著頭皮的一層，補在髮束的縫隙後面。
func _scalp(out: Array) -> void:
	var rows := 6
	var cols := 20
	for r in rows + 1:
		for c in cols + 1:
			var v := float(r) / rows
			var e := lerpf(-0.85, 0.5, v)
			# 髮際線從太陽穴斜到耳後，往下收到脖子
			var edge := lerpf(2.05, 1.35, smoothstep(0.0, 0.55, v))
			var a := lerpf(edge, TAU - edge, float(c) / cols)
			var d := Parts.Builder.direction(a, e)
			var slim := lerpf(0.84, 1.0, smoothstep(0.0, 0.5, v))
			out[Mesh.ARRAY_VERTEX].append(d * Vector3(0.081 * slim, 0.098, 0.088 * slim))
			out[Mesh.ARRAY_NORMAL].append(d)
			out[Mesh.ARRAY_TEX_UV].append(Vector2(fposmod(c * 0.5, 1.0) * 0.9 + 0.05, lerpf(0.75, 0.2, v)))
			out[Mesh.ARRAY_TEX_UV2].append(Vector2(PART_HAIR, 0))
	for r in rows:
		for c in cols:
			var a := r * (cols + 1) + c
			var b := a + cols + 1
			for i in [a, b + 1, b, a, a + 1, b + 1]:
				out[Mesh.ARRAY_INDEX].append(i)


# ---------------------------------------------------------------- 帽子

static func _shell(hat: int) -> Array:
	return [Vector3(0.106, 0.106, 0.113), Vector3(0, 0.026, 0.002)] if hat == Parts.Hat.CAP else [Vector3(0.121, 0.117, 0.126), Vector3(0, 0.026, 0.006)]


## 比帽緣高多少（仰角，弧度）。
static func _above(p: Vector3, hat: int) -> float:
	var s := _shell(hat)
	var d: Vector3 = (p - s[1]) / s[0]
	var a := atan2(d.x, -d.z)
	var edge: float = Parts._cap_edge(a)
	if hat == Parts.Hat.HELMET:
		edge = Parts._helmet_edge(a, 0.0)
	elif hat == Parts.Hat.CATCHER:
		edge = Parts._catcher_edge(a)
	return asin(clampf(d.normalized().y, -1.0, 1.0)) - edge


## 帽緣以上的點壓進帽殼裡面，帽緣下方慢慢放開。
static func _tuck(p: Vector3, hat: int, fit: float) -> Vector3:
	var t := smoothstep(-0.35, 0.02, _above(p, hat))
	if t <= 0.0:
		return p
	var s := _shell(hat)
	var d: Vector3 = (p - s[1]) / s[0]
	var l := d.length()
	return s[1] + d / l * lerpf(l, minf(l, fit), t) * s[0]


# ---------------------------------------------------------------- 網格

static func _arrays() -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	out[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	out[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	out[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	out[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return out


## 只留下 index 用到的頂點。
static func _compact(arr: Array, index: PackedInt32Array) -> Array:
	var out := _arrays()
	var remap := {}
	for i in index:
		if not remap.has(i):
			remap[i] = remap.size()
			for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
				out[k].append(arr[k][i])
		out[Mesh.ARRAY_INDEX].append(remap[i])
	return out


static func _report(name: String, im: ImporterMesh) -> void:
	var arr := im.get_surface_arrays(0)
	var tris := [(arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3]
	for l in im.get_surface_lod_count(0):
		tris.append((im.get_surface_lod_indices(0, l) as PackedInt32Array).size() / 3)
	print(name, "  頂點 ", (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "  三角形（各層 LOD） ", tris)
