# Increment 1 — Close the Prestige Loop Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the core Steward loop playable end-to-end — run a universe, voluntarily Big Crunch it for Insight, spend Insight to tune two physical constants, and start a measurably stronger next cycle — reusing today's five eras.

**Architecture:** Evolve the existing data-driven code in place. Add a `CONSTANTS` table to `game_data.gd`, pure helpers to `economy.gd` (Insight payout, output multiplier, constant cost, starting Hydrogen), and a meta-progression layer to the `GameState` autoload (`insight`, `constants`, `cycles`, plus `crunch()` and `buy_constant()`), persisted in the save. The UI gets an Insight readout + Collapse button in the header and a Constants section in the right rail. All economy/state logic is TDD'd against the headless `tests/run_tests.gd` runner; UI is verified by a clean headless boot plus a manual editor checklist.

**Tech Stack:** Godot 4.6.3 (standard non-mono build), GDScript, code-built UI, custom SceneTree headless test runner.

---

## Reference: running the test suite

Throughout this plan, "run the tests" means this exact command (from the repo root), which prints a line like `N checks, 0 failures` and exits non-zero on any failure:

```bash
cd "C:/Users/iorda/Projects/games/test-game" && "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . --script res://tests/run_tests.gd 2>&1 | tail -3
```

"Boot the game headless" (UI smoke check — confirms scripts compile and the scene builds with autoloads loaded) means:

```bash
cd "C:/Users/iorda/Projects/games/test-game" && timeout 6 "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . 2>&1 | grep -iE "error|script error|parse" | grep -viE "vulkan|opengl|navigation|display|audio|driver|texture" ; echo "=== boot done ==="
```

A clean boot prints only `=== boot done ===` (no error lines).

---

## File structure

| File | Responsibility | Change |
|------|----------------|--------|
| `scripts/game_data.gd` | Static content tables | **Add** `CONSTANTS` table + `get_constant()` |
| `scripts/economy.gd` | Pure economy math | **Add** `output_multiplier`, `starting_hydrogen`, `constant_cost`, `insight_reward` |
| `scripts/game_state.gd` | Autoload: live state, signals, save/load | **Add** meta-layer (`insight`/`constants`/`cycles`), `init_meta`, `crunch`, `buy_constant`, constant-driven `tick`/`init_state`, save/load of meta |
| `scripts/main.gd` | Top-level UI | **Add** Insight readout + Collapse button (header) and Constants section (right rail), wire signals |
| `tests/run_tests.gd` | Headless test runner | **Add** test functions and register them in `_run_all()` |

No new files. No separate component scripts for Increment 1 (the constant rows are small and built inline in `main.gd`, matching the existing resource-chip pattern).

---

## Task 1: Constants data table

**Files:**
- Modify: `scripts/game_data.gd` (add `CONSTANTS` after `GENERATORS`, and `get_constant()` after `get_resource()`)
- Test: `tests/run_tests.gd`

- [ ] **Step 1: Write the failing test**

Add this function to `tests/run_tests.gd` (anywhere among the other `_test_*` functions):

```gdscript
func _test_constants_data() -> void:
	_check(GameDataS.CONSTANTS.size() == 2, "two constants defined")
	_check(GameDataS.get_constant("baryon_asymmetry")["name"] == "Baryon Asymmetry", "baryon constant name")
	_check(GameDataS.get_constant("primordial_density")["name"] == "Primordial Density", "density constant name")
	_check(GameDataS.get_constant("nope").is_empty(), "missing constant -> empty")
```

Register it by adding `_test_constants_data()` as the first line inside `_run_all()`.

- [ ] **Step 2: Run the tests to verify the new test fails**

Run the test command above.
Expected: FAIL — output includes `Invalid access to property or key 'CONSTANTS'` or a failing check, and the final line shows `failures` > 0.

- [ ] **Step 3: Add the data + accessor**

In `scripts/game_data.gd`, add after the `GENERATORS` array (before the `static func get_generator`):

```gdscript
const CONSTANTS := [
	{"id": "baryon_asymmetry", "name": "Baryon Asymmetry", "desc": "More matter survives annihilation, seeding each new universe with Hydrogen.", "base_cost": 2, "cost_growth": 2},
	{"id": "primordial_density", "name": "Primordial Density", "desc": "A denser young universe forges everything faster.", "base_cost": 3, "cost_growth": 2},
]
```

