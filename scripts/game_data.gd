const RESOURCES := [
	{"id": "energy", "name": "Energy"},
	{"id": "protons", "name": "Protons"},
	{"id": "hydrogen", "name": "Hydrogen"},
	{"id": "nebula", "name": "Nebula Mass"},
	{"id": "heavy", "name": "Heavy Elements"},
]

const ERAS := [
	{"id": 0, "name": "Big Bang", "visual": "bigbang", "advance_resource": "energy", "advance_amount": 500.0},
	{"id": 1, "name": "Particle Soup", "visual": "particles", "advance_resource": "protons", "advance_amount": 150.0},
	{"id": 2, "name": "First Atoms", "visual": "atoms", "advance_resource": "hydrogen", "advance_amount": 150.0},
	{"id": 3, "name": "Gas Clouds", "visual": "clouds", "advance_resource": "nebula", "advance_amount": 150.0},
	{"id": 4, "name": "First Stars", "visual": "stars", "advance_resource": "", "advance_amount": 0.0},
]

const GENERATORS := [
	{"id": "fluctuation", "name": "Quantum Fluctuation", "era": 0, "cost_resource": "energy", "base_cost": 10.0, "cost_growth": 1.15, "produces": "energy", "base_rate": 0.2},
	{"id": "inflation", "name": "Inflation Field", "era": 0, "cost_resource": "energy", "base_cost": 120.0, "cost_growth": 1.16, "produces": "energy", "base_rate": 1.5},
	{"id": "quark", "name": "Quark Field", "era": 1, "cost_resource": "energy", "base_cost": 200.0, "cost_growth": 1.15, "produces": "protons", "base_rate": 0.1},
	{"id": "baryon", "name": "Baryogenesis", "era": 1, "cost_resource": "energy", "base_cost": 1500.0, "cost_growth": 1.17, "produces": "protons", "base_rate": 1.0},
	{"id": "nucleo", "name": "Nucleosynthesis", "era": 2, "cost_resource": "energy", "base_cost": 2000.0, "cost_growth": 1.16, "produces": "hydrogen", "base_rate": 0.1},
	{"id": "recomb", "name": "Recombination", "era": 2, "cost_resource": "energy", "base_cost": 12000.0, "cost_growth": 1.18, "produces": "hydrogen", "base_rate": 0.8},
	{"id": "cloud", "name": "Molecular Cloud", "era": 3, "cost_resource": "energy", "base_cost": 20000.0, "cost_growth": 1.16, "produces": "nebula", "base_rate": 0.1},
	{"id": "collapse", "name": "Gravitational Collapse", "era": 3, "cost_resource": "energy", "base_cost": 120000.0, "cost_growth": 1.18, "produces": "nebula", "base_rate": 0.7},
	{"id": "protostar", "name": "Protostar", "era": 4, "cost_resource": "energy", "base_cost": 200000.0, "cost_growth": 1.16, "produces": "heavy", "base_rate": 0.1},
	{"id": "fusion", "name": "Stellar Fusion", "era": 4, "cost_resource": "energy", "base_cost": 1200000.0, "cost_growth": 1.18, "produces": "heavy", "base_rate": 0.6},
]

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
