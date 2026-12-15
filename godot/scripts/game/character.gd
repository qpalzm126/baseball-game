extends Node3D
## 程式產生的風格化球員：平滑的錐形肢體、球衣配色（頂點色）、頭盔或球帽、手套、釘鞋、背號。
## 骨架不是用 Skeleton3D，而是每一幀依關節位置擺放各段肢體，手腳用兩段式 IK 求出手肘與膝蓋。
## 這樣動作可以完全由程式控制（例如雙手精準握在物理模擬的球棒上），效能也很好（每人約 20 個網格）。
##
## 本地座標：-Z 是角色面向的方向，+X 是角色的右手邊，+Y 向上。

const THIGH := 0.45
const SHIN := 0.44
const ANKLE_H := 0.08
const UPPER_ARM := 0.30
const FOREARM := 0.27
const SPINE := 0.50
const HIP_HALF := 0.10
const SHOULDER_HALF := 0.19
const HEAD_SCALE := 1.32

var colors := {}
var kind := "batter"
var number := "17"

var _body_mat: StandardMaterial3D
var _parts := {}
var _torso: Node3D
var _head: Node3D
var _head_inner: Node3D
var hand_pos := {"l": Vector3.ZERO, "r": Vector3.ZERO}   # 世界座標，給投手持球用


