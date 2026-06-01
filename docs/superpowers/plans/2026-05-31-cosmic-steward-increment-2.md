# Increment 2 — The Transmutation Chain Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the flat "Energy buys everything + gate tokens" economy with a real element chain — additive producers feed a consuming fusion ladder (Hydrogen→Helium→…→Iron), and a repeatable Supernova converts accumulated Iron into Heavy elements.

**Architecture:** Stay data-driven and evolve in place. `game_data.gd` gains the 11 resource tiers, remapped eras, and converters carrying a new `consumes` field (`""` = additive producer, otherwise the input tier it eats). `economy.gd` gains pure `convert_amount` (input-throttled throughput) and `supernova_heavy` (yield) helpers. `game_state.gd::tick` is redesigned: additive producers add their tier, then fusion converters run **highest-tier-first** so matter propagates one rung per tick; a new `trigger_supernova()` consumes all Iron for Heavy. The UI is mostly free (chips/cards build from data); only a Supernova button and a scroll for the 11 resources are new. All logic is TDD'd against `tests/run_tests.gd`.

**Tech Stack:** Godot 4.6.3 (standard non-mono build), GDScript, code-built UI, custom SceneTree headless test runner.

---

## Reference commands

Run the test suite (prints `N checks, 0 failures`):
```bash
cd "C:/Users/iorda/Projects/games/test-game" && "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . --script res://tests/run_tests.gd 2>&1 | tail -3
```

Boot the game headless (UI smoke check — clean = only `=== boot done ===`):
```bash
cd "C:/Users/iorda/Projects/games/test-game" && timeout 6 "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . 2>&1 | grep -iE "error|script error|parse" | grep -viE "vulkan|opengl|navigation|display|audio|driver|texture" ; echo "=== boot done ==="
```

---

## Design reference (what the data encodes)

**Tiers (11):** `energy, quarks, hydrogen, helium, carbon, oxygen, neon, magnesium, silicon, iron, heavy`

**Structures:**
- Base (Energy, additive): `fluctuation`, `inflation` — unchanged.
- Additive producers (`consumes:""`): `quark_field`→quarks, `hydrogen_well`→hydrogen.
- Fusion converters (`consumes` the rung below): `helium_fuser`(hydrogen→helium), `carbon_fuser`(helium→carbon), `oxygen_fuser`(carbon→oxygen), `neon_fuser`(oxygen→neon), `magnesium_fuser`(neon→magnesium), `silicon_fuser`(magnesium→silicon), `iron_fuser`(silicon→iron).
- Supernova: repeatable action consuming **all** Iron → Heavy (`SUPERNOVA_YIELD` per Iron, needs `SUPERNOVA_MIN_IRON`).

**Conversion rule:** a converter moves `min(base_rate × owned × mult × delta, available_input)` from input to output, 1:1. Fusion runs highest→lowest tier each tick, so a rung consumes the *previous* tick's lower-tier output (one rung per tick).

**Eras remap:** `Big Bang(energy) → Particle Soup(quarks) → First Atoms(helium) → Stellar Fusion(silicon) → Supernova(terminal)`. Visual keys (`bigbang/particles/atoms/clouds/stars`) are preserved so `universe_view.gd` is untouched.

**Increment 1 compatibility:** Energy stays the base/build currency; `fluctuation`/`inflation` stay additive (so `_test_buy`/`_test_tick` pass); the era-0 gate stays `energy` 500 (so `_test_advance_era` passes); `hydrogen` still exists (so Baryon Asymmetry seeding works). Prestige, constants, and saves are untouched.

---

## File structure

| File | Change |
|------|--------|
| `scripts/game_data.gd` | Replace `RESOURCES`, `ERAS`, `GENERATORS`; add `SUPERNOVA_YIELD`/`SUPERNOVA_MIN_IRON` |
| `scripts/cosmic_theme.gd` | Replace `RESOURCE_COLORS` with the 11 tiers |
| `scripts/economy.gd` | Add `convert_amount`, `supernova_heavy` |
| `scripts/game_state.gd` | Redesign `tick`; add `can_supernova`/`trigger_supernova` + `supernova_triggered` signal |
| `scripts/main.gd` | Add Supernova button + handler + refresh; wrap resource rail in a scroll |
| `scripts/generator_row.gd` | Tooltip shows conversion for fusion converters |
| `tests/run_tests.gd` | New test functions + registration |

