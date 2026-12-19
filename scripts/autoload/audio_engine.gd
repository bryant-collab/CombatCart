extends Node

# Procedural wasteland audio engine — synthesizes punchy metallic clanks,
# welding sparks, engine roars, cannons, nitro hisses, flare pops, dry-fire clatters,
# turret lock-on beeps, and armor shatters with zero external asset dependencies.

const SAMPLE_RATE := 22050
var sounds: Dictionary = {}


func _ready() -> void:
	_generate_all_sounds()


func _generate_all_sounds() -> void:
	sounds["scrap_clank"] = _make_scrap_clank()
	sounds["weld_spark"] = _make_weld_spark()
	sounds["cannon_fire"] = _make_cannon_fire()
	sounds["mortar_fire"] = _make_mortar_fire()
	sounds["explosion"] = _make_explosion()
	sounds["nitro_hiss"] = _make_nitro_hiss()
	sounds["flare_pop"] = _make_flare_pop()
	sounds["dry_clatter"] = _make_dry_clatter()
	sounds["armor_shatter"] = _make_armor_shatter()
	sounds["harpoon_zip"] = _make_harpoon_zip()
	sounds["turret_lock"] = _make_turret_lock()
	sounds["stamp"] = _make_stamp()
	sounds["countdown_beep"] = _make_beep(440.0, 0.14)
	sounds["countdown_go"] = _make_beep(760.0, 0.28)
	sounds["engine_loop"] = _make_engine_loop()


func play_2d(sound_name: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if not sounds.has(sound_name):
		return
	var player := AudioStreamPlayer.new()
	player.stream = sounds[sound_name]
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func play_3d(sound_name: String, world_pos: Vector3, parent_node: Node, volume_db: float = 0.0, pitch_scale: float = 1.0, max_distance: float = 95.0) -> void:
	if not sounds.has(sound_name) or parent_node == null or not is_instance_valid(parent_node):
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = sounds[sound_name]
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.max_distance = max_distance
	player.unit_size = 14.0
	parent_node.add_child(player)
	player.global_position = world_pos
	player.finished.connect(player.queue_free)
	player.play()


func _pack_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _make_scrap_clank() -> AudioStreamWAV:
	# Punchy metallic clank-and-wrench double ping
	var dur := 0.24
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env1 := exp(-t * 22.0)
		var env2 := exp(-maxf(t - 0.055, 0.0) * 24.0) if t > 0.055 else 0.0
		var ring1 := sin(TAU * 980.0 * t) * 0.5 + sin(TAU * 1510.0 * t) * 0.35 + sin(TAU * 2420.0 * t) * 0.25
		var ring2 := sin(TAU * 1320.0 * t) * 0.5 + sin(TAU * 2090.0 * t) * 0.35
		data[i] = clampf(ring1 * env1 * 0.65 + ring2 * env2 * 0.55, -1.0, 1.0)
	return _pack_wav(data)


func _make_weld_spark() -> AudioStreamWAV:
	# Sizzling electric arc weld + bolt thunk
	var dur := 0.38
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var crackle := (rng.randf() * 2.0 - 1.0) * (0.6 if rng.randf() > 0.35 else 0.15)
		var buzz := sin(TAU * 120.0 * t) * 0.25 + sin(TAU * 240.0 * t) * 0.15
		var env := sin(minf(t / dur, 1.0) * PI)
		var thunk := sin(TAU * 140.0 * t) * exp(-t * 32.0) * 0.7
		data[i] = clampf((crackle * 0.55 + buzz) * env + thunk, -1.0, 1.0)
	return _pack_wav(data)


func _make_cannon_fire() -> AudioStreamWAV:
	var dur := 0.30
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var freq := lerpf(210.0, 42.0, minf(t / 0.18, 1.0))
		var boom := sin(TAU * freq * t) * exp(-t * 11.0)
		var noise := (rng.randf() * 2.0 - 1.0) * exp(-t * 16.0) * 0.65
		data[i] = clampf((boom + noise) * 0.85, -1.0, 1.0)
	return _pack_wav(data)


func _make_mortar_fire() -> AudioStreamWAV:
	var dur := 0.45
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var thump := sin(TAU * lerpf(135.0, 34.0, minf(t / 0.25, 1.0)) * t) * exp(-t * 8.0)
		var whistle := sin(TAU * lerpf(580.0, 920.0, t / dur) * t) * exp(-t * 4.5) * 0.22
		var puff := (rng.randf() * 2.0 - 1.0) * exp(-t * 12.0) * 0.45
		data[i] = clampf(thump * 0.85 + whistle + puff, -1.0, 1.0)
	return _pack_wav(data)


func _make_explosion() -> AudioStreamWAV:
	var dur := 0.65
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var lp := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var raw := rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, raw, 0.16)
		var rumble := sin(TAU * 48.0 * t) * exp(-t * 4.5) * 0.5
		data[i] = clampf((lp * 1.4 + rumble) * exp(-t * 4.2), -1.0, 1.0)
	return _pack_wav(data)


