class_name TrackBuilder
extends Node3D

# Builds a full 3D wasteland racing circuit with 3D elevation, auto-banked turns,
# elevated highway viaduct piers, PBR road & embankment mesh, corrugated steel
# refinery tunnels, Wasteland Nitro Grate boost pads, split-lane roadblocks,
# corner chevron signboards, wedge stunt ramps, and biome-specific wasteland props.

const ROAD_WIDTH := 18.0
const SAMPLE_COUNT := 360
const GROUND_Y := -0.10
const VIADUCT_MIN_EDGE_Y := 0.55

var track_data: Dictionary = {}
var sample_points: PackedVector3Array = PackedVector3Array()
var sample_tangents: PackedVector3Array = PackedVector3Array()
var sample_rights: PackedVector3Array = PackedVector3Array()
var sample_ups: PackedVector3Array = PackedVector3Array()
var sample_banks: PackedFloat32Array = PackedFloat32Array()
var total_length: float = 1.0
var track_center: Vector3 = Vector3.ZERO
var track_radius: float = 260.0
var _road_spatial_grid: Dictionary = {}
var _road_grid_cell: float = 24.0
var _track_bounds_min: Vector2 = Vector2.ZERO
var _track_bounds_max: Vector2 = Vector2.ZERO

# Interactive wasteland elements exposed to RaceManager & WarKart
var turrets: Array[Node3D] = []
var dust_fronts: Array[Node3D] = []
var fragile_bridges: Array[Node3D] = []
var chained_gates: Array[Node3D] = []
var ramp_zones: Array[Dictionary] = [] # {pos, dir, radius, boost_y}
var boost_pads: Array[Dictionary] = [] # {pos, dir, radius, duration}
var road_obstacles: Array[Dictionary] = [] # {pos, radius}
var geyser_spawn_data: Array[Dictionary] = [] # {pos, yaw, right, side, phase}
var shortcut_caches_positions: Array[Vector3] = []
var trailblazer_caches_positions: Array[Vector3] = []
var gate_sample_indices: Array[int] = []
var bridge_sample_indices: Array[int] = []


func build_track(p_track_data: Dictionary) -> void:
	track_data = p_track_data
	var rng := RandomNumberGenerator.new()
	rng.seed = track_data.get("seed", 101)

	ramp_zones.clear()
	boost_pads.clear()
	road_obstacles.clear()
	geyser_spawn_data.clear()
	shortcut_caches_positions.clear()
	trailblazer_caches_positions.clear()
	gate_sample_indices = [int(SAMPLE_COUNT * 0.36), int(SAMPLE_COUNT * 0.72)]
	bridge_sample_indices = [int(SAMPLE_COUNT * 0.25), int(SAMPLE_COUNT * 0.62)]

	_setup_environment()
	var control_pts := _get_control_points(track_data.get("id", "rust_canyon"))
	_sample_closed_spline(control_pts)
	_build_ground_and_road()
	_build_start_gantry()
	_build_ramps()
	_build_boost_pads()
	_build_tunnels()
	_build_road_obstacles()
	_build_corner_chevrons()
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

	# Atmospheric desert haze tuned for longer 2x sightlines
	env.fog_enabled = true
	env.fog_light_color = track_data.get("fog_color", Color(0.84, 0.56, 0.32))
	env.fog_sun_scatter = 0.45
	env.fog_density = 0.0017 if track_id != "smelter_foundry" else 0.0023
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
	sun.directional_shadow_max_distance = 320.0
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
			# ~1950m blistering high-speed salt circuit with soaring elevated highway viaduct,
			# undulating desert dune rollers, wide drifting salt bowl, and west flyover
			return PackedVector3Array([
				Vector3(0, 0.0, 0),
				Vector3(0, 0.0, -120),
				Vector3(60, 4.5, -230),
				Vector3(175, 11.5, -285),
				Vector3(300, 13.5, -255),
				Vector3(385, 9.5, -160),
				Vector3(370, 2.0, -45),
				Vector3(265, 0.0, 10),
				Vector3(245, 3.8, 105),
				Vector3(325, 0.4, 190),
				Vector3(280, 6.2, 290),
				Vector3(165, 2.0, 325),
				Vector3(65, 0.0, 270),
				Vector3(-35, 0.0, 295),
				Vector3(-125, 5.8, 225),
				Vector3(-115, 2.8, 120),
				Vector3(-18, 0.0, 82),
			])
		"smelter_foundry":
			# ~1880m industrial wasteland gauntlet: slag rampart climb, furnace deck,
			# steep refinery plunge, covered smelter shed S-chicane, and elevated pipework loop
			return PackedVector3Array([
				Vector3(0, 0.0, 0),
				Vector3(0, 0.0, -108),
				Vector3(70, 3.2, -198),
				Vector3(175, 9.8, -228),
				Vector3(280, 11.2, -170),
				Vector3(340, 5.5, -75),
				Vector3(265, 0.5, -5),
				Vector3(195, 0.0, 68),
				Vector3(285, 2.6, 148),
				Vector3(315, 7.8, 242),
				Vector3(220, 10.2, 305),
				Vector3(120, 4.5, 275),
				Vector3(45, 0.4, 200),
				Vector3(-45, 1.8, 250),
				Vector3(-120, 6.2, 175),
				Vector3(-90, 2.0, 92),
				Vector3(-16, 0.0, 76),
			])
		_:
			# rust_canyon (default): ~1820m desert canyon rollercoaster with high mesa ridge,
			# banked canyon hairpins, technical S-gorge, elevated switchback, and fast tunnel sprint
			return PackedVector3Array([
				Vector3(0, 0.0, 0),
				Vector3(0, 0.0, -112),
				Vector3(48, 2.8, -215),
				Vector3(145, 8.0, -262),
				Vector3(250, 11.8, -235),
				Vector3(332, 8.2, -152),
				Vector3(345, 2.0, -52),
				Vector3(252, 0.0, -14),
				Vector3(212, 0.0, 76),
				Vector3(305, 4.8, 148),
				Vector3(318, 9.8, 242),
				Vector3(228, 6.0, 305),
				Vector3(122, 1.5, 282),
				Vector3(58, 0.0, 208),
				Vector3(-35, 3.8, 248),
				Vector3(-114, 6.4, 182),
				Vector3(-90, 2.0, 102),
				Vector3(-12, 0.0, 82),
			])


