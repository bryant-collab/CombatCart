extends Node

func _ready() -> void:
	print("=== COMBATCART SMOKE TEST ===")

	# 0. Verify Meshy GLB models load via ModelLibrary
	for model_id in ["war_kart_chassis", "wasteland_wheel", "scrap_cannon", "spiked_plow", "bridge_mortar", "scavenger_turret", "scrap_cache", "wasteland_mine"]:
		var inst := ModelLibrary.instantiate(model_id, Vector3(0.0, 1.0, 0.0))
		assert(inst != null, "Expected GLB model to load: " + model_id)
		inst.free()
	print("[PASS] All 8 Meshy GLB models loaded via ModelLibrary")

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
	print("[PASS] RaceManager simulation + Welded Armor + No Stun-Lock Blender verified")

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

	print("=== ALL SMOKE TESTS PASSED ===")
	get_tree().quit(0)
