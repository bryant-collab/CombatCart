class_name ModelLibrary
extends RefCounted

# Cached GLB loader with automatic bounding-box normalization,
# alignment, and optional subtle paint tinting.

const MODELS_DIR := "res://assets/models/"

static var _scene_cache: Dictionary = {}


static func has_model(model_id: String) -> bool:
	var path := MODELS_DIR + model_id + ".glb"
	return ResourceLoader.exists(path)


static func get_scene(model_id: String) -> PackedScene:
	if _scene_cache.has(model_id):
		return _scene_cache[model_id]
	var path := MODELS_DIR + model_id + ".glb"
	if not ResourceLoader.exists(path):
		_scene_cache[model_id] = null
		return null
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		_scene_cache[model_id] = res
		return res
	_scene_cache[model_id] = null
	return null


static func instantiate(
	model_id: String,
	target_size: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO,
	align_bottom: bool = false,
	tint_color: Color = Color(1.0, 1.0, 1.0, 0.0),
	tint_strength: float = 0.0
) -> Node3D:
	var scene := get_scene(model_id)
	if scene == null:
		return null

	var holder := Node3D.new()
	holder.name = "Model_" + model_id

	var inner := scene.instantiate() as Node3D
	if inner == null:
		holder.queue_free()
		return null

	inner.rotation_degrees = rot_deg
	holder.add_child(inner)

	# Compute combined local AABB of all meshes in holder space (after rotation)
	var bounds := _compute_local_aabb(inner, Transform3D(Basis.from_euler(inner.rotation), Vector3.ZERO))
	if bounds.size.length_squared() > 0.0001:
		var scale_factor := 1.0
		if target_size != Vector3.ZERO:
			var ratios: Array[float] = []
			if target_size.x > 0.0 and bounds.size.x > 0.0001:
				ratios.append(target_size.x / bounds.size.x)
			if target_size.y > 0.0 and bounds.size.y > 0.0001:
				ratios.append(target_size.y / bounds.size.y)
			if target_size.z > 0.0 and bounds.size.z > 0.0001:
				ratios.append(target_size.z / bounds.size.z)
			if ratios.size() > 0:
				# Uniform scale using minimum requested axis ratio to preserve proportions
				scale_factor = ratios[0]
				for r in ratios:
					scale_factor = minf(scale_factor, r)
		inner.scale = Vector3.ONE * scale_factor

		# Recompute offset to center X/Z and center or bottom-align Y
		var scaled_min := bounds.position * scale_factor
		var scaled_center := bounds.get_center() * scale_factor
		var offset := Vector3(-scaled_center.x, 0.0, -scaled_center.z)
		if align_bottom:
			offset.y = -scaled_min.y
		else:
			offset.y = -scaled_center.y
		inner.position = offset

	if tint_strength > 0.0 and tint_color.a > 0.0:
		_apply_subtle_tint(inner, tint_color, tint_strength)

	return holder


static func _compute_local_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var has_bounds := false
	var combined := AABB()

	if node is MeshInstance3D:
		var mi_self := node as MeshInstance3D
		if mi_self.mesh != null:
			combined = _transform_aabb(mi_self.mesh.get_aabb(), parent_xform)
			has_bounds = true

	for child in node.get_children():
		var child_xform := parent_xform
		if child is Node3D:
			var c3 := child as Node3D
			child_xform = parent_xform * c3.transform
		var sub := _compute_local_aabb(child, child_xform)
		if sub.size.length_squared() > 0.00001:
			if not has_bounds:
				combined = sub
				has_bounds = true
			else:
				combined = combined.merge(sub)

	return combined


static func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var p := aabb.position
	var s := aabb.size
	var corners := [
		Vector3(p.x, p.y, p.z),
		Vector3(p.x + s.x, p.y, p.z),
		Vector3(p.x, p.y + s.y, p.z),
		Vector3(p.x, p.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z),
		Vector3(p.x + s.x, p.y, p.z + s.z),
		Vector3(p.x, p.y + s.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z + s.z),
	]
	var first: Vector3 = xform * corners[0]
	var out := AABB(first, Vector3.ZERO)
	for i in range(1, corners.size()):
		out = out.expand(xform * corners[i])
	return out


static func _apply_subtle_tint(node: Node, tint_color: Color, strength: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var surf_count := mi.mesh.get_surface_count()
			for s in range(surf_count):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color.lerp(tint_color, clampf(strength, 0.0, 1.0))
					mi.set_surface_override_material(s, dup)
	for child in node.get_children():
		_apply_subtle_tint(child, tint_color, strength)