func _sample_closed_spline(pts: PackedVector3Array) -> void:
	sample_points.clear()
	sample_tangents.clear()
	sample_rights.clear()
	sample_ups.clear()
	sample_banks.clear()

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
		# Keep road surface cleanly above desert floor plane
		pos.y = maxf(0.0, pos.y)
		sample_points.append(pos)

	# Compute length, bounding center/radius, and raw tangents
	total_length = 0.0
	var min_v := sample_points[0]
	var max_v := sample_points[0]
	for i in range(SAMPLE_COUNT):
		var prev := sample_points[(i - 1 + SAMPLE_COUNT) % SAMPLE_COUNT]
		var curr := sample_points[i]
		var nxt := sample_points[(i + 1) % SAMPLE_COUNT]
		total_length += curr.distance_to(nxt)
		min_v = min_v.min(curr)
		max_v = max_v.max(curr)
		var tang := (nxt - prev).normalized()
		if tang.length_squared() < 0.001:
			tang = Vector3.FORWARD
		sample_tangents.append(tang)

	track_center = Vector3((min_v.x + max_v.x) * 0.5, 0.0, (min_v.z + max_v.z) * 0.5)
	track_radius = maxf(max_v.x - min_v.x, max_v.z - min_v.z) * 0.55
	_track_bounds_min = Vector2(min_v.x, min_v.z)
	_track_bounds_max = Vector2(max_v.x, max_v.z)

	# Compute horizontal curvature for natural super-elevation (banked turns!)
	var raw_curv: PackedFloat32Array = PackedFloat32Array()
	raw_curv.resize(SAMPLE_COUNT)
	for i in range(SAMPLE_COUNT):
		var t_prev := sample_tangents[(i - 4 + SAMPLE_COUNT) % SAMPLE_COUNT]
		var t_next := sample_tangents[(i + 4) % SAMPLE_COUNT]
		var f_prev := Vector3(t_prev.x, 0.0, t_prev.z).normalized()
		var f_next := Vector3(t_next.x, 0.0, t_next.z).normalized()
		raw_curv[i] = f_prev.cross(f_next).y

	# Smooth curvature over a +/-5 sample window & build banked right/up basis vectors
	for i in range(SAMPLE_COUNT):
		var acc := 0.0
		for k in range(-5, 6):
			acc += raw_curv[(i + k + SAMPLE_COUNT) % SAMPLE_COUNT]
		var smooth_curv := acc / 11.0

		# Keep start/finish straight & grid level
		var dist_start := mini(i, SAMPLE_COUNT - i)
		var start_fade := clampf(float(dist_start - 6) / 10.0, 0.0, 1.0)
		var bank_angle := clampf(-smooth_curv * 0.52, -0.23, 0.23) * start_fade
		sample_banks.append(bank_angle)

		var tang := sample_tangents[i]
		var flat_right := tang.cross(Vector3.UP).normalized()
		if flat_right.length_squared() < 0.001:
			flat_right = Vector3.RIGHT
		var banked_right := flat_right.rotated(tang, bank_angle).normalized()
		var banked_up := banked_right.cross(tang).normalized()
		sample_rights.append(banked_right)
		sample_ups.append(banked_up)


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1) +
		(-p0 + p2) * t +
		(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
		(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _get_sample_low_edge_y(i: int) -> float:
	var p := sample_points[i]
	var r := sample_rights[i] * (ROAD_WIDTH * 0.5)
	return minf((p - r).y, (p + r).y)


func _is_elevated_sample(i: int) -> bool:
	return _get_sample_low_edge_y(i) > VIADUCT_MIN_EDGE_Y


func _build_road_spatial_grid() -> void:
	_road_spatial_grid.clear()
	for i in range(SAMPLE_COUNT):
		var p := sample_points[i]
		var cx := int(floorf(p.x / _road_grid_cell))
		var cz := int(floorf(p.z / _road_grid_cell))
		for ox in range(-1, 2):
			for oz in range(-1, 2):
				var key := Vector2i(cx + ox, cz + oz)
				if not _road_spatial_grid.has(key):
					_road_spatial_grid[key] = PackedInt32Array()
				var arr: PackedInt32Array = _road_spatial_grid[key]
				arr.append(i)
				_road_spatial_grid[key] = arr


func _sample_terrain_cutout(wx: float, wz: float) -> Dictionary:
	var key := Vector2i(int(floorf(wx / _road_grid_cell)), int(floorf(wz / _road_grid_cell)))
	if not _road_spatial_grid.has(key):
		return {"height": GROUND_Y, "under_low_road": false}

	var candidates: PackedInt32Array = _road_spatial_grid[key]
	var half_w := ROAD_WIDTH * 0.5
	var cut_inner := half_w + 4.5
	var cut_outer := half_w + 17.5
	var best_y := GROUND_Y
	var under_low_road := false
	var w_xz := Vector2(wx, wz)

	for idx in candidates:
		var j := (idx + 1) % SAMPLE_COUNT
		var p_a := sample_points[idx]
		var p_b := sample_points[j]
		var a_xz := Vector2(p_a.x, p_a.z)
		var ab := Vector2(p_b.x - p_a.x, p_b.z - p_a.z)
		var ab_len2 := ab.length_squared()
		var t := clampf((w_xz - a_xz).dot(ab) / ab_len2, 0.0, 1.0) if ab_len2 > 0.0001 else 0.0
		var closest_xz := a_xz + ab * t
		var dist := w_xz.distance_to(closest_xz)
		if dist > cut_outer:
			continue

		var center := p_a.lerp(p_b, t)
		var right := sample_rights[idx].lerp(sample_rights[j], t).normalized()
		var low_edge_y := center.y - absf(right.y) * half_w
		# Elevated viaduct spans fly above the untouched desert floor
		if low_edge_y > VIADUCT_MIN_EDGE_Y:
			continue

		var horiz_r := Vector2(right.x, right.z)
		var hr_len := horiz_r.length()
		var lat := ((w_xz - Vector2(center.x, center.z)).dot(horiz_r / hr_len)) if hr_len > 0.001 else 0.0
		var clamped_lat := clampf(lat, -half_w, half_w)
		var road_y := center.y + right.y * clamped_lat

		if dist < half_w - 0.35 and absf(lat) < half_w - 0.35 and road_y < GROUND_Y + 0.55:
			under_low_road = true

		# Carve terrain cleanly below any ground-level or banked-down road surface
		var ref_y := minf(road_y, low_edge_y) if dist <= cut_inner else road_y
		if ref_y < GROUND_Y + 0.65:
			var cut_y := minf(GROUND_Y, ref_y - 0.65)
			var seg_y := cut_y
			if dist > cut_inner:
				var u := (dist - cut_inner) / (cut_outer - cut_inner)
				var s := u * u * (3.0 - 2.0 * u)
				seg_y = lerpf(cut_y, GROUND_Y, s)
			best_y = minf(best_y, seg_y)

	return {"height": best_y, "under_low_road": under_low_road}


func get_terrain_height(wx: float, wz: float) -> float:
	return float(_sample_terrain_cutout(wx, wz)["height"])


func _build_sculpted_terrain_mesh() -> ArrayMesh:
	var margin := 55.0
	var min_x := _track_bounds_min.x - margin
	var max_x := _track_bounds_max.x + margin
	var min_z := _track_bounds_min.y - margin
	var max_z := _track_bounds_max.y + margin

	var cell_size := 4.5
	var nx := maxi(16, int(ceilf((max_x - min_x) / cell_size)))
	var nz := maxi(16, int(ceilf((max_z - min_z) / cell_size)))
	var step_x := (max_x - min_x) / float(nx)
	var step_z := (max_z - min_z) / float(nz)
	var cols := nx + 1
	var rows := nz + 1
	var v_count := cols * rows

	var heights := PackedFloat32Array()
	heights.resize(v_count)
	var under_road := PackedByteArray()
	under_road.resize(v_count)

	for gz in range(rows):
		var wz := min_z + float(gz) * step_z
		var row_off := gz * cols
		for gx in range(cols):
			var wx := min_x + float(gx) * step_x
			var sample := _sample_terrain_cutout(wx, wz)
			heights[row_off + gx] = float(sample["height"])
			under_road[row_off + gx] = 1 if bool(sample["under_low_road"]) else 0

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(v_count)
	norms.resize(v_count)
	uvs.resize(v_count)

	for gz in range(rows):
		var wz := min_z + float(gz) * step_z
		var gz_m := maxi(0, gz - 1)
		var gz_p := mini(rows - 1, gz + 1)
		var row_off := gz * cols
		for gx in range(cols):
			var wx := min_x + float(gx) * step_x
			var gx_m := maxi(0, gx - 1)
			var gx_p := mini(cols - 1, gx + 1)
			var idx := row_off + gx
			verts[idx] = Vector3(wx, heights[idx], wz)
			var dhdx := (heights[row_off + gx_p] - heights[row_off + gx_m]) / (float(gx_p - gx_m) * step_x)
			var dhdz := (heights[gz_p * cols + gx] - heights[gz_m * cols + gx]) / (float(gz_p - gz_m) * step_z)
			norms[idx] = Vector3(-dhdx, 1.0, -dhdz).normalized()
			uvs[idx] = Vector2((wx - track_center.x) / 2400.0 + 0.5, (wz - track_center.z) / 2400.0 + 0.5)

	var indices := PackedInt32Array()
	for gz in range(nz):
		var r0 := gz * cols
		var r1 := (gz + 1) * cols
		for gx in range(nx):
			var i00 := r0 + gx
			var i10 := i00 + 1
			var i01 := r1 + gx
			var i11 := i01 + 1
			# Cut out terrain quads strictly inside the low/banked-down road footprint
			if under_road[i00] == 1 and under_road[i10] == 1 and under_road[i01] == 1 and under_road[i11] == 1:
				continue
			# Clockwise winding when viewed from +Y (Godot front face)
			indices.append(i00); indices.append(i10); indices.append(i11)
			indices.append(i00); indices.append(i11); indices.append(i01)

	# Add 4 seamless outer desert skirt quads extending out to +/-1200m around track_center
	var ext_min_x := track_center.x - 1200.0
	var ext_max_x := track_center.x + 1200.0
	var ext_min_z := track_center.z - 1200.0
	var ext_max_z := track_center.z + 1200.0
	var skirt_rects := [
		Rect2(ext_min_x, ext_min_z, ext_max_x - ext_min_x, min_z - ext_min_z), # North
		Rect2(ext_min_x, max_z, ext_max_x - ext_min_x, ext_max_z - max_z),     # South
		Rect2(ext_min_x, min_z, min_x - ext_min_x, max_z - min_z),             # West
		Rect2(max_x, min_z, ext_max_x - max_x, max_z - min_z),                 # East
	]
	for rect: Rect2 in skirt_rects:
		if rect.size.x <= 0.01 or rect.size.y <= 0.01:
			continue
		var base_v := verts.size()
		var p0 := Vector3(rect.position.x, GROUND_Y, rect.position.y)
		var p1 := Vector3(rect.position.x + rect.size.x, GROUND_Y, rect.position.y)
		var p2 := Vector3(rect.position.x + rect.size.x, GROUND_Y, rect.position.y + rect.size.y)
		var p3 := Vector3(rect.position.x, GROUND_Y, rect.position.y + rect.size.y)
		for pt: Vector3 in [p0, p1, p2, p3]:
			verts.append(pt)
			norms.append(Vector3.UP)
			uvs.append(Vector2((pt.x - track_center.x) / 2400.0 + 0.5, (pt.z - track_center.z) / 2400.0 + 0.5))
		indices.append(base_v + 0); indices.append(base_v + 1); indices.append(base_v + 2)
		indices.append(base_v + 0); indices.append(base_v + 2); indices.append(base_v + 3)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_ground_and_road() -> void:
	var track_id: String = track_data.get("id", "rust_canyon")
	var ground_col: Color = track_data.get("ground_color", Color(0.66, 0.41, 0.22))
	var road_col: Color = track_data.get("road_color", Color(0.26, 0.22, 0.20))

	_build_road_spatial_grid()

	# Sculpted PBR wasteland terrain that cuts out / carves cleanly beneath low & banked road sections
	# while staying flat at desert floor beneath elevated viaduct spans
	var ground := MeshInstance3D.new()
	ground.name = "TerrainMesh"
	ground.mesh = _build_sculpted_terrain_mesh()
	var terrain_mat := WastelandMaterials.get_terrain_material(ground_col, track_id).duplicate() as StandardMaterial3D
	terrain_mat.uv1_scale = Vector3(135.0, 135.0, 1.0)
	ground.material_override = terrain_mat
	add_child(ground)

	# Road ribbon mesh with PBR weathered asphalt, painted lane dashes, tire ruts & 3D banking
	# Note: Godot uses clockwise front-face winding when viewed from above (+sample_ups)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := ROAD_WIDTH * 0.5
	var v_accum := 0.0
	for i in range(SAMPLE_COUNT):
		var j := (i + 1) % SAMPLE_COUNT
		var p_a := sample_points[i] + sample_ups[i] * 0.03
		var p_b := sample_points[j] + sample_ups[j] * 0.03
		var seg_len := p_a.distance_to(p_b)
		var v0_uv := v_accum / 12.0
		var v1_uv := (v_accum + seg_len) / 12.0
		v_accum += seg_len

		var r_a := sample_rights[i] * half_w
		var r_b := sample_rights[j] * half_w
		var n_a := sample_ups[i]
		var n_b := sample_ups[j]

		var v0 := p_a - r_a
		var v1 := p_a + r_a
		var v2 := p_b + r_b
		var v3 := p_b - r_b

		# Clockwise from above (+up): (v0 -> v3 -> v2) and (v0 -> v2 -> v1)
		st.set_normal(n_a); st.set_uv(Vector2(0.0, v0_uv)); st.add_vertex(v0)
		st.set_normal(n_b); st.set_uv(Vector2(0.0, v1_uv)); st.add_vertex(v3)
		st.set_normal(n_b); st.set_uv(Vector2(1.0, v1_uv)); st.add_vertex(v2)

		st.set_normal(n_a); st.set_uv(Vector2(0.0, v0_uv)); st.add_vertex(v0)
		st.set_normal(n_b); st.set_uv(Vector2(1.0, v1_uv)); st.add_vertex(v2)
		st.set_normal(n_a); st.set_uv(Vector2(1.0, v0_uv)); st.add_vertex(v1)

	st.generate_tangents()
	var road_inst := MeshInstance3D.new()
	road_inst.name = "RoadMesh"
	road_inst.mesh = st.commit()
	road_inst.material_override = WastelandMaterials.get_road_material(road_col)
	add_child(road_inst)

	# Sloped gravel/rock embankment shoulders (blend seamlessly into carved terrain)
	# + solid 3D concrete viaduct box-girder deck (curbs, side walls & underside belly) on elevated spans
	var sh_st := SurfaceTool.new()
	sh_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck_st := SurfaceTool.new()
	deck_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_w := half_w + 4.2
	var curb_w := half_w + 1.65
	var deck_h := 1.05

	for i in range(SAMPLE_COUNT):
		var j := (i + 1) % SAMPLE_COUNT
		var p_a := sample_points[i]
		var p_b := sample_points[j]
		var elev_a := _is_elevated_sample(i)
		var elev_b := _is_elevated_sample(j)
		var v0 := float(i) * 0.25
		var v1 := float(i + 1) * 0.25

		if elev_a or elev_b:
			# Solid concrete viaduct deck: top curbs, outer girder walls & underside belly
			var tl_a := p_a - sample_rights[i] * curb_w + sample_ups[i] * 0.02
			var tl_b := p_b - sample_rights[j] * curb_w + sample_ups[j] * 0.02
			var tli_a := p_a - sample_rights[i] * (half_w - 0.12) + sample_ups[i] * 0.02
			var tli_b := p_b - sample_rights[j] * (half_w - 0.12) + sample_ups[j] * 0.02
			var tri_a := p_a + sample_rights[i] * (half_w - 0.12) + sample_ups[i] * 0.02
			var tri_b := p_b + sample_rights[j] * (half_w - 0.12) + sample_ups[j] * 0.02
			var tr_a := p_a + sample_rights[i] * curb_w + sample_ups[i] * 0.02
			var tr_b := p_b + sample_rights[j] * curb_w + sample_ups[j] * 0.02
			var bl_a := p_a - sample_rights[i] * (curb_w - 0.45) - sample_ups[i] * deck_h
			var bl_b := p_b - sample_rights[j] * (curb_w - 0.45) - sample_ups[j] * deck_h
			var br_a := p_a + sample_rights[i] * (curb_w - 0.45) - sample_ups[i] * deck_h
			var br_b := p_b + sample_rights[j] * (curb_w - 0.45) - sample_ups[j] * deck_h

			# Left & right top curbs (CW from +up)
			_uv_quad(deck_st, tl_a, tl_b, tli_b, tli_a, v0, v1)
			_uv_quad(deck_st, tri_a, tri_b, tr_b, tr_a, v0, v1)
			# Left & right outer girder walls (CW from outside)
			_uv_quad(deck_st, bl_a, bl_b, tl_b, tl_a, v0, v1)
			_uv_quad(deck_st, tr_a, tr_b, br_b, br_a, v0, v1)
			# Solid underside belly (CW from below)
			_uv_quad(deck_st, br_a, br_b, bl_b, bl_a, v0, v1)
		else:
			# Ground-level / terrain-cutout sloped gravel embankment shoulders
			for side: float in [-1.0, 1.0]:
				var r_a := sample_rights[i] * side
				var r_b := sample_rights[j] * side
				var in_a := p_a + r_a * (half_w - 0.14) + sample_ups[i] * 0.015
				var in_b := p_b + r_b * (half_w - 0.14) + sample_ups[j] * 0.015
				var out_a := p_a + r_a * outer_w
				out_a.y = get_terrain_height(out_a.x, out_a.z) - 0.14
				var out_b := p_b + r_b * outer_w
				out_b.y = get_terrain_height(out_b.x, out_b.z) - 0.14
				if side > 0.0:
					_uv_quad(sh_st, in_a, in_b, out_b, out_a, v0, v1)
				else:
					_uv_quad(sh_st, out_a, out_b, in_b, in_a, v0, v1)

	sh_st.generate_normals()
	var shoulder_inst := MeshInstance3D.new()
	shoulder_inst.name = "ShoulderMesh"
	shoulder_inst.mesh = sh_st.commit()
	shoulder_inst.material_override = WastelandMaterials.get_concrete_material(ground_col.lerp(road_col, 0.45))
	add_child(shoulder_inst)

	var conc_mat := WastelandMaterials.get_concrete_material()
	deck_st.generate_normals()
	var deck_inst := MeshInstance3D.new()
	deck_inst.name = "ViaductDeckMesh"
	deck_inst.mesh = deck_st.commit()
	deck_inst.material_override = conc_mat
	add_child(deck_inst)

	# Heavy concrete & rusted-steel viaduct support piers beneath elevated highway spans!
	# Cross-beam caps match road banking so supports sit cleanly underneath the deck (never poking through).
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.46, 0.24, 0.13), false)
	var corr_mat := WastelandMaterials.get_rusted_steel_material(Color(0.56, 0.30, 0.15), true)
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()

	for i in range(0, SAMPLE_COUNT, 4):
		if not _is_elevated_sample(i):
			continue
		var p := sample_points[i]
		var tang := sample_tangents[i]
		var right := sample_rights[i]
		var up := sample_ups[i]
		var yaw := atan2(tang.x, tang.z)

		# Bank-matched concrete cross-beam cap flush beneath the viaduct underside
		var cap_node := Node3D.new()
		cap_node.basis = Basis(-right, up, tang).orthonormalized()
		cap_node.position = p - up * (deck_h + 0.36)
		add_child(cap_node)
		_add_box(cap_node, Vector3(ROAD_WIDTH + 2.4, 0.78, 1.65), Vector3.ZERO, conc_mat)

		# Twin vertical concrete columns reaching from terrain floor up to each side of the tilted cap
		var col_tops: Array[Vector3] = []
		var min_col_h := 999.0
		for sx: float in [-1.0, 1.0]:
			var col_top := (p - up * (deck_h + 0.45)) + right * (sx * (half_w - 2.2))
			col_tops.append(col_top)
			var terr_y := get_terrain_height(col_top.x, col_top.z)
			var base_y := terr_y - 0.35
			var col_h := col_top.y - base_y
			if col_h <= 0.35:
				continue
			min_col_h = minf(min_col_h, col_h)

			var col_root := Node3D.new()
			col_root.position = Vector3(col_top.x, 0.0, col_top.z)
			col_root.rotation.y = yaw
			add_child(col_root)
			_add_box(col_root, Vector3(1.65, col_h, 1.65), Vector3(0.0, base_y + col_h * 0.5, 0.0), conc_mat)
			_add_box(col_root, Vector3(2.35, 0.55, 2.35), Vector3(0.0, terr_y + 0.22, 0.0), rust_mat)

		# Cross-bracing steel girder on tall piers
		if col_tops.size() == 2 and min_col_h > 4.4:
			var mid_xz := (col_tops[0] + col_tops[1]) * 0.5
			var brace_y := GROUND_Y + min_col_h * 0.5
			var brace_root := Node3D.new()
			brace_root.position = Vector3(mid_xz.x, brace_y, mid_xz.z)
			brace_root.rotation.y = yaw
			add_child(brace_root)
			var brace := _add_box(brace_root, Vector3(ROAD_WIDTH - 4.2, 0.45, 0.45), Vector3.ZERO, rust_mat)
			brace.rotation_degrees.z = 16.0 if (i % 8 == 0) else -16.0

	# Roadside rusted scrap-steel guardrail posts + corrugated rail segments + hazard caps
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.28, 1.35, 0.28)
	var foot_mesh := BoxMesh.new()
	foot_mesh.size = Vector3(0.58, 0.28, 0.58)
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.36, 0.26, 0.36)

	for i in range(0, SAMPLE_COUNT, 6):
		var p := sample_points[i]
		var tang := sample_tangents[i]
		var right := sample_rights[i]
		var yaw := atan2(tang.x, tang.z)
		var next_i := (i + 6) % SAMPLE_COUNT
		var p_next := sample_points[next_i]
		var r_next := sample_rights[next_i]
		var is_elevated := _is_elevated_sample(i) or _is_elevated_sample(next_i)

		for side: float in [-1.0, 1.0]:
			if side < 0.0 and _is_near_any_gate(i, 9):
				continue
			var pos_a := p + right * (half_w + 1.15) * side
			var pos_b := p_next + r_next * (half_w + 1.15) * side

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

			# Continuous corrugated bridge rail on elevated viaducts, every other span on flat ground
			if (is_elevated or (i / 6) % 2 == 0) and not (side < 0.0 and _is_near_any_gate(next_i, 9)):
				var mid := (pos_a + pos_b) * 0.5
				var span_len := pos_a.distance_to(pos_b)
				if span_len > 1.0 and span_len < 36.0:
					var rail := MeshInstance3D.new()
					var rm := BoxMesh.new()
					rm.size = Vector3(0.18, 0.46, span_len)
					rail.mesh = rm
					rail.material_override = corr_mat
					add_child(rail)
					rail.look_at_from_position(mid + Vector3(0, 0.85, 0), pos_b + Vector3(0, 0.85, 0), Vector3.UP)


