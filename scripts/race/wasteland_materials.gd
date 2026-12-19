class_name WastelandMaterials
extends RefCounted

# Shared cached procedural PBR textures, materials, and shaders for all non-GLB
# wasteland surfaces so they match the visual fidelity of the GLB hero models.

static var _cache: Dictionary = {}


static func _get_or_build(key: String, builder: Callable) -> Variant:
	if _cache.has(key):
		return _cache[key]
	var val: Variant = builder.call()
	_cache[key] = val
	return val


# ---------------------------------------------------------------------------
# PROCEDURAL SEAMLESS TEXTURES (ImageTexture — synchronous, works in headless)
# ---------------------------------------------------------------------------

static func get_noise_image(
	seed_val: int,
	freq: float,
	octaves: int = 4,
	size: int = 256,
	noise_type: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
	cellular: bool = false
) -> Image:
	var key := "nimg_%d_%.3f_%d_%d_%d_%d" % [seed_val, freq, octaves, size, int(noise_type), int(cellular)]
	return _get_or_build(key, func() -> Image:
		var fn := FastNoiseLite.new()
		fn.seed = seed_val
		fn.frequency = freq
		fn.fractal_octaves = octaves
		fn.noise_type = FastNoiseLite.TYPE_CELLULAR if cellular else noise_type
		if cellular:
			fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		return fn.get_seamless_image(size, size, false, false, 0.15)
	)


static func _normal_from_height(height_img: Image, strength: float = 2.0) -> ImageTexture:
	var w := height_img.get_width()
	var h := height_img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var ym := (y - 1 + h) % h
		var yp := (y + 1) % h
		for x in range(w):
			var xm := (x - 1 + w) % w
			var xp := (x + 1) % w
			var hl := height_img.get_pixel(xm, y).r
			var hr := height_img.get_pixel(xp, y).r
			var hu := height_img.get_pixel(x, ym).r
			var hd := height_img.get_pixel(x, yp).r
			var dx := (hl - hr) * strength
			var dy := (hu - hd) * strength
			var n := Vector3(dx, dy, 1.0).normalized()
			out.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


static func _colorize_noise(noise_img: Image, col_dark: Color, col_mid: Color, col_light: Color) -> ImageTexture:
	var w := noise_img.get_width()
	var h := noise_img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var v := noise_img.get_pixel(x, y).r
			var c: Color
			if v < 0.5:
				c = col_dark.lerp(col_mid, v * 2.0)
			else:
				c = col_mid.lerp(col_light, (v - 0.5) * 2.0)
			out.set_pixel(x, y, c)
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


static func get_hazard_stripe_texture(size: int = 128) -> ImageTexture:
	return _get_or_build("tex_hazard_%d" % size, func() -> ImageTexture:
		var img := Image.create(size, size, false, Image.FORMAT_RGB8)
		var grit := get_noise_image(707, 0.08, 3, size)
		var yellow := Color(0.92, 0.66, 0.10)
		var black := Color(0.11, 0.10, 0.09)
		var rust := Color(0.42, 0.21, 0.10)
		for y in range(size):
			for x in range(size):
				var stripe := int(floor(float(x + y) / (float(size) / 6.0))) % 2
				var g := grit.get_pixel(x, y).r
				var base := yellow if stripe == 0 else black
				if g > 0.72:
					base = base.lerp(rust, (g - 0.72) * 2.6)
				else:
					base = base.darkened((0.5 - g) * 0.22)
				img.set_pixel(x, y, base)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)


static func get_checkered_finish_texture(size: int = 256) -> ImageTexture:
	return _get_or_build("tex_checker_%d" % size, func() -> ImageTexture:
		var img := Image.create(size, size, false, Image.FORMAT_RGB8)
		var grit := get_noise_image(808, 0.06, 3, size)
		var white := Color(0.90, 0.85, 0.74)
		var dark := Color(0.14, 0.12, 0.11)
		var dust := Color(0.55, 0.38, 0.24)
		var cells := 8
		var cell_px := size / cells
		for y in range(size):
			for x in range(size):
				var cx := x / cell_px
				var cy := y / cell_px
				var base := white if ((cx + cy) % 2 == 0) else dark
				var g := grit.get_pixel(x, y).r
				# Weathered dust & tire scuffs across finish line
				if g > 0.64:
					base = base.lerp(dust, (g - 0.64) * 1.8)
				else:
					base = base.darkened((0.5 - g) * 0.18)
				img.set_pixel(x, y, base)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)


