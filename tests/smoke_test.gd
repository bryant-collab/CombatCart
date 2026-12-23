extends Node

func _ready() -> void:
	print("=== COMBATCART SMOKE TEST ===")

	# 0. Verify Meshy GLB models load via ModelLibrary
	for model_id in ["war_kart_chassis", "wasteland_wheel", "scrap_cannon", "spiked_plow", "bridge_mortar", "scavenger_turret", "scrap_cache", "wasteland_mine", "mesa_1"]:
		var inst := ModelLibrary.instantiate(model_id, Vector3(0.0, 1.0, 0.0))
		assert(inst != null, "Expected GLB model to load: " + model_id)
		inst.free()
	print("[PASS] All 9 GLB models loaded via ModelLibrary")

	# 1. Lobby Code encode/decode
	var code := NetworkManager.encode_lobby_code("192.168.1.42", 28765)
	var dec := NetworkManager.decode_lobby_code(code)
	assert(dec["ok"] and dec["ip"] == "192.168.1.42" and dec["port"] == 28765, "Lobby code roundtrip failed")
	print("[PASS] Lobby Code roundtrip: ", code)

	# 2. Reset Solo Cup & Contracts
	GameState.reset_cup(true, 3)
	GameState.prepare_race_receipts_and_contracts()
	assert(GameState.players.size() == 4, "Expected 1 human + 3 bots")
	assert(GameState.players[1]["contracts"].size() == 2, "Expected 2 Warlord contracts")
	print("[PASS] Solo Cup + Warlord Contracts initialized")

	# 3. RaceManager instantiation, 30 frames simulation, combat, armor & No Stun-Lock invuln
	var race := RaceManager.new()
	add_child(race)
	race.countdown = 0.0
	race.race_active = true
	for _i in range(30):
		race._process(0.05)

	var k1 := race.karts[1]
	# First hit strips 1 welded armor plate & grants invuln
	var hit1 := k1.take_hit(true)
	assert(hit1["absorbed_by_armor"] and hit1["armor_stripped"], "Expected welded armor to absorb hit")
	# Immediate follow-up hit must be blocked by No Stun-Lock Blender invuln!
	var hit2 := k1.take_hit(true)
	assert(hit2["blocked_by_invuln"], "Expected post-hit invuln to block stun-lock")

	# Verify FragileBridges align flush with the banked & pitched road surface
	for bi in range(race.fragile_bridges.size()):
		var br_idx: int = race.track.bridge_sample_indices[bi]
		var br_up: Vector3 = race.fragile_bridges[bi].global_transform.basis.y.normalized()
		var road_up: Vector3 = race.track.get_sample_up(br_idx)
		assert(br_up.dot(road_up) > 0.999, "FragileBridge up vector does not match banked road normal")

	# Verify WarKart rig_root aligns to banked road normal (all 4 wheels stay grounded!)
	var banked_idx := 118
	var bp := race.track.get_sample_position(banked_idx)
	var bt := race.track.get_sample_tangent(banked_idx)
	k1.global_position = bp
	k1.global_transform.basis = Basis.looking_at(Vector3(bt.x, 0.0, bt.z).normalized(), Vector3.UP)
	k1.track_sample_idx = banked_idx
	k1.grounded = true
	k1.speed = 0.0
	k1.steering_input = 0.0
	k1.spinout_timer = 0.0
	var empty_karts: Array[WarKart] = []
	for _step in range(15):
		k1.step_race(0.05, race.track, true, empty_karts, [])
	var surf_bank := race.track.get_road_surface(k1.global_position, k1.track_sample_idx)
	var rig_up: Vector3 = k1.rig_root.global_transform.basis.y.normalized()
	assert(rig_up.dot(surf_bank["normal"]) > 0.99, "WarKart rig_root did not align to banked road normal! dot=" + str(rig_up.dot(surf_bank["normal"])))
	print("[PASS] RaceManager simulation + Welded Armor + Banked Kart & Bridge Alignment verified")

	race._finalize_race()
	race.queue_free()

	# 4. Receipt Screen
	var rec := ReceiptScreen.new()
	add_child(rec)
	rec.queue_free()
	print("[PASS] Scrapyard Receipt screen instantiated")

	# 5. 3D Scrapyard Garage Shop + Limited-Stock Special purchase
	GameState.players[1]["scrap"] = 500
	GameState.roll_round_shop_stock()
	var shop := GarageShopScreen.new()
	add_child(shop)
	var first_special: String = GameState.special_stock.keys()[0]
	var before_stock: int = GameState.special_stock[first_special]
	var bought := GameState.purchase_item(1, first_special)
	assert(bought, "Expected special purchase to succeed")
	assert(GameState.special_stock[first_special] == before_stock - 1, "Expected limited stock to decrement")
	shop.queue_free()
	print("[PASS] 3D Garage Shop + Contested Limited-Stock Special purchase verified")

	# 6. Cup Podium Screen
	var podium := CupPodiumScreen.new()
	add_child(podium)
	podium.queue_free()
	print("[PASS] Cup Podium screen instantiated")

	# 7. Verify all non-GLB tracks (2x length, 3D elevation, banking, boost pads, ramps, obstacles, geysers)
	for td in ItemCatalog.tracks:
		var tb := TrackBuilder.new()
		add_child(tb)
		tb.build_track(td)
		assert(tb.sample_points.size() == TrackBuilder.SAMPLE_COUNT, "Track build failed: " + td["id"])
		assert(tb.total_length >= 1600.0, "Expected 2x extended track length (>=1600m) for " + td["id"])
		var max_y := 0.0
		var max_bank := 0.0
		for i in range(tb.sample_points.size()):
			max_y = maxf(max_y, tb.sample_points[i].y)
			max_bank = maxf(max_bank, absf(tb.sample_banks[i]))
		assert(max_y >= 9.0, "Expected 3D elevation (>=9m) for " + td["id"])
		assert(max_bank >= 0.08, "Expected banked turns for " + td["id"])
		assert(tb.boost_pads.size() >= 5, "Expected Wasteland Nitro Grate boost pads for " + td["id"])
		assert(tb.ramp_zones.size() >= 5, "Expected stunt ramps for " + td["id"])
		assert(tb.road_obstacles.size() >= 4, "Expected split-lane road obstacles for " + td["id"])
		assert(tb.geyser_spawn_data.size() >= 4, "Expected flame geysers for " + td["id"])
		var surf := tb.get_road_surface(tb.sample_points[45], 45)
		assert(absf(float(surf["height"]) - tb.sample_points[45].y) < 0.25, "get_road_surface height mismatch")
		# Verify road ribbon has upward CW winding (visible from above) and terrain never clips above road
		var road_mi: MeshInstance3D = tb.get_node("RoadMesh")
		var road_verts: PackedVector3Array = road_mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for ti in range(0, road_verts.size(), 3):
			var face_n := (road_verts[ti + 2] - road_verts[ti]).cross(road_verts[ti + 1] - road_verts[ti]).normalized()
			assert(face_n.y > 0.5, "Road triangle has inverted winding on " + td["id"])
		var half_w := TrackBuilder.ROAD_WIDTH * 0.5
		for i in range(0, tb.sample_points.size(), 3):
			var sp := tb.sample_points[i]
			var sr := tb.sample_rights[i]
			var su := tb.sample_ups[i]
			for lat: float in [-half_w, 0.0, half_w]:
				var pt: Vector3 = sp + sr * lat + su * 0.03
				var th := tb.get_terrain_height(pt.x, pt.z)
				assert(pt.y - th >= 0.08, "Terrain clipped through road on " + td["id"])
		assert(tb.get_node("ViaductDeckMesh") != null, "Expected solid ViaductDeckMesh on " + td["id"])
		print("[TRACK] %s: length=%.1fm, max_elev=%.1fm, max_bank=%.1f deg, pads=%d, ramps=%d" % [
			td["id"], tb.total_length, max_y, rad_to_deg(max_bank), tb.boost_pads.size(), tb.ramp_zones.size()
		])
		tb.queue_free()

	var weapon_combos := [
		{"front": "sawblade_ram", "rear": "flare_launcher", "roof": "napalm_tanker"},
		{"front": "grinder_harpoon", "rear": "oil_slick", "roof": "thunder_spears"},
		{"front": "shortcut_breacher", "rear": "mine_dropper", "roof": "napalm_tanker"},
		{"front": "sawblade_ram", "rear": "smoke_screen", "roof": "thunder_spears"},
	]
	for wc in weapon_combos:
		var prof := {
			"id": 99, "name": "TEST", "color": Color(0.9, 0.35, 0.12), "is_bot": false,
			"loadout": {
				"front": wc["front"], "front_ammo": 3,
				"rear": wc["rear"], "rear_ammo": 3,
				"roof": wc["roof"], "roof_ammo": 2,
				"armor": 3, "nitro": 4, "knobby_tires": true,
			},
		}
		var wk := WarKart.new()
		add_child(wk)
		wk.setup(prof, false, true)
		wk.trigger_weld_flash()
		wk.step_preview(0.1)
		wk.queue_free()

	for htype in ["crater", "napalm_wall", "oil_slick", "mine", "smoke"]:
		var hz := WastelandHazards.PersistentHazard.new()
		add_child(hz)
		hz.setup(1, htype, Vector3.ZERO, 0.5)
		hz.step(0.1)
		hz.queue_free()

	for wtype in ["scrap_cannon", "sawblade_ram", "thunder_spears", "turret_rocket", "grinder_harpoon", "shortcut_breacher"]:
		var pr := WastelandHazards.ScrapProjectile.new()
		add_child(pr)
		pr.setup(1, wtype, Vector3(0, 1, 0), Vector3.FORWARD, 40.0, Color(1.0, 0.5, 0.1))
		pr.step(0.05)
		pr.queue_free()

	var ms := WastelandHazards.MortarShell.new()
	add_child(ms)
	ms.setup(1, "bridge_mortar", Vector3.ZERO, Vector3.FORWARD)
	ms.step(0.05)
	ms.queue_free()

	var br := WastelandHazards.FragileBridge.new()
	add_child(br)
	br.setup(Vector3.ZERO, 0.0)
	br.crack()
	br.collapse()
	br.queue_free()

	var gt := WastelandHazards.ChainedGate.new()
	add_child(gt)
	gt.setup(Vector3.ZERO, 0.0)
	gt.breach()
	gt.queue_free()

	var fg := WastelandHazards.FlameGeyserHazard.new()
	add_child(fg)
	fg.setup(Vector3.ZERO, 0.0, Vector3.RIGHT, 1.0, 3.2)
	fg.step(0.1)
	assert(fg.erupting, "Expected FlameGeyserHazard to erupt during eruption phase")
	fg.queue_free()
	print("[PASS] All non-GLB tracks, weapon rigs, hazards, projectiles & VFX verified")

	# 8. ControlsManager: Xbox controller defaults, remapping, conflict swap, persistence & reset
	ControlsManager.reset_to_defaults(false)
	assert(ControlsManager.format_action_binding("accelerate", ControlsManager.DEVICE_CONTROLLER) == "RT", "Expected RT for Xbox accelerate")
	assert(ControlsManager.format_action_binding("brake", ControlsManager.DEVICE_CONTROLLER) == "LT", "Expected LT for Xbox brake")
	assert(ControlsManager.format_action_binding("drift", ControlsManager.DEVICE_CONTROLLER) == "LB", "Expected LB for Xbox drift")
	assert(ControlsManager.format_action_binding("nitro", ControlsManager.DEVICE_CONTROLLER) == "A", "Expected A for Xbox nitro")
	assert(ControlsManager.format_action_binding("fire_front", ControlsManager.DEVICE_CONTROLLER) == "X", "Expected X for Xbox fire_front")
	assert(ControlsManager.format_action_binding("fire_rear", ControlsManager.DEVICE_CONTROLLER) == "B", "Expected B for Xbox fire_rear")
	assert(ControlsManager.format_action_binding("fire_roof", ControlsManager.DEVICE_CONTROLLER) == "Y", "Expected Y for Xbox fire_roof")

	# Remap keyboard and Xbox controller bindings
	var key_f := InputEventKey.new()
	key_f.physical_keycode = KEY_F
	assert(ControlsManager.set_action_binding("fire_front", ControlsManager.DEVICE_KEYBOARD, key_f, false), "Expected keyboard remap to succeed")
	assert(ControlsManager.format_action_binding("fire_front", ControlsManager.DEVICE_KEYBOARD) == "F", "Expected fire_front keyboard to be F")
	# Ensure Xbox controller binding for fire_front was preserved
	assert(ControlsManager.format_action_binding("fire_front", ControlsManager.DEVICE_CONTROLLER) == "X", "Expected Xbox fire_front to remain X")

	# Remap Xbox nitro to RB, and test conflict swap (binding fire_front to B swaps with fire_rear)
	var btn_rb := InputEventJoypadButton.new()
	btn_rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	assert(ControlsManager.set_action_binding("nitro", ControlsManager.DEVICE_CONTROLLER, btn_rb, false), "Expected Xbox RB remap to succeed")
	assert(ControlsManager.format_action_binding("nitro", ControlsManager.DEVICE_CONTROLLER) == "RB", "Expected Xbox nitro to be RB")

	var btn_b := InputEventJoypadButton.new()
	btn_b.button_index = JOY_BUTTON_B
	assert(ControlsManager.set_action_binding("fire_front", ControlsManager.DEVICE_CONTROLLER, btn_b, false), "Expected conflict swap remap to succeed")
	assert(ControlsManager.format_action_binding("fire_front", ControlsManager.DEVICE_CONTROLLER) == "B", "Expected fire_front Xbox to be B")
	assert(ControlsManager.format_action_binding("fire_rear", ControlsManager.DEVICE_CONTROLLER) == "X", "Expected fire_rear Xbox to swap to X")

	# Persistence roundtrip to temp file
	var tmp_cfg := "/tmp/combatcart_test_controls.cfg"
	assert(ControlsManager.save_bindings(tmp_cfg) == OK, "Expected save_bindings to succeed")
	ControlsManager.reset_to_defaults(false)
	assert(ControlsManager.format_action_binding("nitro", ControlsManager.DEVICE_CONTROLLER) == "A", "Expected reset to restore Xbox nitro to A")
	assert(ControlsManager.load_bindings(tmp_cfg), "Expected load_bindings to succeed")
	assert(ControlsManager.format_action_binding("nitro", ControlsManager.DEVICE_CONTROLLER) == "RB", "Expected loaded Xbox nitro to be RB")
	assert(ControlsManager.format_action_binding("fire_front", ControlsManager.DEVICE_KEYBOARD) == "F", "Expected loaded keyboard fire_front to be F")
	DirAccess.remove_absolute(tmp_cfg)

	# Reset back to defaults
	ControlsManager.reset_to_defaults(false)
	assert(ControlsManager.format_action_binding("fire_front", ControlsManager.DEVICE_KEYBOARD) == "Q / J", "Expected keyboard fire_front reset to Q / J")
	assert(ControlsManager.format_action_binding("fire_front", ControlsManager.DEVICE_CONTROLLER) == "X", "Expected Xbox fire_front reset to X")
	print("[PASS] ControlsManager Xbox defaults, remapping, swap, persistence & reset verified")

	# 9. OptionsMenu + Main startup options & Escape toggle
	var opt := OptionsMenu.new()
	add_child(opt)
	opt.open(true, false)
	assert(opt.visible, "Expected OptionsMenu to be visible after open()")
	opt.close()
	assert(not opt.visible, "Expected OptionsMenu to hide after close()")
	opt.queue_free()

	var main_scene: PackedScene = load("res://scenes/main.tscn")
	var main_inst := main_scene.instantiate()
	add_child(main_inst)
	assert(main_inst._options_menu != null and main_inst._options_menu.visible, "Expected OptionsMenu to open on game start")
	var esc_ev := InputEventKey.new()
	esc_ev.physical_keycode = KEY_ESCAPE
	esc_ev.pressed = true
	main_inst._input(esc_ev)
	assert(not main_inst._options_menu.visible, "Expected Escape to close OptionsMenu")
	main_inst._input(esc_ev)
	assert(main_inst._options_menu.visible, "Expected Escape to reopen OptionsMenu")
	var start_ev := InputEventJoypadButton.new()
	start_ev.button_index = JOY_BUTTON_START
	start_ev.pressed = true
	main_inst._input(start_ev)
	assert(not main_inst._options_menu.visible, "Expected Xbox Menu (Start) button to close OptionsMenu")
	main_inst.queue_free()
	print("[PASS] OptionsMenu startup display and Escape / Xbox Menu toggle verified")

	print("=== ALL SMOKE TESTS PASSED ===")
	get_tree().quit(0)
