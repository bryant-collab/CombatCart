class_name TrackBuilder
extends Node3D

# Builds a full 3D wasteland racing circuit with PBR road & embankment mesh,
# sculpted stratified desert mesas, industrial truss gantry & arches, wedge stunt
# ramps, corrugated guardrails, and biome-specific wasteland props.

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
var ramp_zones: Array[Dictionary] = [] # {pos, dir, radius, boost_y}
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
	var track_id: String = track_data.get("id", "rust_canyon")
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = track_data.get("sky_top", Color(0.55, 0.32, 0.18))
	sky_mat.sky_horizon_color = track_data.get("sky_horizon", Color(0.92, 0.62, 0.34))
	sky_mat.ground_horizon_color = track_data.get("sky_horizon", Color(0.92, 0.62, 0.34))
	sky_mat.ground_bottom_color = track_data.get("ground_color", Color(0.6, 0.38, 0.2))
	sky_mat.sky_curve = 0.22
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.14
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Atmospheric desert haze
	env.fog_enabled = true
	env.fog_light_color = track_data.get("fog_color", Color(0.84, 0.56, 0.32))
	env.fog_sun_scatter = 0.45
	env.fog_density = 0.0024 if track_id != "smelter_foundry" else 0.0032
	env.fog_aerial_perspective = 0.55

	# Production post-processing: ACES tonemapping, subtle bloom for flames/beacons, SSAO
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.85
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.35

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.72) if track_id != "smelter_foundry" else Color(1.0, 0.72, 0.48)
	sun.light_energy = 1.65 if track_id != "smelter_foundry" else 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.shadow_bias = 0.04
	sun.rotation_degrees = Vector3(-36.0, 32.0, 0.0)
	add_child(sun)

	# Warm desert bounce fill light from opposite azimuth (no shadows)
	var fill := DirectionalLight3D.new()
	fill.light_color = track_data.get("fog_color", Color(0.84, 0.56, 0.32)).lightened(0.15)
	fill.light_energy = 0.32
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-18.0, -142.0, 0.0)
	add_child(fill)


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
	var track_id: String = track_data.get("id", "rust_canyon")
	var ground_col: Color = track_data.get("ground_color", Color(0.66, 0.41, 0.22))
	var road_col: Color = track_data.get("road_color", Color(0.26, 0.22, 0.20))

	# Textured PBR wasteland desert/salt/ash floor
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(960.0, 960.0)
	ground_mesh.subdivide_width = 16
	ground_mesh.subdivide_depth = 16
	var ground := MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = WastelandMaterials.get_terrain_material(ground_col, track_id)
	ground.position = Vector3(80.0, -0.08, 0.0)
	add_child(ground)

	# Road ribbon mesh with PBR weathered asphalt, painted lane dashes & tire ruts
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := ROAD_WIDTH * 0.5
	var v_accum := 0.0
	for i in range(SAMPLE_COUNT):
		var j := (i + 1) % SAMPLE_COUNT
		var p_a := sample_points[i] + Vector3(0, 0.03, 0)
		var p_b := sample_points[j] + Vector3(0, 0.03, 0)
		var seg_len := p_a.distance_to(p_b)
		var v0_uv := v_accum / 12.0
		var v1_uv := (v_accum + seg_len) / 12.0
		v_accum += seg_len

		var r_a := sample_rights[i] * half_w
		var r_b := sample_rights[j] * half_w

		var v0 := p_a - r_a
		var v1 := p_a + r_a
		var v2 := p_b + r_b
		var v3 := p_b - r_b

		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, v0_uv))
		st.add_vertex(v0)
		st.set_uv(Vector2(1.0, v0_uv))
		st.add_vertex(v1)
		st.set_uv(Vector2(1.0, v1_uv))
		st.add_vertex(v2)

		st.set_uv(Vector2(0.0, v0_uv))
		st.add_vertex(v0)
		st.set_uv(Vector2(1.0, v1_uv))
		st.add_vertex(v2)
		st.set_uv(Vector2(0.0, v1_uv))
		st.add_vertex(v3)

	st.generate_tangents()
	var road_inst := MeshInstance3D.new()
	road_inst.mesh = st.commit()
	road_inst.material_override = WastelandMaterials.get_road_material(road_col)
	add_child(road_inst)

	# Sloped gravel/berm embankment shoulders blending road cleanly into desert floor
	var sh_st := SurfaceTool.new()
	sh_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_w := half_w + 3.2
	for side: float in [-1.0, 1.0]:
		for i in range(SAMPLE_COUNT):
			var j := (i + 1) % SAMPLE_COUNT
			var p_a := sample_points[i]
			var p_b := sample_points[j]
			var r_a := sample_rights[i] * side
			var r_b := sample_rights[j] * side

			var in_a := p_a + r_a * (half_w - 0.15) + Vector3(0, 0.025, 0)
			var out_a := p_a + r_a * outer_w + Vector3(0, -0.09, 0)
			var in_b := p_b + r_b * (half_w - 0.15) + Vector3(0, 0.025, 0)
			var out_b := p_b + r_b * outer_w + Vector3(0, -0.09, 0)
			var nrm := (Vector3.UP + r_a * 0.12).normalized()

			sh_st.set_normal(nrm)
			if side > 0.0:
				sh_st.set_uv(Vector2(0, float(i) * 0.25))
				sh_st.add_vertex(in_a)
				sh_st.set_uv(Vector2(1, float(i) * 0.25))
				sh_st.add_vertex(out_a)
				sh_st.set_uv(Vector2(1, float(i + 1) * 0.25))
				sh_st.add_vertex(out_b)

				sh_st.set_uv(Vector2(0, float(i) * 0.25))
				sh_st.add_vertex(in_a)
				sh_st.set_uv(Vector2(1, float(i + 1) * 0.25))
				sh_st.add_vertex(out_b)
				sh_st.set_uv(Vector2(0, float(i + 1) * 0.25))
				sh_st.add_vertex(in_b)
			else:
				sh_st.set_uv(Vector2(0, float(i) * 0.25))
				sh_st.add_vertex(out_a)
				sh_st.set_uv(Vector2(1, float(i) * 0.25))
				sh_st.add_vertex(in_a)
				sh_st.set_uv(Vector2(1, float(i + 1) * 0.25))
				sh_st.add_vertex(in_b)

				sh_st.set_uv(Vector2(0, float(i) * 0.25))
				sh_st.add_vertex(out_a)
				sh_st.set_uv(Vector2(1, float(i + 1) * 0.25))
				sh_st.add_vertex(in_b)
				sh_st.set_uv(Vector2(0, float(i + 1) * 0.25))
				sh_st.add_vertex(out_b)

	var shoulder_inst := MeshInstance3D.new()
	shoulder_inst.mesh = sh_st.commit()
	shoulder_inst.material_override = WastelandMaterials.get_concrete_material(ground_col.lerp(road_col, 0.45))
	add_child(shoulder_inst)

	# Roadside rusted scrap-steel guardrail posts + corrugated rail segments + hazard caps
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.46, 0.24, 0.13), false)
	var corr_mat := WastelandMaterials.get_rusted_steel_material(Color(0.56, 0.30, 0.15), true)
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()
	var conc_mat := WastelandMaterials.get_concrete_material()

	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.28, 1.35, 0.28)
	var foot_mesh := BoxMesh.new()
	foot_mesh.size = Vector3(0.58, 0.28, 0.58)
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.36, 0.26, 0.36)

	var gate_idx := int(SAMPLE_COUNT * 0.54)
	for i in range(0, SAMPLE_COUNT, 6):
		# Leave opening on left side near chained shortcut gate
		var p := sample_points[i]
		var tang := sample_tangents[i]
		var right := sample_rights[i]
		var yaw := atan2(tang.x, tang.z)
		var next_i := (i + 6) % SAMPLE_COUNT
		var p_next := sample_points[next_i]
		var r_next := sample_rights[next_i]

		for side: float in [-1.0, 1.0]:
			if side < 0.0 and abs(i - gate_idx) <= 8:
				continue
			var pos_a := p + right * (half_w + 1.55) * side
			var pos_b := p_next + r_next * (half_w + 1.55) * side

			# Steel I-post + concrete footing + hazard reflector cap
			var post_node := Node3D.new()
			post_node.position = pos_a
			post_node.rotation.y = yaw
			add_child(post_node)

			var foot := MeshInstance3D.new()
			foot.mesh = foot_mesh
			foot.material_override = conc_mat
			foot.position.y = 0.10
			post_node.add_child(foot)

			var post := MeshInstance3D.new()
			post.mesh = post_mesh
			post.material_override = rust_mat
			post.position.y = 0.72
			post_node.add_child(post)

			var cap := MeshInstance3D.new()
			cap.mesh = cap_mesh
			cap.material_override = haz_mat
			cap.position.y = 1.38
			post_node.add_child(cap)

			# Corrugated steel guardrail beam connecting every other span
			if (i / 6) % 2 == 0 and not (side < 0.0 and abs(next_i - gate_idx) <= 8):
				var mid := (pos_a + pos_b) * 0.5
				var span_len := pos_a.distance_to(pos_b)
				if span_len > 1.0 and span_len < 30.0:
					var rail := MeshInstance3D.new()
					var rm := BoxMesh.new()
					rm.size = Vector3(0.16, 0.42, span_len)
					rail.mesh = rm
					rail.material_override = corr_mat
					add_child(rail)
					rail.look_at_from_position(mid + Vector3(0, 0.85, 0), pos_b + Vector3(0, 0.85, 0), Vector3.UP)


