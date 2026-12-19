class_name TrackBuilder
extends Node3D

# Builds a full 3D wasteland racing circuit with road mesh, desert mesas,
# rusted arches, ramps, fragile bridge, chained shortcut gate, scavenger turrets,
# dust fronts, and untouched scrap caches.

const ROAD_WIDTH := 18.0
const SAMPLE_COUNT := 180

var track_data: Dictionary = {}
var sample_points: PackedVector3Array = PackedVector3Array()
var sample_tangents: PackedVector3Array = PackedVector3Array()
var sample_rights: PackedVector3Array = PackedVector3Array()
var total_length: float = 1.0

# Interactive wasteland elements exposed to RaceManager
var turrets: Array[Node3D] = []
var dust_fronts: Array[Node3D] = []
var fragile_bridges: Array[Node3D] = []
var chained_gates: Array[Node3D] = []
var ramp_zones: Array[Dictionary] = [] # {pos, dir, length, width, boost_y}
var shortcut_caches_positions: Array[Vector3] = []
var trailblazer_caches_positions: Array[Vector3] = []


func build_track(p_track_data: Dictionary) -> void:
	track_data = p_track_data
	var rng := RandomNumberGenerator.new()
	rng.seed = track_data.get("seed", 101)

	_setup_environment()
	var control_pts := _get_control_points(track_data.get("id", "rust_canyon"))
	_sample_closed_spline(control_pts)
	_build_ground_and_road()
	_build_start_gantry()
	_build_ramps()
	_build_scenery(rng)
	_prepare_hazard_spawn_data()


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = track_data.get("sky_top", Color(0.55, 0.32, 0.18))
	sky_mat.sky_horizon_color = track_data.get("sky_horizon", Color(0.92, 0.62, 0.34))
	sky_mat.ground_horizon_color = track_data.get("sky_horizon", Color(0.92, 0.62, 0.34))
	sky_mat.ground_bottom_color = track_data.get("ground_color", Color(0.6, 0.38, 0.2))
	sky_mat.sun_angle_max = 22.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = track_data.get("fog_color", Color(0.84, 0.56, 0.32))
	env.fog_density = 0.0022
	env.tonemap_mode = Environment.TONE_MAPPER_ACES

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	add_child(sun)


func _get_control_points(track_id: String) -> PackedVector3Array:
	match track_id:
		"salt_viaduct":
			return PackedVector3Array([
				Vector3(0, 0, 0),
				Vector3(0, 0, -95),
				Vector3(55, 0, -165),
				Vector3(145, 0, -160),
				Vector3(205, 0, -95),
				Vector3(185, 0, -10),
				Vector3(115, 0, 25),
				Vector3(135, 0, 95),
				Vector3(85, 0, 145),
				Vector3(12, 0, 110),
			])
		"smelter_foundry":
			return PackedVector3Array([
				Vector3(0, 0, 0),
				Vector3(0, 0, -85),
				Vector3(75, 0, -135),
				Vector3(155, 0, -110),
				Vector3(195, 0, -30),
				Vector3(130, 0, 20),
				Vector3(175, 0, 95),
				Vector3(95, 0, 155),
				Vector3(20, 0, 125),
				Vector3(-25, 0, 65),
			])
		_:
			# rust_canyon (default)
			return PackedVector3Array([
				Vector3(0, 0, 0),
				Vector3(0, 0, -90),
				Vector3(45, 0, -155),
				Vector3(125, 0, -140),
				Vector3(165, 0, -75),
				Vector3(120, 0, -15),
				Vector3(165, 0, 55),
				Vector3(115, 0, 125),
				Vector3(35, 0, 130),
				Vector3(-15, 0, 70),
			])


