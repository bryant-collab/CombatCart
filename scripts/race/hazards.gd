class_name WastelandHazards
extends Node

# Container module defining all dynamic & persistent wasteland hazards,
# projectiles, track-altering scars, Trailblazer turrets/dust fronts,
# fragile bridges, chained shortcut gates, and physical Vulture Salvage pickups.


class ScrapProjectile extends Node3D:
	var owner_id: int = 0
	var weapon_id: String = "scrap_cannon"
	var velocity: Vector3 = Vector3.ZERO
	var lifetime: float = 2.6
	var radius: float = 1.45
	var homing_target: Node3D = null
	var turn_rate: float = 4.2
	var is_turret_shot: bool = false
	var is_breacher: bool = false
	var is_harpoon: bool = false
	var deflected: bool = false
	var _spin_node: Node3D = null

	func setup(p_owner: int, p_weapon: String, p_pos: Vector3, p_dir: Vector3, speed: float, color: Color) -> void:
		owner_id = p_owner
		weapon_id = p_weapon
		position = p_pos
		velocity = p_dir.normalized() * speed
		is_breacher = (p_weapon == "shortcut_breacher")
		is_harpoon = (p_weapon == "grinder_harpoon")

		var gun_mat := WastelandMaterials.get_gunmetal_material()
		var haz_mat := WastelandMaterials.get_hazard_stripe_material()
		var glow_mat := StandardMaterial3D.new()
		glow_mat.albedo_color = color
		glow_mat.emission_enabled = true
		glow_mat.emission = color
		glow_mat.emission_energy_multiplier = 2.8

		var plume_mat := StandardMaterial3D.new()
		plume_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		plume_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		plume_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		plume_mat.albedo_color = Color(color.r, color.g, color.b, 0.85)

		if p_weapon == "sawblade_ram":
			radius = 1.75
			_spin_node = Node3D.new()
			add_child(_spin_node)
			var disc := MeshInstance3D.new()
			disc.mesh = _build_proj_sawblade(0.92, 0.10, 16)
			disc.material_override = WastelandMaterials.get_gunmetal_material(Color(0.72, 0.68, 0.65))
			_spin_node.add_child(disc)
			var rim := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 0.72
			rm.outer_radius = 0.86
			rm.rings = 16
			rm.ring_segments = 6
			rim.mesh = rm
			rim.material_override = glow_mat
			_spin_node.add_child(rim)
		elif p_weapon == "thunder_spears" or p_weapon == "turret_rocket":
			radius = 1.65
			var body := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.16
			bm.bottom_radius = 0.18
			bm.height = 1.45
			body.mesh = bm
			body.material_override = gun_mat
			body.rotation_degrees.x = 90.0
			add_child(body)
			var nose := MeshInstance3D.new()
			var nm := CylinderMesh.new()
			nm.top_radius = 0.02
			nm.bottom_radius = 0.17
			nm.height = 0.48
			nose.mesh = nm
			nose.material_override = glow_mat
			nose.rotation_degrees.x = -90.0
			nose.position.z = -0.94
			add_child(nose)
			# 4 tail fins
			for f in range(4):
				var fin := MeshInstance3D.new()
				var fm := BoxMesh.new()
				fm.size = Vector3(0.05, 0.36, 0.34)
				fin.mesh = fm
				fin.material_override = haz_mat
				var a := float(f) * PI * 0.5
				fin.position = Vector3(cos(a) * 0.20, sin(a) * 0.20, 0.55)
				fin.rotation.z = a
				add_child(fin)
			var jet := MeshInstance3D.new()
			var jm := CylinderMesh.new()
			jm.top_radius = 0.03
			jm.bottom_radius = 0.16
			jm.height = 1.05
			jet.mesh = jm
			jet.material_override = plume_mat
			jet.rotation_degrees.x = 90.0
			jet.position.z = 1.25
			add_child(jet)
		elif is_harpoon:
			radius = 1.55
			var shaft := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.06
			sm.bottom_radius = 0.06
			sm.height = 1.8
			shaft.mesh = sm
			shaft.material_override = gun_mat
			shaft.rotation_degrees.x = 90.0
			add_child(shaft)
			var tip := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.02
			tm.bottom_radius = 0.24
			tm.height = 0.55
			tip.mesh = tm
			tip.material_override = glow_mat
			tip.rotation_degrees.x = -90.0
			tip.position.z = -1.05
			add_child(tip)
			var trail := MeshInstance3D.new()
			var trm := CylinderMesh.new()
			trm.top_radius = 0.03
			trm.bottom_radius = 0.08
			trm.height = 1.8
			trail.mesh = trm
			trail.material_override = plume_mat
			trail.rotation_degrees.x = 90.0
			trail.position.z = 1.6
			add_child(trail)
		elif is_breacher:
			radius = 2.4
			var shell := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.34
			sm.bottom_radius = 0.38
			sm.height = 1.35
			shell.mesh = sm
			shell.material_override = haz_mat
			shell.rotation_degrees.x = 90.0
			add_child(shell)
			var warhead := MeshInstance3D.new()
			var wm := SphereMesh.new()
			wm.radius = 0.36
			wm.height = 0.72
			warhead.mesh = wm
			warhead.material_override = glow_mat
			warhead.position.z = -0.68
			add_child(warhead)
			var jet := MeshInstance3D.new()
			var jm := CylinderMesh.new()
			jm.top_radius = 0.06
			jm.bottom_radius = 0.30
			jm.height = 1.2
			jet.mesh = jm
			jet.material_override = plume_mat
			jet.rotation_degrees.x = 90.0
			jet.position.z = 1.25
			add_child(jet)
		else:
			# scrap_cannon: glowing jagged molten slug + fiery tracer tail
			radius = 1.45
			var slug := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.36
			sm.height = 0.72
			sm.radial_segments = 8
			sm.rings = 5
			slug.mesh = sm
			slug.material_override = glow_mat
			add_child(slug)
			var tail := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.04
			tm.bottom_radius = 0.24
			tm.height = 1.45
			tail.mesh = tm
			tail.material_override = plume_mat
			tail.rotation_degrees.x = 90.0
			tail.position.z = 0.85
			add_child(tail)

	func _build_proj_sawblade(rad: float, thick: float, teeth: int) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ht := thick * 0.5
		var ir := rad * 0.76
		for i in range(teeth):
			var a0 := float(i) / float(teeth) * TAU
			var a1 := (float(i) + 0.45) / float(teeth) * TAU
			var a2 := float(i + 1) / float(teeth) * TAU
			var ct := Vector3(0, ht, 0)
			var cb := Vector3(0, -ht, 0)
			var p0t := Vector3(cos(a0) * ir, ht, sin(a0) * ir)
			var p1t := Vector3(cos(a1) * rad, ht, sin(a1) * rad)
			var p2t := Vector3(cos(a2) * ir, ht, sin(a2) * ir)
			var p0b := Vector3(p0t.x, -ht, p0t.z)
			var p1b := Vector3(p1t.x, -ht, p1t.z)
			var p2b := Vector3(p2t.x, -ht, p2t.z)
			st.add_vertex(ct); st.add_vertex(p0t); st.add_vertex(p1t)
			st.add_vertex(ct); st.add_vertex(p1t); st.add_vertex(p2t)
			st.add_vertex(cb); st.add_vertex(p1b); st.add_vertex(p0b)
			st.add_vertex(cb); st.add_vertex(p2b); st.add_vertex(p1b)
		st.generate_normals()
		return st.commit()

	func step(dt: float) -> bool:
		lifetime -= dt
		if lifetime <= 0.0:
			return false
		if homing_target != null and is_instance_valid(homing_target) and not deflected:
			var desired := (homing_target.global_position + Vector3(0, 0.8, 0) - global_position).normalized()
			var spd := velocity.length()
			velocity = velocity.normalized().lerp(desired, clampf(turn_rate * dt, 0.0, 1.0)).normalized() * spd
		global_position += velocity * dt
		if velocity.length_squared() > 0.1:
			look_at(global_position + velocity, Vector3.UP)
		if _spin_node != null:
			_spin_node.rotation.y += dt * 26.0
		return true