## kind = "batter" 或 "pitcher"。
func setup(p_kind: String, p_colors: Dictionary, p_number: String) -> void:
	kind = p_kind
	colors = p_colors
	number = p_number
	_body_mat = StandardMaterial3D.new()
	_body_mat.vertex_color_use_as_albedo = true
	_body_mat.roughness = 0.72
	_body_mat.rim_enabled = true
	_body_mat.rim = 0.3
	_body_mat.rim_tint = 0.6
	var jersey: Color = colors["jersey"]
	var pants: Color = colors["pants"]
	var socks: Color = colors["socks"]
	var trim: Color = colors["trim"]
	var skin: Color = colors["skin"]
	var shoe: Color = colors["shoe"]

	# 腿：大腿是褲子；小腿上段褲子、下段長襪
	for s in ["l", "r"]:
		_add_part("thigh_" + s, _lathe(THIGH, 0.085, 0.062, [[0.0, pants]], 0.012))
		_add_part("shin_" + s, _lathe(SHIN, 0.058, 0.042, [[0.0, socks], [0.56, trim], [0.62, pants]], 0.01))
		_add_part("foot_" + s, _lathe(0.26, 0.045, 0.04, [[0.0, Color(0.92, 0.92, 0.92)], [0.08, shoe]], 0.0, 1.0, 0.7))
		# 手臂：上臂是短袖（袖口滾邊）＋皮膚，前臂皮膚
		_add_part("upper_" + s, _lathe(UPPER_ARM, 0.05, 0.04, [[0.0, skin], [0.38, trim], [0.45, jersey]], 0.006))
		_add_part("fore_" + s, _lathe(FOREARM, 0.038, 0.03, [[0.0, skin]], 0.004))
		var hand_color: Color = colors.get("gloves", skin)
		_add_part("hand_" + s, _ellipsoid(Vector3(0.042, 0.05, 0.036), hand_color))

	# 骨盆（褲子＋腰帶）與軀幹（球衣）
	_add_part("pelvis", _lathe(0.22, 0.15, 0.17, [[0.0, pants], [0.84, Color(0.07, 0.07, 0.09)]], 0.0, 0.72))
	_torso = Node3D.new()
	add_child(_torso)
	var torso_mesh := MeshInstance3D.new()
	torso_mesh.mesh = _lathe(SPINE, 0.155, 0.19, [[0.0, jersey]], 0.02, 0.66, 0.6)
	torso_mesh.material_override = _body_mat
	_torso.add_child(torso_mesh)
	var num := Label3D.new()
	num.text = number
	num.font_size = 72
	num.pixel_size = 0.0032
	num.outline_size = 10
	num.modulate = trim
	num.outline_modulate = Color(1, 1, 1) if jersey.get_luminance() < 0.5 else Color(0.05, 0.08, 0.2)
	num.position = Vector3(0.0, 0.30, 0.132)
	num.double_sided = false
	_torso.add_child(num)
	_add_part("neck", _lathe(0.1, 0.05, 0.048, [[0.0, skin]]))

	# 頭：皮膚＋頭盔或球帽
	_head = Node3D.new()
	add_child(_head)
	# 頭整體放大成 Q 版比例，五官用著色器畫在頭上（簡單可愛的風格）
	_head_inner = Node3D.new()
	_head_inner.scale = Vector3.ONE * HEAD_SCALE
	_head.add_child(_head_inner)
	var head_mesh := MeshInstance3D.new()
	head_mesh.mesh = _ellipsoid(Vector3(0.095, 0.11, 0.1), skin)
	head_mesh.material_override = _face_material(skin, colors.get("eyes", Color(0.1, 0.08, 0.08)), colors.get("brows", Color(0.16, 0.11, 0.08)))
	_head_inner.add_child(head_mesh)
	var nose := MeshInstance3D.new()
	nose.mesh = _ellipsoid(Vector3(0.011, 0.013, 0.01), skin.darkened(0.05))
	nose.material_override = _body_mat
	nose.position = Vector3(0, -0.018, -0.097)
	_head_inner.add_child(nose)
	for sx in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = _ellipsoid(Vector3(0.016, 0.03, 0.022), skin.darkened(0.04))
		ear.material_override = _body_mat
		ear.position = Vector3(sx * 0.093, -0.005, 0.0)
		_head_inner.add_child(ear)
	var hat_color: Color = colors["hat"]
	var hat_mat := StandardMaterial3D.new()
	hat_mat.albedo_color = hat_color
	if kind == "batter":
		hat_mat.roughness = 0.18
		hat_mat.clearcoat_enabled = true
		hat_mat.clearcoat = 0.8
		var shell := _hemisphere(0.128, 0.9)
		shell.material_override = hat_mat
		shell.position = Vector3(0, 0.042, 0.012)
		_head_inner.add_child(shell)
		var brim := MeshInstance3D.new()
		brim.mesh = _ellipsoid(Vector3(0.1, 0.012, 0.07), hat_color, false)
		brim.material_override = hat_mat
		brim.position = Vector3(0, 0.05, -0.112)
		brim.rotation.x = 0.22
		_head_inner.add_child(brim)
		var flap := MeshInstance3D.new()
		flap.mesh = _ellipsoid(Vector3(0.022, 0.05, 0.045), hat_color, false)
		flap.material_override = hat_mat
		flap.name = "flap"
		_head_inner.add_child(flap)
	else:
		hat_mat.roughness = 0.8
		var crown := _hemisphere(0.118, 0.75)
		crown.material_override = hat_mat
		crown.position = Vector3(0, 0.035, 0.005)
		_head_inner.add_child(crown)
		var brim := MeshInstance3D.new()
		brim.mesh = _ellipsoid(Vector3(0.09, 0.008, 0.085), hat_color, false)
		brim.material_override = hat_mat
		brim.position = Vector3(0, 0.04, -0.12)
		brim.rotation.x = 0.18
		_head_inner.add_child(brim)
		var hair := MeshInstance3D.new()
		hair.mesh = _ellipsoid(Vector3(0.078, 0.055, 0.06), Color(0.12, 0.09, 0.07), false)
		hair.material_override = _body_mat
		hair.position = Vector3(0, 0.005, 0.05)
		_head_inner.add_child(hair)
	_no_shadows(_head)
	if kind == "pitcher":
		# 手套
		var mitt := MeshInstance3D.new()
		mitt.mesh = _ellipsoid(Vector3(0.085, 0.11, 0.045), Color(0.45, 0.26, 0.12))
		mitt.material_override = _body_mat
		mitt.name = "mitt"
		add_child(mitt)
		_parts["mitt"] = mitt


## 打者的護耳在面向投手那一側。side = 1 右打（護耳在左），-1 左打。
func set_flap_side(lead_is_left: bool) -> void:
	var flap := _head_inner.get_node_or_null("flap") as MeshInstance3D
	if flap:
		flap.position = Vector3(-0.105 if lead_is_left else 0.105, -0.01, 0.01)