func _build_start_gantry() -> void:
	var p := sample_points[0]
	var tang := sample_tangents[0]
	var yaw := atan2(tang.x, tang.z)

	var gantry := Node3D.new()
	gantry.position = p
	gantry.rotation.y = yaw
	add_child(gantry)

	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.42, 0.22, 0.13), false)
	var corr_mat := WastelandMaterials.get_rusted_steel_material(Color(0.50, 0.27, 0.15), true)
	var gun_mat := WastelandMaterials.get_gunmetal_material()
	var conc_mat := WastelandMaterials.get_concrete_material()
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()

	var banner_mat := StandardMaterial3D.new()
	banner_mat.albedo_color = Color(0.95, 0.52, 0.10)
	banner_mat.emission_enabled = true
	banner_mat.emission = Color(0.95, 0.42, 0.06)
	banner_mat.emission_energy_multiplier = 1.65

	var half_span := ROAD_WIDTH * 0.5 + 1.8

	# Twin industrial steel lattice towers with concrete footings & cross-braces
	for side: float in [-1.0, 1.0]:
		var x_base := side * half_span
		var footing := _add_box(gantry, Vector3(2.4, 0.9, 2.4), Vector3(x_base, 0.45, 0.0), conc_mat)
		footing.rotation.y = 0.0

		# 4 corner steel columns per tower
		for dx in [-0.55, 0.55]:
			for dz in [-0.55, 0.55]:
				_add_box(gantry, Vector3(0.24, 9.2, 0.24), Vector3(x_base + dx, 4.9, dz), rust_mat)

		# Horizontal tie bars & diagonal X-bracing
		for h_idx in range(4):
			var y_lvl := 1.8 + h_idx * 2.1
			_add_box(gantry, Vector3(1.35, 0.18, 1.35), Vector3(x_base, y_lvl, 0.0), gun_mat)
			var brace := _add_box(gantry, Vector3(0.14, 2.25, 0.14), Vector3(x_base, y_lvl + 1.0, 0.55), rust_mat)
			brace.rotation_degrees.z = 28.0 if (h_idx % 2 == 0) else -28.0

		# Hazard stripe collar near tower base
		_add_box(gantry, Vector3(1.55, 0.85, 1.55), Vector3(x_base, 1.35, 0.0), haz_mat)

	# Overhead box-truss bridge span
	var total_w := half_span * 2.0 + 1.8
	_add_box(gantry, Vector3(total_w, 0.35, 1.85), Vector3(0, 7.6, 0), gun_mat)
	_add_box(gantry, Vector3(total_w, 0.35, 1.85), Vector3(0, 9.3, 0), gun_mat)
	_add_box(gantry, Vector3(total_w - 1.2, 1.35, 1.45), Vector3(0, 8.45, 0), corr_mat)

	# Diagonal truss ribs on front & back of bridge
	for k in range(-5, 6):
		var bx := float(k) * 1.9
		var rib := _add_box(gantry, Vector3(0.16, 1.85, 0.16), Vector3(bx, 8.45, 0.85), rust_mat)
		rib.rotation_degrees.z = 32.0 if (k % 2 == 0) else -32.0

	# Glowing wasteland start/finish fascia sign & hazard borders
	_add_box(gantry, Vector3(ROAD_WIDTH * 0.72, 0.88, 0.24), Vector3(0, 8.45, 0.96), banner_mat)
	_add_box(gantry, Vector3(ROAD_WIDTH * 0.72, 0.88, 0.24), Vector3(0, 8.45, -0.96), banner_mat)
	_add_box(gantry, Vector3(ROAD_WIDTH * 0.76, 0.24, 0.32), Vector3(0, 9.02, 0.96), haz_mat)
	_add_box(gantry, Vector3(ROAD_WIDTH * 0.76, 0.24, 0.32), Vector3(0, 7.88, 0.96), haz_mat)

	# 3 Hanging race starting-light pods with glowing amber/red lenses
	var lens_colors := [Color(1.0, 0.22, 0.08), Color(1.0, 0.58, 0.08), Color(1.0, 0.82, 0.12)]
	for i in range(3):
		var px := (i - 1) * 3.8
		_add_box(gantry, Vector3(0.95, 1.25, 0.65), Vector3(px, 6.85, 0.0), gun_mat)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = lens_colors[i]
		lmat.emission_enabled = true
		lmat.emission = lens_colors[i]
		lmat.emission_energy_multiplier = 2.8
		var lens := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.28
		cm.height = 0.14
		lens.mesh = cm
		lens.material_override = lmat
		lens.rotation_degrees.x = 90.0
		lens.position = Vector3(px, 6.85, 0.34)
		gantry.add_child(lens)

	# Weathered checkered start/finish strip flush with road
	var line := MeshInstance3D.new()
	var lm := PlaneMesh.new()
	lm.size = Vector2(ROAD_WIDTH - 0.6, 2.8)
	line.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_texture = WastelandMaterials.get_checkered_finish_texture(256)
	lmat.roughness = 0.86
	lmat.uv1_scale = Vector3(4.0, 1.0, 1.0)
	line.material_override = lmat
	line.position = Vector3(0, 0.055, 0)
	gantry.add_child(line)


