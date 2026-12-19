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
var boost_pad_timer: float = 0.0
var _boost_pad_cd: float = 0.0
var _prev_surface_y: float = 0.0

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
var _armor_meshes: Array[Node3D] = []
var _nitro_meshes: Array[Node3D] = []
var _nitro_flames: Array[Node3D] = []
var _nitro_light: OmniLight3D = null
var _hopper_fill_mesh: Node3D = null
var _sawblade_spin_node: Node3D = null
var _weld_particles: CPUParticles3D = null
var _weld_light: OmniLight3D = null
var _dust_particles: CPUParticles3D = null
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
	_nitro_light = null
	_sawblade_spin_node = null
	_weld_particles = null
	_weld_light = null
	_dust_particles = null

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = paint_color
	body_mat.metallic = 0.45
	body_mat.roughness = 0.55

	var iron_mat := WastelandMaterials.get_gunmetal_material()
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.48, 0.26, 0.14), false)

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

	# Twin Exhaust Pipes (primitive fallback only) + Layered Additive Plasma Nitro Plumes
	var outer_flame_mat := WastelandMaterials.get_nitro_flame_material(false)
	var inner_flame_mat := WastelandMaterials.get_nitro_flame_material(true)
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

		var flame_holder := Node3D.new()
		flame_holder.position = Vector3(x_side, 0.92, 2.22)
		flame_holder.visible = false
		rig_root.add_child(flame_holder)

		var outer_jet := MeshInstance3D.new()
		var ofm := CylinderMesh.new()
		ofm.top_radius = 0.03
		ofm.bottom_radius = 0.26
		ofm.height = 1.95
		ofm.radial_segments = 14
		outer_jet.mesh = ofm
		outer_jet.material_override = outer_flame_mat
		outer_jet.rotation_degrees.x = 90.0
		outer_jet.position = Vector3(0.0, 0.0, 0.95)
		flame_holder.add_child(outer_jet)

		var inner_jet := MeshInstance3D.new()
		var ifm := CylinderMesh.new()
		ifm.top_radius = 0.02
		ifm.bottom_radius = 0.13
		ifm.height = 1.35
		ifm.radial_segments = 12
		inner_jet.mesh = ifm
		inner_jet.material_override = inner_flame_mat
		inner_jet.rotation_degrees.x = 90.0
		inner_jet.position = Vector3(0.0, 0.0, 0.65)
		flame_holder.add_child(inner_jet)

		_nitro_flames.append(flame_holder)

	_nitro_light = OmniLight3D.new()
	_nitro_light.light_color = Color(0.25, 0.80, 1.0)
	_nitro_light.light_energy = 3.2
	_nitro_light.omni_range = 6.5
	_nitro_light.position = Vector3(0.0, 0.95, 2.85)
	_nitro_light.visible = false
	rig_root.add_child(_nitro_light)

	# Diegetic Scrap Hopper (open-top riveted steel bin on rear-left that fills with golden scrap nuggets!)
	var hopper_root := Node3D.new()
	hopper_root.position = Vector3(-0.96, 1.05, 1.32)
	rig_root.add_child(hopper_root)
	var hopper_wall_mat := WastelandMaterials.get_rusted_steel_material(Color(0.46, 0.25, 0.14), true)
	# Floor + 4 slatted walls + 4 corner steel posts
	_add_rig_box(hopper_root, Vector3(0.62, 0.08, 0.90), Vector3(0, -0.24, 0), iron_mat)
	_add_rig_box(hopper_root, Vector3(0.07, 0.52, 0.90), Vector3(-0.28, 0.04, 0), hopper_wall_mat)
	_add_rig_box(hopper_root, Vector3(0.07, 0.52, 0.90), Vector3(0.28, 0.04, 0), hopper_wall_mat)
	_add_rig_box(hopper_root, Vector3(0.62, 0.52, 0.07), Vector3(0, 0.04, -0.42), hopper_wall_mat)
	_add_rig_box(hopper_root, Vector3(0.62, 0.52, 0.07), Vector3(0, 0.04, 0.42), hopper_wall_mat)
	for cx in [-0.29, 0.29]:
		for cz in [-0.43, 0.43]:
			_add_rig_box(hopper_root, Vector3(0.08, 0.62, 0.08), Vector3(cx, 0.08, cz), iron_mat)

	_hopper_fill_mesh = Node3D.new()
	_hopper_fill_mesh.position = Vector3(0.0, -0.18, 0.0)
	_hopper_fill_mesh.scale.y = 0.15
	hopper_root.add_child(_hopper_fill_mesh)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.76, 0.18)
	gold_mat.metallic = 0.85
	gold_mat.roughness = 0.28
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.58, 0.10)
	gold_mat.emission_energy_multiplier = 1.45
	# Cluster of irregular scrap ingots inside the hopper
	var nuggets := [
		{"pos": Vector3(-0.08, 0.22, -0.18), "sz": Vector3(0.24, 0.36, 0.28), "rot": Vector3(8, 22, -10)},
		{"pos": Vector3(0.10, 0.26, 0.05), "sz": Vector3(0.22, 0.42, 0.32), "rot": Vector3(-12, -18, 14)},
		{"pos": Vector3(-0.05, 0.20, 0.22), "sz": Vector3(0.28, 0.34, 0.24), "rot": Vector3(15, 35, 6)},
		{"pos": Vector3(0.06, 0.30, -0.14), "sz": Vector3(0.18, 0.38, 0.22), "rot": Vector3(-8, 14, -18)},
	]
	for ng in nuggets:
		var m := _add_rig_box(_hopper_fill_mesh, ng["sz"], ng["pos"], gold_mat)
		m.rotation_degrees = ng["rot"]

	# Diegetic Welded Armor Plates (up to 3 riveted, braced scrap-steel armor assemblies)
	var armor_mat := WastelandMaterials.get_riveted_armor_material(Color(0.60, 0.56, 0.50))
	var armor_configs := [
		{"pos": Vector3(-1.46 if has_custom_chassis else -1.22, 0.88, 0.0), "size": Vector3(0.16, 0.68, 2.38), "front": false},
		{"pos": Vector3(1.46 if has_custom_chassis else 1.22, 0.88, 0.0), "size": Vector3(0.16, 0.68, 2.38), "front": false},
		{"pos": Vector3(0.0, 0.92, -2.18 if has_custom_chassis else -2.02), "size": Vector3(2.12, 0.56, 0.18), "front": true},
	]
	var armor_count: int = loadout.get("armor", 0)
	for i in range(3):
		var cfg: Dictionary = armor_configs[i]
		var plate_node := _build_armor_plate_assembly(cfg["size"], cfg["front"], armor_mat, iron_mat)
		plate_node.position = cfg["pos"]
		plate_node.visible = (i < armor_count)
		rig_root.add_child(plate_node)
		_armor_meshes.append(plate_node)

	# Diegetic Nitro Canisters (up to 4 pressurized N2O tanks with domes, straps & glowing bands)
	var nitro_glow_mat := StandardMaterial3D.new()
	nitro_glow_mat.albedo_color = Color(0.20, 0.82, 1.0)
	nitro_glow_mat.emission_enabled = true
	nitro_glow_mat.emission = Color(0.14, 0.72, 1.0)
	nitro_glow_mat.emission_energy_multiplier = 2.2
	var brass_mat := WastelandMaterials.get_gunmetal_material(Color(0.76, 0.58, 0.24))
	var nitro_count: int = loadout.get("nitro", 0)
	for i in range(4):
		var can := Node3D.new()
		can.position = Vector3(-0.36 + i * 0.24, 1.32, 1.56)
		can.visible = (i < nitro_count)

		var tank := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = 0.115
		nm.bottom_radius = 0.115
		nm.height = 0.56
		nm.radial_segments = 12
		tank.mesh = nm
		tank.material_override = iron_mat
		can.add_child(tank)

		# Glowing cyan sight-glass energy band
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.122
		bm.bottom_radius = 0.122
		bm.height = 0.24
		bm.radial_segments = 12
		band.mesh = bm
		band.material_override = nitro_glow_mat
		can.add_child(band)

		# Domed cap + brass pressure valve
		var dome := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.115
		dm.height = 0.22
		dm.radial_segments = 12
		dm.rings = 6
		dome.mesh = dm
		dome.material_override = iron_mat
		dome.position.y = 0.28
		can.add_child(dome)

		var valve := MeshInstance3D.new()
		var vm := CylinderMesh.new()
		vm.top_radius = 0.045
		vm.bottom_radius = 0.055
		vm.height = 0.12
		valve.mesh = vm
		valve.material_override = brass_mat
		valve.position.y = 0.40
		can.add_child(valve)

		rig_root.add_child(can)
		_nitro_meshes.append(can)

	# Mounted Front Hardpoint Weapon
	_build_front_weapon_mesh(loadout.get("front", ""))
	# Mounted Rear Hardpoint Weapon
	_build_rear_weapon_mesh(loadout.get("rear", ""))
	# Mounted Roof Hardpoint Weapon
	_build_roof_weapon_mesh(loadout.get("roof", ""))

	# Garage Welding Spark Shower + Arc Flash Light
	_weld_particles = CPUParticles3D.new()
	_weld_particles.emitting = false
	_weld_particles.amount = 28
	_weld_particles.lifetime = 0.45
	_weld_particles.direction = Vector3(0, 1, 0)
	_weld_particles.spread = 85.0
	_weld_particles.initial_velocity_min = 4.5
	_weld_particles.initial_velocity_max = 10.5
	_weld_particles.gravity = Vector3(0, -20.0, 0)
	_weld_particles.position = Vector3(0.0, 1.35, -0.4)
	var spm := BoxMesh.new()
	spm.size = Vector3(0.06, 0.06, 0.26)
	var spmat := StandardMaterial3D.new()
	spmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spmat.albedo_color = Color(1.0, 0.88, 0.32)
	spm.material = spmat
	_weld_particles.mesh = spm
	_weld_particles.particle_flag_align_y = true
	rig_root.add_child(_weld_particles)

	_weld_light = OmniLight3D.new()
	_weld_light.light_color = Color(1.0, 0.82, 0.35)
	_weld_light.light_energy = 0.0
	_weld_light.omni_range = 7.5
	_weld_light.position = Vector3(0.0, 1.65, -0.5)
	rig_root.add_child(_weld_light)

	# Rear Wheel Wasteland Dust Kickup Particles (race only)
	if not is_garage_preview:
		_dust_particles = CPUParticles3D.new()
		_dust_particles.emitting = false
		_dust_particles.amount = 18
		_dust_particles.lifetime = 0.55
		_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_dust_particles.emission_box_extents = Vector3(1.1, 0.15, 0.25)
		_dust_particles.direction = Vector3(0, 0.45, 1.0)
		_dust_particles.spread = 28.0
		_dust_particles.initial_velocity_min = 2.0
		_dust_particles.initial_velocity_max = 5.5
		_dust_particles.gravity = Vector3(0, 1.2, 0)
		_dust_particles.scale_amount_min = 0.65
		_dust_particles.scale_amount_max = 1.45
		_dust_particles.position = Vector3(0.0, 0.35, 1.85)
		var dqm := QuadMesh.new()
		dqm.size = Vector2(0.85, 0.85)
		var dqmat := StandardMaterial3D.new()
		dqmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		dqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dqmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		dqmat.albedo_texture = WastelandMaterials.get_soft_particle_texture(64)
		dqmat.albedo_color = Color(0.76, 0.54, 0.34, 0.42)
		dqm.material = dqmat
		_dust_particles.mesh = dqm
		rig_root.add_child(_dust_particles)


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

	var gun_mat := WastelandMaterials.get_gunmetal_material()
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.50, 0.26, 0.14), false)
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()

	var wp := Node3D.new()
	rig_root.add_child(wp)

	match weapon_id:
		"sawblade_ram":
			# Hydraulic dual-arm bumper frame + curved steel guard + spinning toothed circular sawblade
			wp.position = Vector3(0.0, 0.72, -2.15)
			for side in [-0.55, 0.55]:
				_add_rig_box(wp, Vector3(0.18, 0.18, 0.95), Vector3(side, 0.0, 0.25), gun_mat)
				var piston := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.06
				pm.bottom_radius = 0.06
				pm.height = 0.7
				piston.mesh = pm
				piston.material_override = rust_mat
				piston.rotation_degrees.x = 90.0
				piston.position = Vector3(side * 0.75, 0.12, 0.25)
				wp.add_child(piston)
			# Rear protective blade shroud with hazard trim
			_add_rig_box(wp, Vector3(1.65, 0.26, 0.35), Vector3(0.0, 0.10, 0.20), haz_mat)
			# Spinning toothed circular sawblade
			_sawblade_spin_node = Node3D.new()
			_sawblade_spin_node.position = Vector3(0.0, 0.02, -0.35)
			wp.add_child(_sawblade_spin_node)
			var blade_disc := MeshInstance3D.new()
			blade_disc.mesh = _create_sawblade_mesh(0.86, 0.09, 18)
			blade_disc.material_override = WastelandMaterials.get_gunmetal_material(Color(0.68, 0.65, 0.62))
			_sawblade_spin_node.add_child(blade_disc)
			var hub := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.22
			hm.bottom_radius = 0.22
			hm.height = 0.20
			hub.mesh = hm
			hub.material_override = rust_mat
			_sawblade_spin_node.add_child(hub)
		"grinder_harpoon":
			# Pneumatic twin-rail harpoon launcher + cable winch drum + barbed spearhead
			wp.position = Vector3(0.68, 1.24, -1.55)
			_add_rig_box(wp, Vector3(0.46, 0.18, 1.35), Vector3(0, -0.10, 0), gun_mat)
			for rx in [-0.16, 0.16]:
				_add_rig_box(wp, Vector3(0.08, 0.14, 1.55), Vector3(rx, 0.06, -0.15), rust_mat)
			# Winch cable drum on side
			var drum := MeshInstance3D.new()
			var dm := CylinderMesh.new()
			dm.top_radius = 0.20
			dm.bottom_radius = 0.20
			dm.height = 0.28
			drum.mesh = dm
			drum.material_override = haz_mat
			drum.rotation_degrees.z = 90.0
			drum.position = Vector3(0.28, -0.02, 0.28)
			wp.add_child(drum)
			# Loaded barbed harpoon spear
			var shaft := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.045
			sm.bottom_radius = 0.045
			sm.height = 1.65
			shaft.mesh = sm
			shaft.material_override = gun_mat
			shaft.rotation_degrees.x = 90.0
			shaft.position = Vector3(0, 0.08, -0.35)
			wp.add_child(shaft)
			var tip_mat := StandardMaterial3D.new()
			tip_mat.albedo_color = Color(1.0, 0.65, 0.14)
			tip_mat.emission_enabled = true
			tip_mat.emission = Color(1.0, 0.52, 0.08)
			tip_mat.emission_energy_multiplier = 2.0
			var tip := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.01
			tm.bottom_radius = 0.18
			tm.height = 0.42
			tip.mesh = tm
			tip.material_override = tip_mat
			tip.rotation_degrees.x = -90.0
			tip.position = Vector3(0, 0.08, -1.25)
			wp.add_child(tip)
		"shortcut_breacher":
			# Heavy hydraulic demolition ram + blast shield + twin armed breaching charges
			wp.position = Vector3(0.0, 0.80, -2.25)
			var shield := _add_rig_box(wp, Vector3(1.95, 0.72, 0.24), Vector3(0, 0.0, 0.05), WastelandMaterials.get_riveted_armor_material(Color(0.45, 0.40, 0.36)))
			shield.rotation_degrees.x = 14.0
			_add_rig_box(wp, Vector3(1.85, 0.22, 0.28), Vector3(0, 0.26, -0.04), haz_mat)
			var charge_mat := StandardMaterial3D.new()
			charge_mat.albedo_color = Color(1.0, 0.22, 0.12)
			charge_mat.emission_enabled = true
			charge_mat.emission = Color(1.0, 0.18, 0.08)
			charge_mat.emission_energy_multiplier = 2.8
			for side in [-0.52, 0.52]:
				var cyl := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.18
				cm.bottom_radius = 0.22
				cm.height = 0.68
				cyl.mesh = cm
				cyl.material_override = gun_mat
				cyl.rotation_degrees.x = 90.0
				cyl.position = Vector3(side, -0.02, -0.28)
				wp.add_child(cyl)
				var cap := MeshInstance3D.new()
				var capm := SphereMesh.new()
				capm.radius = 0.16
				capm.height = 0.32
				cap.mesh = capm
				cap.material_override = charge_mat
				cap.position = Vector3(side, -0.02, -0.62)
				wp.add_child(cap)
		_:
			# Fallback for spiked_plow / scrap_cannon if GLB missing
			var fallback := _add_rig_box(wp, Vector3(1.2, 0.5, 0.8), Vector3(0, 0.8, -2.2), rust_mat)
			fallback.rotation_degrees.x = 10.0


