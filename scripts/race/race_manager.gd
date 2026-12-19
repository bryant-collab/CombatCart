class_name RaceManager
extends Node3D

signal race_finished

var track: TrackBuilder = null
var karts: Array[WarKart] = []
var local_kart: WarKart = null
var camera: Camera3D = null

var projectiles: Array[WastelandHazards.ScrapProjectile] = []
var mortars: Array[WastelandHazards.MortarShell] = []
var hazards: Array[WastelandHazards.PersistentHazard] = []
var pickups: Array[WastelandHazards.ScrapPickup] = []
var turrets: Array[WastelandHazards.ScavengerTurret] = []
var dust_fronts: Array[WastelandHazards.DustFrontHazard] = []
var fragile_bridges: Array[WastelandHazards.FragileBridge] = []
var chained_gates: Array[WastelandHazards.ChainedGate] = []
var flame_geysers: Array[WastelandHazards.FlameGeyserHazard] = []

var target_laps: int = 3
var countdown: float = 3.2
var _last_countdown_int: int = 4
var race_active: bool = false
var race_time: float = 0.0
var finish_order: Array[int] = []
var _post_finish_timer: float = -1.0
var _net_sync_timer: float = 0.0

# Anti-abuse diminishing returns: "attacker_victim" -> last_hit_time
var _recent_hits: Dictionary = {}

# Minimal gritty HUD nodes (no floating score popups, no radial threat arcs)
var _hud_layer: CanvasLayer = null
var _lbl_pos: Label = null
var _lbl_lap: Label = null
var _lbl_speed: Label = null
var _lbl_scrap: Label = null
var _lbl_weapons: Label = null
var _lbl_contracts: Label = null
var _lbl_banner: Label = null
var _lbl_alert: Label = null
var _alert_timer: float = 0.0


func _ready() -> void:
	var track_data := GameState.get_current_track()
	target_laps = track_data.get("laps", 3)

	track = TrackBuilder.new()
	add_child(track)
	track.build_track(track_data)

	_spawn_track_hazards_and_caches()
	_spawn_karts()
	_setup_camera()
	_build_hud()

	NetworkManager.kart_state_received.connect(_on_remote_kart_state)
	NetworkManager.weapon_fired_remote.connect(_on_remote_weapon_fired)


func _exit_tree() -> void:
	if NetworkManager.kart_state_received.is_connected(_on_remote_kart_state):
		NetworkManager.kart_state_received.disconnect(_on_remote_kart_state)
	if NetworkManager.weapon_fired_remote.is_connected(_on_remote_weapon_fired):
		NetworkManager.weapon_fired_remote.disconnect(_on_remote_weapon_fired)


func _spawn_track_hazards_and_caches() -> void:
	# 5 Awakening Scavenger Turrets distributed across the 2x circuit (Trailblazer hazard!)
	for frac in [0.18, 0.37, 0.56, 0.75, 0.90]:
		var idx := int(TrackBuilder.SAMPLE_COUNT * frac) % TrackBuilder.SAMPLE_COUNT
		var side := 1.0 if int(frac * 100) % 2 == 0 else -1.0
		var pos := track.get_sample_position(idx) + track.get_sample_right(idx) * (TrackBuilder.ROAD_WIDTH * 0.62) * side
		var t := WastelandHazards.ScavengerTurret.new()
		t.setup(pos)
		add_child(t)
		turrets.append(t)

	# 4 Sandstorm / Dust Fronts across the extended circuit (Trailblazer hazard!)
	for frac in [0.14, 0.43, 0.68, 0.87]:
		var idx := int(TrackBuilder.SAMPLE_COUNT * frac) % TrackBuilder.SAMPLE_COUNT
		var tang := track.get_sample_tangent(idx)
		var df := WastelandHazards.DustFrontHazard.new()
		df.setup(track.get_sample_position(idx), atan2(tang.x, tang.z))
		add_child(df)
		dust_fronts.append(df)

	# 2 Fragile Salt-Crust Bridges (crack under leader or collapse under Bridge-Buster Mortar!)
	for br_idx in track.bridge_sample_indices:
		var br_pos := track.get_sample_position(br_idx)
		var br_tang := track.get_sample_tangent(br_idx)
		var br_right := track.get_sample_right(br_idx)
		var br_up := track.get_sample_up(br_idx)
		var br_basis := Basis(-br_right, br_up, br_tang).orthonormalized()
		var bridge := WastelandHazards.FragileBridge.new()
		bridge.setup(br_pos + br_up * 0.04, atan2(br_tang.x, br_tang.z), br_basis)
		add_child(bridge)
		fragile_bridges.append(bridge)

	# 2 Chained Shortcut Gates (permanently breached by Shortcut Breacher or Mortar!)
	for gate_idx in track.gate_sample_indices:
		var gate_tang := track.get_sample_tangent(gate_idx)
		var gate_right := track.get_sample_right(gate_idx)
		var gate_up := track.get_sample_up(gate_idx)
		var gate_pos := track.get_sample_position(gate_idx) - gate_right * 10.0
		var gate_basis := Basis(-gate_right, gate_up, gate_tang).orthonormalized()
		var gate := WastelandHazards.ChainedGate.new()
		gate.setup(gate_pos, atan2(gate_tang.x, gate_tang.z), gate_basis)
		add_child(gate)
		chained_gates.append(gate)

	# 4 Roadside Refinery Flame Geysers (rhythmic erupting exhaust jets!)
	for gd in track.geyser_spawn_data:
		var fg := WastelandHazards.FlameGeyserHazard.new()
		fg.setup(gd["pos"], float(gd["yaw"]), gd["right"], float(gd["side"]), float(gd["phase"]))
		add_child(fg)
		flame_geysers.append(fg)

	# Untouched Scrap Caches on risky Trailblazer edges + aerial jump-apex cache
	for cpos in track.trailblazer_caches_positions:
		_spawn_scrap_pickup(cpos, 45, true)

	# Shortcut Scrap Caches behind the Chained Gates
	for spos in track.shortcut_caches_positions:
		_spawn_scrap_pickup(spos, 50, true)


