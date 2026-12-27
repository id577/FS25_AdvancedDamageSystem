# Instructions for Contributors and AI Agents

These rules apply to everyone working on this mod — human contributors and AI coding agents alike (Codex, Claude, Antigravity, Cursor, and others). Claude Code loads these rules automatically via `CLAUDE.md`, which imports this file.

Before making changes, review neighboring files and follow the existing architecture and visual style. The goal of the project is not only working code, but also a clear, cohesive, modular mod that is easy to extend and maintain.

## Codex chat titles

In this project, use the chat rename tool when available as soon as the main task is clear. Choose one prefix by the user's primary activity:

- `[PR]` for reviewing a pull request, including a bug fix or feature PR. Example: `[PR] Service Cart #321`.
- `[BUG]` for investigating or fixing a bug. Example: `[BUG] Утечка масла #323`.
- `[FEAT]` for developing a new mod feature. Example: `[FEAT] Мобильная мастерская`.

Keep the topic short and specific. Preserve recognizable English names. Append the relevant GitHub number as ` #123` only when known, using the PR number for reviews and the issue number for bugs or features. Add it if learned later. For other tasks, use a short title without a prefix. Respect manually chosen titles.

## Mod Philosophy

ADS makes vehicle ownership more meaningful: players learn to notice a machine's condition, operate it properly, maintain it, and plan repairs. Depth comes from understandable causes and interconnected consequences, while players choose how much work to perform themselves. Apply the following principles when designing or extending mechanics.

### 1. Moderate, plausible realism

Mechanics follow real principles of how machinery works, while allowing simplifications and abstractions. Simulating every physical detail is unnecessary; preserving a plausible relationship between cause, action, and outcome matters more.

A simplification is acceptable as long as it does not produce absurd behavior or contradict other mechanics. Added complexity must offer a useful choice, understandable information, or an interesting interaction.

### 2. Complete and consistent mechanics

A mechanic must form a complete cycle: how a condition arises, its signs, its consequences, ways to address it, and the resulting outcome. Adding a failure is insufficient if the player has no meaningful way to detect and resolve it.

Comparable objects, actions, and interfaces must follow a consistent approach. If replacing parts of one class uses an established system, new parts in that class must use the same system. Differences are justified by the machine's design or working conditions. Players should be able to apply what they have learned to similar tasks.

### 3. Interconnected mechanics

New mechanics must become part of the existing simulation. Their value comes from the connections and decisions they introduce.

For example, a reversible fan clears the radiator; radiator cleanliness affects cooling; temperature affects wear and failure risk; failures affect vehicle operation and the need for repairs. An action gains meaning through the entire chain of consequences.

Avoid isolated needs whose only interaction is a separate action that removes them. Connections must have an understandable basis; artificially making everything affect everything is equally undesirable.

### 4. Depth of participation without mandatory tedium

Every potentially tedious procedure must have a simple, fully functional alternative. Players may change oil and maintain vehicles themselves or leave the work to a workshop.

Extra effort must offer an understandable benefit: savings, convenience, control over the result, or the ability to work on site. The simpler option must remain a normal choice. A reasonable charge for professional service is justified; artificially worsening its result just because the player chose not to perform the manual procedure is not.

Deep mechanics should invite participation rather than force players to repeat the same actions.

### 5. Vehicle condition is revealed through observation and diagnostics

Players do not automatically receive every internal parameter or exact percentage. They assess machinery through sounds, visible signs, changes in behavior, instrument readings, and inspections. More precise information requires appropriate diagnostics.

Attention and experience should help players detect problems earlier and make better decisions. Hidden data must not become unpredictable punishment: problems must have observable signs or a justified means of detection.

### 6. Operation determines wear and reliability

Vehicle condition must depend on how the machine is treated. Load, temperature, working conditions, driving habits, and timely maintenance must have real consequences in the simulation.

Natural wear is acceptable even under proper operation, but careful use must noticeably preserve service life, while overloading and neglected maintenance accelerate its consumption. These consequences may accumulate gradually.

Players must be able to recognize that their decisions affect a machine's service life and reliability, and maintenance and repairs must remain meaningful throughout its use.

### 7. Configurable mechanics