---

## Task 1: Resource tiers, era remap, converter data, theme colors

**Files:** Modify `scripts/game_data.gd`, `scripts/cosmic_theme.gd`; Test `tests/run_tests.gd`.

- [ ] **Step 1: Write the failing test.** Add to `tests/run_tests.gd`:

```gdscript
func _test_chain_data() -> void:
	# 11 tiers, old markers gone
	_check(GameDataS.RESOURCES.size() == 11, "eleven resource tiers")
	_check(GameDataS.get_resource("silicon")["name"] == "Silicon", "silicon tier exists")
	_check(GameDataS.get_resource("iron")["name"] == "Iron", "iron tier exists")
	_check(GameDataS.get_resource("protons").is_empty(), "old protons tier removed")
	_check(GameDataS.get_resource("nebula").is_empty(), "old nebula tier removed")
	# eras remapped onto chain milestones, still 5, era 4 terminal
	_check(GameDataS.ERAS.size() == 5, "still five eras")
	_check(GameDataS.get_era(1)["advance_resource"] == "quarks", "era 1 gates on quarks")
	_check(GameDataS.get_era(2)["advance_resource"] == "helium", "era 2 gates on helium")
	_check(GameDataS.get_era(3)["advance_resource"] == "silicon", "era 3 gates on silicon")
	_check(GameDataS.get_era(3)["name"] == "Stellar Fusion", "era 3 renamed")
	_check(GameDataS.get_era(4)["advance_resource"] == "", "era 4 terminal")
	# converters carry a consumes field
	_check(GameDataS.get_generator("fluctuation")["consumes"] == "", "base producer is additive")
	_check(GameDataS.get_generator("quark_field")["consumes"] == "", "quark field is additive")
	_check(GameDataS.get_generator("helium_fuser")["consumes"] == "hydrogen", "helium fuses from hydrogen")
	_check(GameDataS.get_generator("iron_fuser")["consumes"] == "silicon", "iron fuses from silicon")
	_check(GameDataS.get_generator("iron_fuser")["produces"] == "iron", "iron fuser tops the chain")
	# every consumes is "" or a valid resource id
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
	# supernova tuning present
	_check(GameDataS.SUPERNOVA_MIN_IRON > 0.0, "supernova has a minimum iron threshold")
	_check(GameDataS.SUPERNOVA_YIELD > 0.0, "supernova has a heavy yield")
```

