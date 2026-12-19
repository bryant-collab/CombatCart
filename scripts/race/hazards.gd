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

	func setup(p_owner: int, p_weapon: String, p_pos: Vector3, p_dir: Vector3, speed: float, color: Color) -> void:
		owner_id = p_owner
		weapon_id = p_weapon
		position = p_pos
		velocity = p_dir.normalized() * speed
		is_breacher = (p_weapon == "shortcut_breacher")
		is_harpoon = (p_weapon == "grinder_harpoon")

		var mesh_inst := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.8

		if p_weapon == "sawblade_ram":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.85
			cyl.bottom_radius = 0.85
			cyl.height = 0.18
			mesh_inst.mesh = cyl
			radius = 1.75
		elif p_weapon == "thunder_spears" or p_weapon == "turret_rocket":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.1
			cone.bottom_radius = 0.35
			cone.height = 1.7
			mesh_inst.mesh = cone
			mesh_inst.rotation_degrees.x = 90.0
			radius = 1.65
		else:
			var sph := SphereMesh.new()
			sph.radius = 0.45 if not is_breacher else 0.72
			sph.height = sph.radius * 2.0
			mesh_inst.mesh = sph
			radius = 1.45 if not is_breacher else 2.4

		mesh_inst.material_override = mat
		add_child(mesh_inst)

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

		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.55
		s.height = 1.1
		m.mesh = s
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.4, 0.1)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.35, 0.05)
		mat.emission_energy_multiplier = 2.5
		m.material_override = mat
		add_child(m)

	func step(dt: float) -> bool:
		velocity.y -= gravity * dt
		global_position += velocity * dt
		return global_position.y > 0.25


class PersistentHazard extends Node3D:
	# Covers: crater (Bridge-Buster), napalm_wall (Napalm Tanker), oil_slick, mine, smoke
	var owner_id: int = 0
	var hazard_type: String = "oil_slick"
	var radius: float = 3.8
	var lifetime: float = 45.0
	var armed_delay: float = 0.55
	var active: bool = true
	var _blink_mesh: MeshInstance3D = null
	var _t: float = 0.0

	func setup(p_owner: int, p_type: String, p_pos: Vector3, p_yaw: float = 0.0) -> void:
		owner_id = p_owner
		hazard_type = p_type
		position = Vector3(p_pos.x, 0.08, p_pos.z)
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
		var outer := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 4.2
		cm.bottom_radius = 4.8
		cm.height = 0.28
		outer.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.16, 0.12, 0.10)
		mat.roughness = 1.0
		outer.material_override = mat
		add_child(outer)

		var inner := MeshInstance3D.new()
		var im := CylinderMesh.new()
		im.top_radius = 2.9
		im.bottom_radius = 2.4
		im.height = 0.34
		inner.mesh = im
		var imat := StandardMaterial3D.new()
		imat.albedo_color = Color(0.08, 0.06, 0.05)
		imat.emission_enabled = true
		imat.emission = Color(0.6, 0.18, 0.04)
		imat.emission_energy_multiplier = 0.7
		inner.material_override = imat
		add_child(inner)

	func _build_napalm() -> void:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.42, 0.05)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.35, 0.04)
		mat.emission_energy_multiplier = 2.8
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.85
		for i in range(-2, 3):
			var flame := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.2, 2.2 + absf(i) * -0.2, 1.5)
			flame.mesh = bm
			flame.material_override = mat
			flame.position = Vector3(i * 2.1, 1.05, 0)
			add_child(flame)

	func _build_oil() -> void:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 3.6
		cm.bottom_radius = 3.8
		cm.height = 0.08
		m.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.06, 0.05, 0.09)
		mat.metallic = 0.75
		mat.roughness = 0.12
		m.material_override = mat
		add_child(m)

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
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.28, 0.25, 0.23)
			mat.metallic = 0.6
			body.material_override = mat
			body.position.y = 0.18
			add_child(body)

		_blink_mesh = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		_blink_mesh.mesh = sm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(1.0, 0.15, 0.1)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.12, 0.08)
		bmat.emission_energy_multiplier = 3.0
		_blink_mesh.material_override = bmat
		_blink_mesh.position.y = 0.62 if mine_model != null else 0.42
		add_child(_blink_mesh)

	func _build_smoke() -> void:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.30, 0.29, 0.72)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for i in range(4):
			var puff := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 2.6 + (i % 2) * 0.6
			sm.height = sm.radius * 1.6
			puff.mesh = sm
			puff.material_override = mat
			puff.position = Vector3((i - 1.5) * 1.6, 1.8, (i % 2 - 0.5) * 1.5)
			add_child(puff)

	func step(dt: float) -> bool:
		_t += dt
		if armed_delay > 0.0:
			armed_delay -= dt
		lifetime -= dt
		if _blink_mesh != null:
			_blink_mesh.visible = fmod(_t, 0.45) < 0.24
		if hazard_type == "napalm_wall":
			scale.y = 0.9 + 0.22 * sin(_t * 14.0)
		return active and lifetime > 0.0