## 頭上的配件不投射陰影，避免帽簷把整張臉遮暗。
func _no_shadows(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadows(c)


func _add_part(part_name: String, mesh: Mesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _body_mat
	add_child(mi)
	_parts[part_name] = mi


# ---------------------------------------------------------------- 擺姿勢

## pose 的欄位（全部是本地座標）：
## pelvis: Vector3、pelvis_yaw、chest_yaw、chest_tilt、chest_roll、head_yaw: float
## hand_l / hand_r / foot_l / foot_r: Vector3（腳的位置是腳踝在地面的投影）
## 可選：heel_l / heel_r（腳跟抬起高度）、glove_hand（"l" 或 "r"）
func apply_pose(pose: Dictionary) -> void:
	var pelvis: Vector3 = pose["pelvis"]
	var pb := Basis(Vector3.UP, float(pose.get("pelvis_yaw", 0.0)))
	var fwd := pb * Vector3(0, 0, -1)
	_place_frame(_parts["pelvis"], pb, pelvis + Vector3(0, -0.12, 0))

	# 腿
	for s in ["l", "r"]:
		var sign := -1.0 if s == "l" else 1.0
		var hip := pelvis + pb * Vector3(sign * HIP_HALF, -0.06, 0.0)
		var foot: Vector3 = pose["foot_" + s]
		var heel: float = pose.get("heel_" + s, 0.0)
		var ankle := foot + Vector3(0, ANKLE_H + heel, 0)
		var pole := hip + fwd * 0.6 + pb * Vector3(sign * 0.12, 0, 0)
		var knee := _ik(hip, ankle, THIGH, SHIN, pole)
		ankle = _reach(hip, ankle, THIGH + SHIN)
		_place_limb(_parts["thigh_" + s], hip, knee, THIGH, fwd)
		_place_limb(_parts["shin_" + s], knee, ankle, SHIN, fwd)
		var toe_dir: Vector3 = pose.get("toe_" + s, fwd)
		toe_dir.y = 0.0
		toe_dir = toe_dir.normalized()
		var heel_pt := ankle + Vector3(0, -ANKLE_H * 0.55, 0) - toe_dir * 0.06
		var toe_pt := heel_pt + (toe_dir + Vector3(0, -heel * 2.0, 0)).normalized() * 0.26
		_place_limb(_parts["foot_" + s], heel_pt, toe_pt, 0.26, Vector3.UP)

	# 軀幹
	var cb := Basis(Vector3.UP, float(pose.get("chest_yaw", 0.0))) * Basis(Vector3.RIGHT, -float(pose.get("chest_tilt", 0.0))) * Basis(Vector3.FORWARD, float(pose.get("chest_roll", 0.0)))
	var spine_base := pelvis + Vector3(0, -0.02, 0)
	_torso.transform = Transform3D(cb, spine_base)
	var neck_base := spine_base + cb * Vector3(0, SPINE - 0.03, 0)
	var neck_top := neck_base + cb * Vector3(0, 0.09, 0) + Vector3(0, 0.02, 0)
	_place_limb(_parts["neck"], neck_base, neck_top, 0.1, cb * Vector3(0, 0, -1))
	var hb := Basis(Vector3.UP, float(pose.get("head_yaw", 0.0))) * Basis(Vector3.RIGHT, float(pose.get("head_pitch", 0.0)))
	_head.transform = Transform3D(hb, neck_top + Vector3(0, 0.095 * HEAD_SCALE, 0))

	# 手臂
	var chest_fwd := cb * Vector3(0, 0, -1)
	for s in ["l", "r"]:
		var sign := -1.0 if s == "l" else 1.0
		var shoulder := neck_base + cb * Vector3(sign * SHOULDER_HALF, -0.05, 0.0)
		var target: Vector3 = pose["hand_" + s]
		var pole: Vector3 = pose.get("elbow_" + s, shoulder + cb * Vector3(sign * 0.3, -0.5, 0.25))
		var elbow := _ik(shoulder, target, UPPER_ARM, FOREARM, pole)
		var wrist := _reach(shoulder, target, UPPER_ARM + FOREARM)
		_place_limb(_parts["upper_" + s], shoulder, elbow, UPPER_ARM, chest_fwd)
		_place_limb(_parts["fore_" + s], elbow, wrist, FOREARM, chest_fwd)
		var hand_dir := (wrist - elbow).normalized()
		var hand_c := wrist + hand_dir * 0.035
		_place_frame(_parts["hand_" + s], _basis_from_y(hand_dir, chest_fwd), hand_c)
		hand_pos[s] = to_global(hand_c + hand_dir * 0.02)
		if _parts.has("mitt") and pose.get("glove_hand", "") == s:
			_place_frame(_parts["mitt"], _basis_from_y(hand_dir, chest_fwd), hand_c + hand_dir * 0.04)


## 兩段式 IK：回傳中間關節（手肘或膝蓋）的位置。
static func _ik(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := target - root
	var dist := clampf(d.length(), 0.02, l1 + l2 - 0.002)
	var dir := d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var a := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
	var h := sqrt(maxf(0.0, l1 * l1 - a * a))
	var pv := pole - root
	var perp := (pv - dir * pv.dot(dir))
	if perp.length() < 0.0001:
		perp = dir.cross(Vector3.RIGHT)
	return root + dir * a + perp.normalized() * h


static func _reach(root: Vector3, target: Vector3, max_len: float) -> Vector3:
	var d := target - root
	if d.length() > max_len - 0.002:
		return root + d.normalized() * (max_len - 0.002)
	return target


static func _basis_from_y(y_dir: Vector3, ref: Vector3) -> Basis:
	var y := y_dir.normalized()
	var r := ref
	if absf(y.dot(r.normalized())) > 0.95:
		r = Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT
	var x := y.cross(r).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _place_limb(mi: MeshInstance3D, a: Vector3, b: Vector3, length: float, ref: Vector3) -> void:
	var v := b - a
	var l := maxf(v.length(), 0.001)
	var basis := _basis_from_y(v / l, ref)
	mi.transform = Transform3D(basis.scaled_local(Vector3(1, l / length, 1)), a)


func _place_frame(mi: MeshInstance3D, basis: Basis, pos: Vector3) -> void:
	mi.transform = Transform3D(basis, pos)


# ---------------------------------------------------------------- 網格產生

## 繞 Y 軸旋轉的錐形肢體，兩端是圓頂。y 從 0 到 length；stops 是 [[起點 t, 顏色], ...]（t: 0 底 → 1 頂）。
## bulge 是中段肌肉的隆起量，depth 是前後方向的扁平比例，flat_bottom 讓底部稍微壓扁（鞋子）。
static func _lathe(length: float, r0: float, r1: float, stops: Array, bulge := 0.0, depth := 1.0, flat_bottom := 1.0) -> ArrayMesh:
	var rings: Array = []   # [y, r, t]
	var cap := 4
	for k in range(cap, 0, -1):
		var ang := float(k) / cap * PI * 0.5
		rings.append([-sin(ang) * r0 * 0.8 * flat_bottom, cos(ang) * r0, 0.0])
	# 均勻的環，再在每個換色點多插兩圈，讓顏色分界清楚（像真的球衣滾邊）
	var ts: Array[float] = []
	for k in 9:
		ts.append(float(k) / 8.0)
	for stop in stops:
		var st0 := float(stop[0])
		if st0 > 0.0 and st0 < 1.0:
			ts.append(st0 - 0.002)
			ts.append(st0)
	ts.sort()
	for t in ts:
		rings.append([t * length, lerpf(r0, r1, t) + bulge * sin(t * PI), t])
	for k in range(1, cap + 1):
		var ang := float(k) / cap * PI * 0.5
		rings.append([length + sin(ang) * r1 * 0.8, cos(ang) * r1, 1.0])
	var seg := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 底部與頂部的極點
	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	verts.append(Vector3(0, -r0 * 0.8 * flat_bottom, 0))
	cols.append(_stop_color(stops, 0.0))
	for ring in rings:
		var y: float = ring[0]
		var r: float = ring[1]
		var c: Color = _stop_color(stops, float(ring[2]))
		for i in seg:
			var a := TAU * i / seg
			verts.append(Vector3(cos(a) * r, y, sin(a) * r * depth))
			cols.append(c)
	verts.append(Vector3(0, length + r1 * 0.8, 0))
	cols.append(_stop_color(stops, 1.0))
	for i in verts.size():
		st.set_color(cols[i])
		st.add_vertex(verts[i])
	var nr := rings.size()
	var top := verts.size() - 1
	for i in seg:
		var j := (i + 1) % seg
		st.add_index(0)
		st.add_index(1 + j)
		st.add_index(1 + i)
	for r in nr - 1:
		var b0 := 1 + r * seg
		var b1 := 1 + (r + 1) * seg
		for i in seg:
			var j := (i + 1) % seg
			st.add_index(b0 + i)
			st.add_index(b1 + j)
			st.add_index(b1 + i)
			st.add_index(b0 + i)
			st.add_index(b0 + j)
			st.add_index(b1 + j)
	var last := 1 + (nr - 1) * seg
	for i in seg:
		var j := (i + 1) % seg
		st.add_index(top)
		st.add_index(last + i)
		st.add_index(last + j)
	st.generate_normals()
	return st.commit()


static func _ellipsoid(radii: Vector3, color: Color, _lit := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 10
	var seg := 16
	for r in rings + 1:
		var v := float(r) / rings
		var phi := PI * v
		for i in seg + 1:
			var u := float(i) / seg
			var th := TAU * u
			var n := Vector3(sin(phi) * cos(th), -cos(phi), sin(phi) * sin(th))
			st.set_color(color)
			st.set_normal((n / radii).normalized())
			st.add_vertex(n * radii)
	for r in rings:
		for i in seg:
			var a := r * (seg + 1) + i
			var b := a + seg + 1
			st.add_index(a)
			st.add_index(b + 1)
			st.add_index(b)
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b + 1)
	return st.commit()


func _hemisphere(radius: float, y_scale: float) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius
	s.is_hemisphere = true
	s.radial_segments = 24
	s.rings = 8
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.scale = Vector3(1.0, y_scale, 1.08)
	return mi


static func _stop_color(stops: Array, t: float) -> Color:
	var c: Color = stops[0][1]
	for st in stops:
		if t >= float(st[0]):
			c = st[1]
	return c


const FACE_SHADER := """
shader_type spatial;
uniform vec3 skin : source_color;
uniform vec3 eye_color : source_color;
uniform vec3 brow_color : source_color;
varying vec3 lp;
void vertex() { lp = VERTEX; }
float ellipse(vec2 p, vec2 c, vec2 r) { vec2 d = (p - c) / r; return dot(d, d); }
void fragment() {
	vec3 d = normalize(lp / vec3(0.095, 0.11, 0.1));
	vec3 col = skin;
	float rough = 0.65;
	if (d.z < 0.0) {
		vec2 p = vec2(atan(d.x, -d.z), asin(clamp(d.y, -1.0, 1.0)));
		vec2 q = vec2(abs(p.x), p.y);
		// 腮紅
		float blush = 1.0 - smoothstep(0.0, 1.0, ellipse(q, vec2(0.5, -0.28), vec2(0.13, 0.08)));
		col = mix(col, vec3(0.95, 0.55, 0.55), blush * 0.35);
		// 眼睛：直立的橢圓，加上高光
		float e = ellipse(q, vec2(0.3, 0.02), vec2(0.075, 0.115));
		float eye = 1.0 - smoothstep(0.85, 1.0, e);
		col = mix(col, eye_color, eye);
		float hl = ellipse(p, vec2(sign(p.x) * 0.3 + 0.025, 0.065), vec2(0.026, 0.032));
		col = mix(col, vec3(1.0), (1.0 - smoothstep(0.7, 1.0, hl)) * eye);
		rough = mix(rough, 0.15, eye);
		// 眉毛：微彎的粗線
		float bx = q.x - 0.3;
		float by = q.y - (0.23 - 1.6 * bx * bx + 0.06 * bx);
		float brow = (1.0 - smoothstep(0.016, 0.026, abs(by))) * (1.0 - smoothstep(0.08, 0.1, abs(bx)));
		col = mix(col, brow_color, brow);
		// 嘴巴：微笑的弧線
		vec2 m = p - vec2(0.0, -0.16);
		float r = length(m);
		float arc = (1.0 - smoothstep(0.014, 0.024, abs(r - 0.17))) * step(m.y, -0.08) * (1.0 - smoothstep(0.15, 0.17, abs(m.x)));
		col = mix(col, vec3(0.45, 0.16, 0.16), arc);
	}
	ALBEDO = col;
	EMISSION = col * 0.12;   // 背光時臉也不會太暗
	ROUGHNESS = rough;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
"""


static func _face_material(skin: Color, eyes: Color, brows: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = FACE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("skin", skin)
	m.set_shader_parameter("eye_color", eyes)
	m.set_shader_parameter("brow_color", brows)
	return m
