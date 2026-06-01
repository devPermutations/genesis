extends Node

const GameData = preload("res://scripts/game_data.gd")
const Economy = preload("res://scripts/economy.gd")

signal resources_changed
signal owned_changed
signal era_advanced(era_index)
signal insight_changed
signal crunched(gained_insight)
signal supernova_triggered(heavy_produced)

const BASE_ENERGY_RATE := 0.5
const SAVE_PATH := "user://genesis_save.json"
const AUTOSAVE_INTERVAL := 10.0

var resources := {}
var owned := {}
var current_era := 0
var _autosave_t := 0.0
var insight := 0
var constants := {}
var cycles := 0

func _ready() -> void:
	init_meta()
	init_state()
	# Running from the editor always starts a fresh universe; exported builds persist.
	if not OS.has_feature("editor"):
		load_game()

func init_state() -> void:
	resources = {}
	for r in GameData.RESOURCES:
		resources[r["id"]] = 0.0
	resources["energy"] = 10.0
	resources["hydrogen"] = Economy.starting_hydrogen(int(constants.get("baryon_asymmetry", 0)))
	owned = {}
	for g in GameData.GENERATORS:
		owned[g["id"]] = 0
	current_era = 0

func init_meta() -> void:
	# Hard reset of the persistent meta-layer (Insight, constants, cycle count).
	# Runs at boot before load, and on a full data wipe -- never on a per-cycle crunch.
	insight = 0
	constants = {}
	for c in GameData.CONSTANTS:
		constants[c["id"]] = 0
	cycles = 0

func _process(delta: float) -> void:
	tick(delta)
	if OS.has_feature("editor"):
		return
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_INTERVAL:
		_autosave_t = 0.0
		save_game()

func tick(delta: float) -> void:
	var mult := Economy.output_multiplier(int(constants.get("primordial_density", 0)))
	resources["energy"] += BASE_ENERGY_RATE * mult * delta
	# Additive producers (base energy + raw matter) add their tier directly.
	for g in GameData.GENERATORS:
		var n: int = owned[g["id"]]
		if n > 0 and g["consumes"] == "":
			resources[g["produces"]] += Economy.generator_output(g["base_rate"], n) * mult * delta
	# Fusion converters consume the rung below. Process highest tier first (the
	# converters are listed ascending, so iterate in reverse) so matter climbs
	# one rung per tick instead of racing the whole ladder in a single frame.
	var fusion: Array = []
	for g in GameData.GENERATORS:
		if g["consumes"] != "":
			fusion.append(g)
	for i in range(fusion.size() - 1, -1, -1):
		var g: Dictionary = fusion[i]
		var n: int = owned[g["id"]]
		if n == 0:
			continue
		var moved := Economy.convert_amount(g["base_rate"], n, resources[g["consumes"]], delta, mult)
		resources[g["consumes"]] -= moved
		resources[g["produces"]] += moved
		# Fusion is exothermic -- it pumps energy back, the feedback that lets the
		# economy outrun exponential costs (and trails off toward the iron wall).
		resources["energy"] += moved * float(g.get("energy_per_fusion", 0.0))
	resources_changed.emit()

func cost_of(generator_id: String) -> float:
	var g := GameData.get_generator(generator_id)
	return Economy.cost(g["base_cost"], g["cost_growth"], owned[generator_id])

func can_buy(generator_id: String) -> bool:
	var g := GameData.get_generator(generator_id)
	return resources[g["cost_resource"]] >= cost_of(generator_id)

func buy(generator_id: String) -> bool:
	if not can_buy(generator_id):
		return false
	var g := GameData.get_generator(generator_id)
	resources[g["cost_resource"]] -= cost_of(generator_id)
	owned[generator_id] += 1
	owned_changed.emit()
	resources_changed.emit()
	return true

func can_advance_era() -> bool:
	var era := GameData.get_era(current_era)
	if era["advance_resource"] == "":
		return false
	return resources[era["advance_resource"]] >= era["advance_amount"]

func advance_era() -> bool:
	if not can_advance_era():
		return false
	current_era += 1
	era_advanced.emit(current_era)
	return true

func can_crunch() -> bool:
	return Economy.insight_reward(current_era, resources["energy"]) > 0

func crunch() -> int:
	var gained := Economy.insight_reward(current_era, resources["energy"])
	if gained <= 0:
		return 0
	insight += gained
	cycles += 1
	init_state()
	insight_changed.emit()
	owned_changed.emit()
	resources_changed.emit()
	era_advanced.emit(current_era)
	crunched.emit(gained)
	return gained

func constant_cost_of(id: String) -> int:
	var c := GameData.get_constant(id)
	return Economy.constant_cost(int(c["base_cost"]), int(c["cost_growth"]), int(constants.get(id, 0)))

func can_buy_constant(id: String) -> bool:
	return insight >= constant_cost_of(id)

func buy_constant(id: String) -> bool:
	if not can_buy_constant(id):
		return false
	insight -= constant_cost_of(id)
	constants[id] = int(constants.get(id, 0)) + 1
	insight_changed.emit()
	return true

func can_supernova() -> bool:
	return resources["iron"] >= GameData.SUPERNOVA_MIN_IRON

func trigger_supernova() -> float:
	if not can_supernova():
		return 0.0
	var produced := Economy.supernova_heavy(resources["iron"], GameData.SUPERNOVA_YIELD)
	resources["heavy"] += produced
	resources["iron"] = 0.0
	resources_changed.emit()
	supernova_triggered.emit(produced)
	return produced

func apply_antimatter_nudge(nudge_fraction: float) -> float:
	var bonus := Economy.antimatter_bonus(int(constants.get("baryon_asymmetry", 0)), nudge_fraction)
	resources["hydrogen"] += bonus
	resources_changed.emit()
	return bonus

func save_game() -> void:
	_save_to(SAVE_PATH)

func load_game() -> void:
	_load_from(SAVE_PATH)

func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	init_meta()
	init_state()
	_autosave_t = 0.0
	resources_changed.emit()
	owned_changed.emit()
	era_advanced.emit(current_era)

func _save_to(path: String) -> void:
	var data := {
		"resources": resources,
		"owned": owned,
		"current_era": current_era,
		"insight": insight,
		"constants": constants,
		"cycles": cycles,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _load_from(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for k in parsed.get("resources", {}):
		if resources.has(k):
			resources[k] = float(parsed["resources"][k])
	for k in parsed.get("owned", {}):
		if owned.has(k):
			owned[k] = int(parsed["owned"][k])
	current_era = clampi(int(parsed.get("current_era", 0)), 0, GameData.ERAS.size() - 1)
	insight = int(parsed.get("insight", 0))
	cycles = int(parsed.get("cycles", 0))
	for k in parsed.get("constants", {}):
		if constants.has(k):
			constants[k] = int(parsed["constants"][k])