func _uv_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, v0: float, v1: float) -> void:
	st.set_uv(Vector2(0, v0)); st.add_vertex(a)
	st.set_uv(Vector2(1, v0)); st.add_vertex(b)
	st.set_uv(Vector2(1, v1)); st.add_vertex(c)
	st.set_uv(Vector2(0, v0)); st.add_vertex(a)
	st.set_uv(Vector2(1, v1)); st.add_vertex(c)
	st.set_uv(Vector2(0, v1)); st.add_vertex(d)


func _is_near_any_gate(sample_idx: int, margin: int) -> bool:
	for g_idx in gate_sample_indices:
		var d := absi(sample_idx - g_idx)
		d = mini(d, SAMPLE_COUNT - d)
		if d <= margin:
			return true
	return false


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

	for side: float in [-1.0, 1.0]:
		var x_base := side * half_span
		_add_box(gantry, Vector3(2.4, 0.9, 2.4), Vector3(x_base, 0.45, 0.0), conc_mat)
		for dx in [-0.55, 0.55]:
			for dz in [-0.55, 0.55]:
				_add_box(gantry, Vector3(0.24, 9.2, 0.24), Vector3(x_base + dx, 4.9, dz), rust_mat)
		for h_idx in range(4):
			var y_lvl := 1.8 + h_idx * 2.1
			_add_box(gantry, Vector3(1.35, 0.18, 1.35), Vector3(x_base, y_lvl, 0.0), gun_mat)
			var brace := _add_box(gantry, Vector3(0.14, 2.25, 0.14), Vector3(x_base, y_lvl + 1.0, 0.55), rust_mat)
			brace.rotation_degrees.z = 28.0 if (h_idx % 2 == 0) else -28.0
		_add_box(gantry, Vector3(1.55, 0.85, 1.55), Vector3(x_base, 1.35, 0.0), haz_mat)

	var total_w := half_span * 2.0 + 1.8
	_add_box(gantry, Vector3(total_w, 0.35, 1.85), Vector3(0, 7.6, 0), gun_mat)
	_add_box(gantry, Vector3(total_w, 0.35, 1.85), Vector3(0, 9.3, 0), gun_mat)
	_add_box(gantry, Vector3(total_w - 1.2, 1.35, 1.45), Vector3(0, 8.45, 0), corr_mat)

	for k in range(-5, 6):
		var bx := float(k) * 1.9
		var rib := _add_box(gantry, Vector3(0.16, 1.85, 0.16), Vector3(bx, 8.45, 0.85), rust_mat)
		rib.rotation_degrees.z = 32.0 if (k % 2 == 0) else -32.0

	_add_box(gantry, Vector3(ROAD_WIDTH * 0.72, 0.88, 0.24), Vector3(0, 8.45, 0.96), banner_mat)
	_add_box(gantry, Vector3(ROAD_WIDTH * 0.72, 0.88, 0.24), Vector3(0, 8.45, -0.96), banner_mat)
	_add_box(gantry, Vector3(ROAD_WIDTH * 0.76, 0.24, 0.32), Vector3(0, 9.02, 0.96), haz_mat)
	_add_box(gantry, Vector3(ROAD_WIDTH * 0.76, 0.24, 0.32), Vector3(0, 7.88, 0.96), haz_mat)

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
	# 5 welded steel wedge jump ramps placed on crests & straights for "Witness Me!" big air!
	# Includes a split-lane dual ramp choice at 0.50 with an aerial Scrap Cache reward.
	var ramp_configs := [
		{"frac": 0.16, "lat": 0.0, "boost_y": 12.0, "width": 7.8},
		{"frac": 0.32, "lat": 2.4, "boost_y": 12.8, "width": 6.8},
		{"frac": 0.50, "lat": -3.8, "boost_y": 12.2, "width": 6.0},
		{"frac": 0.50, "lat": 3.8, "boost_y": 12.2, "width": 6.0},
		{"frac": 0.80, "lat": 0.0, "boost_y": 13.5, "width": 8.0},
	]
	var deck_mat := WastelandMaterials.get_rusted_steel_material(Color(0.52, 0.28, 0.15), true)
	var steel_mat := WastelandMaterials.get_gunmetal_material()
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.62, 0.12)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.55, 0.08)
	beacon_mat.emission_energy_multiplier = 2.8

	for cfg in ramp_configs:
		var idx := int(SAMPLE_COUNT * float(cfg["frac"])) % SAMPLE_COUNT
		var lat: float = cfg["lat"]
		var w: float = cfg["width"]
		var p := sample_points[idx] + sample_rights[idx] * lat
		var tang := sample_tangents[idx]
		var right := sample_rights[idx]
		var up := sample_ups[idx]

		var ramp_root := Node3D.new()
		# Wedge entry is -Z, takeoff lip is +Z, so local +Z aligns with track forward tangent
		ramp_root.basis = Basis(-right, up, tang).orthonormalized()
		ramp_root.position = p + up * 0.03
		add_child(ramp_root)

		var wedge := MeshInstance3D.new()
		wedge.mesh = _create_wedge_mesh(w, 1.9, 8.8)
		wedge.material_override = deck_mat
		ramp_root.add_child(wedge)

		var lip := _add_box(ramp_root, Vector3(w + 0.1, 0.22, 0.95), Vector3(0, 1.80, 3.92), haz_mat)
		lip.rotation_degrees.x = -12.0

		for side: float in [-1.0, 1.0]:
			var sx := side * (w * 0.5 + 0.08)
			var rail := _add_box(ramp_root, Vector3(0.26, 0.42, 8.9), Vector3(sx, 0.96, 0.0), steel_mat)
			rail.rotation_degrees.x = -12.2
			_add_box(ramp_root, Vector3(0.30, 2.28, 0.30), Vector3(sx, 1.14, 4.22), steel_mat)

			var flare := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.24
			sm.height = 0.48
			flare.mesh = sm
			flare.material_override = beacon_mat
			flare.position = Vector3(sx, 2.38, 4.22)
			ramp_root.add_child(flare)

		ramp_zones.append({
			"pos": p,
			"dir": tang,
			"radius": w * 0.62 + 1.2,
			"boost_y": float(cfg["boost_y"]),
		})