func _build_rear_weapon_mesh(weapon_id: String) -> void:
	if weapon_id == "":
		return
	var gun_mat := WastelandMaterials.get_gunmetal_material()
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.46, 0.24, 0.13), true)
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()

	var wp := Node3D.new()
	wp.position = Vector3(0.0, 0.78, 2.08)
	rig_root.add_child(wp)

	match weapon_id:
		"flare_launcher":
			# Angled 4-tube chaff & flare mortar rack with glowing brass/amber flare caps
			_add_rig_box(wp, Vector3(1.38, 0.22, 0.36), Vector3(0, -0.06, 0), gun_mat)
			var flare_mat := StandardMaterial3D.new()
			flare_mat.albedo_color = Color(1.0, 0.82, 0.25)
			flare_mat.emission_enabled = true
			flare_mat.emission = Color(1.0, 0.72, 0.15)
			flare_mat.emission_energy_multiplier = 2.4
			for i in range(4):
				var tx := -0.48 + i * 0.32
				var tube := MeshInstance3D.new()
				var tm := CylinderMesh.new()
				tm.top_radius = 0.09
				tm.bottom_radius = 0.10
				tm.height = 0.56
				tube.mesh = tm
				tube.material_override = gun_mat
				tube.position = Vector3(tx, 0.18, 0.08)
				tube.rotation_degrees = Vector3(32.0, 0.0, (i - 1.5) * -9.0)
				wp.add_child(tube)
				var cap := MeshInstance3D.new()
				var cm := SphereMesh.new()
				cm.radius = 0.075
				cm.height = 0.15
				cap.mesh = cm
				cap.material_override = flare_mat
				cap.position = Vector3(tx, 0.40, 0.22)
				wp.add_child(cap)
		"oil_slick":
			# Horizontal strapped 55-gallon wasteland oil drum + brass spray nozzle
			var drum := MeshInstance3D.new()
			var dm := CylinderMesh.new()
			dm.top_radius = 0.32
			dm.bottom_radius = 0.32
			dm.height = 1.28
			dm.radial_segments = 14
			drum.mesh = dm
			drum.material_override = WastelandMaterials.get_gunmetal_material(Color(0.16, 0.15, 0.20))
			drum.rotation_degrees.z = 90.0
			drum.position = Vector3(0, 0.05, 0.08)
			wp.add_child(drum)
			for sx in [-0.38, 0.38]:
				var strap := MeshInstance3D.new()
				var sm := CylinderMesh.new()
				sm.top_radius = 0.34
				sm.bottom_radius = 0.34
				sm.height = 0.10
				strap.mesh = sm
				strap.material_override = haz_mat
				strap.rotation_degrees.z = 90.0
				strap.position = Vector3(sx, 0.05, 0.08)
				wp.add_child(strap)
			var nozzle := MeshInstance3D.new()
			var nm := CylinderMesh.new()
			nm.top_radius = 0.06
			nm.bottom_radius = 0.12
			nm.height = 0.28
			nozzle.mesh = nm
			nozzle.material_override = rust_mat
			nozzle.rotation_degrees.x = 65.0
			nozzle.position = Vector3(0, -0.18, 0.36)
			wp.add_child(nozzle)
		"mine_dropper":
			# Sloped armored mine-chute dispenser with hazard chevrons and armed mine silhouette
			var chute := _add_rig_box(wp, Vector3(1.18, 0.42, 0.68), Vector3(0, 0.02, 0.08), rust_mat)
			chute.rotation_degrees.x = 18.0
			_add_rig_box(wp, Vector3(1.22, 0.16, 0.14), Vector3(0, 0.24, 0.36), haz_mat)
			var mine_disc := MeshInstance3D.new()
			var md := CylinderMesh.new()
			md.top_radius = 0.34
			md.bottom_radius = 0.38
			md.height = 0.14
			mine_disc.mesh = md
			mine_disc.material_override = gun_mat
			mine_disc.position = Vector3(0, -0.12, 0.26)
			mine_disc.rotation_degrees.x = 18.0
			wp.add_child(mine_disc)
			var led := MeshInstance3D.new()
			var lm := SphereMesh.new()
			lm.radius = 0.08
			lm.height = 0.16
			led.mesh = lm
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = Color(1.0, 0.15, 0.1)
			lmat.emission_enabled = true
			lmat.emission = Color(1.0, 0.1, 0.06)
			lmat.emission_energy_multiplier = 3.2
			led.material_override = lmat
			led.position = Vector3(0, -0.02, 0.30)
			wp.add_child(led)
		_:
			# smoke_screen: Twin pressurized soot canisters + exhaust manifold cones
			_add_rig_box(wp, Vector3(1.25, 0.16, 0.28), Vector3(0, 0.02, 0.0), gun_mat)
			for sx in [-0.42, 0.42]:
				var tank := MeshInstance3D.new()
				var tm := CylinderMesh.new()
				tm.top_radius = 0.19
				tm.bottom_radius = 0.19
				tm.height = 0.62
				tank.mesh = tm
				tank.material_override = WastelandMaterials.get_gunmetal_material(Color(0.35, 0.35, 0.37))
				tank.position = Vector3(sx, 0.15, 0.08)
				wp.add_child(tank)
				var vent := MeshInstance3D.new()
				var vm := CylinderMesh.new()
				vm.top_radius = 0.07
				vm.bottom_radius = 0.16
				vm.height = 0.26
				vent.mesh = vm
				vent.material_override = rust_mat
				vent.rotation_degrees.x = 72.0
				vent.position = Vector3(sx, 0.08, 0.34)
				wp.add_child(vent)