class ScrapPickup extends Node3D:
	var value: int = 18
	var is_cache: bool = false
	var collected: bool = false
	var vacuum_target: Node3D = null
	var _t: float = 0.0

	func setup(p_pos: Vector3, p_value: int, p_is_cache: bool = false) -> void:
		position = p_pos
		value = p_value
		is_cache = p_is_cache

		var target_h := 1.45 if p_is_cache else 0.92
		var cache_model := ModelLibrary.instantiate("scrap_cache", Vector3(0.0, target_h, 0.0), Vector3.ZERO, false)
		if cache_model != null:
			add_child(cache_model)
			return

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
		position.y = 0.75 + sin(_t * 4.0) * 0.18
		return not collected


class ScavengerTurret extends Node3D:
	# Trailblazer hazard: awakens and locks onto 1st place!
	var alive: bool = true
	var lock_timer: float = 0.0
	var fire_cooldown: float = 0.0
	var locked_target: Node3D = null
	var _head: Node3D = null
	var _laser: MeshInstance3D = null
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
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.36, 0.22, 0.16)
			mat.metallic = 0.6
			base.material_override = mat
			base.position.y = 2.1
			add_child(base)

			_head = Node3D.new()
			_head.position.y = 4.4
			add_child(_head)

			var pod := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(1.5, 1.1, 2.0)
			pod.mesh = pm
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color(0.68, 0.22, 0.12)
			pmat.metallic = 0.55
			pod.material_override = pmat
			_head.add_child(pod)

		_laser = MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.12, 0.12, 32.0)
		_laser.mesh = lm
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(1.0, 0.15, 0.1)
		lmat.emission_enabled = true
		lmat.emission = Color(1.0, 0.1, 0.05)
		lmat.emission_energy_multiplier = 3.5
		_laser.material_override = lmat
		_laser.position = Vector3(0.0, 4.15 if _uses_custom_model else 0.0, -16.0)
		_laser.visible = false
		_head.add_child(_laser)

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
	# Swirling desert sandstorm / dust front that 1st place blasts through
	var radius: float = 9.0
	var cleared_cooldown: float = 0.0
	var _t: float = 0.0

	func setup(p_pos: Vector3, p_yaw: float) -> void:
		position = p_pos
		rotation.y = p_yaw
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.76, 0.48, 0.24, 0.52)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for i in range(-2, 3):
			var wall := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 4.2
			sm.height = 7.0
			wall.mesh = sm
			wall.material_override = mat
			wall.position = Vector3(i * 3.4, 3.0, 0)
			add_child(wall)

	func step(dt: float) -> void:
		_t += dt
		if cleared_cooldown > 0.0:
			cleared_cooldown -= dt
		for i in range(get_child_count()):
			var c := get_child(i) as Node3D
			c.position.y = 3.0 + sin(_t * 3.5 + i) * 0.65


class FragileBridge extends Node3D:
	# Unstable salt-crust / catwalk section; cracks under leader or collapses under Mortar!
	var collapsed: bool = false
	var cracked: bool = false
	var radius: float = 7.5
	var _deck: MeshInstance3D = null
	var _mat: StandardMaterial3D = null

	func setup(p_pos: Vector3, p_yaw: float) -> void:
		position = p_pos
		rotation.y = p_yaw
		_deck = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(17.5, 0.35, 11.0)
		_deck.mesh = bm
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.68, 0.56, 0.42)
		_mat.roughness = 0.85
		_deck.material_override = _mat
		_deck.position.y = 0.15
		add_child(_deck)

	func crack() -> void:
		if collapsed or cracked:
			return
		cracked = true
		_mat.albedo_color = Color(0.45, 0.28, 0.18)

	func collapse() -> void:
		if collapsed:
			return
		collapsed = true
		_mat.albedo_color = Color(0.12, 0.08, 0.07)
		_deck.position.y = -0.15
		_deck.rotation_degrees.x = 6.0


class ChainedGate extends Node3D:
	# Chained-shut wasteland shortcut gate; permanently blown open by Shortcut Breacher or Mortar!
	var breached: bool = false
	var radius: float = 7.5
	var _door_left: MeshInstance3D = null
	var _door_right: MeshInstance3D = null

	func setup(p_pos: Vector3, p_yaw: float) -> void:
		position = p_pos
		rotation.y = p_yaw
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.25, 0.12)
		mat.metallic = 0.65
		mat.roughness = 0.65

		_door_left = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(4.5, 4.0, 0.7)
		_door_left.mesh = bm
		_door_left.material_override = mat
		_door_left.position = Vector3(-2.3, 2.0, 0)
		add_child(_door_left)

		_door_right = MeshInstance3D.new()
		_door_right.mesh = bm
		_door_right.material_override = mat
		_door_right.position = Vector3(2.3, 2.0, 0)
		add_child(_door_right)

	func breach() -> void:
		if breached:
			return
		breached = true
		_door_left.rotation_degrees.y = -75.0
		_door_left.position = Vector3(-5.2, 2.0, 1.8)
		_door_right.rotation_degrees.y = 75.0
		_door_right.position = Vector3(5.2, 2.0, 1.8)