func _build_boost_pads() -> void:
	# 6 Wasteland Nitro Grates (pressurized refinery exhaust boost strips embedded in the road!)
	# Placed on apex exits, straightaways, and risky outer/inner lines for Mario Kart-style bursts.
	var pad_configs := [
		{"frac": 0.06, "lat": 0.0, "dur": 1.15},
		{"frac": 0.21, "lat": -3.2, "dur": 1.25},
		{"frac": 0.42, "lat": 2.8, "dur": 1.25},
		{"frac": 0.58, "lat": 0.0, "dur": 1.35},
		{"frac": 0.77, "lat": -2.5, "dur": 1.25},
		{"frac": 0.91, "lat": 0.0, "dur": 1.35},
	]
	var frame_mat := WastelandMaterials.get_gunmetal_material()
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()
	var jet_mat := StandardMaterial3D.new()
	jet_mat.albedo_color = Color(0.22, 0.86, 1.0)
	jet_mat.emission_enabled = true
	jet_mat.emission = Color(0.14, 0.76, 1.0)
	jet_mat.emission_energy_multiplier = 3.1

	for cfg in pad_configs:
		var idx := int(SAMPLE_COUNT * float(cfg["frac"])) % SAMPLE_COUNT
		var lat: float = cfg["lat"]
		var p := sample_points[idx] + sample_rights[idx] * lat
		var tang := sample_tangents[idx]
		var right := sample_rights[idx]
		var up := sample_ups[idx]

		var pad_root := Node3D.new()
		pad_root.basis = Basis(-right, up, tang).orthonormalized()
		pad_root.position = p + up * 0.05
		add_child(pad_root)

		# Heavy riveted steel floor grate frame
		_add_box(pad_root, Vector3(5.6, 0.12, 8.6), Vector3(0, 0.02, 0), frame_mat)
		# Hazard-striped side curbs
		_add_box(pad_root, Vector3(0.45, 0.18, 8.6), Vector3(-2.6, 0.06, 0), haz_mat)
		_add_box(pad_root, Vector3(0.45, 0.18, 8.6), Vector3(2.6, 0.06, 0), haz_mat)

		# 3 forward-pointing pressurized plasma/nitro chevron exhaust slits
		for c in range(3):
			var cz := -2.6 + c * 2.6
			var left_bar := _add_box(pad_root, Vector3(2.15, 0.08, 0.42), Vector3(-0.92, 0.09, cz), jet_mat)
			left_bar.rotation_degrees.y = -28.0
			var right_bar := _add_box(pad_root, Vector3(2.15, 0.08, 0.42), Vector3(0.92, 0.09, cz), jet_mat)
			right_bar.rotation_degrees.y = 28.0

		boost_pads.append({
			"pos": p,
			"dir": tang,
			"radius": 4.4,
			"duration": float(cfg["dur"]),
		})