func _build_ramps() -> void:
	# Place 2 welded steel wedge jump ramps for "Witness Me!" air stunts
	var ramp_indices := [int(SAMPLE_COUNT * 0.22), int(SAMPLE_COUNT * 0.68)]
	var deck_mat := WastelandMaterials.get_rusted_steel_material(Color(0.52, 0.28, 0.15), true)
	var steel_mat := WastelandMaterials.get_gunmetal_material()
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.62, 0.12)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.55, 0.08)
	beacon_mat.emission_energy_multiplier = 2.8

	var wedge_mesh := _create_wedge_mesh(7.6, 1.85, 8.6)

	for idx in ramp_indices:
		var p := sample_points[idx]
		var tang := sample_tangents[idx]
		var yaw := atan2(tang.x, tang.z)

		var ramp_root := Node3D.new()
		ramp_root.position = p + Vector3(0, 0.03, 0)
		ramp_root.rotation.y = yaw
		add_child(ramp_root)

		# Solid beveled steel wedge flush with road
		var wedge := MeshInstance3D.new()
		wedge.mesh = wedge_mesh
		wedge.material_override = deck_mat
		ramp_root.add_child(wedge)

		# Hazard chevron takeoff lip along top edge
		var lip := _add_box(ramp_root, Vector3(7.7, 0.22, 0.95), Vector3(0, 1.76, 3.85), haz_mat)
		lip.rotation_degrees.x = -12.0

		# Heavy I-beam side rails + amber beacon flares on corners
		for side: float in [-1.0, 1.0]:
			var sx := side * 3.85
			var rail := _add_box(ramp_root, Vector3(0.28, 0.42, 8.7), Vector3(sx, 0.95, 0.0), steel_mat)
			rail.rotation_degrees.x = -12.1
			_add_box(ramp_root, Vector3(0.32, 2.25, 0.32), Vector3(sx, 1.12, 4.15), steel_mat)

			var flare := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.24
			sm.height = 0.48
			flare.mesh = sm
			flare.material_override = beacon_mat
			flare.position = Vector3(sx, 2.35, 4.15)
			ramp_root.add_child(flare)

		ramp_zones.append({
			"pos": p,
			"dir": tang,
			"radius": 5.2,
			"boost_y": 11.5,
		})