func _spawn_karts() -> void:
	var pids := GameState.players.keys()
	pids.sort()
	for i in range(pids.size()):
		var pid: int = pids[i]
		var profile: Dictionary = GameState.players[pid]
		var k := WarKart.new()
		var is_local := (pid == GameState.local_player_id)
		add_child(k)
		k.setup(profile, is_local, false)
		k.global_transform = track.get_spawn_transform(i)
		k.track_sample_idx = track.get_closest_sample_index(k.global_position)
		k.max_sample_reached = 0
		k.weapon_fired.connect(_on_kart_weapon_fired)
		k.flare_deployed.connect(_on_kart_flare_deployed)
		k.stunt_completed.connect(_on_kart_stunt_completed)
		karts.append(k)
		if is_local:
			local_kart = k


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.far = 1200.0
	add_child(camera)
	if local_kart != null:
		camera.global_position = local_kart.global_position + local_kart.global_transform.basis.z * 10.5 + Vector3(0, 5.0, 0)
		camera.look_at(local_kart.global_position + Vector3(0, 1.5, 0), Vector3.UP)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	# Top-left framed steel telemetry plate (Position, Lap, Scrap Wallet)
	var tl_panel := PanelContainer.new()
	tl_panel.position = Vector2(20, 18)
	tl_panel.add_theme_stylebox_override("panel", WastelandUI.make_hud_panel_style(WastelandUI.COL_ACCENT))
	_hud_layer.add_child(tl_panel)

	var top_left := VBoxContainer.new()
	top_left.add_theme_constant_override("separation", 2)
	tl_panel.add_child(top_left)

	_lbl_pos = _make_hud_label(34, Color(0.98, 0.72, 0.22))
	_lbl_lap = _make_hud_label(18, Color(0.92, 0.88, 0.80))
	_lbl_scrap = _make_hud_label(20, Color(1.0, 0.82, 0.26))
	top_left.add_child(_lbl_pos)
	top_left.add_child(_lbl_lap)
	top_left.add_child(_lbl_scrap)

	# Warlord Contracts framed plate (top-right)
	var tr_panel := PanelContainer.new()
	tr_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_panel.position = Vector2(-360, 18)
	tr_panel.custom_minimum_size = Vector2(340, 0)
	tr_panel.add_theme_stylebox_override("panel", WastelandUI.make_hud_panel_style(WastelandUI.COL_BORDER))
	_hud_layer.add_child(tr_panel)

	_lbl_contracts = _make_hud_label(14, Color(0.94, 0.86, 0.70))
	_lbl_contracts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr_panel.add_child(_lbl_contracts)

	# Bottom-right framed Speedometer + Hardpoint Weapons plate
	var br_panel := PanelContainer.new()
	br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_panel.position = Vector2(-415, -152)
	br_panel.custom_minimum_size = Vector2(395, 0)
	br_panel.add_theme_stylebox_override("panel", WastelandUI.make_hud_panel_style(WastelandUI.COL_BORDER))
	_hud_layer.add_child(br_panel)

	var bot_right := VBoxContainer.new()
	bot_right.add_theme_constant_override("separation", 4)
	br_panel.add_child(bot_right)

	_lbl_speed = _make_hud_label(28, Color(0.98, 0.92, 0.82))
	_lbl_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_weapons = _make_hud_label(14, Color(0.90, 0.84, 0.74))
	_lbl_weapons.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bot_right.add_child(_lbl_speed)
	bot_right.add_child(_lbl_weapons)

	# Center Countdown / Race Event Banner
	_lbl_banner = _make_hud_label(56, Color(1.0, 0.65, 0.15))
	_lbl_banner.set_anchors_preset(Control.PRESET_CENTER)
	_lbl_banner.position = Vector2(-300, -120)
	_lbl_banner.custom_minimum_size = Vector2(600, 90)
	_lbl_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(_lbl_banner)

	# Subtle Wasteland Event Line (top-center)
	_lbl_alert = _make_hud_label(18, Color(1.0, 0.78, 0.3))
	_lbl_alert.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_alert.position = Vector2(-300, 22)
	_lbl_alert.custom_minimum_size = Vector2(600, 40)
	_lbl_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_layer.add_child(_lbl_alert)