func _build_roof_weapon_mesh(weapon_id: String) -> void:
	if weapon_id == "":
		return

	if weapon_id == "bridge_mortar":
		var mortar_model := ModelLibrary.instantiate("bridge_mortar", Vector3(0.0, 1.35, 0.0), Vector3(0.0, -90.0, 0.0), true)
		if mortar_model != null:
			mortar_model.position = Vector3(0.0, 1.98, 0.20)
			rig_root.add_child(mortar_model)
			return

	var gun_mat := WastelandMaterials.get_gunmetal_material()
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.55, 0.24, 0.12), false)
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()

	var wp := Node3D.new()
	wp.position = Vector3(0.0, 2.08, 0.22)
	rig_root.add_child(wp)

	match weapon_id:
		"napalm_tanker":
			# Strapped pressurized napalm fuel tank with domed caps, cradle, hazard bands & rear igniter
			_add_rig_box(wp, Vector3(1.45, 0.14, 0.72), Vector3(0, -0.02, 0), gun_mat)
			var tank_mat := WastelandMaterials.get_rusted_steel_material(Color(0.76, 0.26, 0.09), false)
			var body := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.38
			bm.bottom_radius = 0.38
			bm.height = 1.35
			bm.radial_segments = 16
			body.mesh = bm
			body.material_override = tank_mat
			body.rotation_degrees.z = 90.0
			body.position = Vector3(0, 0.36, 0)
			wp.add_child(body)
			for sx in [-0.67, 0.67]:
				var cap := MeshInstance3D.new()
				var cm := SphereMesh.new()
				cm.radius = 0.38
				cm.height = 0.56
				cm.radial_segments = 14
				cm.rings = 8
				cap.mesh = cm
				cap.material_override = tank_mat
				cap.position = Vector3(sx, 0.36, 0)
				wp.add_child(cap)
			for sx in [-0.36, 0.36]:
				var strap := MeshInstance3D.new()
				var sm := CylinderMesh.new()
				sm.top_radius = 0.405
				sm.bottom_radius = 0.405
				sm.height = 0.12
				strap.mesh = sm
				strap.material_override = haz_mat
				strap.rotation_degrees.z = 90.0
				strap.position = Vector3(sx, 0.36, 0)
				wp.add_child(strap)
			# Glowing pilot-light igniter nozzle on rear
			var pilot_mat := StandardMaterial3D.new()
			pilot_mat.albedo_color = Color(1.0, 0.45, 0.08)
			pilot_mat.emission_enabled = true
			pilot_mat.emission = Color(1.0, 0.38, 0.05)
			pilot_mat.emission_energy_multiplier = 3.0
			var igniter := MeshInstance3D.new()
			var im := SphereMesh.new()
			im.radius = 0.12
			im.height = 0.24
			igniter.mesh = im
			igniter.material_override = pilot_mat
			igniter.position = Vector3(0, 0.36, 0.48)
			wp.add_child(igniter)
		"bridge_mortar":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.36
			cm.bottom_radius = 0.42
			cm.height = 1.4
			var m := MeshInstance3D.new()
			m.mesh = cm
			m.material_override = rust_mat
			m.position = Vector3(0, 0.48, 0)
			m.rotation_degrees.x = -28.0
			wp.add_child(m)
		_:
			# thunder_spears: Turret pedestal + 3-tube rocket pod + protruding glowing spear tips
			var ped := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.28
			pm.bottom_radius = 0.38
			pm.height = 0.28
			ped.mesh = pm
			ped.material_override = gun_mat
			ped.position = Vector3(0, 0.06, 0)
			wp.add_child(ped)
			_add_rig_box(wp, Vector3(1.12, 0.44, 1.18), Vector3(0, 0.38, 0), rust_mat)
			_add_rig_box(wp, Vector3(1.16, 0.14, 0.22), Vector3(0, 0.56, -0.45), haz_mat)
			var tip_mat := StandardMaterial3D.new()
			tip_mat.albedo_color = Color(1.0, 0.52, 0.10)
			tip_mat.emission_enabled = true
			tip_mat.emission = Color(1.0, 0.42, 0.06)
			tip_mat.emission_energy_multiplier = 2.6
			for i in range(3):
				var rx := (i - 1) * 0.34
				var tube := MeshInstance3D.new()
				var tm := CylinderMesh.new()
				tm.top_radius = 0.12
				tm.bottom_radius = 0.12
				tm.height = 1.32
				tube.mesh = tm
				tube.material_override = gun_mat
				tube.rotation_degrees.x = 90.0
				tube.position = Vector3(rx, 0.38, -0.05)
				wp.add_child(tube)
				var nose := MeshInstance3D.new()
				var nm := CylinderMesh.new()
				nm.top_radius = 0.015
				nm.bottom_radius = 0.11
				nm.height = 0.34
				nose.mesh = nm
				nose.material_override = tip_mat
				nose.rotation_degrees.x = -90.0
				nose.position = Vector3(rx, 0.38, -0.82)
				wp.add_child(nose)