func _make_nitro_hiss() -> AudioStreamWAV:
	var dur := 0.55
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var prev := 0.0
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var raw := rng.randf() * 2.0 - 1.0
		var hp := raw - prev * 0.75
		prev = raw
		var whoosh := sin(TAU * lerpf(180.0, 420.0, t / dur) * t) * 0.2
		var env := minf(t * 12.0, 1.0) * exp(-maxf(t - 0.12, 0.0) * 3.8)
		data[i] = clampf((hp * 0.55 + whoosh) * env, -1.0, 1.0)
	return _pack_wav(data)


func _make_flare_pop() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var pop := sin(TAU * lerpf(620.0, 180.0, minf(t / 0.08, 1.0)) * t) * exp(-t * 28.0)
		var fizz := (rng.randf() * 2.0 - 1.0) * exp(-t * 9.0) * 0.4
		data[i] = clampf(pop * 0.75 + fizz, -1.0, 1.0)
	return _pack_wav(data)


func _make_dry_clatter() -> AudioStreamWAV:
	# Empty weapon rack clattering dry
	var dur := 0.14
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var click1 := sin(TAU * 420.0 * t) * exp(-t * 45.0)
		var click2 := sin(TAU * 310.0 * t) * exp(-maxf(t - 0.045, 0.0) * 50.0) if t > 0.045 else 0.0
		data[i] = clampf((click1 + click2) * 0.7, -1.0, 1.0)
	return _pack_wav(data)


func _make_armor_shatter() -> AudioStreamWAV:
	var dur := 0.36
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var clang := (sin(TAU * 520.0 * t) + sin(TAU * 790.0 * t) * 0.7 + sin(TAU * 1190.0 * t) * 0.5) * exp(-t * 10.0)
		var crunch := (rng.randf() * 2.0 - 1.0) * exp(-t * 14.0) * 0.5
		data[i] = clampf((clang * 0.45 + crunch), -1.0, 1.0)
	return _pack_wav(data)


func _make_harpoon_zip() -> AudioStreamWAV:
	var dur := 0.25
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var f := lerpf(320.0, 1400.0, t / dur)
		data[i] = sin(TAU * f * t) * exp(-t * 7.5) * 0.6
	return _pack_wav(data)


func _make_turret_lock() -> AudioStreamWAV:
	var dur := 0.22
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var pulse := 1.0 if fmod(t, 0.07) < 0.04 else 0.0
		data[i] = sin(TAU * 1180.0 * t) * pulse * 0.45
	return _pack_wav(data)


func _make_stamp() -> AudioStreamWAV:
	var dur := 0.16
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var thud := sin(TAU * 95.0 * t) * exp(-t * 25.0)
		var grit := (rng.randf() * 2.0 - 1.0) * exp(-t * 32.0) * 0.35
		data[i] = clampf(thud * 0.8 + grit, -1.0, 1.0)
	return _pack_wav(data)


func _make_beep(freq: float, dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		data[i] = sin(TAU * freq * t) * exp(-t * 6.0) * 0.45
	return _pack_wav(data)


func _make_engine_loop() -> AudioStreamWAV:
	# Gritty V8 wasteland rumble loop
	var dur := 0.5
	var n := int(dur * SAMPLE_RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var base := sin(TAU * 52.0 * t) * 0.45
		var harm1 := sin(TAU * 104.0 * t) * 0.28
		var harm2 := sin(TAU * 156.0 * t) * 0.15
		var chop := 0.8 + 0.2 * sin(TAU * 16.0 * t)
		data[i] = clampf((base + harm1 + harm2) * chop * 0.5, -1.0, 1.0)
	return _pack_wav(data, true)
