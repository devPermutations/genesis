# Genesis — Cosmic Idle Prototype (Design)

**Date:** 2026-05-30
**Status:** Approved design, pre-implementation
**Engine:** Godot 4.6.3 (mono build installed, but game written in **GDScript**)
**Target:** Web (HTML5) first; desktop binary later

## Goal

A playable idle/incremental prototype themed on the universe evolving after
the Big Bang: matter builds from energy → particles → atoms → gas clouds →
stars. Lean architecture, fun core loop, proven concept. Not a polished
shippable game yet.

## Key decisions

| Decision | Choice | Why |
|----------|--------|-----|
| Ambition | Playable prototype | Prove the loop fast, keep architecture lean |
| Core loop | Idle + buy generators | Resources auto-accumulate; spend to boost rate |
| Resource model | Hybrid | One main currency (Energy) early; era unlocks gated by a threshold resource |
| Presentation | UI dashboard + visual centerpiece | Readable dashboard plus an animated universe panel that changes per era |
| Eras | 5 | Big Bang → Particle Soup → First Atoms → Gas Clouds → First Stars |
| Language | GDScript (not C#) | C# web export is an unreleased prototype in Godot 4.6; GDScript exports to web cleanly and to desktop binaries later |
| Template | From scratch, data-driven | Idle core is small; borrow patterns, not someone else's structure |

## Architecture

Pure GDScript. One autoload singleton for state, one main scene for UI, one
visual panel node. All content is **data-driven** — eras and generators are
plain data, so adding content later means editing a dictionary, not writing
code.

```
test-game/
  project.godot
  export_presets.cfg          # web preset
  scripts/
    game_data.gd              # CONTENT: eras, generators, costs (const data)
    game_state.gd  (autoload) # STATE: amounts, owned counts, tick loop, buy/unlock, save
    number_format.gd          # 1234567 -> "1.23M"
  scenes/
    main.tscn / main.gd       # dashboard UI, wires everything
    generator_row.tscn/.gd    # one buyable generator (reused per generator)
    universe_view.tscn/.gd    # animated centerpiece, swaps visual per era
  tests/                      # pure-math tests (cost, production, formatting)
  docs/superpowers/specs/     # this document
```

## Components

- **`game_data.gd`** — single source of truth for content.
  - Era = `{name, unlock_resource, unlock_amount, generators[], visual_key}`
  - Generator = `{id, name, cost_resource, base_cost, cost_growth, produces, base_rate}`
- **`game_state.gd` (autoload)** — owns `resources{}`, `owned{}`, `current_era`.
  Runs `_process(delta)` to accumulate production. Exposes `buy(id)`,
  `can_advance_era()`, `advance_era()`. Emits signals (`resources_changed`,
  `era_advanced`) so the UI reacts instead of polling every frame.
- **`main.gd`** — top bar (resource counters), generator list (one
  `generator_row` per unlocked generator), and an "Advance Era" button that
  enables when the gate threshold is met.
- **`universe_view.gd`** — listens for `era_advanced`, swaps a `GPUParticles2D`
  configuration + color per era (point → haze → clustering → nebula → stars).
- **`number_format.gd`** — K/M/B/T suffix formatting for large numbers.

## Core math

- **Cost scaling:** `cost = base_cost * cost_growth ^ owned` (geometric,
  ~1.15 growth). Each purchase costs more.
- **Production:** each tick, every resource gains
  `sum(owned[g] * base_rate[g]) * delta` over its producing generators.
- **Hybrid gating:** Energy is the main early currency. Advancing to era N+1
  requires accumulating a threshold of that era's gate resource
  (e.g. 100 Protons → First Atoms). Advancing reveals the next era's generators.

## Content — the 5 eras

| Era | Gate to unlock | Generators produce |
|-----|----------------|--------------------|
| 1. Big Bang | start | Energy (quantum fluctuations, inflation fields) |
| 2. Particle Soup | spend Energy | Quarks → Protons/Neutrons |
| 3. First Atoms | enough Protons | Hydrogen & Helium |
| 4. Gas Clouds | enough Hydrogen | Nebula Mass |
| 5. First Stars | enough Nebula Mass | Heavy Elements |

2–3 generators per era, hand-tuned so each era clears in a satisfying
minute or two during the prototype.

Out of scope but obvious next content: Galaxies, Heavy Elements deep tree,
Planets, Life, and a prestige/reset layer.

## Save / offline

- Minimal JSON save to `user://` on a 10s autosave timer and on quit.
- **Offline progress is out of scope** for the prototype (doubles time-accounting
  complexity). Easy to add later by stamping a timestamp at save and crediting
  elapsed production on load.

## Testing

- Cost, production, and number-formatting are pure functions → unit-tested
  directly with small headless test scripts.
- UI and visuals verified by running the web build and playing it.

## Error handling

Lean. `buy()` is a no-op when unaffordable; resource values clamped ≥ 0.
No defensive code for impossible states.

## Non-goals (this prototype)

- C# / .NET code
- Offline progress
- Prestige / reset layer
- Polished art, audio, settings menus
- Desktop binary export (kept possible, not built yet)
