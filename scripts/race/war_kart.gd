class_name WarKart
extends Node3D

signal weapon_fired(kart: WarKart, slot: String, weapon_id: String, muzzle_pos: Vector3, fire_dir: Vector3)
signal flare_deployed(kart: WarKart)
signal stunt_completed(kart: WarKart, stunt_name: String)

const BASE_MAX_SPEED := 39.0
const NITRO_MAX_SPEED := 57.0
const ACCEL := 26.0
const BRAKE_FORCE := 34.0
const TURN_SPEED := 2.35
const GRAVITY := 26.0

var player_id: int = 1
var player_name: String = "WAR-RIG"
var paint_color: Color = Color(0.85, 0.32, 0.12)
var is_local_player: bool = false
var is_bot: bool = false
var is_garage_preview: bool = false

# Live race loadout state (copied from GameState at race start, synced back at finish)
var loadout: Dictionary = {}

# Physics state
var speed: float = 0.0
var vertical_vel: float = 0.0
var grounded: bool = true
var steering_input: float = 0.0
var is_drifting: bool = false
var drift_timer: float = 0.0
var air_timer: float = 0.0
var nitro_active_timer: float = 0.0
var slipstream_timer: float = 0.0
var slow_timer: float = 0.0
var spinout_timer: float = 0.0
var invuln_timer: float = 0.0 # No Stun-Lock Blender!
var flare_shield_timer: float = 0.0
var harpoon_boost_timer: float = 0.0

# Weapon cooldowns
var cd_front: float = 0.0
var cd_rear: float = 0.0
var cd_roof: float = 0.0
var _ai_fire_cd: float = 1.5
var _ai_lane_offset: float = 0.0

# Track progress
var track_sample_idx: int = 0
var lap: int = 1
var max_sample_reached: int = 0
var total_progress: float = 0.0
var finished: bool = false
var finish_time: float = 0.0
var placement: int = 1
var hit_streak: int = 0
var scrap_hopper_fill: float = 0.0

# Visual nodes
var rig_root: Node3D = null
var _wheels: Array[Node3D] = []
var _armor_meshes: Array[MeshInstance3D] = []
var _nitro_meshes: Array[MeshInstance3D] = []
var _nitro_flames: Array[MeshInstance3D] = []
var _hopper_fill_mesh: MeshInstance3D = null
var _weld_sparks: Array[MeshInstance3D] = []
var _weld_flash_timer: float = 0.0
var _engine_audio: AudioStreamPlayer3D = null
var _flying_debris: Array[Dictionary] = []


func setup(p_profile: Dictionary, p_local: bool, p_garage_preview: bool = false) -> void:
	player_id = p_profile["id"]
	player_name = p_profile["name"]
	paint_color = p_profile["color"]
	is_bot = p_profile["is_bot"]
	is_local_player = p_local
	is_garage_preview = p_garage_preview
	loadout = p_profile["loadout"].duplicate(true)

	var rng := RandomNumberGenerator.new()
	rng.seed = abs(player_id) * 91 + 7
	_ai_lane_offset = rng.randf_range(-4.5, 4.5)

	rig_root = Node3D.new()
	add_child(rig_root)
	rebuild_rig_visuals()

	if not is_garage_preview:
		_engine_audio = AudioStreamPlayer3D.new()
		_engine_audio.stream = AudioEngine.sounds.get("engine_loop")
		_engine_audio.volume_db = -14.0 if is_local_player else -19.0
		_engine_audio.max_distance = 55.0
		add_child(_engine_audio)
		if _engine_audio.stream != null:
			_engine_audio.play()