When adding a mechanic or feature that can be disabled without disrupting the rest of the simulation, include a setting to turn it off. If its degree of impact can be scaled, include a setting to adjust it as well.

### 8. Performance and scalability by design

Design each mechanic for both a single vehicle and a large multiplayer fleet. Account for CPU work, temporary allocations, network traffic and dedicated-server behavior from the start. Inactive mechanics should cost very little. Preserve simulation accuracy, responsiveness and gameplay when optimizing.

## Repository Workflow and Scope

- Target Pull Requests at the **`dev`** branch. The `main` branch is a clean release branch containing only runtime mod files.
- Keep game directories (`effects/`, `gui/`, `images/`, `objects/`, `scripts/`, `sounds/`, `translations/`, `xml/`) strictly limited to runtime formats (`.lua`, `.xml`, `.dds`, `.png`, `.i3d`, `.shapes`, `.ogg`). Never commit source `.blend`/`.mp3`/`.txt` mapping dumps, backups, or process reports.
- Keep changes focused on the intended task. When fixing a bug, preserve behavior outside the fix: do not silently alter balance, failure probabilities, service prices or durations, diagnostic visibility, or default settings unless explicitly requested and justified.
- Temporary scripts and probes go into `tmp/` (gitignored) and must not be committed. Permanent checks belong in `tests/`.
- Module header comments are the primary documentation of a subsystem; keep them current whenever behavior changes.

## Project Layout

- `scripts/ADS_Main.lua` loads shared code, GUI and events; `scripts/core/ADS_Specialization.lua` loads the core modules. Keep both as loaders and coordinators.
- `scripts/ADS_Config.lua` holds balance values and toggles; `scripts/ADS_Utils.lua` holds truly generic helpers; `scripts/ADS_ConsoleCommands.lua` holds all console commands; `scripts/ADS_UsedVehicles.lua` owns used-vehicle history, appraisal hooks, and seller registrations.
- `scripts/core/` holds the gameplay subsystems:
  - `ADS_Components.lua` — per-component resource, stress, failures, and valuation.
  - `ADS_Consumables.lua` — fluids, filters, clogging, grease, and replacement tracking (always use `getHydraulicOilKey` when accessing hydraulic oil so shared UTTO and separate HVLP circuits stay consistent).
  - `ADS_Factors.lua` — continuous and event-based wear/stress factors.
  - `ADS_Thermal.lua`, `ADS_Hydraulic.lua`, `ADS_Electrical.lua` — physical thermal, hydraulic, and electrical simulations.
  - `ADS_VehicleProfile.lua` and `scripts/core/catalog/` — static construction profiles by vehicle/category, overridable via `ADS_VehicleSetup.lua`.
  - `ADS_VehiclePerformance.lua` — active wear and breakdown effects.
  - `ADS_ServicePoints.lua`, `ADS_FieldDrain.lua`, `ADS_FieldFilters.lua`, `ADS_ParkedLeaks.lua`, `ADS_Puddles.lua` — interactive hands-on inspection, draining, filter service, and leak stains.
  - `ADS_Maintenance.lua` — maintenance rules and service execution; `ADS_AIWorker.lua` — hired-worker, Courseplay, and AutoDrive integration.
- `scripts/events/` network events, `scripts/items/` placeable items and hand tools, `scripts/input/` input handling.
- `gui/dialogs/`, `gui/pages/`, `gui/hud/`, `gui/elements/`, `gui/profiles/` — GUI. Dialogs of one subsystem share a folder, for example `gui/dialogs/workshop/`.
- `translations/` — 16 `l10n_*.xml` localization files; `tests/` — automated Lua 5.1 and Python test suite.

### Workshop subsystem