static func get_corrugated_normal(size: int = 128) -> ImageTexture:
	return _get_or_build("tex_corrugated_n_%d" % size, func() -> ImageTexture:
		var h_img := Image.create(size, size, false, Image.FORMAT_RGB8)
		var grit := get_noise_image(909, 0.12, 3, size)
		for y in range(size):
			for x in range(size):
				var rib := sin(float(x) / float(size) * TAU * 8.0) * 0.38 + 0.5
				var g := grit.get_pixel(x, y).r * 0.22
				var v := clampf(rib + g - 0.11, 0.0, 1.0)
				h_img.set_pixel(x, y, Color(v, v, v))
		return _normal_from_height(h_img, 3.2)
	)


static func get_riveted_plate_normal(size: int = 128) -> ImageTexture:
	return _get_or_build("tex_rivet_n_%d" % size, func() -> ImageTexture:
		var h_img := Image.create(size, size, false, Image.FORMAT_RGB8)
		var grit := get_noise_image(411, 0.09, 4, size)
		var margin := 14
		var spacing := 25
		for y in range(size):
			for x in range(size):
				var v := 0.5 + (grit.get_pixel(x, y).r - 0.5) * 0.18
				# Panel seam bevel near border
				if x < 4 or x >= size - 4 or y < 4 or y >= size - 4:
					v -= 0.28
				# Rivet studs along perimeter
				var near_edge := (x < margin * 2 or x > size - margin * 2 or y < margin * 2 or y > size - margin * 2)
				if near_edge:
					var rx := float((x % spacing) - spacing / 2)
					var ry := float((y % spacing) - spacing / 2)
					var d := sqrt(rx * rx + ry * ry)
					if d < 5.0:
						v += (1.0 - d / 5.0) * 0.42
				v = clampf(v, 0.0, 1.0)
				h_img.set_pixel(x, y, Color(v, v, v))
		return _normal_from_height(h_img, 3.0)
	)


static func get_road_albedo(road_color: Color, size: int = 256) -> ImageTexture:
	var key := "tex_road_a_%s_%d" % [road_color.to_html(false), size]
	return _get_or_build(key, func() -> ImageTexture:
		var img := Image.create(size, size, false, Image.FORMAT_RGB8)
		var grit := get_noise_image(112, 0.07, 4, size)
		var cracks := get_noise_image(119, 0.055, 3, size, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, true)
		var dust_col := road_color.lightened(0.28)
		var dark_rut := road_color.darkened(0.26)
		var line_col := Color(0.86, 0.68, 0.26)
		for y in range(size):
			var dash_on := ((y * 2) / size) % 2 == 0 and (y % (size / 2)) > 12 and (y % (size / 2)) < (size / 2 - 12)
			for x in range(size):
				var u := float(x) / float(size)
				var g := grit.get_pixel(x, y).r
				var cr := cracks.get_pixel(x, y).r
				var c := road_color.lerp(road_color.lightened(0.14), (g - 0.5) * 0.85)
				# Dual worn tire track ruts
				var rut_l := exp(-pow((u - 0.30) / 0.09, 2.0))
				var rut_r := exp(-pow((u - 0.70) / 0.09, 2.0))
				c = c.lerp(dark_rut, clampf((rut_l + rut_r) * 0.55, 0.0, 0.55))
				# Dusty gravel shoulders fading inward from edges
				var edge_dist := minf(u, 1.0 - u)
				if edge_dist < 0.13:
					var t := 1.0 - edge_dist / 0.13
					c = c.lerp(dust_col, t * t * (0.65 + g * 0.35))
				# Asphalt cracks
				if cr < 0.09:
					c = c.darkened((0.09 - cr) * 4.5)
				# Faded painted double edge lines & center dashed yellow line
				if (absf(u - 0.11) < 0.012 or absf(u - 0.89) < 0.012) and g > 0.28:
					c = c.lerp(Color(0.76, 0.72, 0.64), 0.58)
				if dash_on and absf(u - 0.5) < 0.016 and g > 0.22:
					c = c.lerp(line_col, 0.76)
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)