func _build_armor_plate_assembly(sz: Vector3, is_front: bool, armor_mat: Material, brace_mat: Material) -> Node3D:
	var root := Node3D.new()
	_add_rig_box(root, sz, Vector3.ZERO, armor_mat)
	# Top & bottom steel angle-iron edge brackets + diagonal rebar strut
	if is_front:
		_add_rig_box(root, Vector3(sz.x + 0.06, 0.08, sz.z + 0.05), Vector3(0, sz.y * 0.46, 0), brace_mat)
		_add_rig_box(root, Vector3(sz.x + 0.06, 0.08, sz.z + 0.05), Vector3(0, -sz.y * 0.46, 0), brace_mat)
		var bar := _add_rig_box(root, Vector3(sz.x * 0.85, 0.07, 0.07), Vector3(0, 0, -sz.z * 0.55), brace_mat)
		bar.rotation_degrees.z = 11.0
	else:
		_add_rig_box(root, Vector3(sz.x + 0.05, 0.08, sz.z + 0.06), Vector3(0, sz.y * 0.46, 0), brace_mat)
		_add_rig_box(root, Vector3(sz.x + 0.05, 0.08, sz.z + 0.06), Vector3(0, -sz.y * 0.46, 0), brace_mat)
		var bar := _add_rig_box(root, Vector3(0.07, 0.07, sz.z * 0.88), Vector3(0, 0, 0), brace_mat)
		bar.rotation_degrees.x = 12.0
	return root