class MortarShell extends Node3D:
	var owner_id: int = 0
	var weapon_id: String = "bridge_mortar"
	var velocity: Vector3 = Vector3.ZERO
	var gravity: float = 28.0

	func setup(p_owner: int, p_weapon: String, p_pos: Vector3, p_dir: Vector3) -> void:
		owner_id = p_owner
		weapon_id = p_weapon
		position = p_pos + Vector3(0, 2.2, 0)
		velocity = p_dir.normalized() * 44.0 + Vector3(0, 15.5, 0)

		var gun_mat := WastelandMaterials.get_gunmetal_material()
		var glow_mat := StandardMaterial3D.new()
		glow_mat.albedo_color = Color(1.0, 0.42, 0.08)
		glow_mat.emission_enabled = true
		glow_mat.emission = Color(1.0, 0.36, 0.05)
		glow_mat.emission_energy_multiplier = 3.2

		# Artillery mortar bomb casing + glowing nose + 4 stabilizing fins + smoke/ember trail
		var body := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.28
		bm.bottom_radius = 0.34
		bm.height = 1.15
		body.mesh = bm
		body.material_override = gun_mat
		body.rotation_degrees.x = 90.0
		add_child(body)

		var nose := MeshInstance3D.new()
		var nm := SphereMesh.new()
		nm.radius = 0.30
		nm.height = 0.60
		nose.mesh = nm
		nose.material_override = glow_mat
		nose.position.z = -0.58
		add_child(nose)

		for f in range(4):
			var fin := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.06, 0.42, 0.38)
			fin.mesh = fm
			fin.material_override = WastelandMaterials.get_hazard_stripe_material()
			var a := float(f) * PI * 0.5
			fin.position = Vector3(cos(a) * 0.24, sin(a) * 0.24, 0.48)
			fin.rotation.z = a
			add_child(fin)

		var trail := CPUParticles3D.new()
		trail.amount = 18
		trail.lifetime = 0.45
		trail.local_coords = false
		trail.direction = Vector3(0, 0, 1)
		trail.spread = 20.0
		trail.initial_velocity_min = 1.0
		trail.initial_velocity_max = 3.5
		trail.gravity = Vector3(0, 1.5, 0)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.8, 0.8)
		var qmat := StandardMaterial3D.new()
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qmat.albedo_texture = WastelandMaterials.get_soft_particle_texture(64)
		qmat.albedo_color = Color(0.95, 0.48, 0.16, 0.65)
		qm.material = qmat
		trail.mesh = qm
		trail.emitting = true
		add_child(trail)

	func step(dt: float, ground_y: float = 0.0) -> bool:
		velocity.y -= gravity * dt
		global_position += velocity * dt
		if velocity.length_squared() > 0.2:
			look_at(global_position + velocity, Vector3.UP)
		return global_position.y > ground_y + 0.25