func _create_wedge_mesh(width: float, height: float, length: float) -> ArrayMesh:
	var hw := width * 0.5
	var hl := length * 0.5
	# Entry at -Z (y=0), takeoff crest at +Z (y=height)
	var fl := Vector3(-hw, 0.0, -hl)
	var fr := Vector3(hw, 0.0, -hl)
	var bl := Vector3(-hw, 0.0, hl)
	var br := Vector3(hw, 0.0, hl)
	var tl := Vector3(-hw, height, hl)
	var tr := Vector3(hw, height, hl)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Sloped top deck
	_quad(st, fl, fr, tr, tl)
	# Back vertical wall
	_quad(st, bl, tl, tr, br)
	# Left triangle side
	_tri(st, fl, tl, bl)
	# Right triangle side
	_tri(st, fr, br, tr)

	st.generate_normals()
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(0, 0))
	st.add_vertex(a)
	st.set_uv(Vector2(1, 0))
	st.add_vertex(b)
	st.set_uv(Vector2(0.5, 1))
	st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0, 0))
	st.add_vertex(a)
	st.set_uv(Vector2(1, 0))
	st.add_vertex(b)
	st.set_uv(Vector2(1, 1))
	st.add_vertex(c)

	st.set_uv(Vector2(0, 0))
	st.add_vertex(a)
	st.set_uv(Vector2(1, 1))
	st.add_vertex(c)
	st.set_uv(Vector2(0, 1))
	st.add_vertex(d)