- `scripts/core/workshop/ADS_Workshop.lua` is the workshop API: workshop types, parameters, modifiers, access rules, quote adjusters, order charges and options, schedule, progress rules, start delays, badges and lifecycle events.
- `scripts/core/workshop/ADS_WorkshopState.lua` holds mission-level workshop state (global, farm or vehicle scope) with one shared serializer for the savegame and the network, plus player actions.
- One file per workshop type holds that type's mechanics, built on the API only: `ADS_DealerWorkshop.lua` (warranty `ADS_Warranty`, seasonal queue `ADS_DealerQueue`), `ADS_MobileWorkshop.lua`, `ADS_OwnWorkshop.lua`, `ADS_PlayerWorkshop.lua`. A new mechanic of a type goes into that type's file; a new workshop type gets a new file.
- `ADS_Evacuation.lua` handles paid vehicle transport; `ADS_RepairContracts.lua` provides the repair-contract integration API.
- `gui/dialogs/workshop/` holds the workshop window (`ADS_WorkshopDialog` with `ADS_WorkshopManagePage`), work-order confirmation, inspection setup, evacuation, workshop type, and service-partner dialogs.

## Architecture

- Organize by subsystem: one folder per subsystem once it has several modules, one file per independently meaningful part inside it (its own state or rules, evolving separately, or used by several modules).
- Prefer extending the module that already owns the feature. A new helper, console command, presentation rule, validation step or small group of closely related functions is not a reason for a new file: add a section and local functions to the owner. Console commands go into `ADS_ConsoleCommands.lua`.
- Do not create one-function modules or thin indirection layers. A file may be split to keep it navigable only along a clear boundary (for example a separate page of a dialog), placed next to the file it extends.
- Keep public global names stable when files move or merge. If two public tables share a file, give each its own `=` section and its own `local M`.
- Do not duplicate calculations and rules across the GUI, events and core: there must be a single source of truth.
- When adding or moving a file, update the loader `source(...)`, GUI `loadGui` paths, test `dofile` paths and path comments, and preserve dependency order: a module must be loaded before its first use.

### GUI and Visual Style

- When designing or extending any user interface (dialogs, menu pages, HUD widgets, tooltips, or radial menus), strictly follow the existing visual style of ADS menus so the entire mod looks and feels unified.
- Reuse existing profiles in `gui/profiles/` (`guiProfiles.xml`, `adsItemTradeProfiles.xml`), layout patterns, spacing, typography, color scales (including the 5-step condition/quality bar palette), badges/chips, and icon style rather than introducing mismatched one-off styling.
- Before creating a new dialog or screen, inspect existing screens in `gui/dialogs/` and `gui/pages/` and match their header, footer, button, list-row, and tooltip structure.
- Always verify consistency between `.lua`/`.xml` pairs, element IDs, profile names, image paths, and registrations in `modDesc.xml` or loaders.

### Store Icons for 3D Models

- Render store icons in perspective using the ADS three-quarter view. Use the FS Icon Generator store profile (`FarmingSimulator2025/fsIconGenerator/config_store.ini`) with `camera_y_rot = 40`, `camera_x_rot = -20` and `overwrite_rotation = True`. In other renderers, place the camera 40° from +Z toward +X in GIANTS coordinates, looking down 20° with zero roll.
- When rendering from XML, check `storeData.storeIconRendering.settings` for camera overrides. Before adding or replacing a DDS, compare the result side by side with similar items in `images/pictures/store/` (e.g. `motorOil10.dds` or `dieselGenerator.dds`). If the wrong side is visible, rotate the model in a temporary render scene and keep the camera angles fixed.

## FS25 Runtime, Timers, and Performance

- **Lua 5.1 only:** FS25 runs Lua 5.1. Do not use Lua 5.2+ syntax or standard library features (`goto`, `//` floor division, native bitwise operators `&`/`|`, etc.). Load mod files via `source(modDirectory .. "...")`, never `require`.
- **Dedicated server safety:** Use `ADS_Utils.isHeadlessServer()` to guard client presentation. A dedicated host can report `vehicle.isClient == true`. Never access client-only HUD, rendering, audio playback, input, or local player state from server logic.
- **Timer-based updates:** Avoid per-frame calculations whenever periodic updates, cached snapshots, or event-driven invalidation preserve responsiveness and correctness.
- Extend the update cycle that already owns the subsystem before adding a new timer:
  - `ADS_Main.update` distributes vehicles across frames and runs `adsUpdate` on a user-configurable interval (`ADS_Config.MAIN.UPDATE_DELAY`, default 250 ms) for active vehicles, plus a slower passive parked cycle (`ADS_Config.MAIN.INACTIVE_UPDATE_DELAY`) for inactive vehicles. Preserve this distribution instead of processing the entire fleet in one frame.
  - `ADS_VehicleState.updateVehicleStateSnapshot` separates state calculations into three timers (`VEHICLE_STATE.UPDATE_DELAY_ONE/TWO/THREE`, 50/200/500 ms). Put new state calculations in the appropriate group and reuse the cached snapshot in consumers.
  - Runtime states and active effects use the specialization timer in `AdvancedDamageSystem:onUpdate` (`SPECIALIZATION.UPDATE_DELAY`, 100 ms). Keep periodic effect evaluation in this cycle rather than moving it into per-frame callbacks.