func rebuild_rig_visuals() -> void:
	if rig_root == null:
		return
	for c in rig_root.get_children():
		c.queue_free()
	_wheels.clear()
	_armor_meshes.clear()
	_nitro_meshes.clear()
	_nitro_flames.clear()
	_weld_sparks.clear()

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = paint_color
	body_mat.metallic = 0.45
	body_mat.roughness = 0.55

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.24, 0.22, 0.21)
	iron_mat.metallic = 0.72
	iron_mat.roughness = 0.48

	var rust_mat := StandardMaterial3D.new()
	rust_mat.albedo_color = Color(0.48, 0.26, 0.14)
	rust_mat.metallic = 0.55
	rust_mat.roughness = 0.72

	# Main war-rig chassis (Meshy GLB if available, fallback to primitives)
	var chassis_model := ModelLibrary.instantiate(
		"war_kart_chassis",
		Vector3(0.0, 0.0, 4.2),
		Vector3(0.0, -90.0, 0.0),
		true,
		paint_color,
		0.36
	)
	var has_custom_chassis := chassis_model != null
	if has_custom_chassis:
		chassis_model.position = Vector3(0.0, 0.34, 0.0)
		rig_root.add_child(chassis_model)
	else:
		var chassis := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(2.2, 0.72, 3.9)
		chassis.mesh = cm
		chassis.material_override = body_mat
		chassis.position = Vector3(0, 0.72, 0)
		rig_root.add_child(chassis)

		# Exposed V8 Engine Block on hood
		var engine := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.95, 0.52, 1.1)
		engine.mesh = em
		engine.material_override = iron_mat
		engine.position = Vector3(0, 1.22, -1.05)
		rig_root.add_child(engine)

		# Roll Cage & Driver Seat
		for x_side in [-0.85, 0.85]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.14, 0.95, 1.55)
			bar.mesh = bm
			bar.material_override = iron_mat
			bar.position = Vector3(x_side, 1.48, 0.25)
			rig_root.add_child(bar)
		var roof_plate := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(1.85, 0.14, 1.6)
		roof_plate.mesh = rm
		roof_plate.material_override = rust_mat
		roof_plate.position = Vector3(0, 1.96, 0.25)
		rig_root.add_child(roof_plate)

	# 4 Wheels (chunkier knobby tires if equipped!)
	var has_knobby: bool = loadout.get("knobby_tires", false)
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.12, 0.11, 0.10) if not has_knobby else Color(0.18, 0.15, 0.12)
	tire_mat.roughness = 0.95
	var w_positions := [
		Vector3(-1.38 if has_custom_chassis else -1.25, 0.48, -1.28),
		Vector3(1.38 if has_custom_chassis else 1.25, 0.48, -1.28),
		Vector3(-1.44 if has_custom_chassis else -1.28, 0.56, 1.24),
		Vector3(1.44 if has_custom_chassis else 1.28, 0.56, 1.24),
	]
	for i in range(4):
		var w_holder := Node3D.new()
		var rad := (0.49 if i < 2 else 0.57) * (1.22 if has_knobby else 1.0)
		var w_pos: Vector3 = w_positions[i]
		w_pos.y = rad
		w_holder.position = w_pos
		var wheel_rot := Vector3(0.0, -90.0 if (i % 2 == 0) else 90.0, 0.0)
		var wheel_model := ModelLibrary.instantiate("wasteland_wheel", Vector3(0.0, rad * 2.0, 0.0), wheel_rot, false)
		if wheel_model != null:
			w_holder.add_child(wheel_model)
		else:
			var wm := CylinderMesh.new()
			wm.top_radius = rad
			wm.bottom_radius = rad
			wm.height = 0.55 if has_knobby else 0.42
			var w_inst := MeshInstance3D.new()
			w_inst.mesh = wm
			w_inst.material_override = tire_mat
			w_inst.rotation_degrees.z = 90.0
			w_holder.add_child(w_inst)
		rig_root.add_child(w_holder)
		_wheels.append(w_holder)

	# Twin Exhaust Pipes (primitive fallback only) + Blue Nitro Flame Cones
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(0.2, 0.78, 1.0)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(0.15, 0.75, 1.0)
	flame_mat.emission_energy_multiplier = 3.5
	for x_side in [-0.65, 0.65]:
		if not has_custom_chassis:
			var pipe := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.14
			pm.bottom_radius = 0.16
			pm.height = 0.85
			pipe.mesh = pm
			pipe.material_override = iron_mat
			pipe.rotation_degrees.x = 75.0
			pipe.position = Vector3(x_side, 0.92, 2.05)
			rig_root.add_child(pipe)

		var flame := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.04
		fm.bottom_radius = 0.24
		fm.height = 1.6
		flame.mesh = fm
		flame.material_override = flame_mat
		flame.rotation_degrees.x = 90.0
		flame.position = Vector3(x_side, 0.95, 2.95)
		flame.visible = false
		rig_root.add_child(flame)
		_nitro_flames.append(flame)

	# Diegetic Scrap Hopper (physical bin on rear-left that fills with golden scrap!)
	var hopper_frame := MeshInstance3D.new()
	var hfm := BoxMesh.new()
	hfm.size = Vector3(0.55, 0.55, 0.85)
	hopper_frame.mesh = hfm
	hopper_frame.material_override = rust_mat
	hopper_frame.position = Vector3(-0.92, 1.15, 1.35)
	rig_root.add_child(hopper_frame)

	_hopper_fill_mesh = MeshInstance3D.new()
	var hgm := BoxMesh.new()
	hgm.size = Vector3(0.45, 0.45, 0.75)
	_hopper_fill_mesh.mesh = hgm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.75, 0.18)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.62, 0.12)
	hmat.emission_energy_multiplier = 1.6
	_hopper_fill_mesh.material_override = hmat
	_hopper_fill_mesh.position = Vector3(-0.92, 1.18, 1.35)
	_hopper_fill_mesh.scale.y = 0.15
	rig_root.add_child(_hopper_fill_mesh)

	# Diegetic Welded Armor Plates (up to 3 visible bolted plates)
	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = Color(0.64, 0.60, 0.54)
	armor_mat.metallic = 0.8
	armor_mat.roughness = 0.42
	var armor_positions := [
		{"pos": Vector3(-1.46 if has_custom_chassis else -1.22, 0.88, 0.0), "size": Vector3(0.18, 0.65, 2.4)},
		{"pos": Vector3(1.46 if has_custom_chassis else 1.22, 0.88, 0.0), "size": Vector3(0.18, 0.65, 2.4)},
		{"pos": Vector3(0.0, 0.92, -2.18 if has_custom_chassis else -2.02), "size": Vector3(2.1, 0.55, 0.2)},
	]
	var armor_count: int = loadout.get("armor", 0)
	for i in range(3):
		var plate := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = armor_positions[i]["size"]
		plate.mesh = pm
		plate.material_override = armor_mat
		plate.position = armor_positions[i]["pos"]
		plate.visible = (i < armor_count)
		rig_root.add_child(plate)
		_armor_meshes.append(plate)

	# Diegetic Nitro Canisters (up to 4 glowing blue cylinders on rear deck)
	var nitro_mat := StandardMaterial3D.new()
	nitro_mat.albedo_color = Color(0.16, 0.72, 1.0)
	nitro_mat.emission_enabled = true
	nitro_mat.emission = Color(0.14, 0.65, 1.0)
	nitro_mat.emission_energy_multiplier = 1.5
	var nitro_count: int = loadout.get("nitro", 0)
	for i in range(4):
		var can := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = 0.14
		nm.bottom_radius = 0.14
		nm.height = 0.65
		can.mesh = nm
		can.material_override = nitro_mat
		can.position = Vector3(-0.35 + i * 0.24, 1.32, 1.55)
		can.visible = (i < nitro_count)
		rig_root.add_child(can)
		_nitro_meshes.append(can)

	# Mounted Front Hardpoint Weapon
	_build_front_weapon_mesh(loadout.get("front", ""))
	# Mounted Rear Hardpoint Weapon
	_build_rear_weapon_mesh(loadout.get("rear", ""))
	# Mounted Roof Hardpoint Weapon
	_build_roof_weapon_mesh(loadout.get("roof", ""))

	# Weld Spark Cubes (flashed when buying items in the 3D Garage!)
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.85, 0.25)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.7, 0.15)
	spark_mat.emission_energy_multiplier = 4.0
	for i in range(6):
		var sp := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.22, 0.22, 0.22)
		sp.mesh = sm
		sp.material_override = spark_mat
		sp.position = Vector3(cos(i * 1.1) * 1.3, 1.2 + (i % 3) * 0.35, sin(i * 1.1) * 1.6)
		sp.visible = false
		rig_root.add_child(sp)
		_weld_sparks.append(sp)