static func get_road_normal(size: int = 256) -> ImageTexture:
	return _get_or_build("tex_road_n_%d" % size, func() -> ImageTexture:
		var grit := get_noise_image(112, 0.07, 4, size)
		var cracks := get_noise_image(119, 0.055, 3, size, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, true)
		var h_img := Image.create(size, size, false, Image.FORMAT_RGB8)
		for y in range(size):
			for x in range(size):
				var g := grit.get_pixel(x, y).r * 0.6
				var cr := cracks.get_pixel(x, y).r
				var v := g + (0.0 if cr < 0.09 else 0.3)
				h_img.set_pixel(x, y, Color(v, v, v))
		return _normal_from_height(h_img, 2.2)
	)


# ---------------------------------------------------------------------------
# READY-TO-USE CACHED PBR MATERIALS
# ---------------------------------------------------------------------------

static func get_terrain_material(ground_color: Color, track_id: String = "rust_canyon") -> StandardMaterial3D:
	var key := "mat_terrain_%s_%s" % [track_id, ground_color.to_html(false)]
	return _get_or_build(key, func() -> StandardMaterial3D:
		var cellular := (track_id == "salt_viaduct")
		var seed_v := 201 if track_id == "rust_canyon" else (307 if track_id == "salt_viaduct" else 409)
		var n_img := get_noise_image(seed_v, 0.05 if cellular else 0.04, 4, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, cellular)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _colorize_noise(
			n_img,
			ground_color.darkened(0.28),
			ground_color,
			ground_color.lightened(0.22)
		)
		mat.normal_enabled = true
		mat.normal_texture = _normal_from_height(n_img, 2.4 if cellular else 1.8)
		mat.normal_scale = 0.85
		mat.roughness = 0.94 if not cellular else 0.84
		mat.uv1_scale = Vector3(58.0, 58.0, 1.0)
		return mat
	)


static func get_road_material(road_color: Color) -> StandardMaterial3D:
	var key := "mat_road_%s" % road_color.to_html(false)
	return _get_or_build(key, func() -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = get_road_albedo(road_color, 256)
		mat.normal_enabled = true
		mat.normal_texture = get_road_normal(256)
		mat.normal_scale = 0.75
		mat.roughness = 0.88
		mat.metallic = 0.04
		return mat
	)


static func get_rusted_steel_material(tint: Color = Color(0.46, 0.25, 0.14), corrugated: bool = false) -> StandardMaterial3D:
	var key := "mat_rust_%s_%d" % [tint.to_html(false), int(corrugated)]
	return _get_or_build(key, func() -> StandardMaterial3D:
		var n_img := get_noise_image(503, 0.075, 4, 128)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _colorize_noise(n_img, tint.darkened(0.42), tint, tint.lightened(0.24))
		mat.normal_enabled = true
		mat.normal_texture = get_corrugated_normal(128) if corrugated else _normal_from_height(n_img, 2.2)
		mat.normal_scale = 0.9
		mat.metallic = 0.62
		mat.roughness = 0.64
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = false
		return mat
	)


static func get_gunmetal_material(tint: Color = Color(0.25, 0.24, 0.23)) -> StandardMaterial3D:
	var key := "mat_gunmetal_%s" % tint.to_html(false)
	return _get_or_build(key, func() -> StandardMaterial3D:
		var n_img := get_noise_image(617, 0.09, 4, 128)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _colorize_noise(n_img, tint.darkened(0.32), tint, tint.lightened(0.25))
		mat.normal_enabled = true
		mat.normal_texture = _normal_from_height(n_img, 1.5)
		mat.normal_scale = 0.65
		mat.metallic = 0.82
		mat.roughness = 0.38
		mat.uv1_triplanar = true
		return mat
	)


