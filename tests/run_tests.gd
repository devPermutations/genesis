extends SceneTree

const NumberFormatS = preload("res://scripts/number_format.gd")
const EconomyS = preload("res://scripts/economy.gd")
const GameDataS = preload("res://scripts/game_data.gd")
const GameStateS = preload("res://scripts/game_state.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run_all()
	print("%d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		print("FAIL: " + msg)

func _approx(a: float, b: float, eps := 0.0001) -> bool:
	return abs(a - b) < eps

func _test_number_format() -> void:
	_check(NumberFormatS.format(0.0) == "0", "0 -> 0")
	_check(NumberFormatS.format(42.0) == "42", "42 -> 42")
	_check(NumberFormatS.format(999.0) == "999", "999 -> 999")
	_check(NumberFormatS.format(12.5) == "12.5", "12.5 -> 12.5")
	_check(NumberFormatS.format(1000.0) == "1.00K", "1000 -> 1.00K")
	_check(NumberFormatS.format(1500.0) == "1.50K", "1500 -> 1.50K")
	_check(NumberFormatS.format(2000000.0) == "2.00M", "2e6 -> 2.00M")
	_check(NumberFormatS.format(3500000000.0) == "3.50B", "3.5e9 -> 3.50B")

func _test_cost() -> void:
	_check(_approx(EconomyS.cost(10.0, 1.15, 0), 10.0), "cost owned 0")
	_check(_approx(EconomyS.cost(10.0, 1.15, 1), 11.5), "cost owned 1")
	_check(_approx(EconomyS.cost(100.0, 1.5, 2), 225.0), "cost owned 2")

func _test_output() -> void:
	_check(_approx(EconomyS.generator_output(0.2, 0), 0.0), "output owned 0")
	_check(_approx(EconomyS.generator_output(0.2, 5), 1.0), "output owned 5")
	var gens := [{"base_rate": 0.2, "owned": 5}, {"base_rate": 1.0, "owned": 2}]
	_check(_approx(EconomyS.total_output(gens), 3.0), "total output sums")

func _test_game_data() -> void:
	_check(GameDataS.ERAS.size() == 5, "five eras")
	_check(GameDataS.get_era(0)["name"] == "Big Bang", "era 0 name")
	_check(GameDataS.get_era(4)["advance_resource"] == "", "last era has no gate")
	_check(GameDataS.get_generator("fluctuation")["produces"] == "energy", "fluctuation produces energy")
	_check(GameDataS.get_generator("nope").is_empty(), "missing generator -> empty")
	_check(GameDataS.get_resource("energy")["name"] == "Energy", "energy resource name")
	# Data integrity: every generator references valid resources
	var res_ids := []
	for r in GameDataS.RESOURCES:
		res_ids.append(r["id"])
	var ok := true
	for g in GameDataS.GENERATORS:
		if not (g["produces"] in res_ids) or not (g["cost_resource"] in res_ids):
			ok = false
	_check(ok, "all generators reference valid resources")

func _test_buy() -> void:
	var gs = GameStateS.new()
	gs.init_state()
	_check(_approx(gs.resources["energy"], 10.0), "starts with 10 energy")
	_check(gs.owned["fluctuation"] == 0, "starts with 0 fluctuations")
	_check(_approx(gs.cost_of("fluctuation"), 10.0), "first fluctuation costs 10")
	_check(gs.can_buy("fluctuation"), "can buy first fluctuation")
	_check(gs.buy("fluctuation") == true, "buy succeeds")
	_check(gs.owned["fluctuation"] == 1, "now owns 1")
	_check(_approx(gs.resources["energy"], 0.0), "energy spent")
	_check(_approx(gs.cost_of("fluctuation"), 11.5), "next costs 11.5")
	_check(gs.can_buy("fluctuation") == false, "cannot afford next")
	_check(gs.buy("fluctuation") == false, "buy fails when unaffordable")
	gs.free()

func _test_tick() -> void:
	var gs = GameStateS.new()
	gs.init_state()
	# baseline energy only, no generators
	gs.tick(1.0)
	_check(_approx(gs.resources["energy"], 10.5), "baseline adds 0.5/s")
	# with two fluctuations (0.2/s each) over 2s = 0.8 energy, plus baseline 1.0
	gs.init_state()
	gs.owned["fluctuation"] = 2
	gs.tick(2.0)
	_check(_approx(gs.resources["energy"], 10.0 + 1.0 + 0.8), "generators + baseline accumulate")
	gs.free()

func _test_advance_era() -> void:
	var gs = GameStateS.new()
	gs.init_state()
	_check(gs.can_advance_era() == false, "cannot advance without gate met")
	gs.resources["energy"] = 500.0
	_check(gs.can_advance_era() == true, "gate met at 500 energy")
	_check(gs.advance_era() == true, "advance succeeds")
	_check(gs.current_era == 1, "now in era 1")
	# era 4 is terminal
	gs.current_era = 4
	_check(gs.can_advance_era() == false, "last era cannot advance")
	gs.free()

func _test_save_load() -> void:
	var tmp := "user://test_save_tmp.json"
	var gs = GameStateS.new()
	gs.init_state()
	gs.owned["fluctuation"] = 5
	gs.resources["energy"] = 1234.0
	gs.current_era = 2
	gs._save_to(tmp)
	var gs2 = GameStateS.new()
	gs2.init_state()
	gs2._load_from(tmp)
	_check(gs2.owned["fluctuation"] == 5, "owned restored")
	_check(_approx(gs2.resources["energy"], 1234.0), "energy restored")
	_check(gs2.current_era == 2, "era restored")
	# loading a missing file is a no-op (keeps init state)
	var gs3 = GameStateS.new()
	gs3.init_state()
	gs3._load_from("user://does_not_exist_12345.json")
	_check(_approx(gs3.resources["energy"], 10.0), "missing file keeps init state")
	gs.free(); gs2.free(); gs3.free()
	var d := DirAccess.open("user://")
	if d:
		d.remove("test_save_tmp.json")

func _test_constants_data() -> void:
	_check(GameDataS.CONSTANTS.size() == 2, "two constants defined")
	_check(GameDataS.get_constant("baryon_asymmetry")["name"] == "Baryon Asymmetry", "baryon constant name")
	_check(GameDataS.get_constant("primordial_density")["name"] == "Primordial Density", "density constant name")
	_check(GameDataS.get_constant("nope").is_empty(), "missing constant -> empty")

func _test_loop_economy() -> void:
	# output multiplier: +10% per Primordial Density level
	_check(_approx(EconomyS.output_multiplier(0), 1.0), "density 0 -> x1.0")
	_check(_approx(EconomyS.output_multiplier(5), 1.5), "density 5 -> x1.5")
	# starting hydrogen: 5 per Baryon Asymmetry level
	_check(_approx(EconomyS.starting_hydrogen(0), 0.0), "baryon 0 -> 0 H")
	_check(_approx(EconomyS.starting_hydrogen(3), 15.0), "baryon 3 -> 15 H")
	# constant cost: base * growth^level (integer Insight)
	_check(EconomyS.constant_cost(2, 2, 0) == 2, "cost level 0")
	_check(EconomyS.constant_cost(2, 2, 1) == 4, "cost level 1")
	_check(EconomyS.constant_cost(3, 2, 2) == 12, "cost level 2")
	_check(EconomyS.constant_cost(1, 2, 10) == 1024, "cost high level (power of two)")
	_check(EconomyS.constant_cost(3, 3, 5) == 729, "cost non-power-of-two growth rounds correctly")
	# insight reward: 3 per era reached + floor(sqrt(energy/100))
	_check(EconomyS.insight_reward(0, 0.0) == 0, "no progress -> 0 insight")
	_check(EconomyS.insight_reward(4, 0.0) == 12, "era 4 -> 12 insight")
	_check(EconomyS.insight_reward(0, 400.0) == 2, "400 energy -> 2 insight")
	_check(EconomyS.insight_reward(4, 10000.0) == 22, "era 4 + 10k energy -> 22 insight")

func _test_meta_init_and_effects() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	_check(gs.insight == 0, "insight starts 0")
	_check(gs.cycles == 0, "cycles start 0")
	_check(gs.constants["baryon_asymmetry"] == 0, "baryon starts level 0")
	_check(gs.constants["primordial_density"] == 0, "density starts level 0")
	# Baryon Asymmetry seeds starting Hydrogen on a fresh cycle
	gs.constants["baryon_asymmetry"] = 2
	gs.insight = 5
	gs.cycles = 2
	gs.init_state()
	_check(_approx(gs.resources["hydrogen"], 10.0), "baryon 2 -> 10 starting hydrogen")
	_check(_approx(gs.resources["energy"], 10.0), "energy still starts at 10")
	_check(gs.insight == 5, "init_state preserves insight")
	_check(gs.cycles == 2, "init_state preserves cycles")
	# Primordial Density multiplies tick output
	gs.constants["primordial_density"] = 10  # x2.0
	gs.init_state()  # resets resources; constants persist (they live on the object)
	gs.owned["fluctuation"] = 5              # 0.2 * 5 = 1.0/s base
	gs.tick(1.0)
	# baseline 0.5*2 + generators 1.0*2 = 1.0 + 2.0 = 3.0 added to energy
	_check(_approx(gs.resources["energy"], 13.0), "density 10 doubles tick output")
	gs.free()

func _test_clear_save_resets_meta() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.insight = 10
	gs.cycles = 4
	gs.constants["baryon_asymmetry"] = 3
	gs.clear_save()
	_check(gs.insight == 0, "clear_save resets insight")
	_check(gs.cycles == 0, "clear_save resets cycles")
	_check(gs.constants["baryon_asymmetry"] == 0, "clear_save resets constants")
	gs.free()

func _test_crunch_and_constants() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.init_state()
	# cannot crunch a brand-new universe (reward is 0)
	_check(gs.can_crunch() == false, "fresh universe cannot crunch")
	# push progress, then crunch
	gs.current_era = 4
	gs.resources["energy"] = 10000.0
	gs.owned["fluctuation"] = 7
	_check(gs.can_crunch() == true, "progressed universe can crunch")
	var gained := gs.crunch()
	_check(gained == 22, "crunch yields 22 insight (era4 + 10k)")
	_check(gs.insight == 22, "insight banked")
	_check(gs.cycles == 1, "cycle count incremented")
	_check(gs.current_era == 0, "era reset to Big Bang")
	_check(gs.owned["fluctuation"] == 0, "structures reset")
	_check(_approx(gs.resources["energy"], 10.0), "energy reset to 10")
	# spend insight on a constant
	_check(gs.constant_cost_of("baryon_asymmetry") == 2, "baryon level 0 costs 2")
	_check(gs.can_buy_constant("baryon_asymmetry") == true, "can afford baryon")
	_check(gs.buy_constant("baryon_asymmetry") == true, "buy succeeds")
	_check(gs.constants["baryon_asymmetry"] == 1, "baryon now level 1")
	_check(gs.insight == 20, "insight spent (22 - 2)")
	_check(gs.constant_cost_of("baryon_asymmetry") == 4, "next baryon level costs 4")
	# constant persists through a crunch and seeds hydrogen on the next cycle
	gs.current_era = 4
	gs.resources["energy"] = 100.0
	gs.crunch()
	_check(gs.constants["baryon_asymmetry"] == 1, "constant persists through crunch")
	_check(gs.insight == 33, "second crunch banks exactly 13 more insight (20 + 13)")
	_check(_approx(gs.resources["hydrogen"], 5.0), "baryon 1 seeds 5 starting hydrogen")
	# cannot overspend
	gs.insight = 0
	_check(gs.can_buy_constant("primordial_density") == false, "cannot afford with 0 insight")
	_check(gs.buy_constant("primordial_density") == false, "buy fails when unaffordable")
	gs.free()

func _test_save_load_meta() -> void:
	var tmp := "user://test_meta_tmp.json"
	var gs = GameStateS.new()
	gs.init_meta()
	gs.init_state()
	gs.insight = 42
	gs.cycles = 3
	gs.constants["baryon_asymmetry"] = 2
	gs.constants["primordial_density"] = 1
	gs._save_to(tmp)
	var gs2 = GameStateS.new()
	gs2.init_meta()
	gs2.init_state()
	gs2._load_from(tmp)
	_check(gs2.insight == 42, "insight restored")
	_check(gs2.cycles == 3, "cycles restored")
	_check(gs2.constants["baryon_asymmetry"] == 2, "baryon level restored")
	_check(gs2.constants["primordial_density"] == 1, "density level restored")
	# a missing file leaves meta defaults intact
	var gs3 = GameStateS.new()
	gs3.init_meta()
	gs3.init_state()
	gs3._load_from("user://does_not_exist_meta_999.json")
	_check(gs3.insight == 0, "missing file keeps insight 0")
	gs.free(); gs2.free(); gs3.free()
	var d := DirAccess.open("user://")
	if d:
		d.remove("test_meta_tmp.json")

func _test_chain_data() -> void:
	_check(GameDataS.RESOURCES.size() == 11, "eleven resource tiers")
	_check(GameDataS.get_resource("silicon")["name"] == "Silicon", "silicon tier exists")
	_check(GameDataS.get_resource("iron")["name"] == "Iron", "iron tier exists")
	_check(GameDataS.get_resource("protons").is_empty(), "old protons tier removed")
	_check(GameDataS.get_resource("nebula").is_empty(), "old nebula tier removed")
	_check(GameDataS.ERAS.size() == 5, "still five eras")
	_check(GameDataS.get_era(1)["advance_resource"] == "quarks", "era 1 gates on quarks")
	_check(GameDataS.get_era(2)["advance_resource"] == "helium", "era 2 gates on helium")
	_check(GameDataS.get_era(3)["advance_resource"] == "silicon", "era 3 gates on silicon")
	_check(GameDataS.get_era(3)["name"] == "Stellar Fusion", "era 3 renamed")
	_check(GameDataS.get_era(4)["advance_resource"] == "", "era 4 terminal")
	_check(GameDataS.get_generator("fluctuation")["consumes"] == "", "base producer is additive")
	_check(GameDataS.get_generator("quark_field")["consumes"] == "", "quark field is additive")
	_check(GameDataS.get_generator("helium_fuser")["consumes"] == "hydrogen", "helium fuses from hydrogen")
	_check(GameDataS.get_generator("iron_fuser")["consumes"] == "silicon", "iron fuses from silicon")
	_check(GameDataS.get_generator("iron_fuser")["produces"] == "iron", "iron fuser tops the chain")
	# the fusion ladder is unbroken: each fuser consumes the rung below's output
	var ladder_in := ["hydrogen", "helium", "carbon", "oxygen", "neon", "magnesium", "silicon"]
	var ladder_out := ["helium", "carbon", "oxygen", "neon", "magnesium", "silicon", "iron"]
	var fusers := ["helium_fuser", "carbon_fuser", "oxygen_fuser", "neon_fuser", "magnesium_fuser", "silicon_fuser", "iron_fuser"]
	var ladder_ok := true
	for i in range(fusers.size()):
		var fg := GameDataS.get_generator(fusers[i])
		if fg["consumes"] != ladder_in[i] or fg["produces"] != ladder_out[i]:
			ladder_ok = false
	_check(ladder_ok, "fusion ladder is unbroken hydrogen -> ... -> iron")
	var res_ids := []
	for r in GameDataS.RESOURCES:
		res_ids.append(r["id"])
	var ok := true
	for g in GameDataS.GENERATORS:
		var c: String = g.get("consumes", "")
		if c != "" and not (c in res_ids):
			ok = false
		if not (g["produces"] in res_ids) or not (g["cost_resource"] in res_ids):
			ok = false
	_check(ok, "all generator produces/consumes/cost reference valid tiers")
	_check(GameDataS.SUPERNOVA_MIN_IRON > 0.0, "supernova has a minimum iron threshold")
	_check(GameDataS.SUPERNOVA_YIELD > 0.0, "supernova has a heavy yield")

func _test_chain_economy() -> void:
	# convert_amount: min(rate*owned*mult*delta, available)
	_check(_approx(EconomyS.convert_amount(0.4, 10, 100.0, 1.0, 1.0), 4.0), "wants 4, plenty available")
	_check(_approx(EconomyS.convert_amount(0.4, 10, 2.0, 1.0, 1.0), 2.0), "throttled to 2 available")
	_check(_approx(EconomyS.convert_amount(0.4, 10, 100.0, 1.0, 2.0), 8.0), "multiplier doubles throughput")
	_check(_approx(EconomyS.convert_amount(0.4, 10, 100.0, 0.5, 1.0), 2.0), "half delta halves throughput")
	_check(_approx(EconomyS.convert_amount(0.4, 0, 100.0, 1.0, 1.0), 0.0), "no owned -> 0")
	_check(_approx(EconomyS.convert_amount(0.4, 10, 0.0, 1.0, 1.0), 0.0), "no input -> 0")
	# supernova_heavy: iron * yield
	_check(_approx(EconomyS.supernova_heavy(100.0, 0.5), 50.0), "100 iron -> 50 heavy")
	_check(_approx(EconomyS.supernova_heavy(0.0, 0.5), 0.0), "no iron -> 0 heavy")

func _test_fusion_tick() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.init_state()
	gs.resources["hydrogen"] = 100.0
	gs.owned["helium_fuser"] = 10        # 0.4 * 10 = 4.0/s
	gs.tick(1.0)
	_check(_approx(gs.resources["hydrogen"], 96.0), "helium fuser consumed 4 hydrogen")
	_check(_approx(gs.resources["helium"], 4.0), "helium fuser produced 4 helium")
	gs.init_state()
	gs.resources["hydrogen"] = 2.0
	gs.owned["helium_fuser"] = 10
	gs.tick(1.0)
	_check(_approx(gs.resources["hydrogen"], 0.0), "consumed only what was available")
	_check(_approx(gs.resources["helium"], 2.0), "produced only what input allowed")
	gs.init_state()
	gs.resources["hydrogen"] = 100.0
	gs.owned["helium_fuser"] = 10
	gs.owned["carbon_fuser"] = 10
	gs.tick(1.0)
	_check(_approx(gs.resources["helium"], 4.0), "helium made on tick 1")
	_check(_approx(gs.resources["carbon"], 0.0), "carbon waits (processed before helium existed)")
	gs.tick(1.0)
	_check(gs.resources["carbon"] > 0.0, "carbon flows on tick 2")
	gs.init_state()
	gs.owned["quark_field"] = 4          # 0.5 * 4 = 2.0/s, additive
	gs.tick(1.0)
	_check(_approx(gs.resources["quarks"], 2.0), "additive quark field produces quarks")
	gs.free()

func _test_supernova() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.init_state()
	_check(gs.can_supernova() == false, "no iron -> cannot supernova")
	gs.resources["iron"] = GameDataS.SUPERNOVA_MIN_IRON
	_check(gs.can_supernova() == true, "exactly at threshold -> can supernova")
	gs.resources["iron"] = 100.0
	_check(gs.can_supernova() == true, "enough iron -> can supernova")
	var produced := gs.trigger_supernova()
	_check(_approx(produced, 50.0), "100 iron * 0.5 yield = 50 heavy")
	_check(_approx(gs.resources["heavy"], 50.0), "heavy banked")
	_check(_approx(gs.resources["iron"], 0.0), "all iron consumed")
	_check(gs.can_supernova() == false, "iron spent -> cannot supernova again")
	gs.resources["iron"] = 10.0
	_check(gs.trigger_supernova() == 0.0, "below threshold yields nothing")
	_check(_approx(gs.resources["iron"], 10.0), "iron untouched below threshold")
	_check(_approx(gs.resources["heavy"], 50.0), "heavy unchanged below threshold")
	gs.free()

func _test_exothermic_fusion() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.init_state()
	gs.resources["hydrogen"] = 100.0
	gs.resources["energy"] = 0.0
	gs.owned["helium_fuser"] = 10        # fuses 0.4 * 10 = 4 hydrogen/s
	gs.tick(1.0)
	var epf: float = GameDataS.get_generator("helium_fuser")["energy_per_fusion"]
	# energy = baseline 0.5 + fusion byproduct (4 fused * energy_per_fusion)
	_check(_approx(gs.resources["energy"], 0.5 + 4.0 * epf), "fusion releases an energy byproduct")
	_check(epf > 0.0, "helium fusion is exothermic")
	_check(GameDataS.get_generator("iron_fuser")["energy_per_fusion"] < epf, "fusion yield falls up the ladder toward iron")
	gs.free()

func _test_antimatter_economy() -> void:
	_check(GameDataS.ANTIMATTER_NUDGE_CAP > 0.0, "nudge cap defined")
	_check(GameDataS.ANTIMATTER_TAP_STEP > 0.0, "tap step defined")
	_check(GameDataS.ANTIMATTER_DUEL_TIME > 0.0, "duel time defined")
	# bonus = baseline starting hydrogen (5 * baryon level) * nudge fraction
	_check(_approx(EconomyS.antimatter_bonus(4, 0.25), 5.0), "baryon 4 baseline 20 * 0.25 = 5")
	_check(_approx(EconomyS.antimatter_bonus(0, 0.25), 0.0), "no asymmetry -> no bonus")
	_check(_approx(EconomyS.antimatter_bonus(2, 0.0), 0.0), "no nudge -> no bonus")

func _test_antimatter_nudge() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.constants["baryon_asymmetry"] = 4
	gs.init_state()    # seeds baseline hydrogen = 5 * 4 = 20
	_check(_approx(gs.resources["hydrogen"], 20.0), "baseline hydrogen from constant")
	var bonus := gs.apply_antimatter_nudge(0.25)
	_check(_approx(bonus, 5.0), "nudge bonus = 20 * 0.25 = 5")
	_check(_approx(gs.resources["hydrogen"], 25.0), "bonus added on top of baseline")
	# zero asymmetry -> nothing survives, nudge does nothing
	gs.init_meta()
	gs.init_state()
	var b0 := gs.apply_antimatter_nudge(0.25)
	_check(_approx(b0, 0.0), "no asymmetry -> no nudge bonus")
	_check(_approx(gs.resources["hydrogen"], 0.0), "hydrogen stays 0")
	gs.free()

func _run_all() -> void:
	_test_constants_data()
	_test_number_format()
	_test_cost()
	_test_output()
	_test_game_data()
	_test_buy()
	_test_tick()
	_test_advance_era()
	_test_save_load()
	_test_loop_economy()
	_test_meta_init_and_effects()
	_test_clear_save_resets_meta()
	_test_crunch_and_constants()
	_test_save_load_meta()
	_test_chain_data()
	_test_chain_economy()
	_test_fusion_tick()
	_test_supernova()
	_test_exothermic_fusion()
	_test_antimatter_economy()
	_test_antimatter_nudge()