class PersistentHazard extends Node3D:
	# Covers: crater (Bridge-Buster), napalm_wall (Napalm Tanker), oil_slick, mine, smoke
	var owner_id: int = 0
	var hazard_type: String = "oil_slick"
	var radius: float = 3.8
	var lifetime: float = 45.0
	var armed_delay: float = 0.55
	var active: bool = true
	var _blink_mesh: MeshInstance3D = null
	var _flicker_light: OmniLight3D = null
	var _t: float = 0.0

	func setup(p_owner: int, p_type: String, p_pos: Vector3, p_yaw: float = 0.0) -> void:
		owner_id = p_owner
		hazard_type = p_type
		position = Vector3(p_pos.x, p_pos.y + 0.06, p_pos.z)
		rotation.y = p_yaw

		match p_type:
			"crater":
				radius = 4.6
				lifetime = 999.0 # Persists all remaining laps!
				armed_delay = 0.1
				_build_crater()
			"napalm_wall":
				radius = 5.4
				lifetime = 32.0 # Persists for ~1 full lap!
				armed_delay = 0.2
				_build_napalm()
			"oil_slick":
				radius = 3.8
				lifetime = 48.0
				armed_delay = 0.5
				_build_oil()
			"mine":
				radius = 2.6
				lifetime = 999.0
				armed_delay = 0.65
				_build_mine()
			"smoke":
				radius = 6.5
				lifetime = 8.5
				armed_delay = 0.0
				_build_smoke()

	func _build_crater() -> void:
		# Sculpted radial jagged blast crater rim + molten char core + scattered rubble
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 18
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(position.x * 13.0 + position.z * 7.0)) + 17
		var inner_ring: PackedVector3Array = PackedVector3Array()
		var crest_ring: PackedVector3Array = PackedVector3Array()
		var outer_ring: PackedVector3Array = PackedVector3Array()
		for i in range(segs):
			var a := float(i) / float(segs) * TAU
			var j := rng.randf_range(0.84, 1.16)
			inner_ring.append(Vector3(cos(a) * 2.15 * j, -0.02, sin(a) * 2.15 * j))
			crest_ring.append(Vector3(cos(a) * 3.55 * j, 0.42 * rng.randf_range(0.75, 1.25), sin(a) * 3.55 * j))
			outer_ring.append(Vector3(cos(a) * 4.95 * j, 0.0, sin(a) * 4.95 * j))

		for i in range(segs):
			var n := (i + 1) % segs
			# Outer slope up to rim crest
			st.add_vertex(outer_ring[i]); st.add_vertex(outer_ring[n]); st.add_vertex(crest_ring[n])
			st.add_vertex(outer_ring[i]); st.add_vertex(crest_ring[n]); st.add_vertex(crest_ring[i])
			# Inner slope down into blast pit
			st.add_vertex(crest_ring[i]); st.add_vertex(crest_ring[n]); st.add_vertex(inner_ring[n])
			st.add_vertex(crest_ring[i]); st.add_vertex(inner_ring[n]); st.add_vertex(inner_ring[i])
		st.generate_normals()

		var rim := MeshInstance3D.new()
		rim.mesh = st.commit()
		rim.material_override = WastelandMaterials.get_concrete_material(Color(0.20, 0.16, 0.14))
		add_child(rim)

		# Glowing molten scorch floor inside crater pit
		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.4
		cm.bottom_radius = 2.2
		cm.height = 0.08
		core.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.10, 0.06, 0.05)
		cmat.emission_enabled = true
		cmat.emission = Color(0.95, 0.30, 0.05)
		cmat.emission_energy_multiplier = 1.6
		cmat.roughness = 0.95
		core.material_override = cmat
		core.position.y = 0.04
		add_child(core)

		# Scattered jagged asphalt/rock rubble chunks around the rim
		var rubble_mat := WastelandMaterials.get_concrete_material(Color(0.26, 0.22, 0.19))
		for r in range(8):
			var a := float(r) / 8.0 * TAU + rng.randf_range(-0.25, 0.25)
			var dist := rng.randf_range(3.3, 4.7)
			var chunk := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(rng.randf_range(0.45, 0.95), rng.randf_range(0.28, 0.55), rng.randf_range(0.42, 0.85))
			chunk.mesh = bm
			chunk.material_override = rubble_mat
			chunk.position = Vector3(cos(a) * dist, 0.18, sin(a) * dist)
			chunk.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
			add_child(chunk)

	func _build_napalm() -> void:
		# Scorched blackened burn strip across road
		var burn := MeshInstance3D.new()
		var bm := PlaneMesh.new()
		bm.size = Vector2(11.4, 3.2)
		burn.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.08, 0.05, 0.04)
		bmat.emission_enabled = true
		bmat.emission = Color(0.85, 0.24, 0.04)
		bmat.emission_energy_multiplier = 0.9
		bmat.roughness = 0.95
		burn.material_override = bmat
		burn.position.y = 0.03
		add_child(burn)

		# Layered crossed animated fire-wall shader sheets (visible from every angle!)
		var fire_mat := WastelandMaterials.get_napalm_fire_material()
		for layer in range(3):
			var sheet := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(11.2, 3.35)
			qm.subdivide_width = 8
			qm.subdivide_depth = 4
			sheet.mesh = qm
			sheet.material_override = fire_mat
			sheet.position = Vector3(0.0, 1.62, (layer - 1) * 0.65)
			sheet.rotation_degrees.y = (layer - 1) * 14.0
			add_child(sheet)

		# Rising ember sparks
		var embers := CPUParticles3D.new()
		embers.amount = 24
		embers.lifetime = 1.15
		embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		embers.emission_box_extents = Vector3(5.2, 0.25, 0.85)
		embers.direction = Vector3(0, 1, 0)
		embers.spread = 22.0
		embers.initial_velocity_min = 2.5
		embers.initial_velocity_max = 6.0
		embers.gravity = Vector3(0, 1.0, 0)
		var em := BoxMesh.new()
		em.size = Vector3(0.10, 0.18, 0.10)
		var emat := StandardMaterial3D.new()
		emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		emat.albedo_color = Color(1.0, 0.78, 0.22)
		em.material = emat
		embers.mesh = em
		embers.emitting = true
		add_child(embers)

		_flicker_light = OmniLight3D.new()
		_flicker_light.light_color = Color(1.0, 0.45, 0.08)
		_flicker_light.light_energy = 3.5
		_flicker_light.omni_range = 12.0
		_flicker_light.position = Vector3(0, 1.6, 0)
		add_child(_flicker_light)

	func _build_oil() -> void:
		# Organic iridescent thin-film petroleum slick shader puddle
		var puddle := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(8.2, 8.2)
		puddle.mesh = pm
		puddle.material_override = WastelandMaterials.get_oil_slick_material()
		puddle.position.y = 0.03
		add_child(puddle)

		# Toppled leaking rusted oil drum at puddle edge
		var drum := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.34
		dm.bottom_radius = 0.34
		dm.height = 0.96
		dm.radial_segments = 12
		drum.mesh = dm
		drum.material_override = WastelandMaterials.get_rusted_steel_material(Color(0.32, 0.20, 0.14), true)
		drum.position = Vector3(2.4, 0.34, 1.2)
		drum.rotation_degrees = Vector3(0.0, 32.0, 86.0)
		add_child(drum)

	func _build_mine() -> void:
		var mine_model := ModelLibrary.instantiate("wasteland_mine", Vector3(2.15, 0.0, 0.0), Vector3.ZERO, true)
		if mine_model != null:
			add_child(mine_model)
		else:
			var body := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.85
			cm.bottom_radius = 1.05
			cm.height = 0.35
			body.mesh = cm
			body.material_override = WastelandMaterials.get_gunmetal_material()
			body.position.y = 0.18
			add_child(body)

		# Subtle pulsing red arming ring on the ground so mines read clearly at speed
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.15
		tm.outer_radius = 1.32
		tm.rings = 18
		tm.ring_segments = 6
		ring.mesh = tm
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.albedo_color = Color(1.0, 0.16, 0.08, 0.55)
		ring.material_override = rmat
		ring.position.y = 0.06
		add_child(ring)

		_blink_mesh = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.20
		sm.height = 0.40
		_blink_mesh.mesh = sm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.15, 0.1)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.12, 0.08)
		bmat.emission_energy_multiplier = 3.8
		_blink_mesh.material_override = bmat
		_blink_mesh.position.y = 0.62 if mine_model != null else 0.42
		add_child(_blink_mesh)

	func _build_smoke() -> void:
		# Billowing dark wasteland soot particle cloud
		var cloud := CPUParticles3D.new()
		cloud.amount = 34
		cloud.lifetime = 2.1
		cloud.preprocess = 0.8
		cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cloud.emission_box_extents = Vector3(4.2, 0.8, 2.2)
		cloud.direction = Vector3(0, 1, 0)
		cloud.spread = 45.0
		cloud.initial_velocity_min = 0.8
		cloud.initial_velocity_max = 2.4
		cloud.gravity = Vector3(0, 0.4, 0)
		cloud.scale_amount_min = 2.6
		cloud.scale_amount_max = 4.6
		cloud.position.y = 1.2
		var qm := QuadMesh.new()
		qm.size = Vector2(1.4, 1.4)
		var qmat := StandardMaterial3D.new()
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qmat.albedo_texture = WastelandMaterials.get_soft_particle_texture(64)
		qmat.albedo_color = Color(0.20, 0.18, 0.17, 0.72)
		qm.material = qmat
		cloud.mesh = qm
		cloud.emitting = true
		add_child(cloud)

	func step(dt: float) -> bool:
		_t += dt
		if armed_delay > 0.0:
			armed_delay -= dt
		lifetime -= dt
		if _blink_mesh != null:
			_blink_mesh.visible = fmod(_t, 0.45) < 0.24
		if _flicker_light != null:
			_flicker_light.light_energy = 3.2 + sin(_t * 19.0) * 0.85 + cos(_t * 31.0) * 0.45
		return active and lifetime > 0.0


