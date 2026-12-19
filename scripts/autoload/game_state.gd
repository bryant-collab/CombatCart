extends Node

signal state_changed
signal shop_stock_changed
signal shop_hover_changed(peer_id: int, item_id: String)
signal shop_snatch_event(player_name: String, item_name: String)

const STARTING_SCRAP := 120
const CUP_POINTS_TABLE := [10, 7, 5, 3, 2, 1]
const BOT_NAMES := ["CHROME JAW", "RUST VIPER", "AXLE GRINDER", "ASH HOUND", "IRONJACK"]
const PAINT_COLORS := [
	Color(0.85, 0.32, 0.12), # Burnt Rust Orange
	Color(0.22, 0.58, 0.65), # Oxidized Teal
	Color(0.82, 0.66, 0.16), # Wasteland Ochre
	Color(0.68, 0.18, 0.24), # Blood Iron
	Color(0.42, 0.56, 0.28), # Olive Scavenger
	Color(0.55, 0.35, 0.62), # Oil Slick Violet
]

var local_player_id: int = 1
var local_player_name: String = "ROAD WARRIOR"
var is_solo_mode: bool = true
var bot_count: int = 3

# Current Cup state
var current_race_index: int = 0
var cup_track_indices: Array[int] = [0, 1, 2]
var cup_seed: int = 1337

# Dictionary[int, Dictionary] keyed by player_id (peer_id >= 1 for humans, -1..-5 for bots)
var players: Dictionary = {}

# Shop state for current between-race pit stop
var special_stock: Dictionary = {}
var shop_hovers: Dictionary = {} # player_id -> item_id
var shop_ready: Dictionary = {}  # player_id -> bool


func reset_cup(solo: bool = true, num_bots: int = 3) -> void:
	is_solo_mode = solo
	bot_count = clampi(num_bots, 0, 5)
	current_race_index = 0
	cup_seed = randi()
	players.clear()
	shop_hovers.clear()
	shop_ready.clear()
	if solo:
		local_player_id = 1
		register_player(1, local_player_name, false)
		populate_bots()
	roll_round_shop_stock()
	state_changed.emit()


func register_player(pid: int, p_name: String, is_bot: bool) -> Dictionary:
	var color_idx := players.size() % PAINT_COLORS.size()
	var profile := {
		"id": pid,
		"name": p_name.strip_edges().to_upper() if p_name.strip_edges() != "" else "WAR-RIG",
		"color": PAINT_COLORS[color_idx],
		"is_bot": is_bot,
		"cup_points": 0,
		"scrap": STARTING_SCRAP,
		"ready": is_bot,
		"loadout": _default_loadout(),
		"receipt": _empty_receipt(),
		"contracts": [],
	}
	players[pid] = profile
	state_changed.emit()
	return profile


func remove_player(pid: int) -> void:
	players.erase(pid)
	shop_hovers.erase(pid)
	shop_ready.erase(pid)
	state_changed.emit()


func populate_bots() -> void:
	# Remove existing bots first
	var to_remove: Array[int] = []
	for pid in players:
		if players[pid]["is_bot"]:
			to_remove.append(pid)
	for pid in to_remove:
		players.erase(pid)

	for i in range(bot_count):
		var bot_id := -(i + 1)
		var bot_name: String = BOT_NAMES[i % BOT_NAMES.size()]
		register_player(bot_id, bot_name, true)


func _default_loadout() -> Dictionary:
	return {
		"front": "scrap_cannon",
		"front_ammo": 6,
		"rear": "flare_launcher",
		"rear_ammo": 3,
		"roof": "",
		"roof_ammo": 0,
		"armor": 1,
		"nitro": 2,
		"knobby_tires": false,
	}


func _empty_receipt() -> Dictionary:
	return {
		"hits": 0,
		"armor_strips": 0,
		"bounties": 0,
		"royalties": 0,
		"salvage": 0,
		"trailblazer": 0,
		"deflections": 0,
		"stunts": 0,
		"contracts": 0,
		"total": 0,
		"placement": 1,
		"cup_points_gained": 0,
		"finished": false,
		"hit_count": 0,
		"armor_strip_count": 0,
		"salvage_count": 0,
		"hazard_clear_count": 0,
		"deflection_count": 0,
		"stunt_count": 0,
	}


func prepare_race_receipts_and_contracts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = cup_seed + current_race_index * 97
	for pid in players:
		players[pid]["receipt"] = _empty_receipt()
		players[pid]["contracts"] = ItemCatalog.roll_contracts(rng, 2)


func get_current_track() -> Dictionary:
	var idx: int = cup_track_indices[current_race_index % cup_track_indices.size()]
	return ItemCatalog.tracks[idx]