Register it: add `_test_chain_data()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure.** Use the test command. Expected: FAIL (e.g. `RESOURCES.size()` is 5, or `consumes` key missing).

- [ ] **Step 3: Replace `RESOURCES` in `scripts/game_data.gd`.** Replace the entire existing `const RESOURCES := [...]` block with:

```gdscript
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
```

- [ ] **Step 4: Replace `ERAS`.** Replace the entire existing `const ERAS := [...]` block with:

```gdscript
const ERAS := [
	{"id": 0, "name": "Big Bang", "visual": "bigbang", "advance_resource": "energy", "advance_amount": 500.0},
	{"id": 1, "name": "Particle Soup", "visual": "particles", "advance_resource": "quarks", "advance_amount": 150.0},
	{"id": 2, "name": "First Atoms", "visual": "atoms", "advance_resource": "helium", "advance_amount": 150.0},
	{"id": 3, "name": "Stellar Fusion", "visual": "clouds", "advance_resource": "silicon", "advance_amount": 100.0},
	{"id": 4, "name": "Supernova", "visual": "stars", "advance_resource": "", "advance_amount": 0.0},
]
```

- [ ] **Step 5: Replace `GENERATORS` and add supernova tuning.** Replace the entire existing `const GENERATORS := [...]` block with:

```gdscript
const GENERATORS := [
	# Base energy producers (additive)
	{"id": "fluctuation", "name": "Quantum Fluctuation", "era": 0, "cost_resource": "energy", "base_cost": 10.0, "cost_growth": 1.15, "produces": "energy", "consumes": "", "base_rate": 0.2},
	{"id": "inflation", "name": "Inflation Field", "era": 0, "cost_resource": "energy", "base_cost": 120.0, "cost_growth": 1.16, "produces": "energy", "consumes": "", "base_rate": 1.5},
	# Additive matter producers
	{"id": "quark_field", "name": "Quark Field", "era": 1, "cost_resource": "energy", "base_cost": 200.0, "cost_growth": 1.15, "produces": "quarks", "consumes": "", "base_rate": 0.5},
	{"id": "hydrogen_well", "name": "Hydrogen Well", "era": 2, "cost_resource": "energy", "base_cost": 2000.0, "cost_growth": 1.16, "produces": "hydrogen", "consumes": "", "base_rate": 0.5},
	# Fusion converters (consume the rung below). LISTED IN ASCENDING TIER ORDER --
	# game_state.tick relies on this to process them highest-first.
	{"id": "helium_fuser", "name": "Helium Fuser", "era": 2, "cost_resource": "energy", "base_cost": 5000.0, "cost_growth": 1.17, "produces": "helium", "consumes": "hydrogen", "base_rate": 0.4},
	{"id": "carbon_fuser", "name": "Carbon Fuser", "era": 3, "cost_resource": "energy", "base_cost": 20000.0, "cost_growth": 1.17, "produces": "carbon", "consumes": "helium", "base_rate": 0.35},
	{"id": "oxygen_fuser", "name": "Oxygen Fuser", "era": 3, "cost_resource": "energy", "base_cost": 60000.0, "cost_growth": 1.17, "produces": "oxygen", "consumes": "carbon", "base_rate": 0.3},
	{"id": "neon_fuser", "name": "Neon Fuser", "era": 3, "cost_resource": "energy", "base_cost": 180000.0, "cost_growth": 1.18, "produces": "neon", "consumes": "oxygen", "base_rate": 0.28},
	{"id": "magnesium_fuser", "name": "Magnesium Fuser", "era": 3, "cost_resource": "energy", "base_cost": 500000.0, "cost_growth": 1.18, "produces": "magnesium", "consumes": "neon", "base_rate": 0.26},
	{"id": "silicon_fuser", "name": "Silicon Fuser", "era": 3, "cost_resource": "energy", "base_cost": 1500000.0, "cost_growth": 1.18, "produces": "silicon", "consumes": "magnesium", "base_rate": 0.24},
	{"id": "iron_fuser", "name": "Iron Fuser", "era": 3, "cost_resource": "energy", "base_cost": 5000000.0, "cost_growth": 1.19, "produces": "iron", "consumes": "silicon", "base_rate": 0.2},
]

const SUPERNOVA_MIN_IRON := 50.0   # iron needed before a detonation is allowed
const SUPERNOVA_YIELD := 0.5       # heavy elements produced per iron consumed
```

- [ ] **Step 6: Replace `RESOURCE_COLORS` in `scripts/cosmic_theme.gd`.** Replace the entire existing `const RESOURCE_COLORS := {...}` block with:

```gdscript
const RESOURCE_COLORS := {
	"energy": Color(1.0, 0.541, 0.239),     # fire
	"quarks": Color(0.85, 0.30, 0.45),      # hot magenta
	"hydrogen": Color(0.42, 0.86, 0.92),    # cyan
	"helium": Color(0.55, 0.78, 1.0),       # pale blue
	"carbon": Color(0.52, 0.56, 0.62),      # graphite
	"oxygen": Color(0.40, 0.70, 1.0),       # sky blue
	"neon": Color(1.0, 0.45, 0.55),         # neon red
	"magnesium": Color(0.78, 0.85, 0.55),   # pale green
	"silicon": Color(0.72, 0.64, 0.50),     # sand
	"iron": Color(0.80, 0.50, 0.40),        # rust
	"heavy": Color(1.0, 0.83, 0.42),        # gold
}
```

- [ ] **Step 7: Run the tests to verify they pass.** Use the test command. Expected: `0 failures`. The pre-existing `_test_game_data`, `_test_buy`, `_test_tick`, `_test_advance_era` must still pass (fluctuation/inflation/energy/era-0 gate are unchanged).

- [ ] **Step 8: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/game_data.gd scripts/cosmic_theme.gd tests/run_tests.gd && git commit -m "Add element-chain tiers, converters, and remapped eras"
```