func _sample_closed_spline(pts: PackedVector3Array) -> void:
	sample_points.clear()
	sample_tangents.clear()
	sample_rights.clear()
	var n := pts.size()
	for i in range(SAMPLE_COUNT):
		var u := float(i) / float(SAMPLE_COUNT) * float(n)
		var seg := int(floorf(u)) % n
		var t := u - floorf(u)
		var p0 := pts[(seg - 1 + n) % n]
		var p1 := pts[seg]
		var p2 := pts[(seg + 1) % n]
		var p3 := pts[(seg + 2) % n]
		var pos := _catmull_rom(p0, p1, p2, p3, t)
		sample_points.append(pos)

	total_length = 0.0
	for i in range(SAMPLE_COUNT):
		var prev := sample_points[(i - 1 + SAMPLE_COUNT) % SAMPLE_COUNT]
		var curr := sample_points[i]
		var nxt := sample_points[(i + 1) % SAMPLE_COUNT]
		total_length += curr.distance_to(nxt)
		var tang := (nxt - prev).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3.FORWARD
		sample_tangents.append(tang)
		sample_rights.append(tang.cross(Vector3.UP).normalized())


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1) +
		(-p0 + p2) * t +
		(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
		(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _build_ground_and_road() -> void:
	# Vast wasteland desert floor
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(900.0, 900.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = track_data.get("ground_color", Color(0.66, 0.41, 0.22))
	ground_mat.roughness = 0.96
	var ground := MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = ground_mat
	ground.position = Vector3(80.0, -0.08, 0.0)
	add_child(ground)

	# Road ribbon mesh with gravel shoulders
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := ROAD_WIDTH * 0.5
	for i in range(SAMPLE_COUNT):
		var j := (i + 1) % SAMPLE_COUNT
		var p_a := sample_points[i] + Vector3(0, 0.02, 0)
		var p_b := sample_points[j] + Vector3(0, 0.02, 0)
		var r_a := sample_rights[i] * half_w
		var r_b := sample_rights[j] * half_w

		var v0 := p_a - r_a
		var v1 := p_a + r_a
		var v2 := p_b + r_b
		var v3 := p_b - r_b

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0, float(i) * 0.2))
		st.add_vertex(v0)
		st.set_uv(Vector2(1, float(i) * 0.2))
		st.add_vertex(v1)
		st.set_uv(Vector2(1, float(i + 1) * 0.2))
		st.add_vertex(v2)

		st.set_uv(Vector2(0, float(i) * 0.2))
		st.add_vertex(v0)
		st.set_uv(Vector2(1, float(i + 1) * 0.2))
		st.add_vertex(v2)
		st.set_uv(Vector2(0, float(i + 1) * 0.2))
		st.add_vertex(v3)

	var road_mesh := st.commit()
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = track_data.get("road_color", Color(0.26, 0.22, 0.20))
	road_mat.roughness = 0.92
	var road_inst := MeshInstance3D.new()
	road_inst.mesh = road_mesh
	road_inst.material_override = road_mat
	add_child(road_inst)

	# Rusty scrap-metal edge curb strips + center dashed lines
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.72, 0.34, 0.12)
	curb_mat.roughness = 0.85
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.86, 0.72, 0.35)
	dash_mat.roughness = 0.9

	for i in range(0, SAMPLE_COUNT, 3):
		var p := sample_points[i]
		var tang := sample_tangents[i]
		var right := sample_rights[i]
		var yaw := atan2(tang.x, tang.z)

		# Center dash
		var dash := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.45, 0.04, 2.2)
		dash.mesh = dm
		dash.material_override = dash_mat
		dash.position = p + Vector3(0, 0.04, 0)
		dash.rotation.y = yaw
		add_child(dash)

		# Outer scrap posts every 6th sample
		if i % 6 == 0:
			for side in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.45, 1.35, 0.45)
				post.mesh = pm
				post.material_override = curb_mat
				post.position = p + right * (half_w + 1.2) * side + Vector3(0, 0.65, 0)
				post.rotation.y = yaw
				add_child(post)