func roll_round_shop_stock() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = cup_seed + (current_race_index + 1) * 521
	special_stock = ItemCatalog.roll_special_stock(rng, 3)
	shop_hovers.clear()
	shop_ready.clear()
	for pid in players:
		shop_ready[pid] = players[pid]["is_bot"]
	shop_stock_changed.emit()


func can_buy_item(pid: int, item_id: String) -> Dictionary:
	if not players.has(pid):
		return {"ok": false, "reason": "No player"}
	var item := ItemCatalog.get_item(item_id)
	if item.is_empty():
		return {"ok": false, "reason": "Unknown item"}
	var p: Dictionary = players[pid]
	var lo: Dictionary = p["loadout"]

	# Check stock for limited-stock specials
	if item["category"] == "special":
		var rem: int = special_stock.get(item_id, 0)
		if rem <= 0:
			return {"ok": false, "reason": "SOLD OUT"}

	var cost: int = item["cost"]
	var is_refill := false
	var slot: String = item["slot"]

	if slot == ItemCatalog.SLOT_CHASSIS:
		if item_id == "welded_armor" and lo["armor"] >= 3:
			return {"ok": false, "reason": "MAX ARMOR"}
		if item_id == "nitro_canister" and lo["nitro"] >= 4:
			return {"ok": false, "reason": "MAX NITRO"}
		if item_id == "knobby_tires" and lo["knobby_tires"]:
			return {"ok": false, "reason": "INSTALLED"}
	else:
		if lo[slot] == item_id:
			if item["max_ammo"] <= 0:
				return {"ok": false, "reason": "EQUIPPED"}
			if lo[slot + "_ammo"] >= item["max_ammo"]:
				return {"ok": false, "reason": "FULL AMMO"}
			cost = item["ammo_cost"]
			is_refill = true

	if p["scrap"] < cost:
		return {"ok": false, "reason": "NEED $%d" % cost}
	return {"ok": true, "cost": cost, "is_refill": is_refill}


func purchase_item(pid: int, item_id: String) -> bool:
	var check := can_buy_item(pid, item_id)
	if not check["ok"]:
		return false
	var item := ItemCatalog.get_item(item_id)
	var p: Dictionary = players[pid]
	var lo: Dictionary = p["loadout"]
	var cost: int = check["cost"]
	var is_refill: bool = check["is_refill"]
	var slot: String = item["slot"]

	p["scrap"] -= cost

	if slot == ItemCatalog.SLOT_CHASSIS:
		if item_id == "welded_armor":
			lo["armor"] = mini(3, lo["armor"] + 1)
		elif item_id == "nitro_canister":
			lo["nitro"] = mini(4, lo["nitro"] + 1)
		elif item_id == "knobby_tires":
			lo["knobby_tires"] = true
	else:
		if is_refill:
			lo[slot + "_ammo"] = mini(item["max_ammo"], lo[slot + "_ammo"] + item["ammo_per_buy"])
		else:
			lo[slot] = item_id
			lo[slot + "_ammo"] = item["max_ammo"]

	if item["category"] == "special" and not is_refill:
		special_stock[item_id] = maxi(0, special_stock.get(item_id, 0) - 1)
		shop_stock_changed.emit()
		shop_snatch_event.emit(p["name"], item["name"])

	state_changed.emit()
	return true


func run_bot_shopping() -> void:
	# Bots spend their earned Scrap on armor, nitro, ammo refills, and occasional specials
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for pid in players:
		var p: Dictionary = players[pid]
		if not p["is_bot"]:
			continue
		var lo: Dictionary = p["loadout"]
		# Refill equipped weapons first
		for slot in [ItemCatalog.SLOT_FRONT, ItemCatalog.SLOT_REAR, ItemCatalog.SLOT_ROOF]:
			if lo[slot] != "":
				purchase_item(pid, lo[slot])
		# Buy armor if low
		if lo["armor"] < 2:
			purchase_item(pid, "welded_armor")
		# Buy nitro if low
		if lo["nitro"] < 2:
			purchase_item(pid, "nitro_canister")
		# Try buying a roof weapon or special if rich
		if lo["roof"] == "" and p["scrap"] >= 135:
			if rng.randf() < 0.45:
				for sp_id in special_stock:
					if special_stock[sp_id] > 0 and purchase_item(pid, sp_id):
						break
			if lo["roof"] == "":
				purchase_item(pid, "thunder_spears")
		if not lo["knobby_tires"] and p["scrap"] >= 90 and rng.randf() < 0.4:
			purchase_item(pid, "knobby_tires")


func get_sorted_standings() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for pid in players:
		arr.append(players[pid])
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["cup_points"] != b["cup_points"]:
			return a["cup_points"] > b["cup_points"]
		return a["scrap"] > b["scrap"]
	)
	return arr


func is_cup_over() -> bool:
	return current_race_index >= cup_track_indices.size() - 1
