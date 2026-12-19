extends Node

# Hardpoint slots matching brainstorm.md:
# - front: Hood / Front Offense or Plow
# - rear: Bumper / Defense or Obstacles
# - roof: Turret / Heavy or Special
# - chassis: Passive Upgrades (Armor, Nitro, Off-Road Tires)

const SLOT_FRONT := "front"
const SLOT_REAR := "rear"
const SLOT_ROOF := "roof"
const SLOT_CHASSIS := "chassis"

# Item catalog: Staples (always in stock) + Limited-Stock Specials (contested per round)
var items: Dictionary = {
	# --- FRONT / HOOD SLOT ---
	"scrap_cannon": {
		"id": "scrap_cannon",
		"name": "Scrap Cannon",
		"slot": SLOT_FRONT,
		"category": "staple",
		"cost": 80,
		"ammo_cost": 25,
		"max_ammo": 6,
		"ammo_per_buy": 6,
		"cooldown": 0.65,
		"description": "Fires jagged scrap slugs ahead. Reliable hit payouts and turret-buster.",
		"color": Color(0.75, 0.45, 0.25),
	},
	"spiked_plow": {
		"id": "spiked_plow",
		"name": "Spiked Bulldozer Plow",
		"slot": SLOT_FRONT,
		"category": "staple",
		"cost": 95,
		"ammo_cost": 0,
		"max_ammo": 0,
		"ammo_per_buy": 0,
		"cooldown": 1.2,
		"description": "Boosts ram force, shreds rival armor on contact, and clears light debris.",
		"color": Color(0.55, 0.52, 0.48),
	},
	"sawblade_ram": {
		"id": "sawblade_ram",
		"name": "Sawblade Ram",
		"slot": SLOT_FRONT,
		"category": "staple",
		"cost": 115,
		"ammo_cost": 30,
		"max_ammo": 4,
		"ammo_per_buy": 4,
		"cooldown": 1.0,
		"description": "Launches spinning circular saws that ricochet and strip armor plates.",
		"color": Color(0.85, 0.35, 0.18),
	},
	"grinder_harpoon": {
		"id": "grinder_harpoon",
		"name": "Grinder Harpoon",
		"slot": SLOT_FRONT,
		"category": "special",
		"cost": 160,
		"ammo_cost": 45,
		"max_ammo": 3,
		"ammo_per_buy": 3,
		"cooldown": 1.8,
		"description": "BLACK MARKET: Tethers to a kart ahead to slingshot past and rip off armor!",
		"color": Color(0.95, 0.65, 0.15),
	},
	"shortcut_breacher": {
		"id": "shortcut_breacher",
		"name": "Shortcut Breacher",
		"slot": SLOT_FRONT,
		"category": "special",
		"cost": 145,
		"ammo_cost": 40,
		"max_ammo": 2,
		"ammo_per_buy": 2,
		"cooldown": 1.5,
		"description": "BLACK MARKET: Battering charge that blasts open chained wasteland gates permanently!",
		"color": Color(0.95, 0.3, 0.2),
	},

	# --- REAR / BUMPER SLOT ---
	"flare_launcher": {
		"id": "flare_launcher",
		"name": "Chaff & Flare Launcher",
		"slot": SLOT_REAR,
		"category": "staple",
		"cost": 70,
		"ammo_cost": 20,
		"max_ammo": 4,
		"ammo_per_buy": 4,
		"cooldown": 1.1,
		"description": "Bought counterplay: breaks turret & spear lock-on and pays a Deflection Bonus.",
		"color": Color(0.95, 0.85, 0.3),
	},
	"oil_slick": {
		"id": "oil_slick",
		"name": "Oil Drum Dropper",
		"slot": SLOT_REAR,
		"category": "staple",
		"cost": 75,
		"ammo_cost": 25,
		"max_ammo": 4,
		"ammo_per_buy": 4,
		"cooldown": 1.0,
		"description": "Drops persistent slick pools that spin pursuers and pay Chaos Royalties.",
		"color": Color(0.18, 0.16, 0.22),
	},
	"mine_dropper": {
		"id": "mine_dropper",
		"name": "Scrap Mine Dropper",
		"slot": SLOT_REAR,
		"category": "staple",
		"cost": 100,
		"ammo_cost": 35,
		"max_ammo": 3,
		"ammo_per_buy": 3,
		"cooldown": 1.2,
		"description": "Plants armed wasteland mines across laps. Pays Royalties on detonation.",
		"color": Color(0.85, 0.2, 0.15),
	},
	"smoke_screen": {
		"id": "smoke_screen",
		"name": "Soot Smoke Screen",
		"slot": SLOT_REAR,
		"category": "staple",
		"cost": 65,
		"ammo_cost": 20,
		"max_ammo": 4,
		"ammo_per_buy": 4,
		"cooldown": 1.2,
		"description": "Blinds pursuers and disrupts turret locks in a dense wasteland soot cloud.",
		"color": Color(0.45, 0.45, 0.48),
	},

	# --- ROOF / TURRET SLOT ---
	"thunder_spears": {
		"id": "thunder_spears",
		"name": "Homing Thunder-Spears",
		"slot": SLOT_ROOF,
		"category": "staple",
		"cost": 135,
		"ammo_cost": 50,
		"max_ammo": 3,
		"ammo_per_buy": 3,
		"cooldown": 1.6,
		"description": "Lock-on explosive spears that hunt the kart ahead. Counterable by Flares.",
		"color": Color(0.95, 0.55, 0.15),
	},
	"bridge_mortar": {
		"id": "bridge_mortar",
		"name": "Bridge-Buster Mortar",
		"slot": SLOT_ROOF,
		"category": "special",
		"cost": 185,
		"ammo_cost": 60,
		"max_ammo": 2,
		"ammo_per_buy": 2,
		"cooldown": 2.2,
		"description": "TRACK-ALTERING: Blasts persistent craters & collapses fragile catwalks for all remaining laps!",
		"color": Color(0.92, 0.25, 0.12),
	},
	"napalm_tanker": {
		"id": "napalm_tanker",
		"name": "Napalm Tanker",
		"slot": SLOT_ROOF,
		"category": "special",
		"cost": 175,
		"ammo_cost": 55,
		"max_ammo": 2,
		"ammo_per_buy": 2,
		"cooldown": 2.0,
		"description": "TRACK-ALTERING: Ignites a blazing fire wall across the road that persists for a full lap!",
		"color": Color(1.0, 0.42, 0.08),
	},

	# --- CHASSIS / CONSUMABLES & PASSIVES ---
	"welded_armor": {
		"id": "welded_armor",
		"name": "Welded Scrap Armor (+1 Plate)",
		"slot": SLOT_CHASSIS,
		"category": "staple",
		"cost": 55,
		"ammo_cost": 0,
		"max_ammo": 3,
		"ammo_per_buy": 1,
		"cooldown": 0.0,
		"description": "Bolts an armor plate to your rig (max 3). Absorbs hits & flies off visibly on impact!",
		"color": Color(0.62, 0.58, 0.52),
	},
	"nitro_canister": {
		"id": "nitro_canister",
		"name": "Nitro Canister (+1 Charge)",
		"slot": SLOT_CHASSIS,
		"category": "staple",
		"cost": 40,
		"ammo_cost": 0,
		"max_ammo": 4,
		"ammo_per_buy": 1,
		"cooldown": 0.0,
		"description": "Blue-flame wasteland boost charge (max 4). Hisses visibly on your rear rack.",
		"color": Color(0.18, 0.72, 1.0),
	},
	"knobby_tires": {
		"id": "knobby_tires",
		"name": "Knobby Off-Road Tires",
		"slot": SLOT_CHASSIS,
		"category": "staple",
		"cost": 90,
		"ammo_cost": 0,
		"max_ammo": 1,
		"ammo_per_buy": 1,
		"cooldown": 0.0,
		"description": "Heavy treads that keep speed through sand, dust fronts, craters, and off-road shortcuts.",
		"color": Color(0.22, 0.2, 0.19),
	},
}