func _make_hud_label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04, 0.92))
	l.add_theme_constant_override("outline_size", 5)
	return l


func _show_alert(msg: String) -> void:
	_lbl_alert.text = msg
	_alert_timer = 2.4


func _process(dt: float) -> void:
	if _alert_timer > 0.0:
		_alert_timer -= dt
		if _alert_timer <= 0.0:
			_lbl_alert.text = ""

	# Countdown phase
	if not race_active:
		countdown -= dt
		var c_int := int(ceil(countdown))
		if c_int != _last_countdown_int and c_int > 0:
			_last_countdown_int = c_int
			_lbl_banner.text = str(c_int)
			AudioEngine.play_2d("countdown_beep", -4.0)
		if countdown <= 0.0:
			race_active = true
			_lbl_banner.text = "WITNESS ME!"
			AudioEngine.play_2d("countdown_go", -3.0)
			get_tree().create_timer(1.1).timeout.connect(func() -> void:
				if is_instance_valid(_lbl_banner):
					_lbl_banner.text = ""
			)
	else:
		race_time += dt

	# Step karts
	for k in karts:
		if k.is_local_player or k.is_bot or not NetworkManager.is_network_active():
			k.step_race(dt, track, race_active, karts, hazards)
		if race_active and not k.finished and k.lap > target_laps:
			_mark_kart_finished(k)

	# Network sync for local kart
	if NetworkManager.is_network_active() and local_kart != null:
		_net_sync_timer += dt
		if _net_sync_timer >= 0.05:
			_net_sync_timer = 0.0
			NetworkManager.send_kart_state({
				"pos": local_kart.global_position,
				"rot_y": local_kart.rotation.y,
				"speed": local_kart.speed,
				"lap": local_kart.lap,
				"progress": local_kart.total_progress,
			})

	_update_placements()
	_handle_kart_collisions()
	_step_projectiles(dt)
	_step_mortars(dt)
	_step_hazards(dt)
	_step_pickups(dt)
	_step_trailblazer_world(dt)
	_update_camera(dt)
	_update_hud()

	# Post-finish countdown before transitioning to Scrapyard Receipt
	if _post_finish_timer > 0.0:
		_post_finish_timer -= dt
		if _post_finish_timer <= 0.0:
			_finalize_race()


func _update_placements() -> void:
	var sorted := karts.duplicate()
	sorted.sort_custom(func(a: WarKart, b: WarKart) -> bool:
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.total_progress > b.total_progress
	)
	for i in range(sorted.size()):
		sorted[i].placement = i + 1


func _get_leader_kart() -> WarKart:
	for k in karts:
		if k.placement == 1 and not k.finished:
			return k
	return null


func _handle_kart_collisions() -> void:
	for i in range(karts.size()):
		for j in range(i + 1, karts.size()):
			var a := karts[i]
			var b := karts[j]
			var delta := b.global_position - a.global_position
			delta.y = 0.0
			var dist := delta.length()
			if dist < 2.9 and dist > 0.01:
				var push := delta.normalized() * (2.9 - dist) * 0.55
				a.global_position -= push
				b.global_position += push

				# Ram check (especially deadly with Spiked Bulldozer Plow!)
				var a_plow: bool = a.loadout.get("front", "") == "spiked_plow"
				var b_plow: bool = b.loadout.get("front", "") == "spiked_plow"
				if a_plow and a.speed > b.speed + 5.0:
					_apply_combat_hit(a, b, "spiked_plow", true)
				elif b_plow and b.speed > a.speed + 5.0:
					_apply_combat_hit(b, a, "spiked_plow", true)


func _on_kart_weapon_fired(kart: WarKart, slot: String, weapon_id: String, muzzle_pos: Vector3, fire_dir: Vector3) -> void:
	if kart.is_local_player and NetworkManager.is_network_active():
		NetworkManager.send_weapon_fired(slot, muzzle_pos, fire_dir, weapon_id)
	_spawn_weapon_effect(kart, slot, weapon_id, muzzle_pos, fire_dir)