class ScrapPickup extends Node3D:
	var value: int = 18
	var is_cache: bool = false
	var collected: bool = false
	var vacuum_target: Node3D = null
	var _t: float = 0.0
	var _base_y: float = 0.75

	func setup(p_pos: Vector3, p_value: int, p_is_cache: bool = false) -> void:
		position = p_pos
		_base_y = p_pos.y
		value = p_value
		is_cache = p_is_cache

		var target_h := 1.45 if p_is_cache else 0.92
		var cache_model := ModelLibrary.instantiate("scrap_cache", Vector3(0.0, target_h, 0.0), Vector3.ZERO, false)
		if cache_model != null:
			add_child(cache_model)
		else:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.15, 0.85, 1.15) if p_is_cache else Vector3(0.65, 0.55, 0.65)
			m.mesh = bm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(1.0, 0.78, 0.22) if p_is_cache else Color(0.95, 0.58, 0.16)
			mat.metallic = 0.75
			mat.roughness = 0.35
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.62, 0.12)
			mat.emission_energy_multiplier = 1.7 if p_is_cache else 1.2
			m.material_override = mat
			add_child(m)

		# Subtle golden beacon halo ring so scrap caches read clearly against desert dust
		if p_is_cache:
			var halo := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 1.05
			tm.outer_radius = 1.22
			tm.rings = 18
			tm.ring_segments = 6
			halo.mesh = tm
			var hmat := StandardMaterial3D.new()
			hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			hmat.albedo_color = Color(1.0, 0.76, 0.18, 0.52)
			halo.material_override = hmat
			halo.position.y = -0.55
			add_child(halo)

	func step(dt: float) -> bool:
		_t += dt
		rotation.y += dt * 2.8
		if vacuum_target != null and is_instance_valid(vacuum_target):
			var target_pos := vacuum_target.global_position + Vector3(0, 1.1, 0)
			global_position = global_position.lerp(target_pos, clampf(dt * 14.0, 0.0, 1.0))
			scale = scale.lerp(Vector3(0.2, 0.2, 0.2), clampf(dt * 10.0, 0.0, 1.0))
			if global_position.distance_to(target_pos) < 1.2:
				return false
			return true
		position.y = _base_y + sin(_t * 4.0) * 0.18
		return not collected