And add this accessor after `get_resource()`:

```gdscript
static func get_constant(id: String) -> Dictionary:
	for c in CONSTANTS:
		if c["id"] == id:
			return c
	return {}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run the test command. Expected: `0 failures`.

- [ ] **Step 5: Commit**

```bash
git add scripts/game_data.gd tests/run_tests.gd
git commit -m "Add tunable physical constants data table"
```

---

## Task 2: Economy math for the loop

**Files:**
- Modify: `scripts/economy.gd` (append four static functions)
- Test: `tests/run_tests.gd`

- [ ] **Step 1: Write the failing test**

Add to `tests/run_tests.gd`:

```gdscript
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
	# insight reward: 3 per era reached + floor(sqrt(energy/100))
	_check(EconomyS.insight_reward(0, 0.0) == 0, "no progress -> 0 insight")
	_check(EconomyS.insight_reward(4, 0.0) == 12, "era 4 -> 12 insight")
	_check(EconomyS.insight_reward(0, 400.0) == 2, "400 energy -> 2 insight")
	_check(EconomyS.insight_reward(4, 10000.0) == 22, "era 4 + 10k energy -> 22 insight")
```

Register it: add `_test_loop_economy()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure**

Run the test command. Expected: FAIL — `Invalid call ... output_multiplier` / failures > 0.

- [ ] **Step 3: Implement the helpers**

Append to `scripts/economy.gd`:

```gdscript
static func output_multiplier(primordial_density_level: int) -> float:
	return 1.0 + 0.10 * float(primordial_density_level)

static func starting_hydrogen(baryon_asymmetry_level: int) -> float:
	return 5.0 * float(baryon_asymmetry_level)

static func constant_cost(base_cost: int, growth: int, level: int) -> int:
	return base_cost * int(pow(float(growth), float(level)))

static func insight_reward(highest_era: int, energy: float) -> int:
	var era_bonus := highest_era * 3
	var matter_bonus := int(floor(sqrt(max(energy, 0.0) / 100.0)))
	return era_bonus + matter_bonus
```

- [ ] **Step 4: Run the tests to verify they pass**

Run the test command. Expected: `0 failures`.

- [ ] **Step 5: Commit**

```bash
git add scripts/economy.gd tests/run_tests.gd
git commit -m "Add economy math for Insight, constants, and output scaling"
```

---

## Task 3: Meta-state init + constant-driven tick & cycle start

**Files:**
- Modify: `scripts/game_state.gd`
- Test: `tests/run_tests.gd`

This task adds the persistent meta-state fields and makes a cycle's starting Hydrogen and per-tick output respond to constants. It does NOT add crunch yet (Task 4).

- [ ] **Step 1: Write the failing test**

Add to `tests/run_tests.gd`:

```gdscript
func _test_meta_init_and_effects() -> void:
	var gs = GameStateS.new()
	gs.init_meta()
	_check(gs.insight == 0, "insight starts 0")
	_check(gs.cycles == 0, "cycles start 0")
	_check(gs.constants["baryon_asymmetry"] == 0, "baryon starts level 0")
	_check(gs.constants["primordial_density"] == 0, "density starts level 0")
	# Baryon Asymmetry seeds starting Hydrogen on a fresh cycle
	gs.constants["baryon_asymmetry"] = 2
	gs.init_state()
	_check(_approx(gs.resources["hydrogen"], 10.0), "baryon 2 -> 10 starting hydrogen")
	_check(_approx(gs.resources["energy"], 10.0), "energy still starts at 10")
	# Primordial Density multiplies tick output
	gs.constants["primordial_density"] = 10  # x2.0
	gs.init_state()  # resets resources; constants persist (they live on the object)
	gs.owned["fluctuation"] = 5              # 0.2 * 5 = 1.0/s base
	gs.tick(1.0)
	# baseline 0.5*2 + generators 1.0*2 = 1.0 + 2.0 = 3.0 added to energy
	_check(_approx(gs.resources["energy"], 13.0), "density 10 doubles tick output")
	gs.free()
```