func _on_remote_weapon_fired(peer_id: int, slot: String, pos: Vector3, dir: Vector3, weapon_id: String) -> void:
	var shooter := _find_kart(peer_id)
	if shooter != null:
		_spawn_weapon_effect(shooter, slot, weapon_id, pos, dir)


func _spawn_weapon_effect(kart: WarKart, _slot: String, weapon_id: String, muzzle_pos: Vector3, fire_dir: Vector3) -> void:
	var item := ItemCatalog.get_item(weapon_id)
	var col: Color = item.get("color", Color(1.0, 0.5, 0.1))

	match weapon_id:
		"scrap_cannon", "sawblade_ram", "shortcut_breacher":
			var proj := WastelandHazards.ScrapProjectile.new()
			var spd := 74.0 if weapon_id == "scrap_cannon" else 62.0
			proj.setup(kart.player_id, weapon_id, muzzle_pos, fire_dir, spd, col)
			add_child(proj)
			projectiles.append(proj)
			AudioEngine.play_3d("cannon_fire", muzzle_pos, self, -2.0, randf_range(0.92, 1.08), 85.0)

		"grinder_harpoon":
			var proj := WastelandHazards.ScrapProjectile.new()
			proj.setup(kart.player_id, weapon_id, muzzle_pos, fire_dir, 86.0, col)
			proj.homing_target = _find_target_ahead(kart, 48.0)
			proj.turn_rate = 6.0
			add_child(proj)
			projectiles.append(proj)
			AudioEngine.play_3d("harpoon_zip", muzzle_pos, self, -2.0, 1.0, 75.0)

		"thunder_spears":
			var proj := WastelandHazards.ScrapProjectile.new()
			proj.setup(kart.player_id, weapon_id, muzzle_pos + Vector3(0, 1.0, 0), fire_dir, 66.0, col)
			proj.homing_target = _find_target_ahead(kart, 70.0)
			proj.turn_rate = 5.2
			add_child(proj)
			projectiles.append(proj)
			AudioEngine.play_3d("mortar_fire", muzzle_pos, self, -2.0, 1.15, 85.0)

		"bridge_mortar":
			var shell := WastelandHazards.MortarShell.new()
			shell.setup(kart.player_id, weapon_id, muzzle_pos, fire_dir)
			add_child(shell)
			mortars.append(shell)
			AudioEngine.play_3d("mortar_fire", muzzle_pos, self, 0.0, 0.9, 95.0)

		"napalm_tanker":
			var yaw := atan2(fire_dir.x, fire_dir.z)
			var drop_pos := kart.global_position - fire_dir * 4.5
			var h := WastelandHazards.PersistentHazard.new()
			h.setup(kart.player_id, "napalm_wall", drop_pos, yaw)
			add_child(h)
			hazards.append(h)
			AudioEngine.play_3d("explosion", drop_pos, self, -1.0, 0.85, 95.0)
			_show_alert("NAPALM FIRE WALL IGNITED!")

		"oil_slick", "mine_dropper", "smoke_screen":
			var h_type := "oil_slick" if weapon_id == "oil_slick" else ("mine" if weapon_id == "mine_dropper" else "smoke")
			var h := WastelandHazards.PersistentHazard.new()
			h.setup(kart.player_id, h_type, muzzle_pos, kart.rotation.y)
			add_child(h)
			hazards.append(h)
			AudioEngine.play_3d("flare_pop", muzzle_pos, self, -4.0, 0.8, 65.0)


func _on_kart_flare_deployed(kart: WarKart) -> void:
	# Break lock-on for any homing projectile or turret targeting this kart!
	var deflected_any := false
	for p in projectiles:
		if is_instance_valid(p) and p.homing_target == kart and not p.deflected:
			p.deflected = true
			p.homing_target = null
			p.velocity = (p.velocity.normalized() + Vector3(randf_range(-0.6, 0.6), 0.45, randf_range(-0.6, 0.6))).normalized() * p.velocity.length()
			deflected_any = true
	for t in turrets:
		if is_instance_valid(t) and t.locked_target == kart:
			t.locked_target = null
			t.lock_timer = 0.0
			t.fire_cooldown = 3.0
			deflected_any = true

	if deflected_any:
		_award_scrap(kart, "deflections", 30, "deflection_count")
		if kart.is_local_player:
			_show_alert("FLARE DEFLECTION! +$30 SCRAP")


func _on_kart_stunt_completed(kart: WarKart, stunt_name: String) -> void:
	_award_scrap(kart, "stunts", 20, "stunt_count")
	if kart.is_local_player:
		_show_alert("WITNESS ME! %s +$20" % stunt_name.to_upper())