class ScavengerTurret extends Node3D:
	# Trailblazer hazard: awakens and locks onto 1st place!
	var alive: bool = true
	var lock_timer: float = 0.0
	var fire_cooldown: float = 0.0
	var locked_target: Node3D = null
	var _head: Node3D = null
	var _laser: Node3D = null
	var _beep_cd: float = 0.0

	var _uses_custom_model: bool = false

	func setup(p_pos: Vector3) -> void:
		position = p_pos
		var turret_model := ModelLibrary.instantiate("scavenger_turret", Vector3(0.0, 5.2, 0.0), Vector3(0.0, 180.0, 0.0), true)
		_uses_custom_model = turret_model != null
		if _uses_custom_model:
			_head = Node3D.new()
			add_child(_head)
			_head.add_child(turret_model)
		else:
			var base := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 1.0
			bm.bottom_radius = 1.6
			bm.height = 4.2
			base.mesh = bm
			base.material_override = WastelandMaterials.get_rusted_steel_material()
			base.position.y = 2.1
			add_child(base)

			_head = Node3D.new()
			_head.position.y = 4.4
			add_child(_head)

			var pod := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(1.5, 1.1, 2.0)
			pod.mesh = pm
			pod.material_override = WastelandMaterials.get_gunmetal_material()
			_head.add_child(pod)

		# Layered additive targeting laser (bright white-red core + translucent red outer beam + muzzle glint)
		_laser = Node3D.new()
		_laser.position = Vector3(0.0, 4.15 if _uses_custom_model else 0.0, 0.0)
		_laser.visible = false
		_head.add_child(_laser)

		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.04
		cm.height = 38.0
		core.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat.albedo_color = Color(1.0, 0.72, 0.65, 0.95)
		core.material_override = cmat
		core.rotation_degrees.x = 90.0
		core.position.z = -19.0
		_laser.add_child(core)

		var halo := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.14
		hm.bottom_radius = 0.14
		hm.height = 38.0
		halo.mesh = hm
		var hmat := StandardMaterial3D.new()
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hmat.albedo_color = Color(1.0, 0.12, 0.06, 0.42)
		halo.material_override = hmat
		halo.rotation_degrees.x = 90.0
		halo.position.z = -19.0
		_laser.add_child(halo)

		var glint := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.28
		gm.height = 0.56
		glint.mesh = gm
		glint.material_override = cmat
		glint.position.z = -0.8
		_laser.add_child(glint)

	func update_turret(dt: float, leader_kart: Node3D) -> bool:
		# Returns true on the exact frame it fires a rocket at the leader
		if not alive:
			return false
		if fire_cooldown > 0.0:
			fire_cooldown -= dt
		if _beep_cd > 0.0:
			_beep_cd -= dt

		if leader_kart != null and is_instance_valid(leader_kart):
			var dist := global_position.distance_to(leader_kart.global_position)
			if dist < 52.0 and fire_cooldown <= 0.0:
				locked_target = leader_kart
				if _uses_custom_model:
					var flat_target := Vector3(leader_kart.global_position.x, global_position.y, leader_kart.global_position.z)
					if flat_target.distance_squared_to(global_position) > 0.01:
						_head.look_at(flat_target, Vector3.UP)
				else:
					_head.look_at(leader_kart.global_position + Vector3(0, 0.9, 0), Vector3.UP)
				_laser.visible = true
				lock_timer += dt
				if _beep_cd <= 0.0:
					_beep_cd = 0.35
					AudioEngine.play_3d("turret_lock", leader_kart.global_position, get_parent(), -4.0, 1.0, 45.0)
				if lock_timer >= 1.25:
					lock_timer = 0.0
					fire_cooldown = 4.2
					_laser.visible = false
					return true
				return false

		locked_target = null
		lock_timer = maxf(0.0, lock_timer - dt * 2.0)
		_laser.visible = false
		return false

	func destroy() -> void:
		alive = false
		visible = false