func _build_front_weapon_mesh(weapon_id: String) -> void:
	if weapon_id == "":
		return

	# Use Meshy GLB assets where available
	if weapon_id == "spiked_plow":
		var plow_model := ModelLibrary.instantiate("spiked_plow", Vector3(2.85, 0.0, 0.0), Vector3(0.0, 180.0, 0.0), true)
		if plow_model != null:
			plow_model.position = Vector3(0.0, 0.14, -2.35)
			rig_root.add_child(plow_model)
			return
	elif weapon_id == "scrap_cannon":
		var cannon_model := ModelLibrary.instantiate("scrap_cannon", Vector3(0.0, 0.0, 1.75), Vector3(0.0, -90.0, 0.0), true)
		if cannon_model != null:
			cannon_model.position = Vector3(0.58, 1.12, -1.55)
			rig_root.add_child(cannon_model)
			return

	var item := ItemCatalog.get_item(weapon_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = item.get("color", Color(0.7, 0.4, 0.2))
	mat.metallic = 0.65
	mat.roughness = 0.45

	var m := MeshInstance3D.new()
	match weapon_id:
		"spiked_plow":
			var bm := BoxMesh.new()
			bm.size = Vector3(2.6, 0.72, 0.55)
			m.mesh = bm
			m.position = Vector3(0, 0.58, -2.25)
			m.rotation_degrees.x = 18.0
		"sawblade_ram":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.78
			cm.bottom_radius = 0.78
			cm.height = 0.16
			m.mesh = cm
			m.position = Vector3(0, 0.75, -2.35)
		"grinder_harpoon":
			var bm := BoxMesh.new()
			bm.size = Vector3(0.45, 0.42, 1.55)
			m.mesh = bm
			m.position = Vector3(0.65, 1.25, -1.85)
		"shortcut_breacher":
			var bm := BoxMesh.new()
			bm.size = Vector3(1.5, 0.75, 0.95)
			m.mesh = bm
			m.position = Vector3(0, 0.82, -2.35)
		_:
			# scrap_cannon
			var cm := CylinderMesh.new()
			cm.top_radius = 0.2
			cm.bottom_radius = 0.26
			cm.height = 1.45
			m.mesh = cm
			m.rotation_degrees.x = 90.0
			m.position = Vector3(0.55, 1.28, -1.75)
	m.material_override = mat
	rig_root.add_child(m)


func _build_rear_weapon_mesh(weapon_id: String) -> void:
	if weapon_id == "":
		return
	var item := ItemCatalog.get_item(weapon_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = item.get("color", Color(0.5, 0.5, 0.5))
	mat.metallic = 0.55
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.35, 0.45, 0.55)
	m.mesh = bm
	m.material_override = mat
	m.position = Vector3(0, 0.68, 2.15)
	rig_root.add_child(m)


func _build_roof_weapon_mesh(weapon_id: String) -> void:
	if weapon_id == "":
		return

	if weapon_id == "bridge_mortar":
		var mortar_model := ModelLibrary.instantiate("bridge_mortar", Vector3(0.0, 1.35, 0.0), Vector3(0.0, -90.0, 0.0), true)
		if mortar_model != null:
			mortar_model.position = Vector3(0.0, 1.98, 0.20)
			rig_root.add_child(mortar_model)
			return

	var item := ItemCatalog.get_item(weapon_id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = item.get("color", Color(0.9, 0.3, 0.1))
	mat.metallic = 0.65
	var m := MeshInstance3D.new()
	match weapon_id:
		"bridge_mortar":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.36
			cm.bottom_radius = 0.42
			cm.height = 1.4
			m.mesh = cm
			m.position = Vector3(0, 2.55, 0.15)
			m.rotation_degrees.x = -28.0
		"napalm_tanker":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.42
			cm.bottom_radius = 0.42
			cm.height = 1.65
			m.mesh = cm
			m.rotation_degrees.z = 90.0
			m.position = Vector3(0, 2.42, 0.25)
		_:
			# thunder_spears
			var bm := BoxMesh.new()
			bm.size = Vector3(1.05, 0.42, 1.35)
			m.mesh = bm
			m.position = Vector3(0, 2.28, 0.2)
	m.material_override = mat
	rig_root.add_child(m)


func trigger_weld_flash() -> void:
	_weld_flash_timer = 0.45


func sync_diegetic_indicators() -> void:
	var armor_count: int = loadout.get("armor", 0)
	for i in range(_armor_meshes.size()):
		_armor_meshes[i].visible = (i < armor_count)
	var nitro_count: int = loadout.get("nitro", 0)
	for i in range(_nitro_meshes.size()):
		_nitro_meshes[i].visible = (i < nitro_count)
	if _hopper_fill_mesh != null:
		_hopper_fill_mesh.scale.y = clampf(0.15 + scrap_hopper_fill * 0.85, 0.15, 1.25)


func notify_scrap_gained(amount: int) -> void:
	scrap_hopper_fill = clampf(scrap_hopper_fill + float(amount) / 180.0, 0.0, 1.0)
	sync_diegetic_indicators()
	if is_local_player:
		AudioEngine.play_2d("scrap_clank", -5.0, randf_range(0.94, 1.08))


func step_preview(dt: float) -> void:
	# Used in the 3D Scrapyard Garage Shop
	rotation.y += dt * 0.55
	if _weld_flash_timer > 0.0:
		_weld_flash_timer -= dt
		for i in range(_weld_sparks.size()):
			var sp := _weld_sparks[i]
			sp.visible = _weld_flash_timer > 0.0
			sp.position.y = 1.1 + (0.45 - _weld_flash_timer) * 2.5 + sin(i * 2.0) * 0.3
			sp.rotation += Vector3(dt * 8.0, dt * 11.0, 0)
	else:
		for sp in _weld_sparks:
			sp.visible = false


func step_race(dt: float, track: TrackBuilder, race_active: bool, all_karts: Array[WarKart], hazards: Array) -> void:
	_update_flying_debris(dt)

	if cd_front > 0.0: cd_front -= dt
	if cd_rear > 0.0: cd_rear -= dt
	if cd_roof > 0.0: cd_roof -= dt
	if nitro_active_timer > 0.0: nitro_active_timer -= dt
	if slipstream_timer > 0.0: slipstream_timer -= dt
	if slow_timer > 0.0: slow_timer -= dt
	if invuln_timer > 0.0: invuln_timer -= dt
	if flare_shield_timer > 0.0: flare_shield_timer -= dt
	if harpoon_boost_timer > 0.0: harpoon_boost_timer -= dt

	# Post-hit invulnerability visual flash (No Stun-Lock Blender!)
	if rig_root != null:
		rig_root.visible = true if invuln_timer <= 0.0 else (fmod(invuln_timer, 0.16) > 0.07)

	# Nitro blue flame visuals
	var flaming := nitro_active_timer > 0.0 or harpoon_boost_timer > 0.0
	for fl in _nitro_flames:
		fl.visible = flaming
		if flaming:
			fl.scale.y = randf_range(0.85, 1.35)

	if not race_active:
		_update_engine_audio()
		return

	var throttle := 0.0
	var steer := 0.0
	var want_drift := false
	var want_nitro := false

	if is_local_player and not finished:
		throttle = Input.get_axis("brake", "accelerate")
		steer = Input.get_axis("steer_right", "steer_left")
		want_drift = Input.is_action_pressed("drift")
		want_nitro = Input.is_action_just_pressed("nitro")
		if Input.is_action_just_pressed("fire_front"):
			try_fire_slot(ItemCatalog.SLOT_FRONT)
		if Input.is_action_just_pressed("fire_rear"):
			try_fire_slot(ItemCatalog.SLOT_REAR)
		if Input.is_action_just_pressed("fire_roof"):
			try_fire_slot(ItemCatalog.SLOT_ROOF)
	elif is_bot or finished:
		var ai_cmd := _compute_ai_controls(dt, track, all_karts, hazards)
		throttle = ai_cmd["throttle"]
		steer = ai_cmd["steer"]
		want_drift = ai_cmd["drift"]
		want_nitro = ai_cmd["nitro"]

	if want_nitro:
		try_use_nitro()

	# Spinout overrides steering briefly
	if spinout_timer > 0.0:
		spinout_timer -= dt
		speed = lerpf(speed, 8.0, clampf(dt * 3.5, 0.0, 1.0))
		rotation.y += dt * 7.5
		if rig_root != null:
			rig_root.rotation.z = lerpf(rig_root.rotation.z, 0.25, dt * 6.0)
	else:
		# Track lateral off-road check
		var lat := track.get_lateral_offset(global_position, track_sample_idx)
		var off_road := absf(lat) > TrackBuilder.ROAD_WIDTH * 0.55
		var off_road_mult := 0.92 if loadout.get("knobby_tires", false) else 0.72

		var max_spd := NITRO_MAX_SPEED if (nitro_active_timer > 0.0 or harpoon_boost_timer > 0.0) else BASE_MAX_SPEED
		if slipstream_timer > 0.0:
			max_spd += 7.0
		if slow_timer > 0.0:
			max_spd *= 0.62 if not loadout.get("knobby_tires", false) else 0.82
		if off_road:
			max_spd *= off_road_mult

		if nitro_active_timer > 0.0 or harpoon_boost_timer > 0.0:
			speed = move_toward(speed, max_spd, ACCEL * 2.4 * dt)
		elif throttle > 0.05:
			speed = move_toward(speed, max_spd * throttle, ACCEL * dt)
		elif throttle < -0.05:
			speed = move_toward(speed, -12.0, BRAKE_FORCE * dt)
		else:
			speed = move_toward(speed, 0.0, 14.0 * dt)

		is_drifting = want_drift and speed > 18.0 and absf(steer) > 0.2 and grounded
		var turn_mult := 1.42 if is_drifting else 1.0
		var speed_factor := clampf(absf(speed) / 14.0, 0.25, 1.0)
		rotation.y += steer * TURN_SPEED * turn_mult * speed_factor * dt * (1.0 if speed >= 0.0 else -1.0)
		steering_input = steer

		if rig_root != null:
			var target_roll := -steer * (0.22 if is_drifting else 0.09)
			rig_root.rotation.z = lerpf(rig_root.rotation.z, target_roll, clampf(dt * 8.0, 0.0, 1.0))

		# Drift Stunt tracking ("Witness Me!")
		if is_drifting:
			drift_timer += dt
			if drift_timer >= 1.35:
				drift_timer = 0.0
				slipstream_timer = maxf(slipstream_timer, 1.1)
				stunt_completed.emit(self, "Wasteland Drift")
		else:
			drift_timer = maxf(0.0, drift_timer - dt * 2.0)

	# Horizontal movement
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	global_position += forward * speed * dt

	# Ramp launch check
	if grounded and speed > 16.0:
		for rz in track.ramp_zones:
			if global_position.distance_to(rz["pos"]) < rz["radius"]:
				vertical_vel = rz["boost_y"]
				grounded = false
				break

	# Vertical physics & Big Air Stunt tracking
	if not grounded:
		air_timer += dt
		vertical_vel -= GRAVITY * dt
		global_position.y += vertical_vel * dt
		if global_position.y <= 0.0:
			global_position.y = 0.0
			vertical_vel = 0.0
			grounded = true
			if air_timer >= 0.72:
				stunt_completed.emit(self, "Big Air")
			air_timer = 0.0
	else:
		global_position.y = 0.0

	# Soft outer canyon wall keep-in-bounds (allowing inner shortcut lane!)
	track_sample_idx = track.get_closest_sample_index(global_position, track_sample_idx)
	var lat_now := track.get_lateral_offset(global_position, track_sample_idx)
	var max_lat := TrackBuilder.ROAD_WIDTH * 0.85
	if absf(lat_now) > max_lat:
		var clamped := clampf(lat_now, -max_lat, max_lat)
		var right := track.get_sample_right(track_sample_idx)
		var center := track.get_sample_position(track_sample_idx)
		global_position.x = center.x + right.x * clamped
		global_position.z = center.z + right.z * clamped
		speed *= 0.94

	# Wheel spin animation
	for w in _wheels:
		w.rotation.x -= speed * dt * 0.9

	_update_progress(track)
	_update_engine_audio()


func _update_progress(track: TrackBuilder) -> void:
	var n := TrackBuilder.SAMPLE_COUNT
	# Detect forward wrap across finish line (from >75% to <25%)
	if max_sample_reached > int(n * 0.75) and track_sample_idx < int(n * 0.25):
		lap += 1
		max_sample_reached = track_sample_idx
	elif track_sample_idx > max_sample_reached and (track_sample_idx - max_sample_reached) < int(n * 0.45):
		max_sample_reached = track_sample_idx
	total_progress = float(lap - 1) + float(track_sample_idx) / float(n)


func _update_engine_audio() -> void:
	if _engine_audio == null:
		return
	var norm := clampf(absf(speed) / NITRO_MAX_SPEED, 0.0, 1.0)
	_engine_audio.pitch_scale = lerpf(0.75, 2.05, norm)


func try_use_nitro() -> bool:
	var nitro: int = loadout.get("nitro", 0)
	if nitro <= 0 or nitro_active_timer > 0.2:
		if is_local_player and nitro <= 0:
			AudioEngine.play_2d("dry_clatter", -6.0)
		return false
	loadout["nitro"] = nitro - 1
	nitro_active_timer = 1.65
	sync_diegetic_indicators()
	AudioEngine.play_3d("nitro_hiss", global_position, get_parent(), -2.0, 1.0, 65.0)
	return true


func try_fire_slot(slot: String) -> bool:
	var weapon_id: String = loadout.get(slot, "")
	if weapon_id == "":
		if is_local_player:
			AudioEngine.play_2d("dry_clatter", -6.0)
		return false

	var cd := cd_front if slot == ItemCatalog.SLOT_FRONT else (cd_rear if slot == ItemCatalog.SLOT_REAR else cd_roof)
	if cd > 0.0:
		return false

	var item := ItemCatalog.get_item(weapon_id)
	var max_ammo: int = item.get("max_ammo", 0)
	var ammo_key := slot + "_ammo"
	if max_ammo > 0:
		var ammo: int = loadout.get(ammo_key, 0)
		if ammo <= 0:
			# Empty weapon rack clatters dry!
			if is_local_player:
				AudioEngine.play_2d("dry_clatter", -4.0)
			return false
		loadout[ammo_key] = ammo - 1

	var cooldown: float = item.get("cooldown", 1.0)
	if slot == ItemCatalog.SLOT_FRONT:
		cd_front = cooldown
	elif slot == ItemCatalog.SLOT_REAR:
		cd_rear = cooldown
	else:
		cd_roof = cooldown

	# Spiked Plow gives a short ram surge on activate
	if weapon_id == "spiked_plow":
		harpoon_boost_timer = maxf(harpoon_boost_timer, 0.65)
		AudioEngine.play_3d("nitro_hiss", global_position, get_parent(), -5.0, 0.85, 50.0)
		return true

	# Flare Launcher activates bought counterplay deflection shield
	if weapon_id == "flare_launcher":
		flare_shield_timer = 2.0
		AudioEngine.play_3d("flare_pop", global_position, get_parent(), -2.0, 1.0, 60.0)
		flare_deployed.emit(self)
		return true

	var forward := (-global_transform.basis.z).normalized()
	var muzzle := global_position + Vector3(0, 1.2, 0) + forward * (2.6 if slot != ItemCatalog.SLOT_REAR else -2.6)
	weapon_fired.emit(self, slot, weapon_id, muzzle, forward)
	return true


func take_hit(knock_spin: bool = true) -> Dictionary:
	# Returns {blocked_by_invuln, absorbed_by_armor, armor_stripped}
	if invuln_timer > 0.0:
		return {"blocked_by_invuln": true, "absorbed_by_armor": false, "armor_stripped": false}

	var armor: int = loadout.get("armor", 0)
	if armor > 0:
		loadout["armor"] = armor - 1
		invuln_timer = 1.6 # Brief post-block grace
		sync_diegetic_indicators()
		_launch_detached_armor_plate()
		AudioEngine.play_3d("armor_shatter", global_position, get_parent(), 0.0, randf_range(0.9, 1.12), 75.0)
		return {"blocked_by_invuln": false, "absorbed_by_armor": true, "armor_stripped": true}

	# Full hit! Apply No Stun-Lock Blender recovery invulnerability
	invuln_timer = 2.35
	hit_streak = 0
	if knock_spin:
		spinout_timer = 0.85
		speed *= 0.45
	else:
		slow_timer = 1.8
		speed *= 0.65
	AudioEngine.play_3d("explosion", global_position, get_parent(), -2.0, randf_range(0.92, 1.08), 80.0)
	return {"blocked_by_invuln": false, "absorbed_by_armor": false, "armor_stripped": false}


func _launch_detached_armor_plate() -> void:
	if get_parent() == null:
		return
	var plate := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 0.65, 1.8)
	plate.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.64, 0.58)
	mat.metallic = 0.8
	plate.material_override = mat
	get_parent().add_child(plate)
	plate.global_position = global_position + Vector3(0, 1.2, 0)
	var vel := Vector3(randf_range(-9.0, 9.0), randf_range(9.0, 14.0), randf_range(-9.0, 9.0))
	_flying_debris.append({"node": plate, "vel": vel, "life": 1.6})