Register it: add `_test_meta_init_and_effects()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure**

Run the test command. Expected: FAIL — `Invalid call ... init_meta` / failures > 0.

- [ ] **Step 3: Add meta fields + `init_meta`**

In `scripts/game_state.gd`, add these vars next to the existing `var current_era := 0` / `var _autosave_t := 0.0` block:

```gdscript
var insight := 0
var constants := {}
var cycles := 0
```

Add the `init_meta()` function (place it directly after `init_state()`):

```gdscript
func init_meta() -> void:
	insight = 0
	cycles = 0
	constants = {}
	for c in GameData.CONSTANTS:
		constants[c["id"]] = 0
```

- [ ] **Step 4: Seed starting Hydrogen from Baryon Asymmetry in `init_state`**

In `scripts/game_state.gd`, modify `init_state()` so the energy line is followed by a hydrogen line. The function becomes:

```gdscript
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
```

(`constants.get(..., 0)` keeps this safe for existing tests that call `init_state()` without `init_meta()`.)

- [ ] **Step 5: Apply the output multiplier in `tick`**

In `scripts/game_state.gd`, modify `tick()` to read the multiplier once and apply it to both baseline and generator output:

```gdscript
func tick(delta: float) -> void:
	var mult := Economy.output_multiplier(int(constants.get("primordial_density", 0)))
	resources["energy"] += BASE_ENERGY_RATE * mult * delta
	for g in GameData.GENERATORS:
		var n: int = owned[g["id"]]
		if n > 0:
			resources[g["produces"]] += Economy.generator_output(g["base_rate"], n) * mult * delta
	resources_changed.emit()
```

- [ ] **Step 6: Run the tests to verify they pass**

Run the test command. Expected: `0 failures` (including the pre-existing `_test_tick` / `_test_buy`, which still pass because `output_multiplier(0) == 1.0` and `starting_hydrogen(0) == 0.0`).

- [ ] **Step 7: Commit**

```bash
git add scripts/game_state.gd tests/run_tests.gd
git commit -m "Add meta-state init; constants drive starting hydrogen and output"
```

---

## Task 4: Big Crunch + buying constants

**Files:**
- Modify: `scripts/game_state.gd` (add signals + methods)
- Test: `tests/run_tests.gd`

- [ ] **Step 1: Write the failing test**

Add to `tests/run_tests.gd`:

```gdscript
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
	_check(gs.insight > 20, "insight accumulated across cycles")
	_check(_approx(gs.resources["hydrogen"], 5.0), "baryon 1 seeds 5 starting hydrogen")
	# cannot overspend
	gs.insight = 0
	_check(gs.can_buy_constant("primordial_density") == false, "cannot afford with 0 insight")
	_check(gs.buy_constant("primordial_density") == false, "buy fails when unaffordable")
	gs.free()
```

Register it: add `_test_crunch_and_constants()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure**

Run the test command. Expected: FAIL — `Invalid call ... can_crunch` / failures > 0.

- [ ] **Step 3: Add signals**

In `scripts/game_state.gd`, add to the existing signal block (after `signal era_advanced(era_index)`):

```gdscript
signal insight_changed
signal crunched(gained_insight)
```

- [ ] **Step 4: Add crunch + constant methods**

In `scripts/game_state.gd`, add these methods after `advance_era()`:

```gdscript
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
```

- [ ] **Step 5: Run the tests to verify they pass**

Run the test command. Expected: `0 failures`.

- [ ] **Step 6: Commit**

```bash
git add scripts/game_state.gd tests/run_tests.gd
git commit -m "Add voluntary Big Crunch payout and constant purchasing"
```

---

## Task 5: Persist the meta-layer in saves

**Files:**
- Modify: `scripts/game_state.gd` (`_save_to` / `_load_from`)
- Test: `tests/run_tests.gd`

- [ ] **Step 1: Write the failing test**

Add to `tests/run_tests.gd`:

```gdscript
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
	# a save without meta keys (old format) leaves defaults intact
	var gs3 = GameStateS.new()
	gs3.init_meta()
	gs3.init_state()
	gs3._load_from("user://does_not_exist_meta_999.json")
	_check(gs3.insight == 0, "missing file keeps insight 0")
	gs.free(); gs2.free(); gs3.free()
	var d := DirAccess.open("user://")
	if d:
		d.remove("test_meta_tmp.json")
```

