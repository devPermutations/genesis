const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx"]

static func format(value: float) -> String:
	if value < 1000.0:
		if value == floor(value):
			return str(int(value))
		return "%.1f" % value
	var v := value
	var tier := 0
	while v >= 1000.0 and tier < SUFFIXES.size() - 1:
		v /= 1000.0
		tier += 1
	return "%.2f%s" % [v, SUFFIXES[tier]]
