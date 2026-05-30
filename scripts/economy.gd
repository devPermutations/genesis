static func cost(base_cost: float, growth: float, owned: int) -> float:
	return base_cost * pow(growth, owned)

static func generator_output(base_rate: float, owned: int) -> float:
	return base_rate * float(owned)

static func total_output(generators: Array) -> float:
	var sum := 0.0
	for g in generators:
		sum += float(g["base_rate"]) * float(g["owned"])
	return sum