func _update_flying_debris(dt: float) -> void:
	for i in range(_flying_debris.size() - 1, -1, -1):
		var d: Dictionary = _flying_debris[i]
		d["life"] -= dt
		var n: Node3D = d["node"]
		if not is_instance_valid(n) or d["life"] <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_flying_debris.remove_at(i)
			continue
		var v: Vector3 = d["vel"]
		v.y -= 24.0 * dt
		d["vel"] = v
		n.global_position += v * dt
		n.rotation += Vector3(dt * 8.0, dt * 6.0, dt * 10.0)


func _compute_ai_controls(dt: float, track: TrackBuilder, all_karts: Array[WarKart], hazards: Array) -> Dictionary:
	var look_idx := (track_sample_idx + 6) % TrackBuilder.SAMPLE_COUNT
	var target_pos := track.get_sample_position(look_idx) + track.get_sample_right(look_idx) * _ai_lane_offset

	# Dodge nearby persistent hazards
	for h in hazards:
		if is_instance_valid(h) and h.hazard_type != "smoke":
			var h_pos: Vector3 = h.global_position
			var d := global_position.distance_to(h_pos)
			if d < 14.0:
				var away: Vector3 = (global_position - h_pos).normalized()
				target_pos += away * 7.5
				break

	var to_target := target_pos - global_position
	to_target.y = 0.0
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var cross_y := forward.cross(to_target.normalized()).y
	var steer := clampf(cross_y * 2.4, -1.0, 1.0)
	var drift := absf(steer) > 0.65 and speed > 26.0
	var nitro_cnt: int = loadout.get("nitro", 0)
	var nitro := absf(steer) < 0.22 and nitro_cnt > 0 and speed > 22.0 and randf() < 0.008

	# AI combat firing
	_ai_fire_cd -= dt
	if _ai_fire_cd <= 0.0 and not finished:
		_ai_fire_cd = randf_range(1.4, 2.8)
		for other in all_karts:
			if other == self or other.finished:
				continue
			var delta := other.global_position - global_position
			var dist := delta.length()
			if dist < 34.0 and delta.normalized().dot(forward) > 0.85:
				if not try_fire_slot(ItemCatalog.SLOT_FRONT):
					try_fire_slot(ItemCatalog.SLOT_ROOF)
				break
			elif dist < 16.0 and delta.normalized().dot(forward) < -0.5:
				try_fire_slot(ItemCatalog.SLOT_REAR)
				break

	return {"throttle": 0.94, "steer": steer, "drift": drift, "nitro": nitro}