class DustFrontHazard extends Node3D:
	# Swirling desert sandstorm / haboob curtain that 1st place blasts through
	var radius: float = 9.0
	var cleared_cooldown: float = 0.0
	var _t: float = 0.0
	var _sheets: Array[MeshInstance3D] = []

	func setup(p_pos: Vector3, p_yaw: float, p_basis: Basis = Basis()) -> void:
		position = p_pos
		if p_basis != Basis():
			basis = p_basis.orthonormalized()
		else:
			rotation.y = p_yaw
		var dust_mat := WastelandMaterials.get_dust_front_material()

		# Layered swirling desert haboob veil sheets
		for i in range(3):
			var veil := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(21.0, 9.2)
			veil.mesh = qm
			veil.material_override = dust_mat
			veil.position = Vector3(0.0, 4.3, (i - 1) * 2.4)
			veil.rotation_degrees.y = (i - 1) * 9.0
			add_child(veil)
			_sheets.append(veil)

		# Billowing desert sandstorm particle wall
		var sand := CPUParticles3D.new()
		sand.amount = 38
		sand.lifetime = 1.65
		sand.preprocess = 0.8
		sand.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		sand.emission_box_extents = Vector3(8.5, 3.2, 2.2)
		sand.direction = Vector3(1.0, 0.2, 0.0)
		sand.spread = 35.0
		sand.initial_velocity_min = 3.5
		sand.initial_velocity_max = 8.5
		sand.gravity = Vector3(0, 0.3, 0)
		sand.scale_amount_min = 2.8
		sand.scale_amount_max = 5.2
		sand.position.y = 3.2
		var qm2 := QuadMesh.new()
		qm2.size = Vector2(1.4, 1.4)
		var qmat := StandardMaterial3D.new()
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		qmat.albedo_texture = WastelandMaterials.get_soft_particle_texture(64)
		qmat.albedo_color = Color(0.84, 0.56, 0.30, 0.42)
		qm2.material = qmat
		sand.mesh = qm2
		sand.emitting = true
		add_child(sand)

	func step(dt: float) -> void:
		_t += dt
		if cleared_cooldown > 0.0:
			cleared_cooldown -= dt
		for i in range(_sheets.size()):
			_sheets[i].position.x = sin(_t * 1.8 + i * 2.1) * 1.1


class FragileBridge extends Node3D:
	# Unstable salt-crust & steel viaduct deck; cracks under leader or collapses under Mortar!
	var collapsed: bool = false
	var cracked: bool = false
	var radius: float = 7.5
	var _slabs: Array[MeshInstance3D] = []
	var _slab_mat: StandardMaterial3D = null
	var _fissures: Array[MeshInstance3D] = []

	func setup(p_pos: Vector3, p_yaw: float, p_basis: Basis = Basis()) -> void:
		position = p_pos
		if p_basis != Basis():
			basis = p_basis.orthonormalized()
		else:
			rotation.y = p_yaw

		var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.45, 0.24, 0.14), false)
		var haz_mat := WastelandMaterials.get_hazard_stripe_material()
		_slab_mat = WastelandMaterials.get_concrete_material(Color(0.72, 0.63, 0.50)).duplicate() as StandardMaterial3D

		# 4 interlocking salt-crust / concrete deck slabs that fracture & buckle independently
		var slab_offsets := [
			Vector3(-4.2, 0.16, -2.7),
			Vector3(4.2, 0.16, -2.7),
			Vector3(-4.2, 0.16, 2.7),
			Vector3(4.2, 0.16, 2.7),
		]
		for off in slab_offsets:
			var slab := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(8.2, 0.32, 5.25)
			slab.mesh = bm
			slab.material_override = _slab_mat
			slab.position = off
			add_child(slab)
			_slabs.append(slab)

		# Side rusted steel guard curbs & warning posts with hazard stripes
		for side in [-1.0, 1.0]:
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.42, 0.85, 11.2)
			rail.mesh = rm
			rail.material_override = rust_mat
			rail.position = Vector3(side * 8.65, 0.52, 0.0)
			add_child(rail)
			for z_p in [-5.2, 0.0, 5.2]:
				var post := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.55, 1.35, 0.55)
				post.mesh = pm
				post.material_override = haz_mat
				post.position = Vector3(side * 8.65, 0.72, z_p)
				add_child(post)

		# Hidden fracture fissure strips revealed on crack() / collapse()
		var crack_mat := StandardMaterial3D.new()
		crack_mat.albedo_color = Color(0.10, 0.07, 0.06)
		crack_mat.emission_enabled = true
		crack_mat.emission = Color(0.85, 0.34, 0.08)
		crack_mat.emission_energy_multiplier = 1.4
		for rot_y in [0.0, 90.0]:
			var fis := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(16.6 if rot_y == 0.0 else 10.6, 0.08, 0.35)
			fis.mesh = fm
			fis.material_override = crack_mat
			fis.position.y = 0.34
			fis.rotation_degrees.y = rot_y
			fis.visible = false
			add_child(fis)
			_fissures.append(fis)

	func crack() -> void:
		if collapsed or cracked:
			return
		cracked = true
		_slab_mat.albedo_color = Color(0.76, 0.58, 0.44)
		for f in _fissures:
			f.visible = true
		for i in range(_slabs.size()):
			_slabs[i].rotation_degrees = Vector3(1.8 if i < 2 else -1.8, 0.0, 1.5 if (i % 2 == 0) else -1.5)

	func collapse() -> void:
		if collapsed:
			return
		collapsed = true
		_slab_mat.albedo_color = Color(0.42, 0.34, 0.30)
		for f in _fissures:
			f.visible = true
		# Buckle slabs dramatically inward into broken rubble
		var collapse_rots := [
			Vector3(10.0, 2.0, -9.0),
			Vector3(9.0, -3.0, 11.0),
			Vector3(-11.0, -2.0, -8.0),
			Vector3(-9.0, 3.0, 10.0),
		]
		for i in range(_slabs.size()):
			_slabs[i].position.y = -0.18
			_slabs[i].rotation_degrees = collapse_rots[i]
		WastelandVFX.spawn_explosion(get_parent(), global_position + Vector3(0, 0.5, 0), 1.45, false)


