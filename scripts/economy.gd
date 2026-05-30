static func cost(base_cost: float, growth: float, owned: int) -> float:
	return base_cost * pow(growth, owned)
