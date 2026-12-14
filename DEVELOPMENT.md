# RULEBREAKER development

## Play

Import `project.godot` in Godot 4 and press F6 with `main.tscn` open, or press F5 from the project. The main menu opens to **Begin survival**. Move with WASD or arrows, dash with Space, and pause with Escape. Choose cards with the mouse or 1–3. Drafts and confirmations stop active play.

## Architecture

- `run.gd` owns the fixed-step run, presentation state, draft cadence and local record file. Gameplay starts in `main.tscn`.
- `runner.gd` owns movement, dash charges, health and recovery state. `hazards.gd` holds hazard geometry, lifecycle and threat budget. `king.gd` owns the encounter timeline.
- `cards.gd` holds immutable definitions, weighted offers and declarative synergy requirements. Run-local `rules.gd` owns cooldowns and interactions, emitting a presentation signal for effects. Domino resolves at most two additional cogs in the same pass.
- `stage.gd`, `interface.gd` and `audio.gd` present the simulation. Distinct RNG streams keep visual effects and offer rolls independent from hazard positions.
- Records and mute preference use a versioned Godot config file with a temporary-file replacement. Runs start fresh after leaving the game.

## Verification

Import assets once and run the smoke suite from the project directory.

```sh
godot --headless --path . --editor --import
godot --headless --path . --script tests/smoke.gd
godot --headless --path . --script tests/pilot.gd
```

The suite checks movement, boundaries, dash safety, warning geometry, all twelve rules and the three synergies, pause and drafts, deterministic offers, boss phase transitions, restart and reopening the record file. Six seeds each exercise six minutes of simulation with contact damage suppressed for coverage. A separate scripted pilot exercises the opening without damage suppression. Visual inspection covers the title, arena, draft, selection, boss and pause layout.

## Phase 1 playtest

Watch for whether you can read each opening warning while looking at Zero, whether the first draft gives you a difficult choice, and whether the King's final chime makes you want another attempt. The King and arena use raster illustrations. Zero and card emblems use layered procedural art. Dedicated character sprite sheets, fully articulated boss artwork and fully illustrated cards remain candidates for the art pass after playtest. Long-term progression, run suspension, additional arenas and modes are later milestones. Cross-device performance and the sound mix still need hands-on testing.