class ChainedGate extends Node3D:
	# Chained-shut wasteland shortcut gate; permanently blown open by Shortcut Breacher or Mortar!
	var breached: bool = false
	var radius: float = 7.5
	var _door_left: Node3D = null
	var _door_right: Node3D = null
	var _chains_group: Node3D = null

	func setup(p_pos: Vector3, p_yaw: float, p_basis: Basis = Basis()) -> void:
		position = p_pos
		if p_basis != Basis():
			basis = p_basis.orthonormalized()
		else:
			rotation.y = p_yaw

		var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.48, 0.24, 0.13), false)
		var corr_mat := WastelandMaterials.get_rusted_steel_material(Color(0.54, 0.28, 0.15), true)
		var gun_mat := WastelandMaterials.get_gunmetal_material()
		var conc_mat := WastelandMaterials.get_concrete_material()
		var haz_mat := WastelandMaterials.get_hazard_stripe_material()

		# Heavy concrete & steel gateposts + overhead lintel arch
		for side in [-1.0, 1.0]:
			_add_part(self, Vector3(1.25, 0.9, 1.25), Vector3(side * 4.95, 0.45, 0.0), conc_mat)
			_add_part(self, Vector3(0.75, 5.2, 0.75), Vector3(side * 4.95, 2.8, 0.0), rust_mat)
		_add_part(self, Vector3(10.8, 0.65, 0.85), Vector3(0.0, 5.35, 0.0), gun_mat)
		_add_part(self, Vector3(9.6, 0.35, 0.92), Vector3(0.0, 5.05, 0.0), haz_mat)

		# Left & Right corrugated iron doors pivoted at outer hinges
		_door_left = _build_gate_door(1.0, corr_mat, gun_mat, haz_mat)
		_door_left.position = Vector3(-4.55, 0.0, 0.0)
		add_child(_door_left)

		_door_right = _build_gate_door(-1.0, corr_mat, gun_mat, haz_mat)
		_door_right.position = Vector3(4.55, 0.0, 0.0)
		add_child(_door_right)

		# Heavy draped steel chains + glowing red breach padlock across center seam
		_chains_group = Node3D.new()
		add_child(_chains_group)
		var chain_bar_1 := _add_part(_chains_group, Vector3(5.6, 0.24, 0.24), Vector3(0, 2.35, 0.44), gun_mat)
		chain_bar_1.rotation_degrees.z = 11.0
		var chain_bar_2 := _add_part(_chains_group, Vector3(5.6, 0.24, 0.24), Vector3(0, 1.85, 0.44), gun_mat)
		chain_bar_2.rotation_degrees.z = -11.0

		var lock_mat := StandardMaterial3D.new()
		lock_mat.albedo_color = Color(1.0, 0.24, 0.10)
		lock_mat.emission_enabled = true
		lock_mat.emission = Color(1.0, 0.20, 0.06)
		lock_mat.emission_energy_multiplier = 3.2
		_add_part(_chains_group, Vector3(0.85, 0.95, 0.42), Vector3(0, 2.1, 0.56), lock_mat)

	func _build_gate_door(inward_sign: float, corr_mat: Material, gun_mat: Material, haz_mat: Material) -> Node3D:
		var pivot := Node3D.new()
		var cx := inward_sign * 2.25
		_add_part(pivot, Vector3(4.45, 4.35, 0.42), Vector3(cx, 2.2, 0.0), corr_mat)
		_add_part(pivot, Vector3(4.5, 0.28, 0.52), Vector3(cx, 4.25, 0.0), gun_mat)
		_add_part(pivot, Vector3(4.5, 0.28, 0.52), Vector3(cx, 0.25, 0.0), gun_mat)
		_add_part(pivot, Vector3(4.4, 0.55, 0.48), Vector3(cx, 1.25, 0.0), haz_mat)
		var brace := _add_part(pivot, Vector3(4.8, 0.22, 0.50), Vector3(cx, 2.2, 0.0), gun_mat)
		brace.rotation_degrees.z = 36.0 * inward_sign
		return pivot

	func _add_part(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		m.mesh = bm
		m.material_override = mat
		m.position = pos
		parent.add_child(m)
		return m

	func breach() -> void:
		if breached:
			return
		breached = true
		if _chains_group != null:
			_chains_group.visible = false
		_door_left.rotation_degrees.y = -88.0
		_door_right.rotation_degrees.y = 88.0
		WastelandVFX.spawn_explosion(get_parent(), global_position + Vector3(0, 2.1, 0), 1.35, true)


class FlameGeyserHazard extends Node3D:
	# Roadside refinery / pressurized gas-line vent that telegraphs then blasts flame across half the road
	const CYCLE_LEN := 4.6
	const TELEGRAPH_START := 2.35
	const ERUPT_START := 3.15

	var erupting: bool = false
	var telegraphing: bool = false
	var jet_dir: Vector3 = Vector3.LEFT
	var jet_length: float = 9.5
	var _t: float = 0.0
	var _flame_group: Node3D = null
	var _warn_lamp: MeshInstance3D = null
	var _warn_mat: StandardMaterial3D = null
	var _flame_light: OmniLight3D = null

	func setup(p_pos: Vector3, p_yaw: float, p_right: Vector3, p_side: float, p_phase: float = 0.0) -> void:
		position = p_pos
		rotation.y = p_yaw
		# Jet shoots inward from the roadside shoulder across the near half of the road
		jet_dir = (-p_right * p_side).normalized()
		_t = p_phase

		var gun_mat := WastelandMaterials.get_gunmetal_material()
		var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.50, 0.24, 0.12), false)
		var haz_mat := WastelandMaterials.get_hazard_stripe_material()

		# Heavy roadside exhaust manifold housing
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 2.1, 2.2)
		base.mesh = bm
		base.material_override = rust_mat
		base.position.y = 1.05
		add_child(base)

		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(1.9, 0.35, 2.3)
		stripe.mesh = sm
		stripe.material_override = haz_mat
		stripe.position.y = 1.95
		add_child(stripe)

		# Directional nozzle pointing inward across the road (-p_side along local X)
		var inward_x := -p_side
		var nozzle := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = 0.42
		nm.bottom_radius = 0.56
		nm.height = 1.4
		nozzle.mesh = nm
		nozzle.material_override = gun_mat
		nozzle.rotation_degrees.z = 90.0 * inward_x
		nozzle.position = Vector3(inward_x * 1.1, 1.15, 0.0)
		add_child(nozzle)

		# Telegraph warning beacon on top of manifold
		_warn_lamp = MeshInstance3D.new()
		var wm := SphereMesh.new()
		wm.radius = 0.34
		wm.height = 0.68
		_warn_lamp.mesh = wm
		_warn_mat = StandardMaterial3D.new()
		_warn_mat.albedo_color = Color(0.55, 0.25, 0.08)
		_warn_mat.emission_enabled = true
		_warn_mat.emission = Color(1.0, 0.48, 0.08)
		_warn_mat.emission_energy_multiplier = 0.5
		_warn_lamp.material_override = _warn_mat
		_warn_lamp.position = Vector3(0.0, 2.48, 0.0)
		add_child(_warn_lamp)

		# Erupting horizontal flame jet assembly
		_flame_group = Node3D.new()
		_flame_group.position = Vector3(inward_x * 1.5, 1.15, 0.0)
		_flame_group.visible = false
		add_child(_flame_group)

		var fire_mat := WastelandMaterials.get_napalm_fire_material()
		for layer in range(2):
			var sheet := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(jet_length, 2.3)
			qm.subdivide_width = 6
			qm.subdivide_depth = 3
			sheet.mesh = qm
			sheet.material_override = fire_mat
			sheet.position = Vector3(inward_x * (jet_length * 0.5), 0.1, (layer - 0.5) * 0.65)
			sheet.rotation_degrees.x = 18.0 if layer == 0 else -18.0
			_flame_group.add_child(sheet)

		_flame_light = OmniLight3D.new()
		_flame_light.light_color = Color(1.0, 0.45, 0.08)
		_flame_light.light_energy = 4.2
		_flame_light.omni_range = 13.0
		_flame_light.position = Vector3(inward_x * (jet_length * 0.45), 0.4, 0.0)
		_flame_group.add_child(_flame_light)

	func step(dt: float) -> void:
		_t = fmod(_t + dt, CYCLE_LEN)
		telegraphing = (_t >= TELEGRAPH_START and _t < ERUPT_START)
		erupting = (_t >= ERUPT_START)
		if _flame_group != null:
			_flame_group.visible = erupting
			if erupting:
				_flame_group.scale.y = randf_range(0.88, 1.18)
		if _flame_light != null and erupting:
			_flame_light.light_energy = randf_range(3.2, 5.2)
		if _warn_mat != null:
			if erupting:
				_warn_mat.emission_energy_multiplier = 4.0
			elif telegraphing:
				_warn_mat.emission_energy_multiplier = 3.5 if fmod(_t, 0.22) < 0.12 else 0.4
			else:
				_warn_mat.emission_energy_multiplier = 0.35

	func is_hitting_point(world_pos: Vector3) -> bool:
		if not erupting:
			return false
		var rel := world_pos - global_position
		if absf(rel.y) > 2.6:
			return false
		var along := rel.dot(jet_dir)
		if along < 0.5 or along > jet_length + 0.8:
			return false
		var perp := (rel - jet_dir * along).length()
		return perp < 2.25