func _build_scenery(rng: RandomNumberGenerator) -> void:
	var track_id: String = track_data.get("id", "rust_canyon")
	var ground_col: Color = track_data.get("ground_color", Color(0.62, 0.36, 0.2))
	var mesa_mat := WastelandMaterials.get_mesa_rock_material(ground_col.darkened(0.18))
	var girder_mat := WastelandMaterials.get_rusted_steel_material(Color(0.38, 0.20, 0.13), false)
	var corr_mat := WastelandMaterials.get_rusted_steel_material(Color(0.52, 0.28, 0.16), true)
	var gun_mat := WastelandMaterials.get_gunmetal_material()
	var conc_mat := WastelandMaterials.get_concrete_material()
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()

	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.45, 0.08)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.35, 0.06)
	beacon_mat.emission_energy_multiplier = 2.6

	# Industrial rusted overhead arches along track
	for frac in [0.15, 0.42, 0.62, 0.85]:
		var idx := int(SAMPLE_COUNT * frac)
		var p := sample_points[idx]
		var tang := sample_tangents[idx]
		var yaw := atan2(tang.x, tang.z)
		var arch := Node3D.new()
		arch.position = p
		arch.rotation.y = yaw
		add_child(arch)

		var leg_x := ROAD_WIDTH * 0.5 + 2.1
		for side: float in [-1.0, 1.0]:
			_add_box(arch, Vector3(2.0, 0.75, 2.0), Vector3(side * leg_x, 0.35, 0.0), conc_mat)
			var leg_a := _add_box(arch, Vector3(0.42, 7.6, 0.42), Vector3(side * leg_x, 3.85, -0.45), girder_mat)
			leg_a.rotation.z = side * 0.12
			var leg_b := _add_box(arch, Vector3(0.42, 7.6, 0.42), Vector3(side * leg_x, 3.85, 0.45), girder_mat)
			leg_b.rotation.z = side * 0.12
			# Corner gusset brace
			var gusset := _add_box(arch, Vector3(0.28, 2.6, 0.28), Vector3(side * (leg_x - 1.35), 6.45, 0.0), gun_mat)
			gusset.rotation_degrees.z = side * 44.0

		# Overhead truss beam + refinery pipe conduit + weathered corrugated signboard
		_add_box(arch, Vector3(ROAD_WIDTH + 3.6, 0.65, 1.15), Vector3(0, 7.35, 0), girder_mat)
		var pipe := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.28
		pm.bottom_radius = 0.28
		pm.height = ROAD_WIDTH + 4.0
		pipe.mesh = pm
		pipe.material_override = gun_mat
		pipe.rotation_degrees.z = 90.0
		pipe.position = Vector3(0, 8.05, 0)
		arch.add_child(pipe)

		_add_box(arch, Vector3(6.8, 1.15, 0.22), Vector3(0, 7.35, 0.68), corr_mat)
		_add_box(arch, Vector3(7.0, 0.24, 0.28), Vector3(0, 6.72, 0.68), haz_mat)

		# Warning beacon on crown
		var lamp := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.26
		lm.height = 0.52
		lamp.mesh = lm
		lamp.material_override = beacon_mat
		lamp.position = Vector3(0, 8.5, 0)
		arch.add_child(lamp)

	# Sculpted multi-tiered stratified wasteland mesas & jagged rock spires
	for _i in range(44):
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(30.0, 235.0)
		var candidate := Vector3(80.0 + cos(angle) * dist, 0.0, sin(angle) * dist)
		if _min_dist_to_track(candidate) < ROAD_WIDTH * 0.95 + 7.0:
			continue
		var top_r := rng.randf_range(4.0, 14.0)
		var bot_r := top_r * rng.randf_range(1.45, 2.05)
		var h := rng.randf_range(10.0, 38.0)
		var mesa := MeshInstance3D.new()
		mesa.mesh = _create_sculpted_mesa_mesh(top_r, bot_r, h, rng)
		mesa.material_override = mesa_mat
		mesa.position = candidate + Vector3(0, -0.35, 0)
		mesa.rotation.y = rng.randf() * TAU
		add_child(mesa)

	# Wasteland roadside props: rusted oil drum clusters, scrap barricades, boulders, silos/smokestacks
	var drum_mesh := CylinderMesh.new()
	drum_mesh.top_radius = 0.44
	drum_mesh.bottom_radius = 0.44
	drum_mesh.height = 1.15
	drum_mesh.radial_segments = 12

	var boulder_mesh := SphereMesh.new()
	boulder_mesh.radius = 1.2
	boulder_mesh.height = 1.5
	boulder_mesh.radial_segments = 8
	boulder_mesh.rings = 5

	for _p in range(38):
		var idx := rng.randi_range(0, SAMPLE_COUNT - 1)
		var side := 1.0 if rng.randf() > 0.5 else -1.0
		var lat_dist := ROAD_WIDTH * 0.5 + rng.randf_range(4.2, 16.5)
		var pos := sample_points[idx] + sample_rights[idx] * lat_dist * side
		if _min_dist_to_track(pos) < ROAD_WIDTH * 0.5 + 3.0:
			continue
		var prop_type := rng.randi_range(0, 3)
		if prop_type == 0:
			# Cluster of 3 rusted oil drums
			for d in range(3):
				var drum := MeshInstance3D.new()
				drum.mesh = drum_mesh
				drum.material_override = corr_mat if d % 2 == 0 else haz_mat
				drum.position = pos + Vector3(cos(d * 2.1) * 0.65, 0.54, sin(d * 2.1) * 0.65)
				drum.rotation.y = rng.randf() * TAU
				add_child(drum)
		elif prop_type == 1:
			# Corrugated scrap barricade wall
			var wall := _add_box(self, Vector3(3.8, 1.9, 0.25), pos + Vector3(0, 0.92, 0), corr_mat)
			wall.rotation = Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.08, 0.08))
		elif prop_type == 2:
			# Craggy boulder cluster
			for b in range(2):
				var rock := MeshInstance3D.new()
				rock.mesh = boulder_mesh
				rock.material_override = mesa_mat
				var sc := rng.randf_range(0.65, 1.65)
				rock.scale = Vector3(sc * 1.2, sc * 0.72, sc)
				rock.position = pos + Vector3(b * 1.4, sc * 0.35, b * 0.8)
				rock.rotation.y = rng.randf() * TAU
				add_child(rock)
		else:
			# Industrial fuel silo / refinery stack (glowing forge vent in Smelter Foundry)
			var silo := Node3D.new()
			silo.position = pos
			add_child(silo)
			var body := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			var s_h := rng.randf_range(6.5, 14.0) if track_id == "smelter_foundry" else rng.randf_range(4.2, 7.5)
			sm.top_radius = 1.35 if track_id == "smelter_foundry" else 2.2
			sm.bottom_radius = sm.top_radius * 1.12
			sm.height = s_h
			sm.radial_segments = 14
			body.mesh = sm
			body.material_override = gun_mat if track_id == "smelter_foundry" else girder_mat
			body.position.y = s_h * 0.5
			silo.add_child(body)

			if track_id == "smelter_foundry":
				var glow := MeshInstance3D.new()
				var gm := CylinderMesh.new()
				gm.top_radius = 1.15
				gm.bottom_radius = 1.15
				gm.height = 0.35
				glow.mesh = gm
				glow.material_override = beacon_mat
				glow.position.y = s_h + 0.1
				silo.add_child(glow)


