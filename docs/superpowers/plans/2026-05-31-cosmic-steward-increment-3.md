# Increment 3 — The Matter–Antimatter Duel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the instant Baryon-Asymmetry Hydrogen seed into a visible cycle-start beat — a matter-vs-antimatter tug-of-war that plays on the Big Bang and after every Crunch, where your tuned constant sets the surviving matter and tapping nudges a small bonus.

**Architecture:** Keep gameplay decoupled from presentation. `init_state` still seeds baseline Hydrogen instantly (state always valid, skipping the duel costs nothing but the bonus). A pure `Economy.antimatter_bonus` + `GameState.apply_antimatter_nudge` apply the optional nudge (TDD'd). A new `antimatter_duel.gd` Control is the tug-of-war overlay; `main.gd` plays it inside the boot intro and on the `crunched` signal, awaiting its `finished(nudge_fraction)` before continuing.

**Tech Stack:** Godot 4.6.3 (standard non-mono build), GDScript, code-built UI, custom SceneTree headless test runner.

---

## Reference commands

Test suite (prints `N checks, 0 failures`):
```bash
cd "C:/Users/iorda/Projects/games/test-game" && "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . --script res://tests/run_tests.gd 2>&1 | tail -3
```

Boot the game headless (clean = only `=== boot done ===`):
```bash
cd "C:/Users/iorda/Projects/games/test-game" && timeout 6 "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . 2>&1 | grep -iE "error|script error|parse" | grep -viE "vulkan|opengl|navigation|display|audio|driver|texture" ; echo "=== boot done ==="
```

Parse-check a single script (for the duel component, which isn't instantiated at boot):
```bash
cd "C:/Users/iorda/Projects/games/test-game" && "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . --check-only --script res://scripts/antimatter_duel.gd 2>&1 | grep -iE "error|parse" ; echo "=== check done ==="
```

---

## Design reference

- **Plays:** boot Big Bang + after every Crunch. ~2.5s, skippable.
- **Resting balance** set by Baryon Asymmetry: level 0 → balanced bar, "TOTAL ANNIHILATION — nothing survives" (teaches why the constant matters; tapping does nothing at level 0). Higher levels → matter ahead.
- **Tap to push matter:** each tap adds `ANTIMATTER_TAP_STEP` to a nudge fraction, capped at `ANTIMATTER_NUDGE_CAP` (+25%). The bonus = `starting_hydrogen(baryon) * nudge_fraction`, added on top of the baseline `init_state` already seeded.
- **Decoupled:** `init_state` unchanged (baseline seed stays); the duel only *adds* the nudge bonus via `GameState.apply_antimatter_nudge`. Skip = baseline only.

## File structure

| File | Change |
|------|--------|
| `scripts/game_data.gd` | Add `ANTIMATTER_NUDGE_CAP`, `ANTIMATTER_TAP_STEP`, `ANTIMATTER_DUEL_TIME` |
| `scripts/economy.gd` | Add `antimatter_bonus(baryon_level, nudge_fraction)` |
| `scripts/game_state.gd` | Add `apply_antimatter_nudge(nudge_fraction)` |
| `scripts/antimatter_duel.gd` | **New** tug-of-war overlay Control with `finished(nudge_fraction)` signal |
| `scripts/main.gd` | `_play_duel()`; call it in `_ignite` and on `crunched` |
| `tests/run_tests.gd` | New tests + registration |

---

## Task 1: Antimatter tuning constants + bonus math

**Files:** Modify `scripts/game_data.gd`, `scripts/economy.gd`; Test `tests/run_tests.gd`.

- [ ] **Step 1: Write the failing test.** Add to `tests/run_tests.gd`:

```gdscript
func _test_antimatter_economy() -> void:
	_check(GameDataS.ANTIMATTER_NUDGE_CAP > 0.0, "nudge cap defined")
	_check(GameDataS.ANTIMATTER_TAP_STEP > 0.0, "tap step defined")
	_check(GameDataS.ANTIMATTER_DUEL_TIME > 0.0, "duel time defined")
	# bonus = baseline starting hydrogen (5 * baryon level) * nudge fraction
	_check(_approx(EconomyS.antimatter_bonus(4, 0.25), 5.0), "baryon 4 baseline 20 * 0.25 = 5")
	_check(_approx(EconomyS.antimatter_bonus(0, 0.25), 0.0), "no asymmetry -> no bonus")
	_check(_approx(EconomyS.antimatter_bonus(2, 0.0), 0.0), "no nudge -> no bonus")
```

Register it: add `_test_antimatter_economy()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure.** Use the test command. Expected: FAIL (`ANTIMATTER_NUDGE_CAP` / `antimatter_bonus` not found).

- [ ] **Step 3: Add the constants.** In `scripts/game_data.gd`, add after the `SUPERNOVA_YIELD` line:

```gdscript

const ANTIMATTER_NUDGE_CAP := 0.25    # max bonus to surviving matter from tapping (+25%)
const ANTIMATTER_TAP_STEP := 0.025    # nudge added per tap (~10 taps to reach the cap)
const ANTIMATTER_DUEL_TIME := 2.5     # seconds the duel window stays open
```

- [ ] **Step 4: Add the bonus helper.** Append to `scripts/economy.gd`:

```gdscript
static func antimatter_bonus(baryon_level: int, nudge_fraction: float) -> float:
	return starting_hydrogen(baryon_level) * nudge_fraction
```

- [ ] **Step 5: Run the tests to verify they pass.** Use the test command. Expected: `0 failures`.

- [ ] **Step 6: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/game_data.gd scripts/economy.gd tests/run_tests.gd && git commit -m "Add antimatter duel tuning constants and nudge-bonus math"
```

---

## Task 2: GameState nudge application

**Files:** Modify `scripts/game_state.gd`; Test `tests/run_tests.gd`.

- [ ] **Step 1: Write the failing test.** Add to `tests/run_tests.gd`:

```gdscript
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
```

Register it: add `_test_antimatter_nudge()` to `_run_all()`.

- [ ] **Step 2: Run the tests to verify failure.** Use the test command. Expected: FAIL (`apply_antimatter_nudge` not found).

- [ ] **Step 3: Add the method.** In `scripts/game_state.gd`, add after `trigger_supernova()`:

```gdscript
func apply_antimatter_nudge(nudge_fraction: float) -> float:
	var bonus := Economy.antimatter_bonus(int(constants.get("baryon_asymmetry", 0)), nudge_fraction)
	resources["hydrogen"] += bonus
	resources_changed.emit()
	return bonus
```

- [ ] **Step 4: Run the tests to verify they pass.** Use the test command. Expected: `0 failures`.

- [ ] **Step 5: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/game_state.gd tests/run_tests.gd && git commit -m "Add apply_antimatter_nudge to bank the duel bonus into hydrogen"
```

---

## Task 3: The duel overlay component

**Files:** Create `scripts/antimatter_duel.gd`. No unit test (code-built UI, not instantiated at boot); verified by a clean parse-check and, in Task 4, by integration boot.

- [ ] **Step 1: Create the component.** Write `scripts/antimatter_duel.gd` with EXACTLY this content:

```gdscript
extends Control

# Matter-antimatter annihilation duel: a short cycle-start beat. The resting
# balance is set by Baryon Asymmetry (level 0 = total annihilation, nothing
# survives). Tapping nudges the surviving matter up to a cap. Emits
# finished(nudge_fraction) when the window ends or Skip is pressed; the caller
# applies the bonus via GameState.apply_antimatter_nudge.

const GameData = preload("res://scripts/game_data.gd")
const CosmicTheme = preload("res://scripts/cosmic_theme.gd")
const MONO_MED := preload("res://fonts/IBMPlexMono-Medium.ttf")

signal finished(nudge_fraction)

var _nudge := 0.0
var _elapsed := 0.0
var _active := false
var _baryon := 0
var _bar: Control
var _matter: ColorRect
var _anti: ColorRect
var _readout: Label

func start(baryon_level: int) -> void:
	_baryon = baryon_level
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)

	var title := Label.new()
	title.text = "ANNIHILATION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", MONO_MED)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", CosmicTheme.INK)
	col.add_child(title)

	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(480, 30)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_matter = ColorRect.new()
	_matter.color = CosmicTheme.ORANGE
	_matter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_matter)
	_anti = ColorRect.new()
	_anti.color = CosmicTheme.VIOLET
	_anti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_anti)
	col.add_child(_bar)

	_readout = Label.new()
	_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_readout.add_theme_color_override("font_color", CosmicTheme.DIM)
	_readout.add_theme_font_size_override("font_size", 12)
	col.add_child(_readout)

	var hint := Label.new()
	hint.text = "TAP TO PUSH MATTER"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", CosmicTheme.DIM)
	hint.add_theme_font_size_override("font_size", 10)
	col.add_child(hint)

	var skip := Button.new()
	skip.text = "Skip"
	skip.flat = true
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.add_theme_color_override("font_color", CosmicTheme.DIM)
	skip.pressed.connect(_finish)
	col.add_child(skip)

	_active = true
	_update_bar()