func _build_tunnels() -> void:
	# Realistic corrugated-steel & girder refinery tunnel / covered canyon gallery
	var track_id: String = track_data.get("id", "rust_canyon")
	var start_frac := 0.67 if track_id == "rust_canyon" else (0.45 if track_id == "smelter_foundry" else 0.74)
	var start_idx := int(SAMPLE_COUNT * start_frac)
	var span_samples := 11

	var girder_mat := WastelandMaterials.get_rusted_steel_material(Color(0.36, 0.20, 0.13), false)
	var corr_mat := WastelandMaterials.get_rusted_steel_material(Color(0.44, 0.26, 0.16), true)
	var conc_mat := WastelandMaterials.get_concrete_material()
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.72, 0.25)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.60, 0.16)
	lamp_mat.emission_energy_multiplier = 3.4

	var half_w := ROAD_WIDTH * 0.5 + 1.85
	var tunnel_h := 7.8

	for k in range(span_samples):
		var idx := (start_idx + k) % SAMPLE_COUNT
		var nxt := (idx + 1) % SAMPLE_COUNT
		var p := sample_points[idx]
		var p_n := sample_points[nxt]
		var tang := sample_tangents[idx]
		var right := sample_rights[idx]
		var up := sample_ups[idx]
		var seg_len := p.distance_to(p_n) + 0.45

		var seg_root := Node3D.new()
		seg_root.basis = Basis(-right, up, tang).orthonormalized()
		seg_root.position = (p + p_n) * 0.5
		add_child(seg_root)

		# Heavy steel rib arch every segment
		for side: float in [-1.0, 1.0]:
			_add_box(seg_root, Vector3(0.65, tunnel_h, 0.65), Vector3(side * half_w, tunnel_h * 0.5, 0), girder_mat)
			# Slotted industrial corrugated side wall panels (gaps let sunlight shafts in!)
			_add_box(seg_root, Vector3(0.28, 3.2, seg_len), Vector3(side * (half_w + 0.25), 1.6, 0), conc_mat)
			_add_box(seg_root, Vector3(0.22, 2.2, seg_len * 0.78), Vector3(side * (half_w + 0.22), 6.2, 0), corr_mat)

		# Corrugated roof deck + overhead cross-girder
		_add_box(seg_root, Vector3(half_w * 2.0 + 1.2, 0.48, seg_len), Vector3(0, tunnel_h, 0), corr_mat)
		_add_box(seg_root, Vector3(half_w * 2.0 + 0.8, 0.62, 0.65), Vector3(0, tunnel_h - 0.35, 0), girder_mat)

		# Warm industrial sodium ceiling work-lamp every other rib
		if k % 2 == 1:
			_add_box(seg_root, Vector3(2.8, 0.26, 0.55), Vector3(0, tunnel_h - 0.72, 0), lamp_mat)


