const RESOURCES := [
	{"id": "energy", "name": "Energy"},
	{"id": "quarks", "name": "Quarks"},
	{"id": "hydrogen", "name": "Hydrogen"},
	{"id": "helium", "name": "Helium"},
	{"id": "carbon", "name": "Carbon"},
	{"id": "oxygen", "name": "Oxygen"},
	{"id": "neon", "name": "Neon"},
	{"id": "magnesium", "name": "Magnesium"},
	{"id": "silicon", "name": "Silicon"},
	{"id": "iron", "name": "Iron"},
	{"id": "heavy", "name": "Heavy Elements"},
]

const ERAS := [
	{"id": 0, "name": "Big Bang", "visual": "bigbang", "advance_resource": "energy", "advance_amount": 500.0},
	{"id": 1, "name": "Particle Soup", "visual": "particles", "advance_resource": "quarks", "advance_amount": 150.0},
	{"id": 2, "name": "First Atoms", "visual": "atoms", "advance_resource": "helium", "advance_amount": 150.0},
	{"id": 3, "name": "Stellar Fusion", "visual": "clouds", "advance_resource": "silicon", "advance_amount": 100.0},
	{"id": 4, "name": "Supernova", "visual": "stars", "advance_resource": "", "advance_amount": 0.0},
]

const GENERATORS := [
	# Base energy producers (additive)
	{"id": "fluctuation", "name": "Quantum Fluctuation", "era": 0, "cost_resource": "energy", "base_cost": 10.0, "cost_growth": 1.15, "produces": "energy", "consumes": "", "base_rate": 0.2},
	{"id": "inflation", "name": "Inflation Field", "era": 0, "cost_resource": "energy", "base_cost": 120.0, "cost_growth": 1.16, "produces": "energy", "consumes": "", "base_rate": 1.5},
	# Additive matter producers
	{"id": "quark_field", "name": "Quark Field", "era": 1, "cost_resource": "energy", "base_cost": 200.0, "cost_growth": 1.15, "produces": "quarks", "consumes": "", "base_rate": 0.5},
	{"id": "hydrogen_well", "name": "Hydrogen Well", "era": 2, "cost_resource": "energy", "base_cost": 2000.0, "cost_growth": 1.16, "produces": "hydrogen", "consumes": "", "base_rate": 0.5},
	# Fusion converters (consume the rung below). LISTED IN ASCENDING TIER ORDER --
	# game_state.tick relies on this to process them highest-first.
	# Fusion is exothermic: each releases `energy_per_fusion` energy per unit fused,
	# falling up the ladder toward iron (the binding-energy peak) where it ~stops.
	{"id": "helium_fuser", "name": "Helium Fuser", "era": 2, "cost_resource": "energy", "base_cost": 5000.0, "cost_growth": 1.17, "produces": "helium", "consumes": "hydrogen", "base_rate": 0.4, "energy_per_fusion": 18.0},
	{"id": "carbon_fuser", "name": "Carbon Fuser", "era": 3, "cost_resource": "energy", "base_cost": 20000.0, "cost_growth": 1.17, "produces": "carbon", "consumes": "helium", "base_rate": 0.35, "energy_per_fusion": 13.0},
	{"id": "oxygen_fuser", "name": "Oxygen Fuser", "era": 3, "cost_resource": "energy", "base_cost": 60000.0, "cost_growth": 1.17, "produces": "oxygen", "consumes": "carbon", "base_rate": 0.3, "energy_per_fusion": 9.0},
	{"id": "neon_fuser", "name": "Neon Fuser", "era": 3, "cost_resource": "energy", "base_cost": 180000.0, "cost_growth": 1.18, "produces": "neon", "consumes": "oxygen", "base_rate": 0.28, "energy_per_fusion": 6.0},
	{"id": "magnesium_fuser", "name": "Magnesium Fuser", "era": 3, "cost_resource": "energy", "base_cost": 500000.0, "cost_growth": 1.18, "produces": "magnesium", "consumes": "neon", "base_rate": 0.26, "energy_per_fusion": 3.5},
	{"id": "silicon_fuser", "name": "Silicon Fuser", "era": 3, "cost_resource": "energy", "base_cost": 1500000.0, "cost_growth": 1.18, "produces": "silicon", "consumes": "magnesium", "base_rate": 0.24, "energy_per_fusion": 1.5},
	{"id": "iron_fuser", "name": "Iron Fuser", "era": 3, "cost_resource": "energy", "base_cost": 5000000.0, "cost_growth": 1.19, "produces": "iron", "consumes": "silicon", "base_rate": 0.2, "energy_per_fusion": 0.3},
]

const SUPERNOVA_MIN_IRON := 50.0   # iron needed before a detonation is allowed
const SUPERNOVA_YIELD := 0.5       # heavy elements produced per iron consumed

const ANTIMATTER_NUDGE_CAP := 0.25    # max bonus to surviving matter from tapping (+25%)
const ANTIMATTER_TAP_STEP := 0.025    # nudge added per tap (~10 taps to reach the cap)
const ANTIMATTER_DUEL_TIME := 2.5     # seconds the duel window stays open

const CONSTANTS := [
	{"id": "baryon_asymmetry", "name": "Baryon Asymmetry", "desc": "More matter survives annihilation, seeding each new universe with Hydrogen.", "base_cost": 2, "cost_growth": 2},
	{"id": "primordial_density", "name": "Primordial Density", "desc": "A denser young universe forges everything faster.", "base_cost": 3, "cost_growth": 2},
]

static func get_generator(id: String) -> Dictionary:
	for g in GENERATORS:
		if g["id"] == id:
			return g
	return {}

static func get_era(index: int) -> Dictionary:
	return ERAS[clampi(index, 0, ERAS.size() - 1)]

static func get_resource(id: String) -> Dictionary:
	for r in RESOURCES:
		if r["id"] == id:
			return r
	return {}

static func get_constant(id: String) -> Dictionary:
	for c in CONSTANTS:
		if c["id"] == id:
			return c
	return {}