- Keep timer intervals in `ADS_Config.lua`. Because main and passive intervals are configurable, always use the cycle's actual elapsed `dt` and preserve remainder handling — never assume a hardcoded tick length or pass only a single frame's `dt` to a periodic calculation.
- Keep per-frame paths lightweight: timer accumulation, necessary input/physics hooks, and smooth presentation. Skip work for excluded vehicles or inactive subsystems, and document any calculation that genuinely requires every-frame execution in a nearby comment.

### Frequently executed code

- Check capabilities and active state before expensive work. Keep the healthy or idle path cheap. When an effect ends, restore modified state and release resources once before skipping further work. Preserve required native callbacks and their return values.
- Prefer active effects and cached vehicle capabilities over repeated registry, component or attachment scans. Avoid temporary tables, deep copies, string formatting, full serialization and repeated engine queries in frequent callbacks. Explain unavoidable expensive work near the code.
- For each cache, identify what invalidates it and how it is rebuilt after relevant changes, loading or joining a session. Release retained references on removal. Read live physics inputs whenever they can change independently of the cache, such as available hydraulic flow between effect revisions.
- Skip unnecessary HUD work when the interface is hidden. For costly distant effects, consider camera distance, local control and transitions back into view. Let existing particles expire and avoid keeping vehicles awake solely for invisible effects. Keep simulation and replication independent of visibility.
- Remove redundant work first. Get explicit approval before reducing simulation frequency, precision or gameplay scope, batching elapsed wear, or changing unrelated base-game behavior for performance.

## Lua and Formatting

- For regular modules, preserve the `ADS_<Feature> = ADS_<Feature> or {}` and `local M = ADS_<Feature>` pattern. Keep internal functions and data `local`, and expose only the necessary API through `M`.
- Follow existing naming conventions: `camelCase` for functions and variables, `UPPER_SNAKE_CASE` for constants, and the `ADS_` prefix for global mod entities.
- Prefer small functions, early returns, and explicit `nil` checks. Do not create implicit global variables.
- Preserve visual sections: major sections use the `=` banner template, nested subsections use the `-` banner template, with uppercase English headings aligned as in neighboring code.
- Comments should explain intent, constraints, or non-obvious reasoning rather than restating the code. For temporary compromises, use a specific `TODO` with context.
- Do not mix a large refactor with a small functional change, and do not reformat unrelated parts of a file.

## State, Networking, and Compatibility

- The server remains the source of truth: the client sends a request, the server validates permissions and data, changes the state, and synchronizes the result.
- Carry every new persistent or networked field through its entire lifecycle: default value, schema, save/load, and stream/update stream. Write and read order and types must be strictly symmetrical.
- Send a complete initial state to joining clients. For ongoing updates, raise the appropriate dirty flag or send the designated event when replicated state changes. Avoid duplicate delivery, repeated unchanged updates and sending server-only intermediates. Use the smallest existing update group that preserves consistency.
- When filtering small changes, compare against the last state marked for replication so gradual changes accumulate. Preserve gameplay thresholds even when rounded values match. Replicate failures, repair eligibility, action availability and charge changes promptly. Keep one-shot events distinct even when their payloads match.
- Preserve backward compatibility with existing savegames, public names, and the network protocol unless explicitly changing them. Load new fields with safe defaults.
- **Public APIs and external integrations:** Keep public symbols and contracts backward-compatible in `ADS_Workshop` / `ADS_WorkshopState`, `ADS_RepairContracts` (*The Contractor*), `ADS_UsedVehicles.registerSeller` (*Used Equipment Yards*), `ADS_Canisters.getCanisterRoom` / `fillCanister` / `getHeldPourFluid` (storage and rack mods), and `<advancedDamageSystem>` vehicle XML overrides used by vehicle modders.

