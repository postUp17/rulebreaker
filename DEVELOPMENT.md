# RULEBREAKER development

## Play

Import `project.godot` in Godot 4 and press F6 with `main.tscn` open, or press F5 from the project. The main menu opens to **Begin survival**. Move with WASD or arrows, dash with Space, and pause with Escape. Choose cards with the mouse or 1–3. Drafts and confirmations stop active play.

## Architecture

- `run.gd` owns the fixed-step run, presentation state, draft cadence and local record file. Gameplay starts in `main.tscn`.
- `runner.gd` owns movement, dash charges, health and recovery state. `hazards.gd` holds hazard geometry, lifecycle and threat budget. `king.gd` owns the encounter timeline.
- `cards.gd` holds immutable definitions, weighted offers and declarative synergy requirements. Run-local `rules.gd` owns cooldowns and interactions, emitting a presentation signal for effects. Domino resolves at most two additional cogs in the same pass.
- `stage.gd`, `interface.gd` and `audio.gd` present the simulation. Distinct RNG streams keep visual effects and offer rolls independent from hazard positions.
- Rolling orbs use a three-clamp clockwork housing around a glass core. Reflected orbs use turquoise brass and glass. The housing is drawn within the existing collision radius.
- Records and mute preference use a versioned Godot config file with a temporary-file replacement. Runs start fresh after leaving the game.

## Verification

Import assets once and run the smoke suite from the project directory.

```sh
godot --headless --path . --editor --import
godot --headless --path . --script tests/smoke.gd
godot --headless --path . --script tests/pilot.gd
```

The suite checks movement, boundaries, dash safety, warning geometry, the original rules, rule synergies and the three mastery paths, pause and drafts, deterministic offers, boss phase transitions, restart and reopening the record file. Six seeds each exercise six minutes of simulation with contact damage suppressed for coverage. A separate scripted pilot exercises the opening without damage suppression. Visual inspection covers the arena, drafts, both bosses, and environmental patterns.

## Phase 1 playtest

Watch for whether you can read each opening warning while looking at Zero, whether the first draft gives you a difficult choice, and whether the King's final chime makes you want another attempt. The arena and bosses use raster illustrations. Zero uses illustrated idle art and a six-frame walk cycle driven by movement speed. Hazard props, integrity gems, and all rule emblems use illustrated atlases. Boss mechanics and hazard telegraphs retain procedural overlays for visibility. Dedicated character sprite sheets and full card illustrations are future art work. Long-term progression, run suspension, additional arenas and modes are later milestones. Cross-device performance and the sound mix still need hands-on testing.

## Gameplay enhancement checkpoint

The original build is recoverable through Git tag `backup-phase-one`. Additional geometry lives in `game/patterns.gd`, and the environmental and Warden timelines live in `game/encounters.gd`. The normal hazard director avoids stacking large fields. Authored encounters use explicit mixes and clear the field at major transitions.

The updated pilot includes an adaptive route, a fixed perimeter loop, and a stationary route with Frozen Time. These are repeatable simulations, with contact damage enabled. The smoke suite additionally checks pattern warnings, splitting, mastery drafts, vortex captures, cooldowns and encounter timelines. In a first player run, check how quickly you notice the laser's rotation arrows, whether you move inward for the floor collapse, and which mastery changes your movement most.

The soundscape is synthesized locally. The arena and both bosses use original generated illustrations, with procedural arm animation, atmosphere, player artwork and effects. The visuals were inspected on an Apple M1 Pro at desktop and smaller window sizes. Human balance, audio mix and broader hardware performance remain playtest items.

## Title screen

`game/title_menu.tscn` is the reusable title surface. Its artwork and shimmer are independent of the gameplay renderer. The new profile fields share the existing versioned configuration and retain unknown fields when writing. This preserves legacy personal bests and sound settings. Full builds and boss counts are recorded for runs that finish in this version. Resume preserves an existing run in memory for the current session.

The menu has a dedicated original loop and sound cues. Smoke coverage includes navigation, immediate and skippable entry, same-session resume, and persisted records, collection, and preferences.

## Gameplay identity pass

The arena now crossfades into the deep observatory after the first King encounter, while play continues in the same coordinate space. The Warden's second phase, Second Hand and the boss floor lights are all driven by the survival clock. Smoke coverage includes buffered dash input, the two-target Foundry cap, and Second Hand warning state. Both the menu wordmark and its lighting overlays are drawn in-engine.
