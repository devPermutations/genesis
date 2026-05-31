# Genesis — The Steward of the Universe

**Date:** 2026-05-31
**Status:** Approved (design locked)
**Supersedes:** the linear 5-era progression in `docs/superpowers/specs/2026-05-30-cosmic-idle-design.md` (that design's eras/economy remain the starting point for Increment 1).

## Vision

The player is the **Steward** — a god-like tender of reality. A single universe cannot be made perfect in one pass. Instead the Steward **iterates**: ignite a Big Bang, shepherd the universe as far up the ladder of matter as current mastery allows, then **collapse it in a Big Crunch** to harvest **Insight**. Insight is spent tuning the **constants of physics** so the next universe reaches further. Across many cycles the Steward eventually forges a universe capable of sustaining **life** — which opens the door to a future, deferred **Biosphere** layer.

The fantasy is *tuning the dials of physics*, not "numbers go up." Every meta-upgrade maps to a real cosmological parameter.

## Core pillars (locked decisions)

1. **Cyclic prestige via constants.** Big Bang → … → voluntary Big Crunch → earn **Insight** → spend Insight to permanently tune **physical constants** → the next Bang plays out better. Constants persist across cycles; matter does not.
2. **Voluntary collapse, progress-scaled payout.** The Steward chooses when to crunch. Insight earned scales with how far up the chain the universe reached and how much matter/elements were accumulated. This creates push-your-luck tension: collapse now to snowball into a faster run, or grind further for a bigger payout.
3. **Within a cycle: a transmutation chain.** Production flows *up* a chain of matter tiers; each structure converts one tier into the next. Reaching a new tier *is* reaching a new era.
4. **Matter–antimatter duel each cycle.** Just after the Bang, a visible tug-of-war resolves mostly by the **Baryon Asymmetry** constant (with a light optional active nudge). The surviving matter excess becomes the cycle's starting Hydrogen.
5. **Life is the north star, and a deferred door.** Reaching life-sustaining conditions is the victory of the cosmology game and the unlock hook for a future **Biosphere** layer (guiding evolution/civilizations). The Biosphere layer is explicitly **out of scope** for now.

## The transmutation chain (single-cycle gameplay)

```
Energy ▶ Quarks ▶│annihilation│▶ Hydrogen ▶ Helium ▶│★ stars ignite│▶
Carbon ▶ Oxygen ▶ … ▶ IRON │—the wall—│ ▶│💥 supernova│▶
Gold · Uranium · heavy elements ▶ CHNOPS ▶ 🌱 LIFE
```

- Each structure is a **converter**: it consumes a lower tier and produces a higher one.
- **Eras are milestones along the chain.** The full timeline (expanded from today's 5 eras) is the real cosmological sequence:

  | Era | Real event | Chain role |
  |-----|------------|------------|
  | Inflation | exponential expansion (~10⁻³⁶–10⁻³² s) | intro/visual (already built: hyperinflation) |
  | Quark–Gluon Plasma | the "quantum soup," too hot to bind | produce Energy / Quarks |
  | Baryogenesis | matter/antimatter annihilate, matter wins ~1 in 10⁹ | the duel → surviving matter → Hydrogen |
  | Nucleosynthesis (BBN) | light nuclei form then stop: ~75% H, ~25% He | Hydrogen + Helium pools; the light-element wall |
  | Recombination (First Atoms) | neutral atoms form (~380,000 yr); CMB released | gate: ionized → neutral gas |
  | Dark Ages | cold neutral gas; gravity clumps it | structure/gravity |
  | First Stars (Cosmic Dawn) | Pop III stars ignite; reionization | unlock fusion |
  | Stellar Fusion | H→He→C→O→…→Fe; iron is the binding peak | climb the periodic table to iron |
  | Supernovae | r-process forges elements past iron; disperses metals | unlock heavy elements |
  | Stellar Generations | enriched gas → rocky planets → CHNOPS | assemble life's ingredients |
  | Life threshold | life-sustaining conditions met | victory + Biosphere door (deferred) |

- **The iron wall is physics, not an arbitrary gate.** Fusion ceases to be exothermic at iron (Fe-56, the most tightly-bound nucleus), so progressing past iron *requires* triggering **supernovae** — a deliberate, dramatic act.

### Creative liberty (acknowledged)

The real universe is accelerating toward a cold "heat death," not a Big Crunch. The Crunch is the closed-universe scenario; cyclic "bounce" cosmologies (Penrose's CCC, the ekpyrotic model) are speculative. We adopt the cyclic frame deliberately as a game device — the Steward is a god, and the loop is the point.

## The Big Crunch (prestige) & constants

- **Trigger:** voluntary, available once the universe has progressed enough to yield Insight.
- **Payout:** `Insight = f(furthest era reached, matter/elements accumulated)`. Exact curve is a balancing detail for the plan.
- **Spend:** Insight permanently buys/upgrades **constants**, each a real cosmological dial:

  | Constant | Real parameter | Game effect |
  |----------|----------------|-------------|
  | **Baryon Asymmetry** | matter excess after annihilation | more starting Hydrogen each cycle |
  | **Expansion / Cooling Rate** | cooling speed | reach recombination/atoms sooner |
  | **Gravitational Coupling** | strength of gravity | gas clumps faster → stars sooner |
  | **Stellar Ignition** | star-formation efficiency | more/earlier first stars |
  | **Fusion Efficiency** | fusion rate | climb H→Fe faster |
  | **Supernova Yield (r-process)** | neutron flux in core-collapse | more heavy elements per supernova |
  | **Metallicity Retention** | enrichment carryover | better seeding toward life |

  (Constant list is the starting set; may grow as eras are added.)

## Architecture direction

Evolve the existing codebase **in place** — do not rewrite. The current structure already fits:

- `game_data.gd` — data-driven `RESOURCES` / `ERAS` / `GENERATORS`. Extend with chain tiers, the fuller era list, and a `CONSTANTS` table.
- `game_state.gd` — autoload holding live state + signals. Add cycle state (`insight`, `constants`, cycle count) and crunch/reset logic.
- `economy.gd` — cost/output math. Extend for converter chains and constant-driven multipliers.
- UI (`main.gd`, `generator_row.gd`, `universe_view.gd`, `cosmic_theme.gd`) — already overlay-based and signal-driven; add the crunch control, Insight/constants panel, and the annihilation duel view as they come online.

## Incremental build order

Each increment is shippable and testable on its own.

- **Increment 1 — Close the loop (FIRST; the subject of the first implementation plan).**
  Reuse today's 5 eras and economy as-is. Add:
  - a **voluntary Big Crunch** action,
  - an **Insight** meta-currency with a progress-scaled payout,
  - **two starter constants** — **Baryon Asymmetry** (raises starting Hydrogen) and one **global production** dial,
  - **reset-on-crunch** (matter/eras/structures reset; Insight + constants persist),
  - persistence of the meta-layer across saves (and across the editor's fresh-start behavior).

  Rationale: the loop is the highest-risk "is this actually fun?" question. Proving it end-to-end with minimal new content is the cheapest way to validate the core fantasy. Accepts minor rework when Increment 2 lands.

- **Increment 2 — Transmutation chain.** Convert the resource model from "Energy + gate tokens" to the element chain; reframe generators as converters; add the iron wall + supernova gate.

- **Increment 3 — Matter/antimatter duel.** A real cycle-start beat: a tug-of-war view weighted by Baryon Asymmetry, resolving into starting Hydrogen.

- **Increment 4 — Full timeline & per-era improvements.** The ~11-stage era list and their associated constants and structures.

- **Increment 5 — Life threshold + Biosphere door.** The victory state and the unlock hook for the deferred Biosphere layer.

## Out of scope (now)

- The **Biosphere layer** (life/evolution/civilization stewardship) — deferred until the cosmology loop is complete and fun.
- Endless/meta-meta prestige tiers beyond Insight.
- Balancing curves beyond what each increment needs to be playable.

## Success criteria for Increment 1

- The player can run a universe, choose to Big Crunch, receive Insight scaled to progress, spend it on Baryon Asymmetry and the production dial, and observe a measurably stronger/faster next cycle.
- Crunch resets matter/eras/structures but preserves Insight and constants.
- The meta-layer persists in exported builds and resets cleanly in the editor (consistent with existing fresh-start behavior).
- Headless tests cover: Insight payout scaling, constant effects on a new cycle, and reset-vs-persist boundaries.