func _create_sculpted_mesa_mesh(top_r: float, bot_r: float, height: float, rng: RandomNumberGenerator) -> ArrayMesh:
	# Multi-tier displaced rock mesa with talus skirt, sheer stratified cliff, and flat cap
	var segs := 14
	var tiers := [
		{"y": 0.0, "r": bot_r * 1.18, "j": 0.24},
		{"y": height * 0.26, "r": bot_r * 0.88, "j": 0.20},
		{"y": height * 0.58, "r": lerpf(bot_r, top_r, 0.58), "j": 0.17},
		{"y": height * 0.86, "r": top_r * 1.08, "j": 0.14},
		{"y": height, "r": top_r, "j": 0.10},
	]
	var angular_jitter: Array[float] = []
	for s in range(segs):
		angular_jitter.append(rng.randf_range(-1.0, 1.0))

	var rings: Array = []
	for t_idx in range(tiers.size()):
		var td: Dictionary = tiers[t_idx]
		var ring: PackedVector3Array = PackedVector3Array()
		for s in range(segs):
			var a := float(s) / float(segs) * TAU
			var jitter := 1.0 + angular_jitter[s] * float(td["j"]) + rng.randf_range(-0.06, 0.06)
			var rad: float = float(td["r"]) * jitter
			ring.append(Vector3(cos(a) * rad, float(td["y"]), sin(a) * rad))
		rings.append(ring)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for t_idx in range(rings.size() - 1):
		var r_lo: PackedVector3Array = rings[t_idx]
		var r_hi: PackedVector3Array = rings[t_idx + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			var a := r_lo[s]
			var b := r_lo[sn]
			var c := r_hi[sn]
			var d := r_hi[s]
			_quad(st, a, b, c, d)

	# Flat plateau cap
	var top_ring: PackedVector3Array = rings[rings.size() - 1]
	var center_top := Vector3(0.0, height + 0.35, 0.0)
	for s in range(segs):
		var sn := (s + 1) % segs
		_tri(st, top_ring[s], top_ring[sn], center_top)

	st.generate_normals()
	return st.commit()


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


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