static func get_riveted_armor_material(tint: Color = Color(0.58, 0.54, 0.48)) -> StandardMaterial3D:
	var key := "mat_armor_%s" % tint.to_html(false)
	return _get_or_build(key, func() -> StandardMaterial3D:
		var n_img := get_noise_image(421, 0.08, 4, 128)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _colorize_noise(n_img, tint.darkened(0.35), tint, tint.lightened(0.22))
		mat.normal_enabled = true
		mat.normal_texture = get_riveted_plate_normal(128)
		mat.normal_scale = 1.15
		mat.metallic = 0.82
		mat.roughness = 0.42
		return mat
	)


static func get_hazard_stripe_material() -> StandardMaterial3D:
	return _get_or_build("mat_hazard", func() -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = get_hazard_stripe_texture(128)
		mat.normal_enabled = true
		mat.normal_texture = get_riveted_plate_normal(128)
		mat.normal_scale = 0.55
		mat.metallic = 0.38
		mat.roughness = 0.58
		return mat
	)


static func get_mesa_rock_material(base_color: Color) -> StandardMaterial3D:
	var key := "mat_mesa_%s" % base_color.to_html(false)
	return _get_or_build(key, func() -> StandardMaterial3D:
		var size := 256
		var n_img := get_noise_image(733, 0.045, 4, size)
		var img := Image.create(size, size, false, Image.FORMAT_RGB8)
		var c_dark := base_color.darkened(0.35)
		var c_light := base_color.lightened(0.24)
		for y in range(size):
			# Horizontal sedimentary strata bands
			var strata := sin(float(y) / float(size) * TAU * 7.0) * 0.18 + sin(float(y) / float(size) * TAU * 19.0) * 0.07
			for x in range(size):
				var v := clampf(n_img.get_pixel(x, y).r * 0.72 + strata + 0.14, 0.0, 1.0)
				var col := c_dark.lerp(base_color, v * 2.0) if v < 0.5 else base_color.lerp(c_light, (v - 0.5) * 2.0)
				img.set_pixel(x, y, col)
		img.generate_mipmaps()
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.normal_enabled = true
		mat.normal_texture = _normal_from_height(n_img, 2.8)
		mat.normal_scale = 1.1
		mat.roughness = 0.94
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.08, 0.08, 0.08)
		return mat
	)


static func get_concrete_material(tint: Color = Color(0.45, 0.42, 0.38)) -> StandardMaterial3D:
	var key := "mat_concrete_%s" % tint.to_html(false)
	return _get_or_build(key, func() -> StandardMaterial3D:
		var n_img := get_noise_image(829, 0.065, 4, 128)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _colorize_noise(n_img, tint.darkened(0.28), tint, tint.lightened(0.18))
		mat.normal_enabled = true
		mat.normal_texture = _normal_from_height(n_img, 1.8)
		mat.normal_scale = 0.8
		mat.roughness = 0.92
		mat.uv1_triplanar = true
		return mat
	)


# ---------------------------------------------------------------------------
# CUSTOM SPATIAL SHADERS (Fire, Oil Sheen, Sandstorm, Plasma Flame, Crater)
# ---------------------------------------------------------------------------

static func get_napalm_fire_material() -> ShaderMaterial:
	return _get_or_build("shmat_napalm", func() -> ShaderMaterial:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform float speed = 3.2;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	float sway = sin(TIME * 7.0 + VERTEX.x * 2.5 + VERTEX.y * 3.0) * 0.14 * (1.0 - UV.y);
	VERTEX.x += sway;
	VERTEX.z += cos(TIME * 5.5 + VERTEX.x * 2.0) * 0.10 * (1.0 - UV.y);
}

void fragment() {
	vec2 uv = UV;
	float h = 1.0 - uv.y;
	vec2 q = vec2(uv.x * 4.2, h * 3.0 - TIME * speed);
	float n = fbm(q);
	float shape = (1.0 - h) * 1.15 - (1.0 - n) * 0.65;
	float edge_x = smoothstep(0.0, 0.14, uv.x) * smoothstep(1.0, 0.86, uv.x);
	float alpha = smoothstep(0.12, 0.58, shape) * edge_x * smoothstep(0.0, 0.12, h);
	vec3 col_core = vec3(1.0, 0.95, 0.55);
	vec3 col_mid = vec3(1.0, 0.42, 0.05);
	vec3 col_tip = vec3(0.65, 0.08, 0.01);
	vec3 col = mix(col_tip, col_mid, smoothstep(0.18, 0.52, shape));
	col = mix(col, col_core, smoothstep(0.55, 0.88, shape));
	ALBEDO = col * 2.4;
	ALPHA = clamp(alpha * 0.92, 0.0, 1.0);
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		return sm
	)