func _build_road_obstacles() -> void:
	# Split-lane wasteland roadblocks (concrete Jersey barriers + rusted scrap barricades)
	# placed inside wide sections so players pick left vs. right racing lines!
	var obs_configs := [
		{"frac": 0.12, "lat": 1.6},
		{"frac": 0.47, "lat": -1.8},
		{"frac": 0.65, "lat": 0.0},
		{"frac": 0.86, "lat": 1.4},
	]
	var conc_mat := WastelandMaterials.get_concrete_material(Color(0.52, 0.47, 0.42))
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.54, 0.26, 0.14), true)
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.48, 0.08)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.38, 0.04)
	beacon_mat.emission_energy_multiplier = 3.0

	for cfg in obs_configs:
		var idx := int(SAMPLE_COUNT * float(cfg["frac"])) % SAMPLE_COUNT
		var lat: float = cfg["lat"]
		var p := sample_points[idx] + sample_rights[idx] * lat
		var tang := sample_tangents[idx]
		var right := sample_rights[idx]
		var up := sample_ups[idx]

		var obs_root := Node3D.new()
		obs_root.basis = Basis(-right, up, tang).orthonormalized()
		obs_root.position = p
		add_child(obs_root)

		# Heavy Jersey barrier island + angled rusted steel plow plate + amber warning flasher
		_add_box(obs_root, Vector3(2.8, 1.15, 5.2), Vector3(0, 0.58, 0), conc_mat)
		_add_box(obs_root, Vector3(3.0, 0.36, 5.4), Vector3(0, 1.24, 0), haz_mat)
		var scrap_slab := _add_box(obs_root, Vector3(2.5, 0.95, 2.8), Vector3(0, 1.65, 0.2), rust_mat)
		scrap_slab.rotation_degrees = Vector3(8.0, 14.0, -6.0)

		for z_end in [-2.4, 2.4]:
			var lamp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.26
			sm.height = 0.52
			lamp.mesh = sm
			lamp.material_override = beacon_mat
			lamp.position = Vector3(0, 1.65, z_end)
			obs_root.add_child(lamp)

		road_obstacles.append({
			"pos": p,
			"radius": 2.9,
		})


