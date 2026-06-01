static func cost(base_cost: float, growth: float, owned: int) -> float:
	return base_cost * pow(growth, owned)

static func generator_output(base_rate: float, owned: int) -> float:
	return base_rate * float(owned)

static func total_output(generators: Array) -> float:
	var sum := 0.0
	for g in generators:
		sum += float(g["base_rate"]) * float(g["owned"])
	return sum

static func output_multiplier(primordial_density_level: int) -> float:
	return 1.0 + 0.10 * float(primordial_density_level)

static func starting_hydrogen(baryon_asymmetry_level: int) -> float:
	return 5.0 * float(baryon_asymmetry_level)

static func constant_cost(base_cost: int, growth: int, level: int) -> int:
	return base_cost * int(round(pow(float(growth), float(level))))

static func insight_reward(highest_era: int, energy: float) -> int:
	var era_bonus := highest_era * 3
	var matter_bonus := int(floor(sqrt(max(energy, 0.0) / 100.0)))
	return era_bonus + matter_bonus

static func convert_amount(base_rate: float, owned: int, available_input: float, delta: float, mult: float) -> float:
	var wanted := base_rate * float(owned) * mult * delta
	return min(wanted, max(available_input, 0.0))

static func supernova_heavy(iron: float, yield_per_iron: float) -> float:
	return max(iron, 0.0) * yield_per_iron

static func antimatter_bonus(baryon_level: int, nudge_fraction: float) -> float:
	return starting_hydrogen(baryon_level) * nudge_fraction