Register it: add `_test_save_load_meta()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure**

Run the test command. Expected: FAIL — `gs2.insight` is 0, not 42; failures > 0.

- [ ] **Step 3: Write the meta keys in `_save_to`**

In `scripts/game_state.gd`, change the `data` dictionary in `_save_to()` to include the meta-layer:

```gdscript
	var data := {
		"resources": resources,
		"owned": owned,
		"current_era": current_era,
		"insight": insight,
		"constants": constants,
		"cycles": cycles,
	}
```

- [ ] **Step 4: Read the meta keys in `_load_from`**

In `scripts/game_state.gd`, in `_load_from()`, after the existing `current_era = clampi(...)` line, add:

```gdscript
	insight = int(parsed.get("insight", 0))
	cycles = int(parsed.get("cycles", 0))
	for k in parsed.get("constants", {}):
		if constants.has(k):
			constants[k] = int(parsed["constants"][k])
```

- [ ] **Step 5: Run the tests to verify they pass**

Run the test command. Expected: `0 failures`.

- [ ] **Step 6: Commit**

```bash
git add scripts/game_state.gd tests/run_tests.gd
git commit -m "Persist Insight, constants, and cycle count in saves"
```

---

## Task 6: UI — Insight readout, Collapse button, Constants section

**Files:**
- Modify: `scripts/main.gd`

No unit tests (code-built Godot UI is not unit-tested in this project); verified by a clean headless boot in this task and the manual checklist in Task 7. All wiring reuses existing patterns (`_build_header`, `_build_resource_rail`, `_make_resource_chip`, signal → refresh).

- [ ] **Step 1: Add UI state vars**

In `scripts/main.gd`, add to the var block (after `var _era_title: Label`):

```gdscript
var _insight_label: Label
var _crunch_button: Button
var _constant_buttons := {}   # constant_id -> Button
```

- [ ] **Step 2: Add Insight readout + Collapse button to the header**

In `scripts/main.gd`, in `_build_header()`, add the Insight label to the `left` column immediately after `left.add_child(_era_title)`:

```gdscript
	_insight_label = Label.new()
	_insight_label.add_theme_color_override("font_color", CosmicTheme.VIOLET)
	_insight_label.add_theme_font_size_override("font_size", 12)
	left.add_child(_insight_label)
```

And add the Collapse button to the `right` column immediately after `right.add_child(_advance_hint)`:

```gdscript
	_crunch_button = Button.new()
	_crunch_button.text = "Collapse Universe"
	_crunch_button.pressed.connect(_on_crunch_pressed)
	right.add_child(_crunch_button)
```

- [ ] **Step 3: Add a Constants section to the right rail**

In `scripts/main.gd`, in `_build_resource_rail()`, after the existing `for r in GameData.RESOURCES: wrap.add_child(_make_resource_chip(r))` loop and before `return wrap`, add:

```gdscript
	var ck := Label.new()
	ck.text = "CONSTANTS"
	ck.add_theme_color_override("font_color", CosmicTheme.DIM)
	ck.add_theme_font_size_override("font_size", 11)
	wrap.add_child(ck)
	for c in GameData.CONSTANTS:
		wrap.add_child(_make_constant_row(c))
