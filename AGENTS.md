# Instructions for AI Agents

These rules apply to every agent working on this mod (Codex, Claude and others). Claude reads them through `CLAUDE.md`, which imports this file. Keep this file tracked in git: cloud sessions only see what is committed.

Before making changes, review neighboring files and follow the existing architecture and style. The goal of the project is not only working code, but also a clear, modular mod that is easy to extend and maintain.

## Mod Philosophy

ADS makes vehicle ownership more meaningful: players learn to notice a machine's condition, operate it properly, maintain it, and plan repairs. Depth comes from understandable causes and interconnected consequences, while players choose how much work to perform themselves. Apply the following principles when designing or extending mechanics.

### 1. Moderate, plausible realism

Mechanics follow real principles of how machinery works, while allowing simplifications and abstractions. Simulating every physical detail is unnecessary; preserving a plausible relationship between cause, action, and outcome matters more.

A simplification is acceptable as long as it does not produce absurd behavior or contradict other mechanics. Added complexity must offer a useful choice, understandable information, or an interesting interaction.

### 2. Complete and consistent mechanics

A mechanic must form a complete cycle: how a condition arises, its signs, its consequences, ways to address it, and the resulting outcome. Adding a failure is insufficient if the player has no meaningful way to detect and resolve it.

Comparable objects and actions must follow a consistent approach. If replacing parts of one class uses an established system, new parts in that class must use the same system. Differences are justified by the machine's design or working conditions. Players should be able to apply what they have learned to similar tasks.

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

## Autonomy, Communication, and Verification

- Infer routine details from the request, repository, and prior context, then carry authorized work through implementation and verification. Ask a focused question only when the answer would materially change the result or when new authority is required.
- Before asking a question, complete all safe, reversible, and clearly authorized work that makes the remaining decision concrete and reviewable. Do not stop at a plan when the user requested a change.
- Keep changes within the authorized task. When fixing a bug, preserve behavior outside the fix; do not also change balance, failure probabilities, service prices or durations, diagnostic visibility, or default settings. If an additional behavior change is necessary and is not already authorized, explain why and obtain approval before implementing it. Routine implementation details remain the agent's responsibility.
- Keep progress reports and final responses concise and lead with the outcome. Use plain language and only enough technical detail for the user to evaluate the work.
- Match verification effort to risk. Run focused checks for the changed area first; broaden or repeat them only after new changes, failures, or unresolved concerns. Do not add tests that merely reproduce the implementation of a reversible, low-impact change.
- Objective checks for this mod include Lua syntax where a compatible checker is available, XML well-formedness, Lua/XML GUI element consistency, loader and `modDesc.xml` registrations, l10n key coverage, affected reference searches, and strict read/write symmetry for saved or networked state. Static and automated checks do not establish in-game behavior; apply the runtime verification requirements in "Data and Verification" below.

## Project Layout

- `scripts/ADS_Main.lua` loads shared code, GUI and events; `scripts/core/ADS_Specialization.lua` loads the core modules. Keep both as loaders and coordinators.
- `scripts/core/` holds the gameplay subsystems. A subsystem that grows into several modules gets its own folder, for example `scripts/core/workshop/`.
- `scripts/events/` network events, `scripts/items/` placeable items and hand tools, `scripts/input/` input handling.
- `gui/dialogs/`, `gui/pages/`, `gui/hud/`, `gui/elements/`, `gui/profiles/`: GUI. The dialogs of one subsystem share a folder, for example `gui/dialogs/workshop/`.
- `ADS_Config.lua` holds balance values and toggles, `ADS_Utils.lua` truly generic helpers.

### Workshop subsystem

- `scripts/core/workshop/ADS_Workshop.lua` is the workshop API: workshop types, parameters, modifiers, access rules, quote adjusters, order charges and options, schedule, progress rules, start delays, badges and lifecycle events.
- `scripts/core/workshop/ADS_WorkshopState.lua` holds mission-level workshop state (global, farm or vehicle scope) with one shared serializer for the savegame and the network, plus player actions.
- One file per workshop type holds that type's mechanics, built on the API only: `ADS_DealerWorkshop.lua` (warranty `ADS_Warranty`, seasonal queue `ADS_DealerQueue`), `ADS_MobileWorkshop.lua`, `ADS_OwnWorkshop.lua`. A new mechanic of a type goes into that type's file; a new workshop type gets a new file.
- `gui/dialogs/workshop/` holds the workshop window (`ADS_WorkshopDialog` with the own-workshop management page `ADS_WorkshopManagePage`), the work order confirmation and the inspection setup dialogs.

## Architecture

- Organize by subsystem: one folder per subsystem once it has several modules, one file per independently meaningful part inside it (its own state or rules, evolving separately, or used by several modules).
- Prefer extending the module that already owns the feature. A new helper, console command, presentation rule, validation step or small group of closely related functions is not a reason for a new file: add a section and local functions to the owner. Console commands go into `ADS_ConsoleCommands.lua`.
- Do not create one-function modules or thin indirection layers. A file may be split to keep it navigable only along a clear boundary (for example a separate page of a dialog), placed next to the file it extends.
- Keep public global names stable when files move or merge. If two public tables share a file, give each its own `=` section and its own `local M`.
- Do not duplicate calculations and rules across the GUI, events and core: there must be a single source of truth.
- When adding or moving a file, update the loader `source(...)`, GUI `loadGui` paths, test `dofile` paths and path comments, and preserve dependency order: a module must be loaded before its first use.

## Timers and Runtime Performance

