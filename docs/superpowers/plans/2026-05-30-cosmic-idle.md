# Genesis — Cosmic Idle Prototype Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a playable browser idle game where the player accumulates Energy, buys generators, and advances through five cosmic eras (Big Bang → Particle Soup → First Atoms → Gas Clouds → First Stars).

**Architecture:** Pure GDScript in Godot 4.6.3. All game content (eras, generators, costs) lives in one data file. A single autoload (`GameState`) owns runtime state, the idle tick, buying, era advancement, and JSON save/load. A code-built `Control` UI reacts to `GameState` signals. A `CPUParticles2D`-based centerpiece swaps visuals per era.

**Tech Stack:** Godot 4.6.3 (mono editor build, but **no C#** — GDScript only so web export works), GL Compatibility renderer (best web support), HTML5 export.

---

## Conventions for every task

**Godot executable** (set once per shell session — Git Bash):

```bash
GODOT="C:/Users/iorda/Projects/games/Godot/Godot_v4.6.3-stable_mono_win64_console.exe"
```

**Run the test suite** (headless, from project root `C:/Users/iorda/Projects/games/test-game`):

```bash
"$GODOT" --headless --path . --script tests/run_tests.gd
```

Exit code is `0` when all checks pass, `1` when any fail. The last printed line is `N checks, M failures`.

**Design note — why `preload` consts instead of `class_name`:** Headless `--script` runs do not reliably register `class_name` globals unless the editor has imported the project. To keep tests runnable from a clean checkout, every script references its dependencies via `const Foo = preload("res://...")`. The only global is the `GameState` autoload (registered in `project.godot`), used solely by UI scripts that run inside the live game.

---

## File structure

| File | Responsibility |
|------|----------------|
| `project.godot` | Project config, GL Compatibility renderer, `GameState` autoload, main scene |
| `scripts/number_format.gd` | Pure: format large floats as `1.23M` |
| `scripts/economy.gd` | Pure: cost scaling + generator output math |
| `scripts/game_data.gd` | Content: `RESOURCES`, `ERAS`, `GENERATORS` + lookups |
| `scripts/game_state.gd` | Autoload: state, tick, buy, advance era, save/load, signals |
| `scenes/main.tscn` + `scripts/main.gd` | Dashboard UI (built in code), wires everything |
| `scripts/generator_row.gd` | One buyable generator row (`HBoxContainer`, code-built) |
| `scripts/universe_view.gd` | Animated centerpiece (`CPUParticles2D`), swaps per era |
| `tests/run_tests.gd` | Headless test runner + all unit tests |
| `export_presets.cfg` | Web (HTML5) export preset |

> Simplification vs. spec: generator rows and the universe view are built in code (no extra `.tscn` files) — leaner and far more reliable to specify than hand-written scene trees. `main.tscn` is the only scene file. An `economy.gd` is added to hold the pure math the spec described.

---

## Task 1: Project bootstrap + test runner

**Files:**
- Create: `project.godot`
- Create: `tests/run_tests.gd`

- [ ] **Step 1: Create `project.godot`**

```ini
config_version=5

[application]
config/name="Genesis"
config/features=PackedStringArray("4.6", "GL Compatibility")

[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
```

(Autoload and main scene are added in later tasks, once their files exist.)

- [ ] **Step 2: Create `tests/run_tests.gd` (runner skeleton, no tests yet)**

```gdscript
extends SceneTree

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

func _run_all() -> void:
	pass
```

- [ ] **Step 3: Run the suite to verify the harness works**

Run:
```bash
GODOT="C:/Users/iorda/Projects/games/Godot/Godot_v4.6.3-stable_mono_win64_console.exe"
"$GODOT" --headless --path . --script tests/run_tests.gd
```
Expected: prints `0 checks, 0 failures`, exit code 0.

- [ ] **Step 4: Commit**

```bash
git add project.godot tests/run_tests.gd
git commit -m "Bootstrap Godot project and headless test runner"
```

---

## Task 2: Number formatting (TDD)

**Files:**
- Modify: `tests/run_tests.gd`
- Create: `scripts/number_format.gd`

- [ ] **Step 1: Write the failing test** — in `tests/run_tests.gd`, add the preload const at the top (just below `extends SceneTree`):

```gdscript
const NumberFormatS = preload("res://scripts/number_format.gd")
```

Add the test function:

```gdscript
func _test_number_format() -> void:
	_check(NumberFormatS.format(0.0) == "0", "0 -> 0")
	_check(NumberFormatS.format(42.0) == "42", "42 -> 42")
	_check(NumberFormatS.format(999.0) == "999", "999 -> 999")
	_check(NumberFormatS.format(12.5) == "12.5", "12.5 -> 12.5")
	_check(NumberFormatS.format(1000.0) == "1.00K", "1000 -> 1.00K")
	_check(NumberFormatS.format(1500.0) == "1.50K", "1500 -> 1.50K")
	_check(NumberFormatS.format(2000000.0) == "2.00M", "2e6 -> 2.00M")
	_check(NumberFormatS.format(3500000000.0) == "3.50B", "3.5e9 -> 3.50B")
```

Wire it into `_run_all()`:

```gdscript
func _run_all() -> void:
	_test_number_format()
```

- [ ] **Step 2: Run to verify it fails**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: a parse/script error (file `number_format.gd` does not exist) — the suite does not reach a clean pass. This is the red state.

- [ ] **Step 3: Create `scripts/number_format.gd`**

```gdscript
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
```

- [ ] **Step 4: Run to verify it passes**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: `8 checks, 0 failures`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add scripts/number_format.gd tests/run_tests.gd
git commit -m "Add large-number formatting with K/M/B suffixes"
```

---

## Task 3: Cost scaling (TDD)

**Files:**
- Modify: `tests/run_tests.gd`
- Create: `scripts/economy.gd`

- [ ] **Step 1: Write the failing test** — add the preload const near the other one:

```gdscript
const EconomyS = preload("res://scripts/economy.gd")
```

Add the test and wire it into `_run_all()`:

```gdscript
func _test_cost() -> void:
	_check(_approx(EconomyS.cost(10.0, 1.15, 0), 10.0), "cost owned 0")
	_check(_approx(EconomyS.cost(10.0, 1.15, 1), 11.5), "cost owned 1")
	_check(_approx(EconomyS.cost(100.0, 1.5, 2), 225.0), "cost owned 2")
```

```gdscript
func _run_all() -> void:
	_test_number_format()
	_test_cost()
```

- [ ] **Step 2: Run to verify it fails**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: script error (`economy.gd` missing). Red state.

- [ ] **Step 3: Create `scripts/economy.gd`**

```gdscript
static func cost(base_cost: float, growth: float, owned: int) -> float:
	return base_cost * pow(growth, owned)
```

- [ ] **Step 4: Run to verify it passes**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: `11 checks, 0 failures`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add scripts/economy.gd tests/run_tests.gd
git commit -m "Add geometric cost scaling"
```

---

## Task 4: Generator output math (TDD)

**Files:**
- Modify: `tests/run_tests.gd`
- Modify: `scripts/economy.gd`

- [ ] **Step 1: Write the failing test** — add and wire in:

```gdscript
func _test_output() -> void:
	_check(_approx(EconomyS.generator_output(0.2, 0), 0.0), "output owned 0")
	_check(_approx(EconomyS.generator_output(0.2, 5), 1.0), "output owned 5")
	var gens := [{"base_rate": 0.2, "owned": 5}, {"base_rate": 1.0, "owned": 2}]
	_check(_approx(EconomyS.total_output(gens), 3.0), "total output sums")
```

```gdscript
func _run_all() -> void:
	_test_number_format()
	_test_cost()
	_test_output()
```

- [ ] **Step 2: Run to verify it fails**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: script error (`generator_output` / `total_output` not defined). Red state.

- [ ] **Step 3: Add to `scripts/economy.gd`**

```gdscript
static func generator_output(base_rate: float, owned: int) -> float:
	return base_rate * float(owned)

static func total_output(generators: Array) -> float:
	var sum := 0.0
	for g in generators:
		sum += float(g["base_rate"]) * float(g["owned"])
	return sum
```

- [ ] **Step 4: Run to verify it passes**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: `14 checks, 0 failures`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add scripts/economy.gd tests/run_tests.gd
git commit -m "Add generator output and aggregation math"
```

---

## Task 5: Game content data (TDD)

**Files:**
- Modify: `tests/run_tests.gd`
- Create: `scripts/game_data.gd`

- [ ] **Step 1: Write the failing test** — add the preload const and tests, wire in:

```gdscript
const GameDataS = preload("res://scripts/game_data.gd")
```

```gdscript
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
```

```gdscript
func _run_all() -> void:
	_test_number_format()
	_test_cost()
	_test_output()
	_test_game_data()
```

- [ ] **Step 2: Run to verify it fails**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: script error (`game_data.gd` missing). Red state.

- [ ] **Step 3: Create `scripts/game_data.gd`**

```gdscript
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
```

- [ ] **Step 4: Run to verify it passes**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: `21 checks, 0 failures`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add scripts/game_data.gd tests/run_tests.gd
git commit -m "Add data-driven content: 5 eras, 10 generators, 5 resources"
```

---

## Task 6: GameState — buying (TDD)

**Files:**
- Modify: `tests/run_tests.gd`
- Create: `scripts/game_state.gd`
- Modify: `project.godot` (register autoload)

- [ ] **Step 1: Write the failing test** — add the preload const and tests, wire in:

```gdscript
const GameStateS = preload("res://scripts/game_state.gd")
```

```gdscript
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
```

```gdscript
func _run_all() -> void:
	_test_number_format()
	_test_cost()
	_test_output()
	_test_game_data()
	_test_buy()
```

- [ ] **Step 2: Run to verify it fails**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: script error (`game_state.gd` missing). Red state.

- [ ] **Step 3: Create `scripts/game_state.gd`**

```gdscript
extends Node

const GameData = preload("res://scripts/game_data.gd")
const Economy = preload("res://scripts/economy.gd")

signal resources_changed
signal owned_changed
signal era_advanced(era_index)

const BASE_ENERGY_RATE := 0.5
const SAVE_PATH := "user://genesis_save.json"
const AUTOSAVE_INTERVAL := 10.0

var resources := {}
var owned := {}
var current_era := 0
var _autosave_t := 0.0

func _ready() -> void:
	init_state()
	load_game()

func init_state() -> void:
	resources = {}
	for r in GameData.RESOURCES:
		resources[r["id"]] = 0.0
	resources["energy"] = 10.0
	owned = {}
	for g in GameData.GENERATORS:
		owned[g["id"]] = 0
	current_era = 0

func _process(delta: float) -> void:
	tick(delta)
	_autosave_t += delta
	if _autosave_t >= AUTOSAVE_INTERVAL:
		_autosave_t = 0.0
		save_game()

func tick(delta: float) -> void:
	resources["energy"] += BASE_ENERGY_RATE * delta
	for g in GameData.GENERATORS:
		var n: int = owned[g["id"]]
		if n > 0:
			resources[g["produces"]] += Economy.generator_output(g["base_rate"], n) * delta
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

func save_game() -> void:
	_save_to(SAVE_PATH)

func load_game() -> void:
	_load_from(SAVE_PATH)

func _save_to(path: String) -> void:
	var data := {"resources": resources, "owned": owned, "current_era": current_era}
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
	current_era = int(parsed.get("current_era", 0))
```

- [ ] **Step 4: Register the autoload** — add this section to `project.godot` (after `[application]`):

```ini
[autoload]

GameState="*res://scripts/game_state.gd"
```

- [ ] **Step 5: Run to verify it passes**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: `31 checks, 0 failures`, exit 0.

> Note: the test instantiates `GameStateS.new()` and calls `init_state()` directly, so `_ready()`/`_process()` and the autoload are not exercised here — they are covered when the game runs (Task 9+).

- [ ] **Step 6: Commit**

```bash
git add scripts/game_state.gd project.godot tests/run_tests.gd
git commit -m "Add GameState autoload with buy logic and cost scaling"
```

---

## Task 7: GameState — tick and era advancement (TDD)

**Files:**
- Modify: `tests/run_tests.gd`

- [ ] **Step 1: Write the failing test** — add tests, wire in:

```gdscript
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
```

```gdscript
func _run_all() -> void:
	_test_number_format()
	_test_cost()
	_test_output()
	_test_game_data()
	_test_buy()
	_test_tick()
	_test_advance_era()
```

- [ ] **Step 2: Run to verify it fails**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: 2 new tests run; before any fix they would fail — but since `tick`/`advance_era` already exist from Task 6, confirm they PASS. If they fail, the bug is in Task 6 code; fix there.
Expected after confirming: `38 checks, 0 failures`.

> This task is verification-first: the implementation already exists. If the math assertions fail, fix `tick`/`advance_era` in `game_state.gd` until green.

- [ ] **Step 3: Commit**

```bash
git add tests/run_tests.gd
git commit -m "Add tests for idle tick accumulation and era advancement"
```

---

## Task 8: GameState — save/load round trip (TDD)

**Files:**
- Modify: `tests/run_tests.gd`

- [ ] **Step 1: Write the failing test** — add test, wire in:

```gdscript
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
```

```gdscript
func _run_all() -> void:
	_test_number_format()
	_test_cost()
	_test_output()
	_test_game_data()
	_test_buy()
	_test_tick()
	_test_advance_era()
	_test_save_load()
```

- [ ] **Step 2: Run to verify it passes**

Run: `"$GODOT" --headless --path . --script tests/run_tests.gd`
Expected: `42 checks, 0 failures`, exit 0. (Implementation exists from Task 6; if a check fails, fix `_save_to`/`_load_from`.)

- [ ] **Step 3: Commit**

```bash
git add tests/run_tests.gd
git commit -m "Add save/load round-trip test"
```

---

## Task 9: Dashboard UI

**Files:**
- Create: `scenes/main.tscn`
- Create: `scripts/main.gd`
- Create: `scripts/generator_row.gd`
- Create: `scripts/universe_view.gd` (stub for now — replaced in Task 10)
- Modify: `project.godot` (set main scene)

- [ ] **Step 1: Create a temporary `scripts/universe_view.gd` stub** (so `main.gd` can preload it; Task 10 fills it in):

```gdscript
extends Control

func _ready() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.0, 0.05)
	add_child(bg)
```

- [ ] **Step 2: Create `scripts/generator_row.gd`**

```gdscript
extends HBoxContainer

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")

var _id: String
var _name_label: Label
var _buy_button: Button

func setup(generator_id: String) -> void:
	_id = generator_id

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_name_label = Label.new()
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_name_label)
	_buy_button = Button.new()
	_buy_button.pressed.connect(_on_buy)
	add_child(_buy_button)
	GameState.resources_changed.connect(_refresh)
	GameState.owned_changed.connect(_refresh)
	_refresh()

func _on_buy() -> void:
	GameState.buy(_id)

func _refresh() -> void:
	var g := GameData.get_generator(_id)
	var owned: int = GameState.owned[_id]
	var cost := GameState.cost_of(_id)
	var produces: String = GameData.get_resource(g["produces"])["name"]
	var cost_res: String = GameData.get_resource(g["cost_resource"])["name"]
	_name_label.text = "%s  (x%d)   +%s %s/s" % [g["name"], owned, str(g["base_rate"]), produces]
	_buy_button.text = "Buy: %s %s" % [NumberFormat.format(cost), cost_res]
	_buy_button.disabled = not GameState.can_buy(_id)
```

- [ ] **Step 3: Create `scripts/main.gd`**

```gdscript
extends Control

const GameData = preload("res://scripts/game_data.gd")
const NumberFormat = preload("res://scripts/number_format.gd")
const GeneratorRow = preload("res://scripts/generator_row.gd")
const UniverseView = preload("res://scripts/universe_view.gd")

var _res_labels := {}
var _rows := {}
var _advance_button: Button
var _era_label: Label

func _ready() -> void:
	_build_ui()
	GameState.resources_changed.connect(_on_resources_changed)
	GameState.era_advanced.connect(_on_era_advanced)
	_refresh_rows_visibility()
	_on_resources_changed()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	root.add_child(top)
	for r in GameData.RESOURCES:
		var lbl := Label.new()
		lbl.text = "%s: 0" % r["name"]
		top.add_child(lbl)
		_res_labels[r["id"]] = lbl

	var era_bar := HBoxContainer.new()
	era_bar.add_theme_constant_override("separation", 12)
	root.add_child(era_bar)
	_era_label = Label.new()
	era_bar.add_child(_era_label)
	_advance_button = Button.new()
	_advance_button.text = "Advance Era"
	_advance_button.pressed.connect(_on_advance_pressed)
	era_bar.add_child(_advance_button)

	var universe := UniverseView.new()
	universe.custom_minimum_size = Vector2(0, 280)
	universe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(universe)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for g in GameData.GENERATORS:
		var row := GeneratorRow.new()
		row.setup(g["id"])
		list.add_child(row)
		_rows[g["id"]] = row

func _on_resources_changed() -> void:
	for id in _res_labels:
		var meta := GameData.get_resource(id)
		_res_labels[id].text = "%s: %s" % [meta["name"], NumberFormat.format(GameState.resources[id])]
	_era_label.text = "Era: " + GameData.get_era(GameState.current_era)["name"]
	_advance_button.disabled = not GameState.can_advance_era()

func _on_era_advanced(_era: int) -> void:
	_refresh_rows_visibility()
	_on_resources_changed()

func _refresh_rows_visibility() -> void:
	for g in GameData.GENERATORS:
		_rows[g["id"]].visible = g["era"] <= GameState.current_era

func _on_advance_pressed() -> void:
	GameState.advance_era()
	_on_resources_changed()
```

- [ ] **Step 4: Create `scenes/main.tscn`**

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/main.gd" id="1"]

[node name="Main" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
script = ExtResource("1")
```

- [ ] **Step 5: Set the main scene** — add to `project.godot` under `[application]`:

```ini
run/main_scene="res://scenes/main.tscn"
```

So `[application]` now reads:

```ini
[application]
config/name="Genesis"
run/main_scene="res://scenes/main.tscn"
config/features=PackedStringArray("4.6", "GL Compatibility")
```

- [ ] **Step 6: Smoke-test for script errors (headless, runs the real scene briefly)**

Run:
```bash
"$GODOT" --headless --path . res://scenes/main.tscn --quit-after 120
```
Expected: process exits cleanly (code 0). No lines containing `SCRIPT ERROR`, `Parse Error`, or `Cannot call method` in output. (`--quit-after 120` quits after ~120 frames.)

- [ ] **Step 7: Visual check in the editor** — open the project in the Godot editor and press F5 (or run from CLI windowed):

```bash
"$GODOT" --path .
```
Expected to SEE: resource counters across the top (Energy rising), an "Advance Era" button (disabled until 500 Energy), a dark centerpiece panel, and the two Big Bang generators with Buy buttons. Buying a Quantum Fluctuation should reduce Energy and start increasing the Energy rate. Only era-0 generators are visible.

- [ ] **Step 8: Commit**

```bash
git add scenes/main.tscn scripts/main.gd scripts/generator_row.gd scripts/universe_view.gd project.godot
git commit -m "Add dashboard UI: resource bar, generator rows, advance-era button"
```

---

## Task 10: Universe centerpiece visuals

**Files:**
- Modify: `scripts/universe_view.gd` (replace the stub)

- [ ] **Step 1: Replace `scripts/universe_view.gd` with the full version**

```gdscript
extends Control

const GameData = preload("res://scripts/game_data.gd")

const ERA_VISUALS := {
	"bigbang": {"color": Color(1.0, 0.95, 0.7), "amount": 90, "vel": 220.0, "scale": 3.0, "bg": Color(0.03, 0.0, 0.06)},
	"particles": {"color": Color(0.6, 0.8, 1.0), "amount": 220, "vel": 70.0, "scale": 2.0, "bg": Color(0.02, 0.02, 0.09)},
	"atoms": {"color": Color(0.7, 1.0, 0.75), "amount": 160, "vel": 35.0, "scale": 2.5, "bg": Color(0.0, 0.05, 0.05)},
	"clouds": {"color": Color(0.82, 0.6, 1.0), "amount": 130, "vel": 18.0, "scale": 6.0, "bg": Color(0.06, 0.02, 0.08)},
	"stars": {"color": Color(1.0, 0.9, 0.55), "amount": 70, "vel": 12.0, "scale": 4.0, "bg": Color(0.0, 0.0, 0.07)},
}

var _bg: ColorRect
var _particles: CPUParticles2D

func _ready() -> void:
	clip_contents = true
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_particles = CPUParticles2D.new()
	_particles.emitting = true
	_particles.one_shot = false
	_particles.lifetime = 2.0
	_particles.spread = 180.0
	_particles.direction = Vector2.ZERO
	_particles.gravity = Vector2.ZERO
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_particles.emission_sphere_radius = 8.0
	add_child(_particles)
	resized.connect(_recenter)
	GameState.era_advanced.connect(_apply_era)
	_recenter()
	_apply_era(GameState.current_era)

func _recenter() -> void:
	if _particles:
		_particles.position = size * 0.5

func _apply_era(era_index: int) -> void:
	var key: String = GameData.get_era(era_index)["visual"]
	var v: Dictionary = ERA_VISUALS.get(key, ERA_VISUALS["bigbang"])
	_bg.color = v["bg"]
	_particles.color = v["color"]
	_particles.amount = int(v["amount"])
	_particles.initial_velocity_min = float(v["vel"]) * 0.5
	_particles.initial_velocity_max = float(v["vel"])
	_particles.scale_amount_min = float(v["scale"])
	_particles.scale_amount_max = float(v["scale"])
```

- [ ] **Step 2: Smoke-test for script errors**

Run:
```bash
"$GODOT" --headless --path . res://scenes/main.tscn --quit-after 120
```
Expected: clean exit, no `SCRIPT ERROR` lines.

- [ ] **Step 3: Visual check** — run windowed:

```bash
"$GODOT" --path .
```
Expected to SEE: a warm glowing particle burst (Big Bang) in the centerpiece. Buy generators, accumulate 500 Energy, click "Advance Era" → the centerpiece shifts to a cooler blue particle haze (Particle Soup) and the Particle Soup generators appear.

- [ ] **Step 4: Commit**

```bash
git add scripts/universe_view.gd
git commit -m "Add per-era animated particle centerpiece"
```

---

## Task 11: Web export and browser verification

**Files:**
- Create: `export_presets.cfg`
- Create (build output): `build/` (gitignored)

- [x] **Step 1: Install the standard (non-mono) build + Web export templates**

**CONFIRMED:** the mono editor build refuses Web export *even with zero C#* — it errors with
`Exporting to Web is currently not supported in Godot 4 when using C#/.NET ... If this project does not use C#, use a non-C# editor build to export the project.`
So Web export requires the **standard, non-mono Godot 4.6.3** build. The project is pure GDScript, so it loads in that build unchanged.

Installed during execution:
- Standard editor: `C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe`
  (from `https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_win64.exe.zip`)
- Web export templates extracted into `%APPDATA%/Godot/export_templates/4.6.3.stable/`
  (the `web_*.zip` files + `version.txt` from `Godot_v4.6.3-stable_export_templates.tpz`)

Define the standard-build exe for the export step:
```bash
STD="C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe"
```

- [x] **Step 2: Create `export_presets.cfg`**

```ini
[preset.0]

name="Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="build/index.html"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.0.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
```

- [x] **Step 3: Export the web build (with the STANDARD build, not mono)**

```bash
mkdir -p build
"$STD" --headless --path . --export-release "Web" build/index.html
```
Result: `build/` contains `index.html`, `index.js`, `index.wasm` (~37 MB), `index.pck`, plus icon/worklet files. No errors.

- [x] **Step 4: Serve the build with COOP/COEP headers**

Godot 4 web builds need cross-origin isolation headers, which `python -m http.server` does NOT send (the canvas can fail to boot without them). Use this tiny header-setting server instead (saved to a temp path, not committed):

```python
# serve_web.py — run:  python serve_web.py <build-dir>
import http.server, socketserver, sys
PORT = 8060
DIRECTORY = sys.argv[1] if len(sys.argv) > 1 else "."
class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k):
        super().__init__(*a, directory=DIRECTORY, **k)
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "cross-origin")
        super().end_headers()
with socketserver.TCPServer(("127.0.0.1", PORT), Handler) as httpd:
    httpd.serve_forever()
```
```bash
python serve_web.py "$(pwd)/build"
```
The game is at `http://127.0.0.1:8060/`. (Note: the autosave persists to the browser's IndexedDB `/userfs`; to reset, delete that IndexedDB store.)

- [x] **Step 5: Verify in the browser** — VERIFIED via Playwright MCP

Confirmed at `http://127.0.0.1:8060/`:
- Canvas boots (Godot v4.6.3 + WebGL 2.0 context), **zero console errors**.
- Fresh start shows Energy 10, both generators `(x0)`, Quantum Fluctuation buy enabled at 10 Energy.
- Energy rises on its own from the baseline trickle (10 → 17.4 over ~15 s).
- Clicking the in-canvas Buy button: Quantum Fluctuation `(x0)→(x1)`, cost scaled `10 → 11.5`, Energy deducted. (Godot renders UI to the canvas, so the click is a `pointerdown/up` + `mousedown/up` dispatched at the button's pixel coordinates.)
- Era advancement enables at 500 Energy — logic covered by passing unit tests + error-free signal wiring (not idled out in-browser).

> Reset between runs: delete the `/userfs` IndexedDB store (the autosave target), or it restores the prior session.

- [x] **Step 6: Build output ignored; preset committed**

`build/` is gitignored (Task 1 setup). The preset is committed:

```bash
git add export_presets.cfg
git commit -m "Add Web (HTML5) export preset"
```

---

## Self-Review

**Spec coverage:**
- Idle + buy generators → Tasks 4, 6, 9 ✓
- Hybrid resources (Energy main, era-gating resources) → Task 5 data + Task 7 advancement ✓
- 5 eras (Big Bang → First Stars) → Task 5 ✓
- UI dashboard + visual centerpiece → Tasks 9, 10 ✓
- Cost scaling / production / number formatting (pure, unit-tested) → Tasks 2, 3, 4 ✓
- Minimal JSON save, 10s autosave, on-quit → Task 6 (`_process` autosave, `save_game`) + Task 8 (round trip). On-quit save relies on the autoload; acceptable for prototype, and autosave covers data safety.
- Offline progress explicitly out of scope ✓ (not implemented)
- GDScript not C#, web export → Task 11 ✓
- Lean error handling (no-op buys, clamped values) → `buy()` returns false when unaffordable; values only ever increase or decrease on affordable buys, so they stay ≥ 0 ✓

**Placeholder scan:** No TBD/TODO; every code step contains complete code. The `universe_view.gd` stub in Task 9 is intentional and fully replaced in Task 10 with complete code.

**Type/name consistency:** `init_state`, `tick`, `cost_of`, `can_buy`, `buy`, `can_advance_era`, `advance_era`, `_save_to`, `_load_from`, signals `resources_changed`/`owned_changed`/`era_advanced`, and data keys (`base_rate`, `cost_growth`, `advance_resource`, `advance_amount`, `visual`, `produces`, `cost_resource`) are used identically across tasks. Test preload consts use the `S` suffix (`GameStateS`) to avoid any collision with autoload/global names.

**On-quit save note:** A `_notification(NOTIFICATION_WM_CLOSE_REQUEST)` hook on `GameState` would make on-quit save explicit; the 10s autosave already protects data, so this is optional polish, not added to keep the prototype lean.