var tracks: Array[Dictionary] = [
	{
		"id": "rust_canyon",
		"name": "Rust Canyon",
		"subtitle": "Extended canyon rollercoaster with mesa climbs, banked switchbacks, nitro grates & refinery tunnel.",
		"laps": 3,
		"sky_top": Color(0.58, 0.34, 0.18),
		"sky_horizon": Color(0.92, 0.62, 0.34),
		"ground_color": Color(0.66, 0.41, 0.22),
		"road_color": Color(0.28, 0.23, 0.20),
		"fog_color": Color(0.84, 0.56, 0.32),
		"seed": 101,
	},
	{
		"id": "salt_viaduct",
		"name": "Salt Flat Viaduct",
		"subtitle": "Soaring elevated highway viaducts, desert dune rollers, split stunt ramps & Scavenger Turrets.",
		"laps": 3,
		"sky_top": Color(0.45, 0.52, 0.62),
		"sky_horizon": Color(0.95, 0.85, 0.68),
		"ground_color": Color(0.82, 0.76, 0.65),
		"road_color": Color(0.32, 0.29, 0.27),
		"fog_color": Color(0.9, 0.82, 0.68),
		"seed": 207,
	},
	{
		"id": "smelter_foundry",
		"name": "Smelter Foundry",
		"subtitle": "Slag ramparts, covered smelter sheds, erupting gas-line flame geysers & heavy chicanes.",
		"laps": 3,
		"sky_top": Color(0.24, 0.15, 0.14),
		"sky_horizon": Color(0.75, 0.32, 0.14),
		"ground_color": Color(0.36, 0.24, 0.19),
		"road_color": Color(0.20, 0.19, 0.19),
		"fog_color": Color(0.62, 0.31, 0.17),
		"seed": 313,
	},
]