func _build_corner_chevrons() -> void:
	# Realistic wasteland chevron turn-warning signboards on sharp outer bends
	var rust_mat := WastelandMaterials.get_rusted_steel_material(Color(0.42, 0.22, 0.12), false)
	var haz_mat := WastelandMaterials.get_hazard_stripe_material()
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.68, 0.14)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.55, 0.08)
	glow_mat.emission_energy_multiplier = 2.2

	var half_w := ROAD_WIDTH * 0.5 + 2.35
	var last_placed := -10
	for i in range(0, SAMPLE_COUNT, 4):
		var bank := sample_banks[i]
		if absf(bank) < 0.085 or (i - last_placed) < 6:
			continue
		last_placed = i
		# Outer edge of the turn: if bank > 0 (right turn), outer edge is left (-1); else right (+1)
		var outer_side := -1.0 if bank > 0.0 else 1.0
		var p := sample_points[i] + sample_rights[i] * half_w * outer_side
		var tang := sample_tangents[i]
		var yaw := atan2(tang.x, tang.z)

		var sign_node := Node3D.new()
		sign_node.position = p
		sign_node.rotation.y = yaw + outer_side * 0.32
		add_child(sign_node)

		_add_box(sign_node, Vector3(0.22, 2.8, 0.22), Vector3(0, 1.4, 0), rust_mat)
		_add_box(sign_node, Vector3(2.4, 1.35, 0.16), Vector3(0, 2.55, 0), haz_mat)
		_add_box(sign_node, Vector3(2.5, 0.18, 0.22), Vector3(0, 3.28, 0), glow_mat)


func _create_wedge_mesh(width: float, height: float, length: float) -> ArrayMesh:
	var hw := width * 0.5
	var hl := length * 0.5
	var fl := Vector3(-hw, 0.0, -hl)
	var fr := Vector3(hw, 0.0, -hl)
	var bl := Vector3(-hw, 0.0, hl)
	var br := Vector3(hw, 0.0, hl)
	var tl := Vector3(-hw, height, hl)
	var tr := Vector3(hw, height, hl)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, fl, fr, tr, tl)
	_quad(st, bl, tl, tr, br)
	_tri(st, fl, tl, bl)
	_tri(st, fr, br, tr)
	st.generate_normals()
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(0.5, 1)); st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 1)); st.add_vertex(d)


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

	# 8 Industrial rusted overhead arches distributed around the 2x track
	for frac in [0.09, 0.20, 0.33, 0.44, 0.56, 0.75, 0.84, 0.94]:
		var idx := int(SAMPLE_COUNT * frac) % SAMPLE_COUNT
		var p := sample_points[idx]
		var tang := sample_tangents[idx]
		var right := sample_rights[idx]
		var up := sample_ups[idx]
		var arch := Node3D.new()
		arch.position = p
		arch.basis = Basis(-right, up, tang).orthonormalized()
		add_child(arch)

		var leg_x := ROAD_WIDTH * 0.5 + 2.1
		for side: float in [-1.0, 1.0]:
			_add_box(arch, Vector3(2.0, 0.75, 2.0), Vector3(side * leg_x, 0.35, 0.0), conc_mat)
			var leg_a := _add_box(arch, Vector3(0.42, 7.6, 0.42), Vector3(side * leg_x, 3.85, -0.45), girder_mat)
			leg_a.rotation.z = side * 0.12
			var leg_b := _add_box(arch, Vector3(0.42, 7.6, 0.42), Vector3(side * leg_x, 3.85, 0.45), girder_mat)
			leg_b.rotation.z = side * 0.12
			var gusset := _add_box(arch, Vector3(0.28, 2.6, 0.28), Vector3(side * (leg_x - 1.35), 6.45, 0.0), gun_mat)
			gusset.rotation_degrees.z = side * 44.0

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

		var lamp := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.26
		lm.height = 0.52
		lamp.mesh = lm
		lamp.material_override = beacon_mat
		lamp.position = Vector3(0, 8.5, 0)
		arch.add_child(lamp)

	# Wasteland mesas & jagged rock spires across expanded desert:
	# mesa_1.glb replaces the dynamically generated mesa mesh, with the
	# sculpted procedural mesh kept as a fallback when the GLB is unavailable.
	for _i in range(88):
		var angle := rng.randf() * TAU
		var dist := rng.randf_range(40.0, track_radius + 260.0)
		var candidate := Vector3(track_center.x + cos(angle) * dist, 0.0, track_center.z + sin(angle) * dist)
		if _min_dist_to_track(candidate) < ROAD_WIDTH * 1.05 + 9.0:
			continue
		var top_r := rng.randf_range(5.0, 18.0)
		var bot_r := top_r * rng.randf_range(1.45, 2.10)
		var h := rng.randf_range(12.0, 48.0)
		# Match the procedural mesa's base skirt diameter (2 * bot_r * 1.18)
		# along mesa_1's long Z axis while capping the mesa at the rolled height.
		var mesa_model := ModelLibrary.instantiate(
			"mesa_1",
			Vector3(0.0, h, bot_r * 2.36),
			Vector3.ZERO,
			true,
			ground_col,
			0.3
		)
		if mesa_model != null:
			mesa_model.position = candidate + Vector3(0, -0.35, 0)
			mesa_model.rotation.y = rng.randf() * TAU
			add_child(mesa_model)
		else:
			var mesa := MeshInstance3D.new()
			mesa.mesh = _create_sculpted_mesa_mesh(top_r, bot_r, h, rng)
			mesa.material_override = mesa_mat
			mesa.position = candidate + Vector3(0, -0.35, 0)
			mesa.rotation.y = rng.randf() * TAU
			add_child(mesa)

	# Wasteland roadside props distributed around full 2x track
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

	for _p in range(74):
		var idx := rng.randi_range(0, SAMPLE_COUNT - 1)
		var side := 1.0 if rng.randf() > 0.5 else -1.0
		var lat_dist := ROAD_WIDTH * 0.5 + rng.randf_range(4.8, 19.0)
		var base_p := sample_points[idx]
		var pos := Vector3(base_p.x, 0.0, base_p.z) + Vector3(sample_rights[idx].x, 0.0, sample_rights[idx].z).normalized() * lat_dist * side
		if _min_dist_to_track(pos) < ROAD_WIDTH * 0.5 + 3.4:
			continue
		pos.y = get_terrain_height(pos.x, pos.z)
		var prop_type := rng.randi_range(0, 3)
		if prop_type == 0:
			for d in range(3):
				var drum := MeshInstance3D.new()
				drum.mesh = drum_mesh
				drum.material_override = corr_mat if d % 2 == 0 else haz_mat
				drum.position = pos + Vector3(cos(d * 2.1) * 0.65, 0.54, sin(d * 2.1) * 0.65)
				drum.rotation.y = rng.randf() * TAU
				add_child(drum)
		elif prop_type == 1:
			var wall := _add_box(self, Vector3(3.8, 1.9, 0.25), pos + Vector3(0, 0.92, 0), corr_mat)
			wall.rotation = Vector3(rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.08, 0.08))
		elif prop_type == 2:
			for b in range(2):
				var rock := MeshInstance3D.new()
				rock.mesh = boulder_mesh
				rock.material_override = mesa_mat
				var sc := rng.randf_range(0.65, 1.75)
				rock.scale = Vector3(sc * 1.2, sc * 0.72, sc)
				rock.position = pos + Vector3(b * 1.4, sc * 0.35, b * 0.8)
				rock.rotation.y = rng.randf() * TAU
				add_child(rock)
		else:
			var silo := Node3D.new()
			silo.position = pos
			add_child(silo)
			var body := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			var s_h := rng.randf_range(7.5, 16.0) if track_id == "smelter_foundry" else rng.randf_range(4.8, 9.0)
			sm.top_radius = 1.4 if track_id == "smelter_foundry" else 2.2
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
				gm.top_radius = 1.18
				gm.bottom_radius = 1.18
				gm.height = 0.35
				glow.mesh = gm
				glow.material_override = beacon_mat
				glow.position.y = s_h + 0.1
				silo.add_child(glow)