---

## Task 2: Economy — conversion throughput and supernova yield

**Files:** Modify `scripts/economy.gd`; Test `tests/run_tests.gd`.

- [ ] **Step 1: Write the failing test.** Add to `tests/run_tests.gd`:

```gdscript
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
```

Register it: add `_test_chain_economy()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure.** Test command. Expected: FAIL (`convert_amount` not found).

- [ ] **Step 3: Implement the helpers.** Append to `scripts/economy.gd`:

```gdscript
static func convert_amount(base_rate: float, owned: int, available_input: float, delta: float, mult: float) -> float:
	var wanted := base_rate * float(owned) * mult * delta
	return min(wanted, max(available_input, 0.0))

static func supernova_heavy(iron: float, yield_per_iron: float) -> float:
	return max(iron, 0.0) * yield_per_iron
```

- [ ] **Step 4: Run the tests to verify they pass.** Test command. Expected: `0 failures`.

- [ ] **Step 5: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/economy.gd tests/run_tests.gd && git commit -m "Add conversion throughput and supernova yield math"
```

---

## Task 3: Redesign tick for additive producers + consuming fusion ladder

**Files:** Modify `scripts/game_state.gd`; Test `tests/run_tests.gd`.

- [ ] **Step 1: Write the failing test.** Add to `tests/run_tests.gd`:

```gdscript
func _test_fusion_tick() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.init_state()
	# a fusion converter consumes its input 1:1 and produces its output
	gs.resources["hydrogen"] = 100.0
	gs.owned["helium_fuser"] = 10        # 0.4 * 10 = 4.0/s
	gs.tick(1.0)
	_check(_approx(gs.resources["hydrogen"], 96.0), "helium fuser consumed 4 hydrogen")
	_check(_approx(gs.resources["helium"], 4.0), "helium fuser produced 4 helium")
	# throttled by available input
	gs.init_state()
	gs.resources["hydrogen"] = 2.0
	gs.owned["helium_fuser"] = 10
	gs.tick(1.0)
	_check(_approx(gs.resources["hydrogen"], 0.0), "consumed only what was available")
	_check(_approx(gs.resources["helium"], 2.0), "produced only what input allowed")
	# one rung per tick: carbon waits a tick because fusion runs highest-first
	gs.init_state()
	gs.resources["hydrogen"] = 100.0
	gs.owned["helium_fuser"] = 10
	gs.owned["carbon_fuser"] = 10
	gs.tick(1.0)
	_check(_approx(gs.resources["helium"], 4.0), "helium made on tick 1")
	_check(_approx(gs.resources["carbon"], 0.0), "carbon waits (processed before helium existed)")
	gs.tick(1.0)
	_check(gs.resources["carbon"] > 0.0, "carbon flows on tick 2")
	# additive producers still add their tier (and energy baseline unchanged)
	gs.init_state()
	gs.owned["quark_field"] = 4          # 0.5 * 4 = 2.0/s, additive
	gs.tick(1.0)
	_check(_approx(gs.resources["quarks"], 2.0), "additive quark field produces quarks")
	gs.free()
```

Register it: add `_test_fusion_tick()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure.** Test command. Expected: FAIL (current `tick` doesn't consume; helium stays 0 / hydrogen unchanged).

- [ ] **Step 3: Replace `tick()`.** In `scripts/game_state.gd`, replace the entire existing `tick()` with:

```gdscript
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
	resources_changed.emit()
```

- [ ] **Step 4: Run the tests to verify they pass.** Test command. Expected: `0 failures`. The pre-existing `_test_tick` and `_test_meta_init_and_effects` must still pass (fluctuation is additive, so energy math is unchanged).

- [ ] **Step 5: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/game_state.gd tests/run_tests.gd && git commit -m "Redesign tick: additive producers feed a consuming fusion ladder"
```

---

## Task 4: Supernova action

**Files:** Modify `scripts/game_state.gd`; Test `tests/run_tests.gd`.

- [ ] **Step 1: Write the failing test.** Add to `tests/run_tests.gd`:

```gdscript
func _test_supernova() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	gs.init_state()
	_check(gs.can_supernova() == false, "no iron -> cannot supernova")
	gs.resources["iron"] = 100.0
	_check(gs.can_supernova() == true, "enough iron -> can supernova")
	var produced := gs.trigger_supernova()
	_check(_approx(produced, 50.0), "100 iron * 0.5 yield = 50 heavy")
	_check(_approx(gs.resources["heavy"], 50.0), "heavy banked")
	_check(_approx(gs.resources["iron"], 0.0), "all iron consumed")
	_check(gs.can_supernova() == false, "iron spent -> cannot supernova again")
	# below the minimum threshold does nothing
	gs.resources["iron"] = 10.0
	_check(gs.trigger_supernova() == 0.0, "below threshold yields nothing")
	_check(_approx(gs.resources["iron"], 10.0), "iron untouched below threshold")
	_check(_approx(gs.resources["heavy"], 50.0), "heavy unchanged below threshold")
	gs.free()
```

Register it: add `_test_supernova()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure.** Test command. Expected: FAIL (`can_supernova` not found).

- [ ] **Step 3: Add the signal.** In `scripts/game_state.gd`, add to the signal block (after `signal crunched(gained_insight)`):

```gdscript
signal supernova_triggered(heavy_produced)
```

- [ ] **Step 4: Add the methods.** In `scripts/game_state.gd`, add after `buy_constant()`:

```gdscript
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
```

- [ ] **Step 5: Run the tests to verify they pass.** Test command. Expected: `0 failures`.

- [ ] **Step 6: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/game_state.gd tests/run_tests.gd && git commit -m "Add repeatable Supernova action: consume iron, burst heavy elements"
```

---

## Task 5: UI — Supernova button, scrollable resources, converter tooltips

**Files:** Modify `scripts/main.gd`, `scripts/generator_row.gd`. No unit tests (code-built UI); verified by clean headless boot + the unit suite still passing.

- [ ] **Step 1: Add the Supernova button var.** In `scripts/main.gd`, add to the var block (after `var _crunch_button: Button`):

```gdscript
var _supernova_button: Button
```

- [ ] **Step 2: Add the Supernova button to the header.** In `_build_header()`, immediately after the block that adds `_crunch_button` to the `right` VBox (`right.add_child(_crunch_button)`), add:

```gdscript
	_supernova_button = Button.new()
	_supernova_button.text = "Trigger Supernova"
	_supernova_button.pressed.connect(_on_supernova_pressed)
	right.add_child(_supernova_button)
```

- [ ] **Step 3: Refresh + handle the button.** In `_refresh_meta()`, add as the final line:

```gdscript
	_supernova_button.disabled = not GameState.can_supernova()
```

Add the handler after `_on_crunch_pressed()`:

```gdscript
func _on_supernova_pressed() -> void:
	GameState.trigger_supernova()
```

In `_ready()`, after the `GameState.crunched.connect(...)` line, add:

```gdscript
	GameState.supernova_triggered.connect(func(_h): _refresh_meta())
```

- [ ] **Step 4: Make the resource rail scroll (11 tiers + constants overflow the bar).** In `scripts/main.gd`, replace the entire `_build_resource_rail()` function with:

```gdscript
func _build_resource_rail() -> Control:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_stretch_ratio = 20.0
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 8)
	var kicker := Label.new()
	kicker.text = "RESOURCES"
	kicker.add_theme_color_override("font_color", CosmicTheme.DIM)
	kicker.add_theme_font_size_override("font_size", 11)
	wrap.add_child(kicker)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	for r in GameData.RESOURCES:
		col.add_child(_make_resource_chip(r))
	var ck := Label.new()
	ck.text = "CONSTANTS"
	ck.add_theme_color_override("font_color", CosmicTheme.DIM)
	ck.add_theme_font_size_override("font_size", 11)
	col.add_child(ck)
	for c in GameData.CONSTANTS:
		col.add_child(_make_constant_row(c))
	scroll.add_child(col)
	wrap.add_child(scroll)
	return wrap
```

- [ ] **Step 5: Show the conversion on fusion cards.** In `scripts/generator_row.gd`, replace the final `tooltip_text = ...` line in `_refresh()` with:

```gdscript
	var consumes_id: String = g.get("consumes", "")
	if consumes_id == "":
		tooltip_text = "+%s %s / sec each" % [str(g["base_rate"]), produces]
	else:
		var consumes_name: String = GameData.get_resource(consumes_id)["name"]
		tooltip_text = "%s %s -> %s / sec each" % [str(g["base_rate"]), consumes_name, produces]
```

- [ ] **Step 6: Boot the game headless to verify it compiles and builds.** Use the boot command. Expected: only `=== boot done ===`.

- [ ] **Step 7: Run the unit suite to confirm nothing regressed.** Use the test command. Expected: `0 failures`.

- [ ] **Step 8: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/main.gd scripts/generator_row.gd && git commit -m "Add Supernova button, scrollable resource rail, converter tooltips"
```

---

## Task 6: Full verification + manual playtest

**Files:** none (verification only)

- [ ] **Step 1: Run the full test suite.** Use the test command. Expected: `N checks, 0 failures` (all original Increment-1 tests plus the new `_test_chain_data`, `_test_chain_economy`, `_test_fusion_tick`, `_test_supernova`).

- [ ] **Step 2: Boot the game headless.** Use the boot command. Expected: only `=== boot done ===`.

- [ ] **Step 3: Manual editor playtest.** Open the editor and press F5:

```bash
"C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64.exe" --path "C:/Users/iorda/Projects/games/test-game" --editor
```

Verify the chain:
- Right rail lists all 11 tiers (Energy → Heavy), scrollable, with Constants below; each chip has its spectral dot color.
- Buy Quantum Fluctuation/Inflation → Energy climbs. Advance eras (era-0 gate is Energy 500) and buy a Quark Field → Quarks accrue; a Hydrogen Well → Hydrogen accrues.
- Buy a Helium Fuser → Hydrogen is consumed and Helium rises. Hover a fuser card → tooltip reads e.g. `0.4 Hydrogen -> Helium / sec each`.
- Stack the fusion ladder up to Iron Fuser → Iron accrues (and lower tiers get drawn down as they feed upward).
- Once Iron ≥ 50, **Trigger Supernova** enables → pressing it zeroes Iron and adds Heavy Elements. Build Iron back up and detonate again.
- Crunch still works and resets the whole chain (Insight/constants persist).

- [ ] **Step 4: Final commit (only if the playtest surfaced a fix).**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add -A && git commit -m "Fix issues found in Increment 2 playtest"
```

If nothing needed fixing, the per-task commits already cover the work.

---

## Self-review notes

- **Spec/design coverage:** 11 tiers (Task 1), additive-vs-consuming converters via the `consumes` field (Tasks 1, 3), input-throttled 1:1 conversion (Task 2) processed highest-first for one-rung-per-tick propagation (Task 3), repeatable Supernova consuming all Iron for Heavy (Task 4), era remap onto chain milestones preserving visual keys (Task 1), and UI for the new resource count + Supernova action (Task 5). Conversion ratio 1:1, additive/consuming boundary at Helium, and 100%-iron supernova all match the approved design defaults.
- **Increment 1 compatibility:** `fluctuation`/`inflation` stay additive and the era-0 Energy gate is unchanged, so `_test_buy`/`_test_tick`/`_test_advance_era`/`_test_meta_init_and_effects` keep passing; prestige, constants, and saves are untouched; `hydrogen` still exists so Baryon Asymmetry seeding still works.
- **Type/name consistency:** `convert_amount(base_rate, owned, available_input, delta, mult)`, `supernova_heavy(iron, yield_per_iron)`, `can_supernova()`/`trigger_supernova()`, signal `supernova_triggered(heavy_produced)`, generator field `consumes`, and consts `SUPERNOVA_MIN_IRON`/`SUPERNOVA_YIELD` are used identically across tasks.
- **Ordering invariant:** `tick`'s highest-first fusion processing depends on the fusion converters being listed in ascending tier order in `GENERATORS` (Task 1) — documented in both the data comment and the tick comment.
- **Deferred to Increment 3+ (per parent spec):** the matter/antimatter duel, the full per-era improvement set, and the Life threshold / Biosphere door.