const CONTRACT_POOL: Array[Dictionary] = [
	{"id": "hits_3", "title": "Road Warrior", "desc": "Land 3 direct weapon hits", "metric": "hits", "target": 3, "reward": 65},
	{"id": "armor_2", "title": "Can Opener", "desc": "Strip 2 rival armor plates", "metric": "armor_strips", "target": 2, "reward": 75},
	{"id": "salvage_4", "title": "Vulture Run", "desc": "Scoop 4 Scrap chunks off the dirt", "metric": "salvage_count", "target": 4, "reward": 60},
	{"id": "hazards_2", "title": "Trailblazer", "desc": "Clear 2 turrets, gates, or dust fronts", "metric": "hazard_clears", "target": 2, "reward": 80},
	{"id": "deflect_1", "title": "Iron Hide", "desc": "Deflect or absorb 1 incoming attack", "metric": "deflections", "target": 1, "reward": 55},
	{"id": "stunt_2", "title": "Witness Me!", "desc": "Pull off 2 wasteland stunts (air/drift)", "metric": "stunts", "target": 2, "reward": 60},
]


func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})


func get_staples() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in items:
		if items[key]["category"] == "staple":
			out.append(items[key])
	return out


func get_specials() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in items:
		if items[key]["category"] == "special":
			out.append(items[key])
	return out


func roll_special_stock(rng: RandomNumberGenerator, count: int = 3) -> Dictionary:
	var specials := get_specials()
	var ids: Array[String] = []
	for s in specials:
		ids.append(s["id"])
	# Shuffle deterministically with rng
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var stock: Dictionary = {}
	for i in range(mini(count, ids.size())):
		# Contested limited stock: 1 or 2 available per round
		stock[ids[i]] = 1 if i == 0 else 2
	return stock


func roll_contracts(rng: RandomNumberGenerator, count: int = 2) -> Array[Dictionary]:
	var pool: Array = CONTRACT_POOL.duplicate(true)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var chosen: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		var c: Dictionary = pool[i]
		c["progress"] = 0
		c["completed"] = false
		chosen.append(c)
	return chosen
