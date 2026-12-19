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

	print("=== ALL SMOKE TESTS PASSED ===")
	get_tree().quit(0)