func _step_projectiles(dt: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p := projectiles[i]
		if not is_instance_valid(p) or not p.step(dt):
			if is_instance_valid(p):
				p.queue_free()
			projectiles.remove_at(i)
			continue

		var hit_something := false

		# Check Chained Shortcut Gate breach!
		for gate in chained_gates:
			if is_instance_valid(gate) and not gate.breached:
				if p.global_position.distance_to(gate.global_position) < gate.radius:
					if p.is_breacher or p.weapon_id == "thunder_spears":
						gate.breach()
						AudioEngine.play_3d("explosion", gate.global_position, self, 0.0, 0.9, 100.0)
						var shooter := _find_kart(p.owner_id)
						if shooter != null:
							_award_scrap(shooter, "trailblazer", 50, "hazard_clear_count")
						_show_alert("SHORTCUT GATE BREACHED!")
						hit_something = true
						break

		# Check Scavenger Turret destruction (Trailblazer clear!)
		if not hit_something and not p.is_turret_shot:
			for t in turrets:
				if is_instance_valid(t) and t.alive:
					if p.global_position.distance_to(t.global_position + Vector3(0, 3.0, 0)) < 4.5:
						t.destroy()
						WastelandVFX.spawn_explosion(self, t.global_position + Vector3(0, 2.8, 0), 1.4, true)
						AudioEngine.play_3d("explosion", t.global_position, self, 0.0, 0.95, 100.0)
						var shooter := _find_kart(p.owner_id)
						if shooter != null:
							_award_scrap(shooter, "trailblazer", 45, "hazard_clear_count")
						_scatter_vulture_salvage(t.global_position, 3)
						_show_alert("SCAVENGER TURRET DESTROYED!")
						hit_something = true
						break

		# Check Kart hits
		if not hit_something:
			for k in karts:
				if k.player_id == p.owner_id:
					continue
				if p.global_position.distance_to(k.global_position + Vector3(0, 1.0, 0)) < p.radius + 1.5:
					if k.flare_shield_timer > 0.0 and (p.homing_target == k or p.is_turret_shot):
						p.deflected = true
						_award_scrap(k, "deflections", 30, "deflection_count")
						if k.is_local_player:
							_show_alert("FLARE DEFLECTION! +$30")
					else:
						var attacker := _find_kart(p.owner_id)
						if p.is_harpoon and attacker != null:
							# Grinder Harpoon slingshots attacker past victim!
							attacker.harpoon_boost_timer = 1.35
							if attacker.is_local_player:
								_show_alert("HARPOON SLINGSHOT!")
						_apply_combat_hit(attacker, k, p.weapon_id, true)
						WastelandVFX.spawn_explosion(self, k.global_position + Vector3(0, 1.1, 0), 0.95, true)
					hit_something = true
					break

		if hit_something:
			p.queue_free()
			projectiles.remove_at(i)


func _step_mortars(dt: float) -> void:
	for i in range(mortars.size() - 1, -1, -1):
		var m := mortars[i]
		if not is_instance_valid(m):
			mortars.remove_at(i)
			continue
		var surf_y: float = track.get_road_surface(m.global_position)["height"]
		if not m.step(dt, surf_y):
			var impact := Vector3(m.global_position.x, surf_y, m.global_position.z)
			WastelandVFX.spawn_explosion(self, impact + Vector3(0, 0.4, 0), 1.75, true)
			AudioEngine.play_3d("explosion", impact, self, 1.0, 0.78, 120.0)

			# Leave persistent crater across all remaining laps!
			var crater := WastelandHazards.PersistentHazard.new()
			crater.setup(m.owner_id, "crater", impact)
			add_child(crater)
			hazards.append(crater)

			# Collapse nearby Fragile Bridge!
			for br in fragile_bridges:
				if is_instance_valid(br) and not br.collapsed and impact.distance_to(br.global_position) < 16.0:
					br.collapse()
					_show_alert("BRIDGE-BUSTER COLLAPSED THE VIADUCT!")

			# Also breach nearby Chained Gate!
			for gate in chained_gates:
				if is_instance_valid(gate) and not gate.breached and impact.distance_to(gate.global_position) < 14.0:
					gate.breach()
					_show_alert("SHORTCUT GATE BLASTED OPEN!")

			# Splash damage to nearby karts
			var attacker := _find_kart(m.owner_id)
			for k in karts:
				if k.global_position.distance_to(impact) < 8.0 and k.player_id != m.owner_id:
					_apply_combat_hit(attacker, k, "bridge_mortar", true)

			m.queue_free()
			mortars.remove_at(i)


func _step_hazards(dt: float) -> void:
	for i in range(hazards.size() - 1, -1, -1):
		var h := hazards[i]
		if not is_instance_valid(h) or not h.step(dt):
			if is_instance_valid(h):
				h.queue_free()
			hazards.remove_at(i)
			continue
		if h.armed_delay > 0.0:
			continue

		for k in karts:
			if k.global_position.distance_to(h.global_position) < h.radius:
				if h.hazard_type == "smoke":
					# Smoke breaks turret lock-on for karts inside
					for t in turrets:
						if is_instance_valid(t) and t.locked_target == k:
							t.locked_target = null
							t.lock_timer = 0.0
					continue
				if k.player_id == h.owner_id and h.hazard_type != "crater":
					continue
				if k.invuln_timer > 0.0:
					continue

				if h.hazard_type == "crater":
					k.slow_timer = maxf(k.slow_timer, 1.3)
					if k.player_id != h.owner_id:
						_pay_chaos_royalty(h.owner_id, 18)
				elif h.hazard_type == "oil_slick":
					k.spinout_timer = maxf(k.spinout_timer, 0.75)
					k.invuln_timer = 2.0
					_pay_chaos_royalty(h.owner_id, 22)
				elif h.hazard_type == "napalm_wall":
					var res := k.take_hit(false)
					if not res["blocked_by_invuln"]:
						_pay_chaos_royalty(h.owner_id, 25)
				elif h.hazard_type == "mine":
					var res := k.take_hit(true)
					WastelandVFX.spawn_explosion(self, h.global_position + Vector3(0, 0.5, 0), 1.25, true)
					if not res["blocked_by_invuln"]:
						_pay_chaos_royalty(h.owner_id, 28)
						_scatter_vulture_salvage(k.global_position, 2)
					h.active = false
					break


func _step_pickups(dt: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk := pickups[i]
		if not is_instance_valid(pk) or not pk.step(dt):
			if is_instance_valid(pk):
				pk.queue_free()
			pickups.remove_at(i)
			continue
		if pk.collected:
			continue
		for k in karts:
			if k.global_position.distance_to(pk.global_position) < 4.5:
				pk.collected = true
				pk.vacuum_target = k
				_award_scrap(k, "salvage", pk.value, "salvage_count")
				break


func _step_trailblazer_world(dt: float) -> void:
	var leader := _get_leader_kart()

	# Awakening Scavenger Turrets lock onto 1st place!
	for t in turrets:
		if is_instance_valid(t) and t.update_turret(dt, leader):
			if leader != null:
				var muzzle := t.global_position + Vector3(0, 4.4, 0)
				var dir := (leader.global_position + Vector3(0, 0.8, 0) - muzzle).normalized()
				var rocket := WastelandHazards.ScrapProjectile.new()
				rocket.setup(0, "turret_rocket", muzzle, dir, 56.0, Color(1.0, 0.25, 0.1))
				rocket.homing_target = leader
				rocket.turn_rate = 3.4
				rocket.is_turret_shot = true
				add_child(rocket)
				projectiles.append(rocket)
				AudioEngine.play_3d("mortar_fire", muzzle, self, -2.0, 1.2, 90.0)

	# Sandstorm / Dust Fronts: 1st place blasts through for Trailblazer Scrap + slipstream!
	for df in dust_fronts:
		if not is_instance_valid(df):
			continue
		df.step(dt)
		for k in karts:
			if k.global_position.distance_to(df.global_position) < df.radius:
				if k == leader and df.cleared_cooldown <= 0.0:
					df.cleared_cooldown = 7.0
					k.slipstream_timer = maxf(k.slipstream_timer, 2.0)
					_award_scrap(k, "trailblazer", 25, "hazard_clear_count")
					if k.is_local_player:
						_show_alert("TRAILBLAZER DUST CLEAR! +$25")
				elif k != leader and not k.loadout.get("knobby_tires", false):
					k.slow_timer = maxf(k.slow_timer, 0.45)

	# Fragile Bridges: crack under leader, slow everyone if collapsed
	for br in fragile_bridges:
		if not is_instance_valid(br):
			continue
		for k in karts:
			if k.global_position.distance_to(br.global_position) < br.radius:
				if k == leader and not br.cracked:
					br.crack()
				if br.collapsed and k.grounded:
					k.slow_timer = maxf(k.slow_timer, 1.4)

	# Roadside Flame Geysers: rhythmic refinery exhaust jets across half the road
	for fg in flame_geysers:
		if not is_instance_valid(fg):
			continue
		fg.step(dt)
		if fg.erupting:
			for k in karts:
				if k.invuln_timer <= 0.0 and fg.is_hitting_point(k.global_position + Vector3(0, 0.8, 0)):
					k.take_hit(false)
					WastelandVFX.spawn_explosion(self, k.global_position + Vector3(0, 1.0, 0), 0.8, true)
					if k.is_local_player:
						_show_alert("REFINERY FLAME GEYSER HIT!")


func _apply_combat_hit(attacker: WarKart, victim: WarKart, _weapon_id: String, knock_spin: bool) -> void:
	var res := victim.take_hit(knock_spin)
	if res["blocked_by_invuln"]:
		return

	if res["absorbed_by_armor"]:
		# Victim bought Armor -> small Deflection rebate!
		_award_scrap(victim, "deflections", 20, "deflection_count")

	if attacker == null:
		return

	# Anti-abuse guardrail: diminishing returns on hitting the same rival within 8s
	var pair_key := "%d_%d" % [attacker.player_id, victim.player_id]
	var last_t: float = _recent_hits.get(pair_key, -99.0)
	var mult := 0.4 if (race_time - last_t) < 8.0 else 1.0
	_recent_hits[pair_key] = race_time

	attacker.hit_streak += 1
	var base_hit := int(round(25.0 * mult))
	_award_scrap(attacker, "hits", base_hit, "hit_count")

	if res["armor_stripped"]:
		_award_scrap(attacker, "armor_strips", int(round(35.0 * mult)), "armor_strip_count")
		_scatter_vulture_salvage(victim.global_position, 2)
	else:
		_scatter_vulture_salvage(victim.global_position, 1)

	# Leader & Streak Bounties (funnel Scrap to challengers!)
	if victim.placement == 1 or victim.hit_streak >= 2:
		var bounty := int(round(20.0 * mult))
		_award_scrap(attacker, "bounties", bounty, "")


func _pay_chaos_royalty(owner_id: int, amount: int) -> void:
	var owner_kart := _find_kart(owner_id)
	if owner_kart != null:
		_award_scrap(owner_kart, "royalties", amount, "")


func _scatter_vulture_salvage(center: Vector3, count: int) -> void:
	for _i in range(count):
		var offset := Vector3(randf_range(-3.5, 3.5), 0.75, randf_range(-3.5, 3.5))
		_spawn_scrap_pickup(center + offset, 18, false)


func _spawn_scrap_pickup(pos: Vector3, value: int, is_cache: bool) -> void:
	var pk := WastelandHazards.ScrapPickup.new()
	pk.setup(pos, value, is_cache)
	add_child(pk)
	pickups.append(pk)


func _award_scrap(kart: WarKart, category: String, amount: int, metric_key: String) -> void:
	if amount <= 0 or not GameState.players.has(kart.player_id):
		return
	var p: Dictionary = GameState.players[kart.player_id]
	var rec: Dictionary = p["receipt"]
	p["scrap"] += amount
	rec[category] = rec.get(category, 0) + amount
	rec["total"] = rec.get("total", 0) + amount
	if metric_key != "":
		rec[metric_key] = rec.get(metric_key, 0) + 1
	kart.notify_scrap_gained(amount)

	# Update Warlord Contracts
	if metric_key != "":
		var contract_metric := _map_receipt_metric_to_contract(metric_key)
		for c in p["contracts"]:
			if not c["completed"] and c["metric"] == contract_metric:
				c["progress"] += 1
				if c["progress"] >= c["target"]:
					c["completed"] = true
					var reward: int = c["reward"]
					p["scrap"] += reward
					rec["contracts"] += reward
					rec["total"] += reward
					kart.notify_scrap_gained(reward)
					if kart.is_local_player:
						_show_alert("WARLORD CONTRACT COMPLETE: %s (+$%d)" % [c["title"].to_upper(), reward])


func _map_receipt_metric_to_contract(metric_key: String) -> String:
	match metric_key:
		"hit_count": return "hits"
		"armor_strip_count": return "armor_strips"
		"salvage_count": return "salvage_count"
		"hazard_clear_count": return "hazard_clears"
		"deflection_count": return "deflections"
		"stunt_count": return "stunts"
		_: return ""


func _mark_kart_finished(kart: WarKart) -> void:
	kart.finished = true
	kart.finish_time = race_time
	finish_order.append(kart.player_id)
	if kart.is_local_player:
		_lbl_banner.text = "FINISHED #%d!" % finish_order.size()
		AudioEngine.play_2d("stamp", -2.0)
		_post_finish_timer = 2.6


func _finalize_race() -> void:
	# Assign final placements to any unfinished bots by current progress
	var remaining := karts.duplicate()
	remaining.sort_custom(func(a: WarKart, b: WarKart) -> bool:
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.total_progress > b.total_progress
	)

	for i in range(remaining.size()):
		var k: WarKart = remaining[i]
		var place := i + 1
		var pts: int = GameState.CUP_POINTS_TABLE[mini(place - 1, GameState.CUP_POINTS_TABLE.size() - 1)]
		var p: Dictionary = GameState.players[k.player_id]
		p["cup_points"] += pts
		p["loadout"] = k.loadout.duplicate(true)
		p["receipt"]["placement"] = place
		p["receipt"]["cup_points_gained"] = pts
		p["receipt"]["finished"] = k.finished or true

	race_finished.emit()


func _find_kart(pid: int) -> WarKart:
	for k in karts:
		if k.player_id == pid:
			return k
	return null


func _find_target_ahead(shooter: WarKart, max_dist: float) -> WarKart:
	var best: WarKart = null
	var best_d := max_dist
	var fwd := (-shooter.global_transform.basis.z).normalized()
	for k in karts:
		if k == shooter or k.finished:
			continue
		var delta := k.global_position - shooter.global_position
		var d := delta.length()
		if d < best_d and delta.normalized().dot(fwd) > 0.35:
			best_d = d
			best = k
	return best


func _on_remote_kart_state(peer_id: int, state: Dictionary) -> void:
	var k := _find_kart(peer_id)
	if k == null or k.is_local_player:
		return
	k.global_position = k.global_position.lerp(state.get("pos", k.global_position), 0.45)
	k.rotation.y = lerp_angle(k.rotation.y, state.get("rot_y", k.rotation.y), 0.45)
	k.speed = state.get("speed", k.speed)
	k.lap = state.get("lap", k.lap)
	k.total_progress = state.get("progress", k.total_progress)


func _update_camera(dt: float) -> void:
	if camera == null or local_kart == null:
		return
	var back := local_kart.global_transform.basis.z
	back.y = 0.0
	if back.length_squared() > 0.001:
		back = back.normalized()
	else:
		back = Vector3.BACK
	var desired_pos := local_kart.global_position + back * 10.6 + Vector3(0, 5.0, 0)
	camera.global_position = camera.global_position.lerp(desired_pos, clampf(dt * 8.5, 0.0, 1.0))
	var look_pt := local_kart.global_position - back * 5.2 + Vector3(0, 1.45, 0)
	camera.look_at(look_pt, Vector3.UP)
	var is_boosting := local_kart.nitro_active_timer > 0.0 or local_kart.harpoon_boost_timer > 0.0 or local_kart.boost_pad_timer > 0.0
	var target_fov := 83.0 if is_boosting else 72.0
	camera.fov = lerpf(camera.fov, target_fov, clampf(dt * 6.0, 0.0, 1.0))


func _update_hud() -> void:
	if local_kart == null:
		return
	var suffix := "ST" if local_kart.placement == 1 else ("ND" if local_kart.placement == 2 else ("RD" if local_kart.placement == 3 else "TH"))
	var trail_tag := "  [TRAILBLAZER]" if local_kart.placement == 1 else ""
	_lbl_pos.text = "%d%s / %d%s" % [local_kart.placement, suffix, karts.size(), trail_tag]
	_lbl_lap.text = "LAP %d / %d  —  %s" % [mini(local_kart.lap, target_laps), target_laps, GameState.get_current_track()["name"].to_upper()]

	var p: Dictionary = GameState.players[local_kart.player_id]
	_lbl_scrap.text = "SCRAP HOPPER: $%d" % p["scrap"]
	_lbl_speed.text = "%d KM/H" % int(absf(local_kart.speed) * 3.6)

	var lo := local_kart.loadout
	var f_txt := _fmt_slot("%s FRONT" % ControlsManager.format_hud_prompt("fire_front"), lo.get("front", ""), lo.get("front_ammo", 0))
	var r_txt := _fmt_slot("%s REAR" % ControlsManager.format_hud_prompt("fire_rear"), lo.get("rear", ""), lo.get("rear_ammo", 0))
	var t_txt := _fmt_slot("%s ROOF" % ControlsManager.format_hud_prompt("fire_roof"), lo.get("roof", ""), lo.get("roof_ammo", 0))
	var nitro_key := ControlsManager.format_hud_prompt("nitro")
	_lbl_weapons.text = "%s\n%s\n%s\n[%s] NITRO: %d   |   ARMOR PLATES: %d" % [f_txt, r_txt, t_txt, nitro_key, lo.get("nitro", 0), lo.get("armor", 0)]

	var c_lines: Array[String] = ["WARLORD CONTRACTS:"]
	for c in p["contracts"]:
		var mark := "[DONE]" if c["completed"] else "(%d/%d)" % [c["progress"], c["target"]]
		c_lines.append("%s %s +$%d" % [mark, c["desc"], c["reward"]])
	_lbl_contracts.text = "\n".join(c_lines)


func _fmt_slot(label: String, weapon_id: String, ammo: int) -> String:
	if weapon_id == "":
		return "[%s] EMPTY" % label
	var item := ItemCatalog.get_item(weapon_id)
	var nm: String = item.get("name", weapon_id)
	if item.get("max_ammo", 0) <= 0:
		return "[%s] %s (PASSIVE)" % [label, nm]
	return "[%s] %s (%d)" % [label, nm, ammo]