func _create_sculpted_mesa_mesh(top_r: float, bot_r: float, height: float, rng: RandomNumberGenerator) -> ArrayMesh:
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
			_quad(st, r_lo[s], r_lo[sn], r_hi[sn], r_hi[s])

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
	# 6 Untouched Scrap Caches on risky Trailblazer edges + 1 aerial jump-apex cache!
	trailblazer_caches_positions.clear()
	for frac in [0.10, 0.28, 0.44, 0.60, 0.76, 0.89]:
		var idx := int(SAMPLE_COUNT * frac) % SAMPLE_COUNT
		var side := 1.0 if int(frac * 100) % 2 == 0 else -1.0
		trailblazer_caches_positions.append(sample_points[idx] + sample_rights[idx] * (ROAD_WIDTH * 0.34) * side + Vector3(0, 0.75, 0))

	# Aerial Scrap Cache hovering past the split-lane stunt ramp at 0.50!
	var air_idx := (int(SAMPLE_COUNT * 0.50) + 3) % SAMPLE_COUNT
	trailblazer_caches_positions.append(sample_points[air_idx] + sample_rights[air_idx] * 3.6 + Vector3(0, 3.2, 0))

	# Shortcut caches behind both Chained Gates
	shortcut_caches_positions.clear()
	for gate_idx in gate_sample_indices:
		var gate_pos := sample_points[gate_idx]
		var gate_right := sample_rights[gate_idx]
		var gate_tang := sample_tangents[gate_idx]
		for k in range(3):
			shortcut_caches_positions.append(gate_pos - gate_right * 11.2 + gate_tang * (4.0 + k * 5.0) + Vector3(0, 0.75, 0))

	# 4 Roadside Flame Geyser / Refinery Exhaust Vents per track
	geyser_spawn_data.clear()
	var geyser_specs := [
		{"frac": 0.19, "side": 1.0, "phase": 0.0},
		{"frac": 0.39, "side": -1.0, "phase": 1.6},
		{"frac": 0.64, "side": 1.0, "phase": 3.1},
		{"frac": 0.83, "side": -1.0, "phase": 0.9},
	]
	for gs in geyser_specs:
		var idx := int(SAMPLE_COUNT * float(gs["frac"])) % SAMPLE_COUNT
		var side: float = gs["side"]
		var tang := sample_tangents[idx]
		var right := sample_rights[idx]
		var pos := sample_points[idx] + right * (ROAD_WIDTH * 0.5 + 0.9) * side
		geyser_spawn_data.append({
			"pos": pos,
			"yaw": atan2(tang.x, tang.z),
			"right": right,
			"side": side,
			"phase": float(gs["phase"]),
		})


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
		for offset in range(-18, 22):
			var idx := (hint_index + offset + SAMPLE_COUNT) % SAMPLE_COUNT
			var sp := sample_points[idx]
			var dx := world_pos.x - sp.x
			var dz := world_pos.z - sp.z
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_idx = idx
		if best_d2 < 1100.0:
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


func get_road_surface(world_pos: Vector3, hint_index: int = -1) -> Dictionary:
	# Continuous 3D spline surface query: returns smooth interpolated height, normal,
	# tangent, right, banking angle, lateral offset, and sample_idx.
	var idx := get_closest_sample_index(world_pos, hint_index)
	var p_curr := sample_points[idx]
	var tang_curr := sample_tangents[idx]
	var along := (world_pos - p_curr).dot(tang_curr)

	var idx_a := idx
	var idx_b := (idx + 1) % SAMPLE_COUNT
	var t := 0.0
	if along >= 0.0:
		var seg_len := maxf(0.01, p_curr.distance_to(sample_points[idx_b]))
		t = clampf(along / seg_len, 0.0, 1.0)
	else:
		idx_b = idx
		idx_a = (idx - 1 + SAMPLE_COUNT) % SAMPLE_COUNT
		var seg_len := maxf(0.01, p_curr.distance_to(sample_points[idx_a]))
		t = clampf(1.0 + along / seg_len, 0.0, 1.0)

	var center := sample_points[idx_a].lerp(sample_points[idx_b], t)
	var tang := sample_tangents[idx_a].lerp(sample_tangents[idx_b], t).normalized()
	var right := sample_rights[idx_a].lerp(sample_rights[idx_b], t).normalized()
	var up := sample_ups[idx_a].lerp(sample_ups[idx_b], t).normalized()
	var bank := lerpf(sample_banks[idx_a], sample_banks[idx_b], t)

	var delta := world_pos - center
	var lateral := delta.dot(right)
	var clamped_lat := clampf(lateral, -ROAD_WIDTH * 0.55, ROAD_WIDTH * 0.55)
	var height := center.y + right.y * clamped_lat

	return {
		"height": height,
		"center": center,
		"normal": up,
		"tangent": tang,
		"right": right,
		"bank": bank,
		"lateral": lateral,
		"sample_idx": idx,
	}


func get_sample_position(idx: int) -> Vector3:
	return sample_points[(idx + SAMPLE_COUNT) % SAMPLE_COUNT]


func get_sample_tangent(idx: int) -> Vector3:
	return sample_tangents[(idx + SAMPLE_COUNT) % SAMPLE_COUNT]


func get_sample_right(idx: int) -> Vector3:
	return sample_rights[(idx + SAMPLE_COUNT) % SAMPLE_COUNT]


func get_sample_up(idx: int) -> Vector3:
	return sample_ups[(idx + SAMPLE_COUNT) % SAMPLE_COUNT]


func get_lateral_offset(world_pos: Vector3, sample_idx: int) -> float:
	var delta := world_pos - sample_points[sample_idx]
	return delta.dot(sample_rights[sample_idx])