- Follow the existing timer-based update architecture. Avoid calculations every frame whenever the required behavior can be maintained with periodic updates, cached results or event-driven invalidation. Choose the lowest update frequency that preserves responsiveness and correctness.
- Extend the update cycle that already owns the subsystem before adding a new timer. `ADS_Main.update` distributes vehicles across frames and calls each vehicle's `adsUpdate` every `ADS_Config.MAIN.UPDATE_DELAY` (currently 250 ms) for wear, consumables, battery and thermal simulation. Preserve this distribution instead of processing the entire fleet in one frame.
- `ADS_VehicleState.updateVehicleStateSnapshot` separates state calculations into three timers configured by `VEHICLE_STATE.UPDATE_DELAY_ONE/TWO/THREE` (currently 50/200/500 ms). Put new state calculations in the appropriate frequency group and reuse the cached snapshot in consumers.
- Runtime states and active effects use the specialization timer in `AdvancedDamageSystem:onUpdate`, configured by `SPECIALIZATION.UPDATE_DELAY` (currently 100 ms). Keep periodic effect evaluation in this cycle; do not move it into per-frame callbacks by default.
- Keep timer intervals in `ADS_Config.lua`. Preserve the owning cycle's time-step semantics and remainder handling so rates and durations remain correct; do not pass only the current frame's `dt` to a calculation that runs periodically.
- Keep per-frame paths lightweight: timer accumulation, necessary input/physics hooks and smooth presentation. Run expensive scans, aggregation and derived-state calculations behind timers or on relevant changes, and skip work for excluded vehicles or inactive subsystems when appropriate. If a new calculation genuinely requires every-frame execution, explain the timing requirement in a nearby comment.

## Working Files and Reports

The mod folder is the product. Do not leave process artifacts in it.

- Report the outcome, decisions, checks and remaining risks in the reply, not in files. Do not write stage reports, review notes, base-commit files, spec copies or copies of old source files into the repository or into `claude/`.
- Temporary scripts and probes go into `tmp/` and are deleted before finishing unless the user asks to keep them. Permanent checks belong in `tests/`.
- Keep `AGENTS.md`, `CLAUDE.md`, permanent tests, and their runner and dependency instructions in git so that teammates can reproduce the checks from a fresh clone. Do not rely on ignored local files for required instructions or verification.
- The module headers are the primary documentation of a subsystem; keep them current when behavior changes. Extra long-lived notes are one file per subsystem in `claude/` (for example `claude/workshop-architecture.md`, mirrored in the project docs), updated in place rather than supplemented with new files. `claude/` is not tracked in git, so cloud sessions do not see it.
- A task that runs in stages keeps one working note at most and deletes it when the task is done.

## Lua and Formatting

- For regular modules, preserve the `ADS_<Feature> = ADS_<Feature> or {}` and `local M = ADS_<Feature>` pattern. Keep internal functions and data `local`, and expose only the necessary API through `M`.
- Follow the existing naming conventions: `camelCase` for functions and variables, `UPPER_SNAKE_CASE` for constants, and the `ADS_` prefix for global mod entities.
- Prefer small functions, early returns, and explicit `nil` checks. Do not create implicit global variables.
- Preserve the file's visual sections. Format major sections using the existing `=` template and nested subsections using the `-` template; write headings in uppercase English and align them as in neighboring code.
- Comments should explain intent, constraints, or non-obvious reasoning rather than restating the code. For temporary compromises, use a specific `TODO` with context.
- Do not mix a large refactor with a small functional change, and do not reformat unrelated parts of a file.

## State, Networking, and Compatibility

- The server remains the source of truth: the client sends a request, the server validates permissions and data, changes the state, and synchronizes the result.
- Carry every new persistent or networked field through its entire lifecycle: default value, schema, save/load, and stream/update stream. The order and types used for writing and reading must be strictly symmetrical.
- After a server-side change to synchronized state, correctly raise the dirty flag or send the designated event.
- Preserve compatibility with existing savegames, public names, and the network protocol unless the task explicitly requires changing them. Load new data with safe default values.

## Data and Verification

- Put balance values and toggles in `ADS_Config.lua`; put user-facing text in `l10n` keys rather than hardcoding interface strings.
- After every completed player-facing feature, fix, or balance change, update the changelog in `modDesc.xml` without waiting for a separate request. Keep all existing description languages in sync and use the current version section; do not bump the version unless requested. Always shorten and consolidate the affected entries, remove duplicates and superseded details, and retain only the main player-visible changes. Do not log internal refactors, temporary steps, or unverified claims.
- Whenever mechanics, balance, operating conditions, diagnostics, failures or effects change, check the related UI tooltips and tutorial hints from `ADS_Tutorial` (including their localization keys) against the final behavior. Proactively propose updates for any affected explanations that are no longer accurate, and include this review in verification.
- When changing the GUI, verify consistency between the `.lua`/`.xml` pair, element names, profiles, image paths, and registrations in `modDesc.xml` or loaders.
- Changes to player-facing UI or interactions require an in-game check of the affected flow. Changes to synchronization require a multiplayer check with a server and a connected client, including a dedicated server when dedicated-server behavior is affected. Changes to persistent state require loading a copy of an existing savegame, saving it, and reloading it to check compatibility and retained values; do not overwrite the user's original save for testing.
- Run relevant automated checks before runtime checks. A passing syntax check or mocked test is not proof of correct rendering, in-game interaction, savegame compatibility, or multiplayer behavior. Report automated and runtime results separately. If a required check is unavailable, state exactly what remains unverified and provide the steps needed to verify it; do not claim that part is verified.
- Before finishing, check affected references and save/network symmetry, review the diff, and make sure no unrelated user files were changed. If there are no automated tests, state that honestly and list the checks performed.
