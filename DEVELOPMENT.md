# Developing Advanced Damage System

You can contribute a fix even if you've never written Lua. Start with one change you can describe and test in Farming Simulator 25. Knowing how a machine behaves in the field can be just as useful as knowing how to program.

Read the [contribution rules](CONTRIBUTING.md) and [technical guidelines](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/AGENTS.md) before editing. Already comfortable with Git? Branch from the latest upstream `dev`, then jump to the [AI prompts](#ai-prompts), [automated tests](#automated-tests), or [ADS console tools](#ads-console-tools).

## Pick a task

Browse [open issues](https://github.com/id577/FS25_AdvancedDamageSystem/issues) and the [Development Board](https://github.com/users/id577/projects/1/views/1). The [task lifecycle](CONTRIBUTING.md#task-lifecycle) explains each stage and priority. Look for `help wanted` to find available work and `good first issue` for beginner-friendly tasks.

Check the assignee, recent comments, and linked pull requests. To claim a free `help wanted` implementation task, comment вЂњI'll work on this.вЂќ If the issue asks for a plan, wait for the maintainer to approve it before coding. For staged work, check whether each stage needs approval. For other existing issues, ask before starting. Discuss major new ideas before investing time in them.

You can share feedback or test results without claiming a task. See the [label guide](CONTRIBUTING.md#issue-labels) for ways to help.

## Set up your workspace

You'll need a GitHub account, a Git client, and an editor. The steps below use [GitHub Desktop](https://desktop.github.com/) as an optional graphical client. Use any editor you like, such as [VS Code](https://code.visualstudio.com/). Install [Python](https://www.python.org/downloads/) for the tests. You'll need FS25 for gameplay and interface checks.

A **fork** is your copy on GitHub. A **clone** is the local copy you edit. A **branch** keeps one task's changes together. ADS ships releases from `main` and accepts contributions into **`dev`**.

1. Open the [ADS repository](https://github.com/id577/FS25_AdvancedDamageSystem) and select **Fork**. Keep the name `FS25_AdvancedDamageSystem`. Clear **Copy the main branch only** if offered so your fork includes `dev`. Create the fork.
2. Close FS25. Back up important saves and move existing ADS folders and ZIPs outside `mods`. Keep a separate test save. Development builds may change saved data.
3. In GitHub Desktop, sign in and choose **File в†’ Clone repository**. Select **your fork**. Set the final local path to the folder below, adjusting it if Windows redirects Documents.

```text
C:\Users\<username>\Documents\My Games\FarmingSimulator2025\mods\FS25_AdvancedDamageSystem
```

4. Clone and select `dev` under **Current Branch**. Check that `modDesc.xml` sits directly inside `FS25_AdvancedDamageSystem`. If there's another folder between them, check the clone path.
5. Launch FS25 and confirm ADS appears in the mod list. Enable it on your test save. Reproduce the original issue if possible and record what happens before editing. Close the game before switching branches.

### Start each task from an up-to-date dev branch

1. On GitHub, open **your fork**, select `dev`, then use **Sync fork в†’ Update branch** if behind. Check that the source is the original ADS `dev`. If GitHub reports conflicts, stop and ask for help before discarding anything.
2. In Desktop, finish or stash outstanding work, select `dev`, then **Fetch origin** and **Pull origin** if offered. This brings the updated fork down to your computer.
3. Choose **Current Branch в†’ New Branch**. Start from `dev` and use a descriptive name such as `fix/123-hydraulic-temperature` or `translation/german`. Check the active branch before editing.

See GitHub's guides to [syncing a fork](https://docs.github.com/en/pull-requests/how-tos/work-with-forks/syncing-a-fork) and [updating a local branch](https://docs.github.com/en/desktop/working-with-your-remote-repository-on-github-or-github-enterprise/syncing-your-branch-in-github-desktop).

## AI prompts

Open the folder containing `modDesc.xml` in Codex, Claude Code, Cursor, or another coding tool. Use your preferred language. Expand a step, copy the prompt, and replace the bracketed text. Check the result before moving on. For a large task, repeat the implementation and testing steps for each small part.

<details>
<summary>1. Investigate an issue and agree on a plan</summary>

```text
Read AGENTS.md and CONTRIBUTING.md. Investigate this ADS task.

[Paste the issue, expected behavior, and reproduction steps here.]

Trace the current behavior through the relevant code. Separate confirmed findings from assumptions. Explain the smallest change that would satisfy the issue, the files involved, and any effects on gameplay, saves, multiplayer, or performance. Suggest acceptance criteria I can test in FS25. Wait for my approval before editing.
```

</details>

<details>
<summary>2. Implement one agreed change</summary>

```text
Read AGENTS.md and implement only this agreed step.

[Paste the agreed plan or step here.]

Check the working tree first and preserve unrelated edits. Follow nearby code and existing ADS systems. Check save and network compatibility where relevant. Update affected hints, translations, documentation, and the current changelog as required. Add focused tests where useful. Run relevant checks and explain what changed in terms a player can verify. Leave the changes uncommitted.
```

</details>

<details>
<summary>3. Review the changes before testing</summary>

```text
Review my branch against the latest original ADS dev branch. Verify the base revision and include uncommitted changes and new files. Read AGENTS.md. Check the issue requirements, Lua 5.1 compatibility, regressions, performance, and affected save or multiplayer paths. Run relevant automated tests. Report findings with file locations, player impact, and reproduction steps. Separate confirmed bugs from risks and list checks still needed in FS25. Do not edit files.
```

</details>

<details>
<summary>4. Prepare an in-game test and investigate unexpected results</summary>

```text
Read AGENTS.md. Prepare a short FS25 test for this change.

[Describe the change, available vehicles, and test environment.]

Give me the setup, actions, expected observations, and cleanup in order. Verify any ADS console commands against their handlers. Flag commands that change saved state. If I provide log excerpts or observations, explain what they prove and suggest the next check. Do not claim to have played the game or edit files.
```

</details>

<details>
<summary>5. Draft a commit and pull request</summary>

```text
Inspect the actual diff against the original ADS dev branch, including local edits and new files. Flag unrelated changes. Draft an English commit message and pull request for this issue.

[Issue number, actual test results, and remaining limitations.]

Explain the player impact and give reproducible verification steps. Separate automated results, personal in-game checks, and untested cases. Do not invent results, commit, push, or publish anything.
```

</details>

<details>
<summary>6. Address review feedback</summary>

```text
Read AGENTS.md and compare these review comments with the current code.

[Paste the comments and any test evidence here.]

Explain which findings you can reproduce. Fix confirmed issues within the agreed scope, preserving unrelated work. Ask before changing the intended behavior. Rerun relevant tests, list the in-game checks I should repeat, and draft a reply for each comment. Do not post replies or push changes.
```

</details>

You own the submitted change. Make sure you can explain what players should experience and personally test any gameplay or interface changes.

## Automated tests

Open a terminal in the folder containing `modDesc.xml`. Install the dependencies once.

```powershell
python -m pip install lupa numpy Pillow
```

Choose tests from [tests/](https://github.com/id577/FS25_AdvancedDamageSystem/tree/dev/tests) that cover your change. For example, these check the workshop API and hydraulic readings.

```powershell
python tests/run_tests.py ADS_WorkshopAPITest.lua ADS_HydraulicReadingsTest.lua
```

Run `python tests/run_tests.py` for the full suite. On a fresh clone, `ADS_DamageBarSelectionTest.lua` and `ADS_HydraulicScopesTest.lua` lack local reference files. See [the runner](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/tests/run_tests.py) for exact paths. Report missing dependencies separately and investigate other failures.

### Labels on 3D models

Map opaque artwork onto the visible face or cut an opening in the backing for the label. Two nearly coincident faces can flicker as the camera moves, even when a Blender render looks clean. Check the exported mesh and move the in-game camera past the label at shallow angles, both up close and from a few metres away.

For the LP-200, run `python tests/ADS_DrumPumpLabelTest.py path/to/drumPump.i3d` on the inline export before conversion. The test suite also checks the installed geometry when the local ADS mesh reader is available. The atlas checks run on every checkout.

## In-game testing

Restart FS25 after editing scripts. Use a disposable save with ADS and only the mods needed to reproduce the issue. Repeat the original steps with the same vehicle, configuration, and settings. Compare the result with your baseline and check a nearby case that should stay unchanged.

Check `Documents\My Games\FarmingSimulator2025\log.txt` for new errors, warnings, and Lua call stacks. Save relevant excerpts before relaunching and remove private information before sharing. Capture screenshots or video for visual changes.

For persistent changes, load a **copy** of an existing save, save it, reload it, and verify the values. For synchronization changes, test with a server and connected client, including a dedicated server if affected. Ask for help in the PR if you lack that setup.

## ADS console tools

### Open the console on PC

With FS25 closed, back up `game.xml` in the same folder as `log.txt`. Inside the existing `<development>` section, set `<controls>true</controls>`. Keep the other settings. Start FS25, load your test save, and press the key below Esc (usually backtick or tilde) twice to reach the input line. Enter one command at a time. Press the key again to close the console. See the [FS25 console guide](https://www.farmsimgame.com/Docs/Farming-Simulator-25/Developer-Console/) for setup help.

Use single-player for these examples. Sit in an ADS-supported tractor. Check the vehicle name in the output before changing anything. When finished, close the game and restore the original controls setting if you changed it.

### Identify the vehicle and its current state

| Command | What to look for |
| --- | --- |
| `ads_vehicleProfileInfo` | Catalog key, match status, configuration, and construction details. Include these when a bug affects only one model. |
| `ads_getDebugVehicleInfo` | Vehicle identity and capabilities. Compare a working machine with the affected one. |
| `ads_getServiceState` | Service state and progress. Compare before and during a workshop order. |
| `ads_fillServiceLog [visits]` | Fills the service log with a generated history to review the log window. Works on the current machine or the nearest one within 15 m. **Replaces the existing log** and changes operating hours, components, faults, consumables and paint; use a test save. |
| `ads_hydraulicInfo` | Implement movement and hydraulic heat on the host. Check while operating the implement. |
| `ads_hitchLoad` | Total, empty and hitch mass of each attached implement, the source of the share, lift load and tyre loads. Compare the calculated share with the game physics standing still with the implement raised. Folding implements have two shares, `hitchLoadShare` (unfolded) and `hitchLoadShareFolded`; the command lists both once each position has been measured. Test a value with `ads_hydraulicSim set hitchLoadShare 0.25 <index>`; set it for the model in Vehicle Setup, or keep it in the catalog or in `vehicle.advancedDamageSystem.hydraulics#hitchLoadShare` and `#hitchLoadShareFolded`. |

### Check a misplaced inspection point

1. Sit in the vehicle or stand within 15 m of it. Run `ads_inspectionPoints info` and check the reported point sources and coordinates.
2. Run `ads_inspectionPoints draw on`. Close the console and compare the markers with the model. Capture a screenshot from an angle that shows the offset.
3. Target the same vehicle and run `ads_inspectionPoints draw off`.

### Trace one engine start

On the host or in single-player, sit in the vehicle with the engine stopped. Run `ads_starterTrace on` and check that the confirmation names your vehicle. Close the console and attempt one start. Run `ads_starterTrace off` afterwards. Search `log.txt` for `ADS starter [` to see timing, starter resource, and events. Include the sequence around the symptom.

### Compare hydraulic pump settings

Use a tractor with an active hydraulic simulation in single-player or on the host. Start without other manual overrides.

1. Run `ads_hydraulicSim info` and record the pump flow and source. If the command reports no pump or disabled simulation, check the profile and settings first.
2. Run `ads_hydraulicSim set pumpFlowLpm 80`. Check the reported flow in litres per minute. Repeat the same lift at the same engine speed and load. A consumer may already be flow-limited, so record what actually changes.
3. Run `ads_hydraulicSim reset` and check the original values again with `ads_hydraulicSim info`. Reset clears **all** manual hydraulic overrides on the vehicle and attached implements.

### Reproduce component wear without waiting

**Use a disposable save copy.** This changes component state and can affect saved progress. Keep an untouched baseline in case the game autosaves.

1. Run `ads_setComponentResource` without arguments. The expected missing-component message is followed by `ADS: Available components:` for this vehicle.
2. If the list includes `alternator`, run `ads_setComponentResource alternator 0.25`. The value is remaining resource on a 0вЂ“1 scale. Look for `0.250` and the separately calculated efficiency in the confirmation.
3. Repeat the relevant test and compare with the baseline. This sets wear directly and does not demonstrate how quickly normal operation causes it. Discard the test copy afterwards.

For more commands, search for `addConsoleCommand` in [ADS_ConsoleCommands.lua](https://github.com/id577/FS25_AdvancedDamageSystem/blob/dev/scripts/ADS_ConsoleCommands.lua) and read the matching handler before use. Some commands change the vehicle even when arguments are omitted.

## Submit your work

1. In Desktop, review **Changes**, including new files. Leave out unrelated edits, backups, logs, and temporary files. Check the [PR requirements](CONTRIBUTING.md#prepare-a-pull-request-for-review) and leave the mod version unchanged.
2. Enter a short English summary such as `fix: correct hydraulic oil temperature calculation`. Use `feat:` for a feature, `fix:` for a bug, `docs:` for documentation, or `test:` for tests. Add details where useful.
3. **Commit** records the selected changes locally. **Publish branch** or **Push origin** sends your commits to your fork.
4. Choose **Create Pull Request** or open the branch on GitHub. Check both sides before submitting.

| GitHub field | Select |
| --- | --- |
| Base repository | `id577/FS25_AdvancedDamageSystem` |
| Base | **`dev`** |
| Head repository | Your fork |
| Compare | Your task branch |

Link the issue with `Related to #123` using the actual number. Explain the change, verification steps, results, limitations, and checks still needed. Attach visual evidence for interface or graphics work. Use a **draft** for early feedback.

## Respond to review

The maintainer may ask for changes, further testing, or discussion. Make revisions on the same branch, repeat affected checks, commit, and push. The existing pull request updates automatically. Explain what you verified and what remains open. If a merge conflict is unclear, ask before discarding anyone's changes.

After the maintainer merges your work, [sync your fork and start a fresh branch](#start-each-task-from-an-up-to-date-dev-branch) for the next task.

## Help without writing code

Reproduce a report, test a PR in multiplayer, compare maintenance costs across machines, share equipment specifications with sources, translate a hint, or contribute original models and recordings. For test reports, include the ADS version or commit, vehicle configuration, steps, and observed result. A clear report can save another contributor hours of investigation.

## Mobile service vehicles for other mods

Add ADS as a dependency in your modDesc.xml. Use the specialization names from ADS directly. This example assumes a car parent that already includes fillUnit and handToolHolders.

```xml
<dependencies>
    <dependency>FS25_AdvancedDamageSystem</dependency>
</dependencies>
<vehicleTypes>
    <type name="serviceTruck" parent="car" filename="$dataS/scripts/vehicles/Vehicle.lua">
        <specialization name="FS25_AdvancedDamageSystem.adsMobileServiceWorkshop"/>
        <specialization name="FS25_AdvancedDamageSystem.adsServiceMaterial"/>
        <specialization name="FS25_AdvancedDamageSystem.adsServiceFluids"/>
    </type>
</vehicleTypes>
```

For a workshop alone, keep only the first specialization. For fluids alone, keep the last two in that order. If your parent lacks fillUnit or handToolHolders, add the missing native specializations before the fluid pair. ADS handles remaining material cost through adsServiceMaterial. Leave adsFieldServiceSkid off your type because it expects the bundled models and equipment.

### Vehicle XML

Put these elements directly under vehicle. Replace the node IDs with your own I3D mappings. The example uses an existing engine tank at index 1 and a dedicated motor oil tank at index 2.

```xml
<adsMobileServiceWorkshop node="serviceCenter" radius="12" lightCrane="false"/>
<adsServiceFluids>
    <motorOil fillUnitIndex="2" filler="oilInlet" outlet="oilHoseStart"/>
</adsServiceFluids>
<handToolHolders>
    <handToolHolder>
        <actions takeText="$l10n_action_takeHandTool" storeText="$l10n_action_returnHandTool"/>
        <holder type="ADSSKIDGUN_MOTOROIL" node="oilGunDock"/>
        <spawnedHandToolFilename>$moddir$FS25_AdvancedDamageSystem/objects/fieldServiceSkid/skidGunMotorOil.xml</spawnedHandToolFilename>
    </handToolHolder>
</handToolHolders>
```

Append this tank to the active fillUnits list after the engine tank. Keep the same indices across selectable configurations.

```xml
<fillUnit fillTypes="ADS_MOTOR_OIL_LIZARD ADS_MOTOR_OIL_ORIGINAL ADS_MOTOR_OIL_PREMIUM"
          capacity="120" synchronizeFullFillLevel="true" updateFillLevelMass="true"/>
```

The workshop is active while parked. By default ADS measures 20 metres from the root to the nearest part of the target vehicle. The node moves the center of this area. No physics trigger is required. Set lightCrane to true for a permanently available light crane. The workshop cannot service itself.

Use one native fill unit per entry. The filler is the target for a drum trolley gun and the reference point for nearby barrels. The outlet anchors the hose. The holder node positions the parked tool and its interaction point. For diesel, configure a native exactFillRootNode on the delivery tank for fuel triggers. Keep the engine consumer separate. For used fluids, the hose handles both collection and transfer to compatible drums.

For a supply gun, optional `stowedHose` points to a separate hose mesh or group that disappears on pickup. Set `hoseLeadLength` in metres to guide the first part of the live hose along the outletвЂ™s local +Z axis. A `display` group uses the skidвЂ™s whole-litre layout with children `digit1_0` through `digit3_9` and `unitL`. Each digit position has ten initially hidden shapes.

Only set `bayIndex` on vehicles implementing `adsGetIsDailyServiceBayOpen`. The optional `accessPlane` on `adsServiceFluids` restricts shuttered mounts and fillers to its negative Z side. See `objects/superDutyWorkshop/superDutyWorkshop.xml` for four shuttered reels and an independently accessible diesel nozzle.

| XML element | Native fill types | Holder type | File in objects/fieldServiceSkid/ |
| --- | --- | --- | --- |
| motorOil | ADS_MOTOR_OIL_* | ADSSKIDGUN_MOTOROIL | skidGunMotorOil.xml |
| utto | ADS_UTTO_OIL_* | ADSSKIDGUN_UTTO | skidGunUtto.xml |
| hydraulicOil | ADS_HYDRAULIC_OIL_* | ADSSKIDGUN_HYDRAULIC | skidGunHydraulic.xml |
| coolant | ADS_COOLANT_* | ADSSKIDGUN_COOLANT | skidGunCoolant.xml |
| diesel | DIESEL, optionally RED_DIESEL when registered | ADSSKIDGUN_DIESEL | skidGunDiesel.xml |
| usedOil | ADS_USED_OIL | ADSSKIDWASTE_OIL | skidWasteOilHose.xml |
| usedCoolant | ADS_USED_COOLANT | ADSSKIDWASTE_COOLANT | skidWasteCoolantHose.xml |

Replace each asterisk with LIZARD, ORIGINAL or PREMIUM. List each accepted grade separately. Omit unused entries. The purchase dialog disables missing supply tanks. See [the Daily](objects/ivecoDaily/daily.xml) for native fill unit and holder examples.

Test the vehicle with ADS enabled. Check the game log for unknown specializations and tool paths. Park and move across the service boundary, buy fluid at a workshop, take and return the gun, dispense into a second vehicle, then reload a copy of the save. Repeat with a remote player and compare tank levels and farm charges after a late join.

## Filling canisters from other mods

Emptied ADS canisters stay in the world and in the player's hands. A rack, stand or tank of another mod can refill them from its own stock. Call these functions through the ADS environment, for example `FS25_AdvancedDamageSystem.ADS_Canisters`:

| Function | Side | Result |
| --- | --- | --- |
| `isCanister(vehicle)` | both | true for an ADS canister |
| `getCanisterRoom(canister, fillTypeIndex)` | both | litres it takes now; with 0 also the text key of the reason |
| `fillCanister(canister, fillTypeIndex, liters, cost)` | server | accepted litres and their cost |

`cost` is the purchase value of the offered litres. The canister takes the share of what fits, so subtract both returned values from your stock. An empty canister accepts every fresh ADS fluid and both used ones (`ADS_USED_OIL`, `ADS_USED_COOLANT`); one with fluid accepts only the same fluid and grade.

```lua
local canisters = FS25_AdvancedDamageSystem.ADS_Canisters
local liters, cost = canisters.fillCanister(canister, stock.fillType, step, stock.cost * step / stock.liters)
stock.liters, stock.cost = stock.liters - liters, stock.cost - cost
```

For a held canister, pass `handTool:getCanisterVehicle()`. The fill level, tape label and held model update and synchronize by themselves. If the fluid is still in an ADS drum pallet, use `transferPumpLiters(pallet, drumIndex, canister, liters)` instead. It moves the litres and the cost and returns the litres moved. ADS checks no distance or farm access here, so check them before the call.

A mod with its own pouring hand tool may wrap `ADS_Canisters.getHeldPourFluid(handTool)`, which returns the fill type index and the litres. ADS then shows the matching filler points and the reticle for that tool. The pour itself stays with the mod.

## Drawing electrical power from another mod

Call these methods on the **server** after the supplying vehicle has loaded. Check for each method if ADS is optional. For an attached implement, register on the tractor that supplies it. Give each device a unique string on that vehicle, including the mod name and an instance identifier. Two callers using the same ID control the same load.

| Vehicle method | Result |
| --- | --- |
| `adsGetElectricalBusVoltage()` | Latest bus voltage and nominal voltage (12 or 24 V), even with no load registered. Reading the bus draws no current. |
| `adsSetElectricalConsumer(id, amps)` | Returns true after accepting a constant current in amperes. Replaces the previous demand for that ID. Zero removes it. Invalid requests return false and leave the previous demand unchanged. The combined add-on limit defaults to 1,000 A per vehicle. |
| `adsGetElectricalConsumerSupply(id)` | Bus voltage and delivered amperes for this device. When power is limited, each consumer receives a proportional share. A dead bus supplies zero current. |

Both readings use physical volts. A reading of `nil` means unavailable. This includes a remote client, a deleted vehicle or a vehicle excluded from ADS. A device reading is also unavailable for an unknown ID or while waiting for the first electrical update after a demand or supply change. Changing one device leaves the last settled readings of unchanged devices available. A successful setter call confirms registration only. Check the actual supply before operating the device.

### Example for an implement pump

Capture the mod name when the script loads. Keep one state table per implement instance. Call the switch function on attach, switch changes and restoration after loading. Call it with `nil, false` on detach or deletion, even when the implement no longer has a root vehicle.

```lua
local modName = g_currentModName

local function createPump(implement)
    return {id = modName .. ".pump." .. tostring(implement.rootNode)}
end

local function switchPump(pump, tractor, enabled)
    local target = enabled and tractor or nil
    if pump.source and pump.source ~= target then
        pump.source:adsSetElectricalConsumer(pump.id, 0)
        pump.source = nil
    end
    if not target then return true end
    if not target.isServer or not target.adsSetElectricalConsumer then return false end
    if not target:adsSetElectricalConsumer(pump.id, 8) then return false end
    pump.source = target
    return true
end

local function readPump(pump)
    if not pump.source then return nil end
    return pump.source:adsGetElectricalConsumerSupply(pump.id)
end
```

Sample `readPump(pump)` on the device's normal server update. After a low-voltage cutoff, remove the demand and monitor `tractor:adsGetElectricalBusVoltage()` if available. Use a higher restart threshold to avoid rapid switching. For a device rated in watts, divide the rated watts by the nominal voltage to request its rated current. ADS holds that current demand until you change it.

Demand stays connected with the key off. ADS suspends simulation during exclusion and resumes outstanding demand on return. A zero request still removes a device while excluded. Send changes only, since changing demand settles the previous electrical interval.

ADS accounts for the electrical load and synchronizes its normal vehicle state. Your mod owns access checks, ignition rules, saved switch state and replication of device behavior. Recreate the runtime ID and reapply the switch state after loading.

## Controlling room heaters from another mod

Use `FS25_AdvancedDamageSystem.ADS_WallHeater` for both wall units and portable fan heaters. Check for `setExternalControl` at runtime after ADS loads. The same mod version may exist in builds without this API.

| Call | Contract |
| --- | --- |
| `for unit in H.getHeaters() do ... end` | Iterate registered units when connecting or restoring wiring. Do not modify the registry during iteration. |
| `H.getHeaterInfo(unit, out)` | Returns nil for unavailable units. Otherwise fills and returns the optional reusable table with `controlNode`, `portable`, `mode` (1 fan, 2 half, 3 full), `enabled`, `working`, `targetC`, `external` and `room`. Only the server knows the room. |
| `H.getRoomTemperature(x, y, z)` | Server world coordinates in metres. Returns Celsius, a room identity and a pending flag. During scanning returns nil, nil, true. Outside a known room returns outdoor temperature, nil, false. Invalid coordinates or client calls return nil. Compare non-nil room identities only within the same update. Never edit or save them. |
| `H.setExternalControl(unit, controller, enabled, targetC)` | Server only. Claims or updates one heater. Pass the same controller object, a boolean and a whole number from 5 to 30 °C. Returns true for accepted and unchanged commands. False means invalid input, unavailable unit or another controller owns it. |
| `H.releaseExternalControl(unit, controller)` | Server only. Returns true when the owner disconnects. Switches off, restores the local target and timer, and unlocks the controls. |

The controller is a stable Lua table, typically your thermostat placeable. One controller can own several units. Validate player access, farm permissions, distance and wiring on your server before calling ADS. ADS synchronizes the appliance. Your mod saves the connections and schedule, replicates its own display and restores control after both objects register. ADS saves controlled units switched off with their manual settings so removing the add-on leaves no lock or unattended heating.

```lua
local function updateHeater(thermostat, heater, targetC)
    local ads = FS25_AdvancedDamageSystem
    local H = ads and ads.ADS_WallHeater
    if not thermostat.isServer or not H or not H.setExternalControl then return false end
    -- A nil setpoint means off while still connected.
    return H.setExternalControl(heater, thermostat, targetC ~= nil, targetC or 5)
end

local function disconnectHeater(thermostat, heater)
    local ads = FS25_AdvancedDamageSystem
    local H = ads and ads.ADS_WallHeater
    if H and H.releaseExternalControl and thermostat.isServer then
        H.releaseExternalControl(heater, thermostat)
    end
end
```

For a thermostat with its own relay, read the sensor once per control interval. Keep the previous command during a pending scan. For relay operation use `H.setExternalControl(heater, thermostat, relayOn, 30)` to retain the heater's 30 °C cutoff. To let ADS handle cycling during sleep or when no sensor room is available, pass `true` and the actual setpoint. A new sensor may initially read outdoor air until a heater starts and the building scan completes.

The local power stage stays adjustable. Fan mode moves air without heating. A portable heater still needs power under normal ADS settings. Check `working` and `mode` for actual operation. Call release on disconnection, loss of a controlling wire or removal. ADS also listens for deletion of controllers that support GIANTS delete listeners. Plain tables require explicit release.

When migrating a wired thermostat, remove the heater event and stream wrappers, configuration edits and timer overrides. Use `info.controlNode` for the switch position and `info.room` for sensor comparisons. Cache resolved units and reuse a result table for periodic reads.
