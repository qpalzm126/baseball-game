extends SceneTree
func _init() -> void:
	var root: Node = load("res://assets/characters/ubc/Superhero_Male_FullBody.gltf").instantiate()
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	for nm in ["spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_l", "lowerarm_l", "hand_l", "middle_01_l", "middle_04_leaf_l", "thumb_01_l", "thumb_04_leaf_l", "foot_l", "ball_leaf_l"]:
		var i := sk.find_bone(nm)
		print(nm, " ", sk.get_bone_global_rest(i).origin)
	var mi: MeshInstance3D = root.find_child("SuperHero_Male", true, false)
	var arr := mi.mesh.surface_get_arrays(0)
	print("format ", mi.mesh.surface_get_format(0), " surfaces ", mi.mesh.get_surface_count(), " blend ", mi.mesh.get_blend_shape_count())
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var per := bones.size() / v.size()
	print("verts ", v.size(), " per ", per, " transform ", mi.transform)
	var box := {}
	for k in v.size():
		var best := 0
		for j in per:
			if w[k * per + j] > w[k * per + best]: best = j
		var b := mi.skin.get_bind_name(bones[k * per + best])
		if not box.has(b): box[b] = AABB(v[k], Vector3.ZERO)
		box[b] = box[b].expand(v[k])
	for b in box: print("%-14s %s" % [b, box[b]])
	quit()
