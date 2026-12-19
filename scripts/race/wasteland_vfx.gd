class_name WastelandVFX
extends RefCounted

# Lightweight self-cleaning 3D combat & wasteland visual effects:
# explosions, armor-shatter sparks, welding bursts, and dust puffs.


static func spawn_explosion(parent: Node, pos: Vector3, scale_factor: float = 1.0, fiery: bool = true) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := _VfxBurst.new()
	parent.add_child(root)
	root.global_position = pos
	root.init_explosion(scale_factor, fiery)


static func spawn_sparks(parent: Node, pos: Vector3, count: int = 16, col: Color = Color(1.0, 0.78, 0.25)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var root := _VfxBurst.new()
	parent.add_child(root)
	root.global_position = pos
	root.init_sparks(count, col)


class _VfxBurst extends Node3D:
	var _life: float = 0.75
	var _max_life: float = 0.75
	var _core: MeshInstance3D = null
	var _ring: MeshInstance3D = null
	var _light: OmniLight3D = null
	var _base_scale: float = 1.0

	func init_explosion(scale_factor: float, fiery: bool) -> void:
		_base_scale = scale_factor
		_life = 0.85
		_max_life = 0.85

		# Flash fireball core
		_core = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.1 * scale_factor
		sm.height = 2.2 * scale_factor
		sm.radial_segments = 14
		sm.rings = 8
		_core.mesh = sm
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat.albedo_color = Color(1.0, 0.58, 0.14, 0.95) if fiery else Color(0.85, 0.72, 0.55, 0.85)
		_core.material_override = cmat
		add_child(_core)

		# Expanding ground shockwave ring
		_ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.75 * scale_factor
		tm.outer_radius = 1.15 * scale_factor
		tm.rings = 16
		tm.ring_segments = 8
		_ring.mesh = tm
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.albedo_color = Color(1.0, 0.45, 0.08, 0.75) if fiery else Color(0.8, 0.65, 0.42, 0.65)
		_ring.material_override = rmat
		_ring.position.y = 0.25
		add_child(_ring)

		# Brief fiery point light
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.52, 0.12) if fiery else Color(0.95, 0.82, 0.55)
		_light.light_energy = 5.5 * scale_factor
		_light.omni_range = 14.0 * scale_factor
		_light.position.y = 1.0
		add_child(_light)

		# Flying embers & dark smoke puffs
		var embers := CPUParticles3D.new()
		embers.one_shot = true
		embers.explosiveness = 0.92
		embers.amount = 22
		embers.lifetime = 0.72
		embers.direction = Vector3(0, 1, 0)
		embers.spread = 75.0
		embers.initial_velocity_min = 6.0 * scale_factor
		embers.initial_velocity_max = 16.0 * scale_factor
		embers.gravity = Vector3(0, -18.0, 0)
		embers.scale_amount_min = 0.16 * scale_factor
		embers.scale_amount_max = 0.42 * scale_factor
		var pm := BoxMesh.new()
		pm.size = Vector3(0.35, 0.35, 0.35)
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(1.0, 0.78, 0.22) if fiery else Color(0.68, 0.56, 0.42)
		pm.material = pmat
		embers.mesh = pm
		embers.emitting = true
		add_child(embers)

		var smoke := CPUParticles3D.new()
		smoke.one_shot = true
		smoke.explosiveness = 0.85
		smoke.amount = 10
		smoke.lifetime = 0.85
		smoke.direction = Vector3(0, 1, 0)
		smoke.spread = 65.0
		smoke.initial_velocity_min = 2.0 * scale_factor
		smoke.initial_velocity_max = 6.5 * scale_factor
		smoke.gravity = Vector3(0, 2.2, 0)
		smoke.scale_amount_min = 1.2 * scale_factor
		smoke.scale_amount_max = 2.4 * scale_factor
		var qm := QuadMesh.new()
		qm.size = Vector2(1.4, 1.4)
		var qmat := StandardMaterial3D.new()
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qmat.albedo_texture = WastelandMaterials.get_soft_particle_texture(64)
		qmat.albedo_color = Color(0.22, 0.18, 0.16, 0.65)
		qm.material = qmat
		smoke.mesh = qm
		smoke.emitting = true
		add_child(smoke)

	func init_sparks(count: int, col: Color) -> void:
		_life = 0.55
		_max_life = 0.55
		var sparks := CPUParticles3D.new()
		sparks.one_shot = true
		sparks.explosiveness = 0.95
		sparks.amount = count
		sparks.lifetime = 0.48
		sparks.direction = Vector3(0, 1, 0)
		sparks.spread = 80.0
		sparks.initial_velocity_min = 5.0
		sparks.initial_velocity_max = 13.0
		sparks.gravity = Vector3(0, -22.0, 0)
		var pm := BoxMesh.new()
		pm.size = Vector3(0.08, 0.08, 0.32)
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = col
		pm.material = pmat
		sparks.mesh = pm
		sparks.particle_flag_align_y = true
		sparks.emitting = true
		add_child(sparks)

	func _process(dt: float) -> void:
		_life -= dt
		if _life <= 0.0:
			queue_free()
			return
		var t := 1.0 - (_life / _max_life)
		if _core != null:
			var sc := lerpf(0.5, 2.3, t)
			_core.scale = Vector3.ONE * sc
			var cmat := _core.material_override as StandardMaterial3D
			if cmat != null:
				cmat.albedo_color.a = clampf((1.0 - t) * 1.15, 0.0, 1.0)
		if _ring != null:
			var rsc := lerpf(0.6, 3.6, t)
			_ring.scale = Vector3(rsc, 1.0, rsc)
			var rmat := _ring.material_override as StandardMaterial3D
			if rmat != null:
				rmat.albedo_color.a = clampf((1.0 - t) * 0.9, 0.0, 1.0)
		if _light != null:
			_light.light_energy = 5.5 * _base_scale * (1.0 - t) * (1.0 - t)