```

Add the `_make_constant_row` builder right after `_make_resource_chip`:

```gdscript
func _make_constant_row(c: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var name_l := Label.new()
	name_l.text = c["name"]
	name_l.add_theme_font_override("font", MONO_MED)
	name_l.add_theme_font_size_override("font_size", 12)
	name_l.add_theme_color_override("font_color", CosmicTheme.INK)
	name_l.tooltip_text = c["desc"]
	box.add_child(name_l)
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(_on_buy_constant.bind(c["id"]))
	box.add_child(btn)
	_constant_buttons[c["id"]] = btn
	return box
```

- [ ] **Step 4: Add the meta refresh + handlers**

In `scripts/main.gd`, add these functions after `_on_advance_pressed()`:

```gdscript
func _refresh_meta() -> void:
	_insight_label.text = "Insight  %d" % GameState.insight
	_crunch_button.disabled = not GameState.can_crunch()
	for id in _constant_buttons:
		var lvl: int = int(GameState.constants.get(id, 0))
		var cost: int = GameState.constant_cost_of(id)
		_constant_buttons[id].text = "Lv %d    %d" % [lvl, cost]
		_constant_buttons[id].disabled = not GameState.can_buy_constant(id)

func _on_crunch_pressed() -> void:
	GameState.crunch()

func _on_buy_constant(id: String) -> void:
	GameState.buy_constant(id)
```

- [ ] **Step 5: Wire the signals and initial refresh**

In `scripts/main.gd`, in `_ready()`, after the existing `GameState.era_advanced.connect(_on_era_advanced)` line, add:

```gdscript
	GameState.insight_changed.connect(_refresh_meta)
	GameState.crunched.connect(func(_g): _refresh_meta())
```

And in `_on_resources_changed()`, add `_refresh_meta()` as the final line of the function (so Collapse availability updates as energy/era change each tick):

```gdscript
	_refresh_meta()
```

- [ ] **Step 6: Boot the game headless to verify it compiles and builds**

Run the "boot the game headless" command from the Reference section.
Expected: only `=== boot done ===` (no error lines).

- [ ] **Step 7: Commit**

```bash
git add scripts/main.gd
git commit -m "Add Insight readout, Collapse Universe button, and Constants UI"
```

---

## Task 7: Full verification + manual playtest

**Files:** none (verification only)

- [ ] **Step 1: Run the full test suite**

Run the test command from the Reference section.
Expected: final line `N checks, 0 failures` (N is higher than the original 42 — all original tests plus the five new `_test_*` functions).

- [ ] **Step 2: Boot the game headless**

Run the "boot the game headless" command.
Expected: only `=== boot done ===`.

- [ ] **Step 3: Manual editor playtest**

Open the project in the standard editor and press F5:

```bash
"C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64.exe" --path "C:/Users/iorda/Projects/games/test-game" --editor
```

Verify the loop by hand:
- Header shows `Insight  0`; **Collapse Universe** is disabled at the start.
- Idle/buy until Energy passes ~100 (or advance an era) → **Collapse Universe** enables.
- Click **Collapse Universe** → Insight increases, era resets to **Big Bang**, structures reset to ×0, Energy back to ~10.
- The right rail shows a **CONSTANTS** section with **Baryon Asymmetry** (`Lv 0   2`) and **Primordial Density** (`Lv 0   3`); buttons enable once you have enough Insight.
- Buy **Primordial Density** → confirm production is visibly faster on the next run.
- Buy **Baryon Asymmetry**, then Collapse → the new cycle starts with some **Hydrogen** already in the pool.

- [ ] **Step 4: Final commit (if any manual-fix tweaks were needed)**

Only if Step 3 surfaced a fix:

```bash
git add -A
git commit -m "Fix issues found in Increment 1 playtest"
```

If no fixes were needed, there is nothing to commit — the per-task commits already cover the work.

---

## Self-review notes

- **Spec coverage:** voluntary crunch (Task 4), Insight progress-scaled payout (Tasks 2+4), two starter constants — Baryon Asymmetry → starting Hydrogen (Tasks 1–3) and Primordial Density global production dial (Tasks 1–3), reset-on-crunch with meta persisting (Task 4), save persistence of meta + editor fresh-start compatibility (Task 5; `OS.has_feature("editor")` gate in `_ready` is unchanged so editor runs still start fresh), and headless tests for payout scaling, constant effects, and reset-vs-persist (Tasks 2–5). All spec success criteria for Increment 1 are covered.
- **Type consistency:** method/signal names are consistent across tasks — `init_meta`, `can_crunch`, `crunch`, `constant_cost_of`, `can_buy_constant`, `buy_constant`, signals `insight_changed` / `crunched(gained_insight)`; `Economy.output_multiplier`/`starting_hydrogen`/`constant_cost`/`insight_reward`; `GameData.CONSTANTS`/`get_constant`.
- **Out of scope (per spec):** transmutation chain, matter/antimatter duel, full timeline, Life threshold, Biosphere layer — all deferred to later increments.