static func get_oil_slick_material() -> ShaderMaterial:
	return _get_or_build("shmat_oil", func() -> ShaderMaterial:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float r = length(centered);
	float n = noise(UV * 6.0) * 0.25 + noise(UV * 13.0) * 0.12;
	float mask = smoothstep(0.95, 0.62, r + n - 0.18);
	if (mask < 0.05) {
		discard;
	}
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float phase = r * 5.0 + n * 7.5 + fresnel * 3.5 + TIME * 0.35;
	vec3 irid = 0.5 + 0.5 * cos(phase + vec3(0.0, 2.094, 4.188));
	vec3 base_oil = vec3(0.03, 0.03, 0.045);
	ALBEDO = mix(base_oil, irid * 0.42, (0.28 + fresnel * 0.62) * mask);
	METALLIC = 0.82;
	ROUGHNESS = 0.07;
	ALPHA = mask * 0.94;
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		return sm
	)


static func get_dust_front_material() -> ShaderMaterial:
	return _get_or_build("shmat_dust_front", func() -> ShaderMaterial:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float n1 = fbm(vec2(uv.x * 3.2 - TIME * 0.85, uv.y * 2.2 - TIME * 0.25));
	float n2 = fbm(vec2(uv.x * 6.0 + TIME * 0.5, uv.y * 4.0 + TIME * 0.35));
	float billow = mix(n1, n2, 0.45);
	float edge_x = smoothstep(0.0, 0.18, uv.x) * smoothstep(1.0, 0.82, uv.x);
	float edge_y = smoothstep(0.0, 0.22, uv.y) * smoothstep(1.0, 0.65, uv.y);
	float alpha = smoothstep(0.24, 0.72, billow) * edge_x * edge_y * 0.68;
	vec3 dark_sand = vec3(0.56, 0.34, 0.17);
	vec3 lit_sand = vec3(0.92, 0.66, 0.38);
	ALBEDO = mix(dark_sand, lit_sand, billow * (1.1 - uv.y * 0.5));
	ROUGHNESS = 0.98;
	ALPHA = alpha;
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		return sm
	)


static func get_nitro_flame_material(inner_core: bool = false) -> ShaderMaterial:
	var key := "shmat_nitro_%d" % int(inner_core)
	return _get_or_build(key, func() -> ShaderMaterial:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec3 tip_color : source_color = vec3(0.08, 0.48, 1.0);
uniform vec3 core_color : source_color = vec3(0.75, 0.96, 1.0);

void fragment() {
	float v = UV.y;
	float pulse = 0.82 + 0.18 * sin(TIME * 48.0 + UV.x * 12.0);
	float fade = smoothstep(0.0, 0.25, v) * smoothstep(1.0, 0.18, v);
	vec3 col = mix(core_color, tip_color, smoothstep(0.1, 0.85, v));
	ALBEDO = col * 3.2 * pulse;
	ALPHA = clamp(fade * 0.95, 0.0, 1.0);
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		if inner_core:
			sm.set_shader_parameter("core_color", Color(1.0, 1.0, 1.0))
			sm.set_shader_parameter("tip_color", Color(0.35, 0.88, 1.0))
		else:
			sm.set_shader_parameter("core_color", Color(0.45, 0.90, 1.0))
			sm.set_shader_parameter("tip_color", Color(0.06, 0.35, 0.95))
		return sm
	)


static func get_soft_particle_texture(size: int = 64) -> ImageTexture:
	return _get_or_build("tex_soft_part_%d" % size, func() -> ImageTexture:
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var half := float(size) * 0.5
		for y in range(size):
			for x in range(size):
				var dx := (float(x) + 0.5 - half) / half
				var dy := (float(y) + 0.5 - half) / half
				var d := sqrt(dx * dx + dy * dy)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)
	)