## Localization, Changelog, and Tooltips

- Put balance values and toggles in `ADS_Config.lua`; put user-facing text in `l10n` keys rather than hardcoding interface strings.
- Maintain `l10n` keys across all 16 files in `translations/l10n_*.xml` (`en`, `de`, `fr`, `ru`, `pl`, `es`, `it`, `cz`, `pt`, `br`, `nl`, `hu`, `fi`, `tr`, `uk`, `kr`) so no missing-key placeholders appear (use English fallback text if a translation is not yet available).
- After every completed player-facing feature, fix, or balance change, update the changelog in `modDesc.xml` across all existing description languages (`en`, `de`, `fr`) in the current version section. Do not bump the version unless requested. Keep entries concise and player-visible; do not log internal refactors or unverified claims.
- Before adding a changelog entry, read the current version section. For a mechanic introduced in this version, keep one entry describing its final player-facing behavior relative to the previous release. Update that entry in place across `en`, `de` and `fr`, merging any duplicates. Do not add separate entries for refinements, balance adjustments or fixes made to that mechanic during the same version. If the existing entry already describes the final behavior, leave it unchanged.
- Whenever mechanics, balance, operating conditions, diagnostics, failures, or effects change, check related UI tooltips and `ADS_Tutorial` hints (and their `l10n` keys) against the final behavior and update outdated explanations.

## Testing and Verification

### Automated Test Suite

- **Dependencies:** `python -m pip install lupa numpy Pillow`
- **Run specific tests:** `python tests/run_tests.py ADS_WorkshopAPITest.lua` (runs each Lua test in an isolated real Lua 5.1 runtime and Python tests in separate processes).
- **Important note on full runs:** Two integration tests (`ADS_DamageBarSelectionTest.lua` and `ADS_HydraulicScopesTest.lua`) depend on local game/mod reference sources under `1_other_data/` that are not distributed in this repository. An unfiltered `python tests/run_tests.py` run will fail on those two tests on a fresh clone — this is expected. Do not delete, skip silently, or stub out those tests; run targeted tests for your changed area instead.

### Performance Review Checklist

For changes to recurring work, simulation, effects or replication, review the applicable questions before finishing. Use 300 vehicles, 30 running machines including 20 AI helpers, and 8 connected players on a dedicated server as an illustrative workload. Scale verification to the risk of the change.

- How often does the code run per vehicle and across the fleet? Can timers align and produce a spike in one frame?
- What work remains for healthy, parked, unsupported or distant vehicles? Which scans, allocations and engine calls repeat?
- What runs on a dedicated server, a listen host and a remote client? Does each transition into and out of an effect restore the correct state?
- What triggers an update, how much data is sent per recipient, and can a late joiner or a client crossing a gameplay threshold see stale state?
- For substantial changes, add or extend focused regression tests. Count expensive calls, dirty flags or events under unchanged state and through transitions. See `tests/ADS_MultiplayerHotPathsTest.lua` and `tests/ADS_MultiplayerSyncPerformanceTest.lua`. Report synthetic results separately from measured in-game performance.

### Verification Standards

- AI agents, including subagents, must not launch Farming Simulator 25, its launcher or a dedicated server, even with a separate test profile. Use offline checks and report which in-game checks remain unverified.
- Match verification effort to risk. Run focused automated tests for the changed area first; do not add redundant tests that merely mirror a trivial reversible change.
- Static and automated checks include Lua 5.1 syntax, XML well-formedness, GUI `.lua`/`.xml` consistency, loader and `modDesc.xml` registrations, `l10n` key coverage, affected reference searches, and strict save/network read-write symmetry.
- Automated checks do not prove in-game behavior:
  - Player-facing UI or interaction changes require an in-game check of the affected flow.
  - Synchronization changes require a multiplayer test with a server and connected client (including a dedicated server when dedicated-server behavior is affected).
  - Persistent-state changes require loading a copy of an existing savegame, saving it, and reloading it to verify compatibility and retained values (never overwrite an original user save for testing).
- Report automated and runtime verification results separately, and state clearly anything that remains unverified along with how to verify it.