func _create_sawblade_mesh(radius: float, thickness: float, teeth: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_t := thickness * 0.5
	var inner_r := radius * 0.78
	for i in range(teeth):
		var a0 := float(i) / float(teeth) * TAU
		var a1 := (float(i) + 0.45) / float(teeth) * TAU
		var a2 := float(i + 1) / float(teeth) * TAU

		var p_c_top := Vector3(0, half_t, 0)
		var p_c_bot := Vector3(0, -half_t, 0)
		var p0_t := Vector3(cos(a0) * inner_r, half_t, sin(a0) * inner_r)
		var p1_t := Vector3(cos(a1) * radius, half_t, sin(a1) * radius)
		var p2_t := Vector3(cos(a2) * inner_r, half_t, sin(a2) * inner_r)
		var p0_b := Vector3(p0_t.x, -half_t, p0_t.z)
		var p1_b := Vector3(p1_t.x, -half_t, p1_t.z)
		var p2_b := Vector3(p2_t.x, -half_t, p2_t.z)

		# Top face
		st.add_vertex(p_c_top); st.add_vertex(p0_t); st.add_vertex(p1_t)
		st.add_vertex(p_c_top); st.add_vertex(p1_t); st.add_vertex(p2_t)
		# Bottom face
		st.add_vertex(p_c_bot); st.add_vertex(p1_b); st.add_vertex(p0_b)
		st.add_vertex(p_c_bot); st.add_vertex(p2_b); st.add_vertex(p1_b)
		# Tooth edges
		st.add_vertex(p0_t); st.add_vertex(p0_b); st.add_vertex(p1_b)
		st.add_vertex(p0_t); st.add_vertex(p1_b); st.add_vertex(p1_t)
		st.add_vertex(p1_t); st.add_vertex(p1_b); st.add_vertex(p2_b)
		st.add_vertex(p1_t); st.add_vertex(p2_b); st.add_vertex(p2_t)

	st.generate_normals()
	return st.commit()


func _add_rig_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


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
	if _sawblade_spin_node != null:
		_sawblade_spin_node.rotation.y += dt * 11.0
	if _weld_flash_timer > 0.0:
		_weld_flash_timer -= dt
		if _weld_particles != null:
			_weld_particles.emitting = true
		if _weld_light != null:
			_weld_light.light_energy = randf_range(2.8, 6.5) * (_weld_flash_timer / 0.45)
	else:
		if _weld_particles != null:
			_weld_particles.emitting = false
		if _weld_light != null:
			_weld_light.light_energy = 0.0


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
	if boost_pad_timer > 0.0: boost_pad_timer -= dt
	if _boost_pad_cd > 0.0: _boost_pad_cd -= dt

	# Post-hit invulnerability visual flash (No Stun-Lock Blender!)
	if rig_root != null:
		rig_root.visible = true if invuln_timer <= 0.0 else (fmod(invuln_timer, 0.16) > 0.07)

	# Nitro blue plasma flame visuals + spinning sawblade + rear tire dust
	var flaming := nitro_active_timer > 0.0 or harpoon_boost_timer > 0.0 or boost_pad_timer > 0.0
	for fl in _nitro_flames:
		fl.visible = flaming
		if flaming:
			fl.scale.z = randf_range(0.85, 1.38)
	if _nitro_light != null:
		_nitro_light.visible = flaming
		if flaming:
			_nitro_light.light_energy = randf_range(2.4, 4.2)
	if _sawblade_spin_node != null:
		_sawblade_spin_node.rotation.y += dt * (18.0 if race_active else 6.0)
	if _dust_particles != null:
		_dust_particles.emitting = race_active and grounded and (absf(speed) > 16.0 or is_drifting)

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

	# Query 3D road surface before steering/speed update
	var surf_pre := track.get_road_surface(global_position, track_sample_idx)
	var lat_pre: float = surf_pre["lateral"]
	var bank_pre: float = surf_pre["bank"]

	# Spinout overrides steering briefly
	if spinout_timer > 0.0:
		spinout_timer -= dt
		speed = lerpf(speed, 8.0, clampf(dt * 3.5, 0.0, 1.0))
		rotation.y += dt * 7.5
	else:
		# Track lateral off-road check
		var off_road := absf(lat_pre) > TrackBuilder.ROAD_WIDTH * 0.55
		var off_road_mult := 0.92 if loadout.get("knobby_tires", false) else 0.72

		var boosted := nitro_active_timer > 0.0 or harpoon_boost_timer > 0.0 or boost_pad_timer > 0.0
		var max_spd := NITRO_MAX_SPEED if boosted else BASE_MAX_SPEED
		if slipstream_timer > 0.0:
			max_spd += 7.0
		if slow_timer > 0.0:
			max_spd *= 0.62 if not loadout.get("knobby_tires", false) else 0.82
		if off_road:
			max_spd *= off_road_mult

		if boosted:
			speed = move_toward(speed, max_spd, ACCEL * 2.5 * dt)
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

	# Query updated 3D road surface at new XZ position
	var surf := track.get_road_surface(global_position, track_sample_idx)
	track_sample_idx = surf["sample_idx"]
	var surface_y: float = surf["height"]
	var tang_now: Vector3 = surf["tangent"]

	# Split-lane roadblock obstacle deflection
	if grounded:
		for obs in track.road_obstacles:
			var obs_pos: Vector3 = obs["pos"]
			var d_vec := Vector3(global_position.x - obs_pos.x, 0.0, global_position.z - obs_pos.z)
			var d_len := d_vec.length()
			var min_r: float = float(obs["radius"]) + 1.1
			if d_len < min_r and d_len > 0.01:
				var push := d_vec.normalized() * (min_r - d_len)
				global_position.x += push.x
				global_position.z += push.z
				speed *= 0.78
				if get_parent() != null:
					WastelandVFX.spawn_sparks(get_parent(), global_position + Vector3(0, 0.8, 0), 8)

	# Wasteland Nitro Grate boost pad trigger
	if grounded and _boost_pad_cd <= 0.0:
		for bp in track.boost_pads:
			if global_position.distance_to(bp["pos"]) < float(bp["radius"]):
				boost_pad_timer = maxf(boost_pad_timer, float(bp["duration"]))
				_boost_pad_cd = 0.75
				speed = maxf(speed, BASE_MAX_SPEED + 10.0)
				AudioEngine.play_3d("nitro_hiss", global_position, get_parent(), -3.0, 1.22, 60.0)
				break

	# Ramp launch check (3D surface-aware!)
	if grounded and speed > 16.0:
		for rz in track.ramp_zones:
			if global_position.distance_to(rz["pos"]) < float(rz["radius"]):
				vertical_vel = float(rz["boost_y"])
				grounded = false
				break

	# Vertical physics, 3D hill following, crest hops & Big Air Stunt tracking
	if not grounded:
		air_timer += dt
		vertical_vel -= GRAVITY * dt
		global_position.y += vertical_vel * dt
		if global_position.y <= surface_y:
			global_position.y = surface_y
			vertical_vel = 0.0
			grounded = true
			if air_timer >= 0.72:
				stunt_completed.emit(self, "Big Air")
			air_timer = 0.0
	else:
		# Smoothly follow 3D hills & viaducts; catch brief air if cresting a steep drop at high speed!
		var drop := _prev_surface_y - surface_y
		if drop > 0.38 and speed > 34.0 and dt > 0.001:
			vertical_vel = maxf(-drop / dt * 0.35, -2.0)
			grounded = false
		else:
			global_position.y = surface_y
	_prev_surface_y = surface_y

	# Align rig smoothly to the 3D road surface normal (banking + hill pitch) so all 4 wheels stay grounded
	if rig_root != null:
		var target_basis := Basis.IDENTITY
		if not grounded:
			var air_pitch := clampf(vertical_vel * 0.025, -0.32, 0.32)
			target_basis = Basis.from_euler(Vector3(air_pitch, 0.0, 0.0))
		else:
			var surf_up: Vector3 = surf["normal"]
			var local_up := (global_transform.basis.inverse() * surf_up).normalized()
			var local_fwd := Vector3.FORWARD
			var proj_fwd := (local_fwd - local_up * local_fwd.dot(local_up)).normalized()
			if proj_fwd.length_squared() < 0.001:
				proj_fwd = Vector3.FORWARD
			var proj_right := proj_fwd.cross(local_up).normalized()
			var ground_basis := Basis(proj_right, local_up, -proj_fwd).orthonormalized()
			var lean_roll := 0.0
			if spinout_timer <= 0.0:
				lean_roll = -steering_input * (0.06 if is_drifting else 0.03)
			target_basis = (ground_basis * Basis(Vector3.BACK, lean_roll)).orthonormalized()
		var cur_q := rig_root.transform.basis.orthonormalized().get_rotation_quaternion()
		var tgt_q := target_basis.get_rotation_quaternion()
		rig_root.transform.basis = Basis(cur_q.slerp(tgt_q, clampf(dt * 14.0, 0.0, 1.0)))

	# Soft outer canyon wall keep-in-bounds (allowing inner shortcut lane!)
	var lat_now: float = surf["lateral"]
	var max_lat := TrackBuilder.ROAD_WIDTH * 0.85
	if absf(lat_now) > max_lat:
		var clamped := clampf(lat_now, -max_lat, max_lat)
		var right: Vector3 = surf["right"]
		var center: Vector3 = surf["center"]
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
	var armor_mat := WastelandMaterials.get_riveted_armor_material(Color(0.62, 0.58, 0.52))
	var brace_mat := WastelandMaterials.get_gunmetal_material()
	var plate := _build_armor_plate_assembly(Vector3(0.18, 0.65, 1.85), false, armor_mat, brace_mat)
	get_parent().add_child(plate)
	plate.global_position = global_position + Vector3(0, 1.2, 0)
	WastelandVFX.spawn_sparks(get_parent(), global_position + Vector3(0, 1.25, 0), 18)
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
	var look_idx := (track_sample_idx + 10) % TrackBuilder.SAMPLE_COUNT
	var target_pos := track.get_sample_position(look_idx) + track.get_sample_right(look_idx) * _ai_lane_offset

	# Dodge nearby persistent hazards & split-lane roadblocks
	for h in hazards:
		if is_instance_valid(h) and h.hazard_type != "smoke":
			var h_pos: Vector3 = h.global_position
			var d := global_position.distance_to(h_pos)
			if d < 14.0:
				var away: Vector3 = (global_position - h_pos).normalized()
				target_pos += away * 7.5
				break
	for obs in track.road_obstacles:
		var o_pos: Vector3 = obs["pos"]
		if global_position.distance_to(o_pos) < 16.0:
			var away_o := Vector3(global_position.x - o_pos.x, 0.0, global_position.z - o_pos.z).normalized()
			target_pos += away_o * 8.0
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