func _build_start_gantry() -> void:
	var p := sample_points[0]
	var tang := sample_tangents[0]
	var right := sample_rights[0]
	var yaw := atan2(tang.x, tang.z)

	var gantry := Node3D.new()
	gantry.position = p
	gantry.rotation.y = yaw
	add_child(gantry)

	var rust_mat := StandardMaterial3D.new()
	rust_mat.albedo_color = Color(0.42, 0.22, 0.14)
	rust_mat.metallic = 0.55
	rust_mat.roughness = 0.7

	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.92, 0.56, 0.12)
	banner_mat.emission_enabled = true
	banner_mat.emission = Color(0.85, 0.38, 0.08)
	banner_mat.emission_energy_multiplier = 0.6

	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.2, 8.5, 1.2)
		pillar.mesh = pm
		pillar.material_override = rust_mat
		pillar.position = Vector3(side * (ROAD_WIDTH * 0.5 + 1.4), 4.25, 0)
		gantry.add_child(pillar)

	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(ROAD_WIDTH + 4.5, 1.4, 1.5)
	beam.mesh = bm
	beam.material_override = rust_mat
	beam.position = Vector3(0, 8.2, 0)
	gantry.add_child(beam)

	var sign_mesh := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(ROAD_WIDTH * 0.72, 1.0, 0.35)
	sign_mesh.mesh = sm
	sign_mesh.material_override = banner_mat
	sign_mesh.position = Vector3(0, 8.2, 0.85)
	gantry.add_child(sign_mesh)

	# Start/Finish stripe on ground
	var line := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(ROAD_WIDTH, 0.06, 2.2)
	line.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.95, 0.9, 0.8)
	line.material_override = lmat
	line.position = Vector3(0, 0.05, 0)
	gantry.add_child(line)


func _build_ramps() -> void:
	# Place 2 rusted jump ramps for "Witness Me!" air stunts
	var ramp_indices := [int(SAMPLE_COUNT * 0.22), int(SAMPLE_COUNT * 0.68)]
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = Color(0.55, 0.28, 0.14)
	ramp_mat.metallic = 0.45
	ramp_mat.roughness = 0.75

	for idx in ramp_indices:
		var p := sample_points[idx]
		var tang := sample_tangents[idx]
		var yaw := atan2(tang.x, tang.z)

		var ramp := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(7.5, 0.45, 8.0)
		ramp.mesh = rm
		ramp.material_override = ramp_mat
		ramp.position = p + Vector3(0, 0.75, 0)
		ramp.rotation = Vector3(-0.22, yaw, 0.0)
		add_child(ramp)

		ramp_zones.append({
			"pos": p,
			"dir": tang,
			"radius": 5.2,
			"boost_y": 11.5,
		})


func _build_scenery(rng: RandomNumberGenerator) -> void:
	var mesa_mat := StandardMaterial3D.new()
	mesa_mat.albedo_color = track_data.get("ground_color", Color(0.62, 0.36, 0.2)).darkened(0.22)
	mesa_mat.roughness = 0.95

	var girder_mat := StandardMaterial3D.new()
	girder_mat.albedo_color = Color(0.38, 0.20, 0.14)
	girder_mat.metallic = 0.6
	girder_mat.roughness = 0.72

	# Rusted overhead arches along track
	for frac in [0.15, 0.42, 0.62, 0.85]:
		var idx := int(SAMPLE_COUNT * frac)
		var p := sample_points[idx]
		var tang := sample_tangents[idx]
		var yaw := atan2(tang.x, tang.z)
		var arch := Node3D.new()
		arch.position = p
		arch.rotation.y = yaw
		add_child(arch)
		for side in [-1.0, 1.0]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.9, 7.2, 0.9)
			leg.mesh = lm
			leg.material_override = girder_mat
			leg.position = Vector3(side * (ROAD_WIDTH * 0.5 + 1.8), 3.6, 0)
			leg.rotation.z = side * 0.14
			arch.add_child(leg)
		var top := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(ROAD_WIDTH + 3.2, 0.8, 0.9)
		top.mesh = tm
		top.material_override = girder_mat
		top.position = Vector3(0, 7.0, 0)
		arch.add_child(top)

	# Wasteland mesas & rock spires outside track corridor
	for _i in range(42):
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(28.0, 220.0)
		var candidate := Vector3(80.0 + cos(angle) * dist, 0.0, sin(angle) * dist)
		if _min_dist_to_track(candidate) < ROAD_WIDTH * 0.9 + 6.0:
			continue
		var mesa := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = rng.randf_range(4.0, 13.0)
		mm.bottom_radius = mm.top_radius * rng.randf_range(1.25, 1.7)
		mm.height = rng.randf_range(9.0, 34.0)
		mm.radial_segments = 7
		mesa.mesh = mm
		mesa.material_override = mesa_mat
		mesa.position = candidate + Vector3(0, mm.height * 0.5 - 0.5, 0)
		add_child(mesa)