func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	var tapped := (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tapped and _baryon > 0:
		_nudge = minf(_nudge + GameData.ANTIMATTER_TAP_STEP, GameData.ANTIMATTER_NUDGE_CAP)

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_update_bar()
	if _elapsed >= GameData.ANTIMATTER_DUEL_TIME:
		_finish()

func _update_bar() -> void:
	if _bar == null or _bar.size.x <= 0.0:
		return
	var w := _bar.size.x
	var h := _bar.size.y
	var front := 0.5
	if _baryon > 0:
		front = clampf(0.5 + float(_baryon) * 0.04 + _nudge * 0.5, 0.0, 0.96)
	_matter.position = Vector2(0, 0)
	_matter.size = Vector2(w * front, h)
	_anti.position = Vector2(w * front, 0)
	_anti.size = Vector2(w * (1.0 - front), h)
	if _baryon == 0:
		_readout.text = "TOTAL ANNIHILATION -- nothing survives"
	else:
		_readout.text = "+%d%% surviving matter" % int(round(_nudge * 100.0))

func _finish() -> void:
	if not _active:
		return
	_active = false
	finished.emit(_nudge)
```

- [ ] **Step 2: Parse-check the component.** Run:

```bash
cd "C:/Users/iorda/Projects/games/test-game" && "C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64_console.exe" --headless --path . --check-only --script res://scripts/antimatter_duel.gd 2>&1 | grep -iE "error|parse" ; echo "=== check done ==="
```

Expected: only `=== check done ===` (no error lines). (This script references only `GameData`/`CosmicTheme` preloads and font — no autoload — so the isolated check resolves cleanly.)

- [ ] **Step 3: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/antimatter_duel.gd && git commit -m "Add matter-antimatter duel overlay component"
```

---

## Task 4: Play the duel from the intro and on crunch

**Files:** Modify `scripts/main.gd`. No unit test; verified by clean headless boot + the unit suite still passing.

- [ ] **Step 1: Preload the component + add a guard var.** In `scripts/main.gd`, add to the const block (after `const UniverseView = preload(...)`):

```gdscript
const AntimatterDuel = preload("res://scripts/antimatter_duel.gd")
```

And to the var block (after `var _igniting := false`):

```gdscript
var _dueling := false
```

- [ ] **Step 2: Add the duel player.** In `scripts/main.gd`, add after `_on_clear()`:

```gdscript
func _play_duel() -> void:
	if _dueling:
		return
	_dueling = true
	var duel := AntimatterDuel.new()
	add_child(duel)
	duel.start(int(GameState.constants.get("baryon_asymmetry", 0)))
	var frac: float = await duel.finished
	GameState.apply_antimatter_nudge(frac)
	if is_instance_valid(duel):
		duel.queue_free()
	_dueling = false
```

- [ ] **Step 3: Play it during the boot intro.** In `scripts/main.gd`, in `_ignite()`, replace this tail of the function:

```gdscript
	# The persistent plasma erupts -- same object, no scene swap, no black flash.
	_uni.erupt(2.8)

	# Once the universe has formed, the bars rise from invisible to 80%.
	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree():
		return
	for bar in _bars:
		bar.visible = true
		create_tween().tween_property(bar, "modulate:a", 0.8, 1.4)

	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(_intro):
		_intro.queue_free()
```

with:

```gdscript
	# The persistent plasma erupts -- same object, no scene swap, no black flash.
	_uni.erupt(2.8)

	# As the foam forms, matter and antimatter annihilate -- the duel.
	await get_tree().create_timer(1.4).timeout
	if not is_inside_tree():
		return
	await _play_duel()
	if not is_inside_tree():
		return

	# Once the universe has formed, the bars rise from invisible to 80%.
	for bar in _bars:
		bar.visible = true
		create_tween().tween_property(bar, "modulate:a", 0.8, 1.4)

	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(_intro):
		_intro.queue_free()
```

- [ ] **Step 4: Play it after each crunch.** In `scripts/main.gd`, in `_ready()`, immediately after the existing line `GameState.crunched.connect(func(_g): _refresh_meta())`, add:

```gdscript
	GameState.crunched.connect(func(_g): _play_duel())
```

- [ ] **Step 5: Boot the game headless to verify it compiles and builds.** Use the boot command. Expected: only `=== boot done ===`.

- [ ] **Step 6: Run the unit suite to confirm nothing regressed.** Use the test command. Expected: `0 failures`.

- [ ] **Step 7: Commit.**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add scripts/main.gd && git commit -m "Play the antimatter duel on the Big Bang and after each crunch"
```

---

## Task 5: Full verification + manual playtest

**Files:** none (verification only)

- [ ] **Step 1: Run the full test suite.** Use the test command. Expected: `N checks, 0 failures` (all prior tests plus `_test_antimatter_economy` and `_test_antimatter_nudge`).

- [ ] **Step 2: Boot the game headless.** Use the boot command. Expected: only `=== boot done ===`.

- [ ] **Step 3: Manual editor playtest.** Open the editor and press F5:

```bash
"C:/Users/iorda/Projects/games/Godot/standard/Godot_v4.6.3-stable_win64.exe" --path "C:/Users/iorda/Projects/games/test-game" --editor
```

Verify the beat:
- On Begin → after the eruption, the **ANNIHILATION** bar appears. With no Baryon Asymmetry yet, it reads "TOTAL ANNIHILATION -- nothing survives" and tapping does nothing; it auto-resolves (or Skip) and the HUD bars fade in.
- Play a cycle, buy **Baryon Asymmetry** with Insight, **Collapse Universe** → after the crunch the duel plays again; now the bar favors matter, **tapping pushes the front right** and the readout climbs toward **+25%**, and the new cycle starts with correspondingly more **Hydrogen**.
- Skip ends the duel immediately and resolves on the constant alone.

- [ ] **Step 4: Final commit (only if the playtest surfaced a fix).**

```bash
cd "C:/Users/iorda/Projects/games/test-game" && git add -A && git commit -m "Fix issues found in Increment 3 playtest"
```

If nothing needed fixing, the per-task commits already cover the work.

---

## Self-review notes

- **Design coverage:** duel plays on boot intro (Task 4 Step 3) and after each crunch (Task 4 Step 4); resting balance from Baryon Asymmetry with the level-0 total-annihilation teaching beat (Task 3 `_update_bar`); tap-to-nudge capped at +25% (Task 3 `_gui_input` + Task 1 consts); bonus banked on top of the unchanged baseline seed (Task 2 + decoupling); skippable + auto-resolve on timeout (Task 3 Skip button + `_process`).
- **Decoupling preserved:** `init_state` is untouched, so skipping the duel yields the baseline Hydrogen and the game state is always valid; the duel only ever *adds* via `apply_antimatter_nudge`.
- **Type/name consistency:** `Economy.antimatter_bonus(baryon_level, nudge_fraction)`, `GameState.apply_antimatter_nudge(nudge_fraction) -> float`, signal `finished(nudge_fraction)`, consts `ANTIMATTER_NUDGE_CAP`/`ANTIMATTER_TAP_STEP`/`ANTIMATTER_DUEL_TIME`, component `AntimatterDuel.start(baryon_level)` — used identically across tasks.
- **Re-entrancy:** `_dueling` guard prevents overlap; `_play_duel` awaits `finished` then frees the overlay. On boot only `_ignite` plays it (no crunch fires during the intro); thereafter the `crunched` signal drives it.
- **Deferred (per parent spec):** the full per-era improvement set (Increment 4) and the Life threshold / Biosphere door (Increment 5).