func _prepare_hazard_spawn_data() -> void:
	# Untouched Scrap Caches on risky Trailblazer edges
	trailblazer_caches_positions.clear()
	for frac in [0.18, 0.48, 0.78]:
		var idx := int(SAMPLE_COUNT * frac)
		var side := 1.0 if int(frac * 10) % 2 == 0 else -1.0
		trailblazer_caches_positions.append(sample_points[idx] + sample_rights[idx] * (ROAD_WIDTH * 0.34) * side + Vector3(0, 0.7, 0))

	# Shortcut caches behind the chained gate (around 0.54)
	shortcut_caches_positions.clear()
	var gate_idx := int(SAMPLE_COUNT * 0.54)
	var gate_pos := sample_points[gate_idx]
	var gate_right := sample_rights[gate_idx]
	var gate_tang := sample_tangents[gate_idx]
	for k in range(3):
		shortcut_caches_positions.append(gate_pos - gate_right * 11.5 + gate_tang * (4.0 + k * 5.0) + Vector3(0, 0.7, 0))


func _min_dist_to_track(pos: Vector3) -> float:
	var best := 99999.0
	for i in range(0, SAMPLE_COUNT, 2):
		var d := Vector2(pos.x - sample_points[i].x, pos.z - sample_points[i].z).length()
		if d < best:
			best = d
	return best


func get_spawn_transform(grid_index: int) -> Transform3D:
	# Place karts in a 2-column wasteland starting grid just behind start line
	var row := grid_index / 2
	var col := grid_index % 2
	var back_idx := (SAMPLE_COUNT - 3 - row * 2) % SAMPLE_COUNT
	var p := sample_points[back_idx]
	var tang := sample_tangents[back_idx]
	var right := sample_rights[back_idx]
	var lateral := (-3.6 if col == 0 else 3.6)
	var spawn_pos := p + right * lateral + Vector3(0, 0.5, 0)
	var basis := Basis.looking_at(tang, Vector3.UP)
	return Transform3D(basis, spawn_pos)


func get_closest_sample_index(world_pos: Vector3, hint_index: int = -1) -> int:
	var best_idx := 0
	var best_d2 := 1e18
	if hint_index >= 0:
		# Local window search first for speed and monotonic stability
		for offset in range(-14, 18):
			var idx := (hint_index + offset + SAMPLE_COUNT) % SAMPLE_COUNT
			var sp := sample_points[idx]
			var dx := world_pos.x - sp.x
			var dz := world_pos.z - sp.z
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_idx = idx
		if best_d2 < 900.0:
			return best_idx
	for i in range(SAMPLE_COUNT):
		var sp := sample_points[i]
		var dx := world_pos.x - sp.x
		var dz := world_pos.z - sp.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx


func get_sample_position(idx: int) -> Vector3:
	return sample_points[(idx + SAMPLE_COUNT) % SAMPLE_COUNT]


func get_sample_tangent(idx: int) -> Vector3:
	return sample_tangents[(idx + SAMPLE_COUNT) % SAMPLE_COUNT]


func get_sample_right(idx: int) -> Vector3:
	return sample_rights[(idx + SAMPLE_COUNT) % SAMPLE_COUNT]


func get_lateral_offset(world_pos: Vector3, sample_idx: int) -> float:
	var delta := world_pos - sample_points[sample_idx]
	return delta.dot(sample_rights[sample_idx])
