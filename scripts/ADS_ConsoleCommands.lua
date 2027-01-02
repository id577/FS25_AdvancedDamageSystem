-- ==========================================================
--                     CONSOLE COMMANDS
-- ==========================================================
-- ads_tyreInfo prints a local, read-only snapshot of FS25 wheel and tyre identities.
-- ads_testLab opens the client-side test bench for the current or closest ADS machine.
-- ads_toggleSpeedMeter and ads_nextDashboardEra preview local HUD styles until exit or reset.
-- ads_fillServiceLog replaces the service log with a generated test history.
-- ads_blockHeater tests a fitted heater on the host without needing an outlet model.
-- ads_startTest arms a temporary starter scenario in the current cab. Only
-- the crank timer, audio and exhaust see the overrides, never the savegame.
-- Local clicks, stall, depleted and SOC auditions bypass the real starter.
-- ads_startSim sets initial conditions for the real single-player diesel model.
-- ads_startDebug displays the host's diesel drive, last attempt and after-start combustion.
-- ads_generatorLoad previews DG7500 demand using existing occupied outlets.
-- ads_reelTest lays and rewinds a client-only cable along a walking route.
-- ads_electricity reports grid load, month-to-date energy and cost by tariff, and lifetime kWh.
-- ads_room install creates a mission-only server heat source. The separate
-- heater sandbox temporarily changes nearby temperatures in single player.
-- Read-only reports accept a per-call output function from Test Lab.
-- Keep it local to each handler so ordinary commands still print to the log.

AdvancedDamageSystem.ConsoleCommands = {}

-- ----------------------------------------------------------
--                         HELPERS
-- ----------------------------------------------------------

function AdvancedDamageSystem.ConsoleCommands:getTargetVehicle()
    if AdvancedDamageSystem.ConsoleCommands._overrideVehicle ~= nil then
        local v = AdvancedDamageSystem.ConsoleCommands._overrideVehicle
        if v.spec_AdvancedDamageSystem ~= nil then
            return v
        end
        print("ADS Error: Override vehicle does not have AdvancedDamageSystem support.")
        return nil
    end
    local vehicle = g_localPlayer ~= nil
        and g_localPlayer.getCurrentVehicle ~= nil
        and g_localPlayer:getCurrentVehicle()
        or nil
    if not vehicle or not vehicle.spec_AdvancedDamageSystem then
        print("ADS Error: You must be in a vehicle with AdvancedDamageSystem support.")
        return nil
    end
    return vehicle
end

local function forwardRemoteCommand(commands, commandName, argsOne, argsTwo)
    if g_currentMission:getIsServer() then
        return false
    end

    local vehicle = nil
    if commandName ~= "setConfigVar" and commandName ~= "debug" then
        vehicle = commands:getTargetVehicle()
        if vehicle == nil then
            return true
        end
    end

    ADS_ConsoleCommandEvent.sendToServer(commandName, argsOne, argsTwo, vehicle)
    return true
end

local function parseArguments(argString, ...)
    local args = {}

    local function appendToken(token)
        if token == nil then
            return
        end

        token = tostring(token)
        if token == "" then
            return
        end

        for splitToken in string.gmatch(token, "[^%s]+") do
            table.insert(args, splitToken)
        end
    end

    appendToken(argString)
    for _, extraArg in ipairs({ ... }) do
        appendToken(extraArg)
    end

    return args
end

local function parsePathTokens(path)
    local tokens = {}
    if type(path) ~= "string" or path == "" then
        return tokens
    end

    for token in string.gmatch(path, "[^%.]+") do
        local numberToken = tonumber(token)
        if numberToken ~= nil then
            table.insert(tokens, numberToken)
        else
            table.insert(tokens, token)
        end
    end

    return tokens
end

local function parseConsoleValue(rawValue)
    if rawValue == nil then
        return nil, false
    end

    local lowerValue = string.lower(tostring(rawValue))
    if lowerValue == "true" then
        return true, true
    end
    if lowerValue == "false" then
        return false, true
    end
    if lowerValue == "nil" then
        return nil, true
    end

    local numberValue = tonumber(rawValue)
    if numberValue ~= nil then
        return numberValue, true
    end

    return rawValue, true
end

local function resolvePathParent(rootTable, fullPath)
    if type(rootTable) ~= "table" then
        return nil, nil, nil, "Root is not a table."
    end

    local tokens = parsePathTokens(fullPath)
    if #tokens == 0 then
        return nil, nil, nil, "Path is empty."
    end

    local current = rootTable
    for i = 1, #tokens - 1 do
        local key = tokens[i]
        if type(current) ~= "table" then
            return nil, nil, nil, string.format("Path segment '%s' is not a table.", tostring(key))
        end

        current = current[key]
        if current == nil then
            return nil, nil, nil, string.format("Path segment '%s' does not exist.", tostring(key))
        end
    end

    return current, tokens[#tokens], tokens
end

local function getPrimaryFuelConsumerInfo(vehicle)
    if vehicle == nil or vehicle.spec_motorized == nil or vehicle.spec_motorized.consumers == nil then
        return nil, nil
    end

    local preferredTypes = {}
    if FillType ~= nil then
        if FillType.DIESEL ~= nil then table.insert(preferredTypes, FillType.DIESEL) end
        if FillType.METHANE ~= nil then table.insert(preferredTypes, FillType.METHANE) end
        if FillType.ELECTRICCHARGE ~= nil then table.insert(preferredTypes, FillType.ELECTRICCHARGE) end
    end

    local function isPreferred(fillType)
        for _, preferredType in ipairs(preferredTypes) do
            if fillType == preferredType then
                return true
            end
        end
        return false
    end

    local fallbackConsumer = nil
    local defFillType = FillType ~= nil and FillType.DEF or nil
    for _, consumer in pairs(vehicle.spec_motorized.consumers) do
        if consumer ~= nil and consumer.fillUnitIndex ~= nil and consumer.fillType ~= nil then
            if isPreferred(consumer.fillType) then
                return consumer.fillUnitIndex, consumer.fillType
            end

            if fallbackConsumer == nil and (defFillType == nil or consumer.fillType ~= defFillType) then
                fallbackConsumer = consumer
            end
        end
    end

    if fallbackConsumer ~= nil then
        return fallbackConsumer.fillUnitIndex, fallbackConsumer.fillType
    end

    return nil, nil
end

local function syncConsoleCloggingState(vehicle, spec, parent, key)
    if vehicle == nil or spec == nil or parent ~= spec then
        return false
    end

    if key ~= "radiatorClogging" and key ~= "airIntakeClogging" then
        return false
    end

    ADS_Consumables.normalizeCloggingState(vehicle)
    return true
end

local function printSpecValueRecursive(prefix, value, visited, depth)
    visited = visited or {}
    depth = depth or 0

    if type(value) ~= "table" then
        print(string.format("%s = %s", prefix, tostring(value)))
        return
    end

    if visited[value] then
        print(string.format("%s = <recursive>", prefix))
        return
    end

    visited[value] = true
    print(string.format("%s = {", prefix))

    local keys = {}
    for key, _ in pairs(value) do
        table.insert(keys, key)
    end

    table.sort(keys, function(a, b)
        if type(a) == type(b) then
            if type(a) == "number" or type(a) == "string" then
                return a < b
            end
        end
        return tostring(a) < tostring(b)
    end)

    local indent = string.rep("  ", depth + 1)
    for _, key in ipairs(keys) do
        local childValue = value[key]
        if type(childValue) == "table" then
            print(string.format("%s[%s] = {", indent, tostring(key)))
            printSpecValueRecursive(indent .. "  ", childValue, visited, depth + 1)
            print(string.format("%s}", indent))
        else
            print(string.format("%s[%s] = %s", indent, tostring(key), tostring(childValue)))
        end
    end

    print(string.format("%s}", string.rep("  ", depth)))
end

-- ----------------------------------------------------------
--                     CORE COMMANDS
-- ----------------------------------------------------------

function AdvancedDamageSystem.ConsoleCommands:reverseFan(rawArgs)
    if forwardRemoteCommand(self, "reverseFan", rawArgs) then return end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local args = parseArguments(rawArgs)
    local action = string.lower(args[1] or "start")
    if #args > 1 or (action ~= "start" and action ~= "stop" and action ~= "status") then
        print("ADS: Usage: ads_reverseFan [start|stop|status] (needs the installed REVERSIBLE_COOLING_FAN upgrade)")
        return
    end
    if action == "start" then
        local success, reason = ADS_Consumables.startRadiatorFanReversal(vehicle)
        if not success then print("ADS: Fan reversal: " .. tostring(reason) .. ".") end
    elseif action == "stop" then
        ADS_Consumables.stopRadiatorFanReversal(vehicle)
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.radiatorFanReversal or {}
    print(string.format("ADS fan reversal: installed=%s | active=%s | cycle=%.1f/%.1f s | cooldown=%.1f s | radiator=%.1f%% | removed=%.1f pp | airIntake=%.1f%% | intakeRemoved=%.1f pp | completed=%d (session only)",
        tostring(ADS_Consumables.hasReversibleFan(vehicle)), tostring(state.active == true),
        (state.elapsed or 0) / 1000, (state.duration or 0) / 1000, (state.cooldownRemaining or 0) / 1000,
        (spec.radiatorClogging or 0) * 100, (state.lastRemoved or 0) * 100,
        (spec.airIntakeClogging or 0) * 100, (state.lastAirIntakeRemoved or 0) * 100, state.completedCycles or 0))
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getRadiatorFanDustEmitters ~= nil then
        local emitters, source = ADS_VehicleProfile.getRadiatorFanDustEmitters(vehicle)
        local dust = spec.radiatorFanDust
        print(string.format("ADS fan dust: %d outlet(s), source=%s | particles=%d | emitting=%s | vehicle=%s | error=%s",
            #emitters, tostring(source), dust ~= nil and #dust.active or 0,
            tostring(dust ~= nil and dust.emitting == true), tostring(vehicle.configFileName), tostring(spec.radiatorFanDustError)))
    end
end

function AdvancedDamageSystem.ConsoleCommands:electricity()
    if g_currentMission == nil or not g_currentMission:getIsServer() then
        print("ADS: ads_electricity is available to the host only.")
        return
    end
    local readings = ADS_Electricity.getReadings()
    local ids = {}
    for id in pairs(readings) do ids[#ids + 1] = id end
    table.sort(ids)
    if #ids == 0 then print("ADS: No grid loads or recorded electricity use.") end
    for _, id in ipairs(ids) do
        local row = readings[id]
        print(string.format("ADS: Farm %d | Grid %.4f kW | Month %.6f kWh, cost %.4f"
            .. " | Day/flat %.6f kWh, cost %.4f | Night %.6f kWh, cost %.4f | Lifetime %.6f kWh",
            id, row.kw, row.kWh, row.cost, row.dayKWh, row.dayCost, row.nightKWh, row.nightCost, row.lifetimeKWh))
    end
end

-- Read-only preview, including idle appliances. Never combine unrelated
-- sockets automatically when more than two leads are connected.
function AdvancedDamageSystem.ConsoleCommands:generatorLoad()
    if not g_currentMission:getIsServer() then
        print("ADS: ads_generatorLoad is available to the host only.")
        return
    end
    local first, second, count = nil, nil, 0
    for outlet in pairs(ADS_PowerOutlet.outlets) do
        local state = outlet.adsPowerOutlet
        local consumer = state.appliance or state.vehicle
        if consumer ~= nil and not consumer.isDeleted and not consumer.isDeleting then
            count = count + 1
            if count == 1 then first = outlet elseif count == 2 then second = outlet end
            local load = ADS_PowerOutlet.getLoadKW(outlet)
            print(string.format("ADS: %s | %.3f kW | DG7500 alone %.3f L/h",
                consumer:getFullName(), load, ADS_DieselGenerator.getFuelRateLph(true, load)))
        end
    end
    if count <= 2 then
        local load = ADS_DieselGenerator.getLoadKW(first, second)
        print(string.format("ADS: DG7500 running estimate | %d/2 sockets | %.3f kW | %.3f L/h",
            count, load, ADS_DieselGenerator.getFuelRateLph(true, load)))
    else
        print("ADS: More than two occupied outlets. Estimates shown for individual loads only.")
    end
end

-- A test supply cannot displace or unplug a real lead.
function AdvancedDamageSystem.ConsoleCommands:blockHeater(rawArgs)
    if not g_currentMission:getIsServer() then
        print("ADS: ads_blockHeater is available to the host only.")
        return
    end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local action = string.lower(parseArguments(rawArgs)[1] or "status")
    local source = ADS_Thermal.getEngineBlockHeaterSource(vehicle)
    if action == "on" then
        if source == nil and ADS_PowerOutlet ~= nil and ADS_PowerOutlet.getConnectedOutlet(vehicle) ~= nil then
            print("ADS: The heater is plugged into an unpowered outlet. Start the generator or disconnect the lead first.")
            return
        end
        if source == nil and not ADS_Thermal.connectEngineBlockHeater(vehicle, {testSupply = true}) then
            print("ADS: Enable block heating, fit a heater in the workshop and stop the engine first.")
            return
        end
    elseif action == "off" then
        if source ~= nil and source.testSupply then ADS_Thermal.disconnectEngineBlockHeater(vehicle, source) end
    elseif action ~= "status" then
        print("ADS: ads_blockHeater [on|off|status]")
        return
    end
    source = ADS_Thermal.getEngineBlockHeaterSource(vehicle)
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    print(string.format("ADS: block heater fitted=%s supply=%s engine=%.2f C target=%.1f C rate=%.2f C/game min",
        tostring(ADS_VehicleProfile.hasEngineBlockHeater(vehicle)),
        source == nil and "off" or (source.testSupply and "test" or "outlet"),
        vehicle.spec_AdvancedDamageSystem.rawEngineTemperature, config.TARGET_C, config.DEGREES_PER_GAME_MINUTE))
end

-- Diagnostic: logs starter attempts, motor state changes and starter wear.
-- Server side (single player or host); the log is written on that machine.
function AdvancedDamageSystem.ConsoleCommands:starterTrace(rawArgs)
    if g_currentMission ~= nil and not g_currentMission:getIsServer() then
        print("ADS: ads_starterTrace works on the server only (single player or host).")
        return
    end
    local args = parseArguments(rawArgs)
    local mode = string.lower(args[1] or "on")
    if mode == "off" then
        AdvancedDamageSystem.starterTrace = nil
        print("ADS starter trace: off")
    elseif mode == "all" then
        AdvancedDamageSystem.starterTrace = true
        print("ADS starter trace: all vehicles")
    elseif mode == "on" then
        local vehicle = self:getTargetVehicle()
        if vehicle == nil then return end
        AdvancedDamageSystem.starterTrace = vehicle
        print(string.format("ADS starter trace: %s", vehicle:getFullName()))
    else
        print("ADS: Usage: ads_starterTrace [on|all|off]")
    end
end

function AdvancedDamageSystem.ConsoleCommands:startDebug(...)
    if g_currentMission == nil or not g_currentMission:getIsServer()
        or ADS_Utils.isHeadlessServer() or not g_currentMission.isMasterUser then
        print("ADS: Run ads_startDebug in single player or in the host's game.")
        return
    end
    local args = parseArguments(...)
    local mode = string.lower(args[1] or "on")
    if #args > 1 or (mode ~= "on" and mode ~= "off") then
        print("ADS: Usage: ads_startDebug [on|off]")
        return
    end

    local hud = ADS_Main.hud
    if mode == "off" then
        ADS_DebugPanel.setStarterVehicle(hud, nil)
        print("ADS starter diagnostics: off")
        return
    end

    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    if not vehicle.isServer or vehicle:getIsADSExcluded() or ADS_VehicleProfile.getEngineFuelType(vehicle) ~= "diesel" then
        print("ADS: Select a diesel vehicle with ADS enabled.")
        return
    end
    ADS_DebugPanel.setStarterVehicle(hud, vehicle)
    print(string.format("ADS starter diagnostics: %s", vehicle:getFullName()))
end

-- ----------------------------------------------------------
--                  PHYSICAL START CONDITIONS
-- ----------------------------------------------------------

do
local faults = {
    injector = "INJECTOR_SET_FAILURE", pump = "HIGH_PRESSURE_FUEL_PUMP_FAILURE",
    compression = "CYLINDER_PISTON_CRANKTRAIN_FAILURE", valves = "CYLINDER_HEAD_VALVE_TRAIN_FAILURE",
    starter = "STARTER_MOTOR_FAILURE", ecu = "ENGINE_CONTROL_UNIT_FAILURE",
    wiring = "ENGINE_WIRING_HARNESS_FAILURE", air = "FUEL_LINE_AIR_LEAK",
    filter = "FUEL_FILTER_CLOGGING", glow = "GLOW_PLUG_FAILURE", grid = "INTAKE_AIR_HEATER_FAILURE"
}
local temperatures = {engine = 120, battery = 85, ambient = 60}

local function help()
    print("ADS: ads_startSim [cold [-20] | warm [85]] [engine=C] [ambient=C] [battery=C] [soc=%] [fault=% ...]")
    print("Unspecified settings come from the original machine. Zero fault severity removes that fault for this test.")
    print("Cold sets engine, air and battery together. Warm sets only the engine. Named values override presets.")
    print("Faults 0-100%: injector pump compression valves starter ecu wiring air (fuel leak) filter glow grid")
    print("ads_startSim cold -20 soc=100  |  ads_startSim cold -15 battery=-5 soc=45 injector=60 pump=30")
    print("ads_startSim warm starter=60  |  ads_startSim repeat | status | reset")
    print("Single player. Start normally. Retry with the key to keep heat. Repeat restores initial conditions.")
    print("Reset, saving or leaving the cab restores the original ADS state. Normal game time and fuel use still apply.")
end

local function parse(args)
    local scenario = {faults = {}, label = table.concat(args, " ")}
    local preset, i = args[1]:lower(), 1
    if preset == "cold" or preset == "warm" then
        local temp = tonumber(args[2])
        i = temp and 3 or 2
        if preset == "cold" then
            temp = temp or -20
            if not (temp >= -60 and temp <= 60) then return nil, "Cold temperature must be -60 to 60 C." end
            scenario.ambient, scenario.battery = temp, temp
        end
        scenario.engine = temp or 85
        if not (scenario.engine >= -60 and scenario.engine <= temperatures.engine) then
            return nil, "Engine temperature must be -60 to 120 C."
        end
    end
    local seen = {}
    for j = i, #args do
        local key, number, unit = args[j]:lower():match("^([a-z]+)=([+-]?%d+%.?%d*)(%%?)$")
        local value = tonumber(number)
        if not value or seen[key] or not (temperatures[key] or faults[key] or key == "soc") then
            return nil, "Unknown, duplicate or invalid setting " .. args[j] .. ". See ads_startSim help."
        end
        seen[key] = true
        if temperatures[key] then
            if unit ~= "" or value < -60 or value > temperatures[key] then
                return nil, key .. " must be -60 to " .. temperatures[key] .. " C."
            end
            scenario[key] = value
        elseif value < 0 or value > 100 then
            return nil, key .. " must be 0 to 100%."
        elseif key == "soc" then
            scenario.soc = value
        else
            scenario.faults[faults[key]] = value
        end
    end
    return scenario
end

local function report(vehicle, spec)
    if not spec.startSim then print("ADS: Start bench off."); return end
    print(string.format("ADS: %s | %s | engine %.1f C | ambient %.1f C | battery %.1f C, %.1f%%",
        vehicle:getFullName(), spec.startSim.scenario.label, spec.rawEngineTemperature or spec.engineTemperature,
        ADS_Thermal.getEnvironmentTemperature(vehicle, 20), ADS_Electrical.getBatteryTemperatureC(vehicle) or 20,
        spec.batterySoc * 100))
    local rt = ADS_VehiclePerformance.getEffectRuntime(vehicle, "ENGINE_HARD_START_MODIFIER")
    local drive = rt and (rt.drive or rt.caughtDrive) or spec.starterDebugLast
    if drive then
        local result = drive.result or "CRANKING"
        if result == "RELEASED" and drive.lastReason then result = result .. " / " .. drive.lastReason end
        print(string.format("ADS: %s | %.2f s | %.0f rpm | %d firings | starter release %s",
            result, drive.elapsedMs / 1000, drive.rpm, drive.fireCount,
            drive.releaseMs and string.format("%.2f s", drive.releaseMs / 1000) or "-"))
        if drive.motorSoundFile then
            print(string.format("ADS: Motor sound #%d | %s | template %s",
                drive.motorSoundIndex, drive.motorSoundFile, drive.motorSoundTemplate or "-"))
        elseif drive.motorSoundIndex == 0 then
            print("ADS: Motor sound | stock fallback")
        end
        local after = drive.afterStart
        if after then
            local outcome = after.stalled and "STALLED" or after.stable and "STABLE" or after.timedOut and "TIMEOUT"
                or spec.dieselAfterStart == after and "STABILIZING" or "STOPPED"
            print(string.format("ADS: %s | %.2f s after ON", outcome, (after.runningMs or 0) / 1000))
        end
    end
end

function AdvancedDamageSystem.ConsoleCommands:startSim(...)
    local args = parseArguments(...)
    local action = (args[1] or "help"):lower()
    if action == "help" then help(); return end
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if (action == "reset" or action == "repeat" or action == "status") and #args ~= 1 then help(); return end
    if action == "status" then report(vehicle, spec); return end
    if action == "reset" then
        ADS_TestLabTools.resetStartSim(vehicle)
        print("ADS: Start bench off.")
        return
    end
    local scenario, reason
    if action == "repeat" then
        if not spec.startSim then print("ADS: No active start scenario."); return end
        scenario = spec.startSim.scenario
    else
        scenario, reason = parse(args)
        if not scenario then print("ADS: " .. reason); return end
    end
    local ok, message = ADS_TestLabTools.beginStartSim(vehicle, scenario)
    if not ok then print("ADS: " .. message); return end
    report(vehicle, spec)
    print("ADS: Start normally. ads_startDebug on | ads_startSim status | repeat | reset")
end
end

-- ----------------------------------------------------------
--                   STARTER SCENARIOS
-- ----------------------------------------------------------

do
local startSounds = {
    clicks = "vehicle.starterSolenoidClick", stall = "vehicle.starterStall", depleted = "vehicle.starterDepleted"
}
local startSources = {
    air = "FUEL_LINE_AIR_LEAK", injector = "INJECTOR_SET_FAILURE",
    pump = "HIGH_PRESSURE_FUEL_PUMP_FAILURE", compression = "CYLINDER_PISTON_CRANKTRAIN_FAILURE",
    wiring = "ENGINE_WIRING_HARNESS_FAILURE", starter = "STARTER_MOTOR_FAILURE",
    battery = "LOW_STARTING_VOLTAGE"
}
local function startTestHelp()
    print("ADS: ads_startTest <profile[+profile...]> [seconds] [engineC] | status | reset")
    print("Sound only: ads_startTest soc <0-100> [seconds] plays immediately for 6 s by default. No starter wear or battery drain.")
    print("Example: ads_startTest soc 15 8 or ads_startTest battery 15% 8. Without %, battery 8 still arms an 8-second start.")
    print("Sound only: ads_startTest clicks (solenoid), stall (starter fault) or depleted (flat battery). No start or reset needed.")
    print("Profiles: air (fuel line), injector, pump, compression, wiring, starter, battery, all, warm, cold")
    print("Use warm alone to preview intermittent firings and gray smoke during cranking. Fault profiles use their own rhythm.")
    print("Catch smoke only: intake (restricted air), plus one of mechanical, ecu or dpf. Omit to use the vehicle.")
    print("Defaults: 6 s at 85 C. Cold preset: 22 s at -20 C. Each command replaces the previous test.")
    print("Example: ads_startTest air+injector+compression 8 85")
    print("For armed profiles hold the normal start key. Real starter wear and battery drain still apply. Exit the cab or use ads_startTest reset.")
end

function AdvancedDamageSystem.ConsoleCommands:startTest(...)
    local args = parseArguments(...)
    local action = string.lower(args[1] or "help")
    if action == "help" then startTestHelp(); return end
    -- Listen on the current client without sending a start request to the host.
    if action == "soc" or (action == "battery" and args[2] and args[2]:sub(-1) == "%") then
        local percent = tonumber((args[2] or ""):match("^(%d+%.?%d*)%%?$"))
        local seconds = tonumber(args[3] or "6")
        if not percent or percent > 100 or not seconds or not (seconds >= 1 and seconds <= 120) or #args > 3 then
            print("ADS: ads_startTest soc <0-100> [seconds 1-120]")
            return
        end
        if ADS_Utils.isHeadlessServer() then return end
        local vehicle = self:getTargetVehicle()
        if not vehicle then return end
        if vehicle:getIsADSExcluded() or ADS_VehicleProfile.getEngineFuelType(vehicle) ~= "diesel" then
            print("ADS: Select a diesel vehicle with ADS enabled.")
        elseif not ADS_VehiclePerformance.playStarterPreview(vehicle, percent, seconds) then
            print("ADS: Stop the engine, release the start key and check the battery and starter samples.")
        elseif percent / 100 < ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD then
            print("ADS: Flat battery sound only. No charge used.")
        else
            print(string.format("ADS: Starter sound only | %g%% | %g s | ads_startTest reset", percent, seconds))
        end
        return
    end
    local sound = startSounds[action]
    if sound then
        if #args ~= 1 then startTestHelp(); return end
        if ADS_Utils.isHeadlessServer() then return end
        local vehicle = self:getTargetVehicle()
        if not vehicle then return end
        ADS_VehiclePerformance.stopStarterPreview(vehicle)
        if not ADS_Audio.play(vehicle, sound) then
            print("ADS: Starter sample unavailable on this vehicle.")
        end
        return
    end
    local reset = action == "reset" or action == "off"
    if not g_currentMission:getIsServer() and not reset and action ~= "status" then
        print("ADS: ads_startTest is available in single player or to the host.")
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if reset then
        ADS_VehiclePerformance.setStarterTest(vehicle, nil)
        print("ADS: Starter test off. Normal starting restored.")
        return
    end
    if spec.startSim and action ~= "status" then
        print("ADS: Use ads_startSim reset before arming a timed preview.")
        return
    end
    if action == "status" and spec.starterPreview then
        local preview = spec.starterPreview
        print(string.format("ADS: Starter sound only | %g%% | %.1f s left | ads_startTest reset",
            preview.percent, (preview.totalMs - preview.elapsedMs) / 1000))
        if not spec.starterTest then return end
    end
    if action ~= "status" then
        if vehicle:getIsADSExcluded() or ADS_VehicleProfile.getEngineFuelType(vehicle) ~= "diesel" then
            print("ADS: Select a diesel vehicle with ADS enabled.")
            return
        end
        local runtime = ADS_VehiclePerformance.getEffectRuntime(vehicle, "ENGINE_HARD_START_MODIFIER")
        if spec.startButtonHeld or spec.isCranking or (runtime and runtime.status ~= "IDLE") then
            print("ADS: Finish the current start or release the key before switching scenarios.")
            return
        end
        local profiles, seconds, temp, exhaust = {}, nil, nil, nil
        local names, sources = {}, {}
        for _, arg in ipairs(args) do
            local number = tonumber(arg)
            if number then
                if not seconds then seconds = number
                elseif not temp then temp = number
                else startTestHelp(); return end
            else
                if seconds or arg:find("^[+,]") or arg:find("[+,]$") or arg:find("[+,][+,]") then
                    startTestHelp()
                    return
                end
                for name in string.lower(arg):gmatch("[^+,]+") do
                    if name == "mechanical" or name == "ecu" or name == "dpf" then
                        if exhaust and exhaust ~= name then
                            print("ADS: Choose one catch smoke preset (mechanical, ecu or dpf).")
                            return
                        end
                        exhaust = name
                    elseif not startSources[name] and name ~= "all" and name ~= "warm" and name ~= "cold" and name ~= "intake" then
                        print("ADS: Unknown starter profile " .. name)
                        startTestHelp()
                        return
                    end
                    if not profiles[name] then names[#names + 1] = name end
                    profiles[name] = true
                end
            end
        end
        seconds = seconds or (profiles.cold and 22 or 6)
        temp = temp or (profiles.cold and -20 or 85)
        if #names == 0 or (profiles.cold and profiles.warm) or not (seconds >= 1 and seconds <= 120)
            or not (temp >= -60 and temp <= 120) then
            print("ADS: Choose a profile, 1..120 seconds and -60..120 C. Use either warm or cold.")
            return
        end
        for name, id in pairs(startSources) do
            if profiles[name] or profiles.all then
                sources[#sources + 1] = {source = {kind = "debug", breakdownId = id}, value = 1}
            end
        end
        -- Replay the same candidate strokes so adding a symptom can be
        -- compared directly. Keep voltage local to the starter sound.
        ADS_VehiclePerformance.setStarterTest(vehicle, {
            id = "ENGINE_HARD_START_MODIFIER", value = seconds, contributions = sources,
            label = table.concat(names, "+"), temperatureC = temp, seed = 742931,
            warmPreview = profiles.warm and #sources == 0,
            pump = profiles.pump or profiles.all,
            exhaust = exhaust, intake = profiles.intake or profiles.all, injector = profiles.injector or profiles.all,
            voltageV = (profiles.battery or profiles.all) and 11.76 or nil
        })
    end
    local test = spec.starterTest
    if not test then print("ADS: Starter test off."); return end
    print(string.format("ADS: %s | starter test %s | %.2f s | %.1f C (start only) | ads_startTest reset",
        vehicle:getFullName(), test.label, test.value, test.temperatureC))
    if action ~= "status" then
        print("ADS: Stop the engine if running, then hold the start key. Real wear and battery drain still apply.")
    end
end
end

function AdvancedDamageSystem.ConsoleCommands:aiWorker(rawArgs)
    local print = self.reportLine or print
    if forwardRemoteCommand(self, "aiWorker", rawArgs) then return end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local args = parseArguments(rawArgs)
    local action = string.lower(args[1] or "status")
    if #args > 1 or (action ~= "status" and action ~= "service") then
        print("ADS: Usage: ads_aiWorker [status|service]")
        return
    end
    if action == "service" then
        local result = ADS_AIWorker.serviceVehicle(vehicle)
        print(string.format("ADS worker service: changed=%s | paid=%.2f | missingMoney=%s",
            tostring(result.changed), result.price, tostring(result.missingMoney)))
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local config = ADS_Config.AI_WORKER.SELF_SERVICE or {}
    local shift = spec.aiWorkerShift
    print(string.format("ADS worker: selfService=%s | refusal=%s | automation=%s | contract=%s | shift=%s | refused=%s | nextCheck=%.1f s",
        tostring(ADS_AIWorker.isSelfServiceEnabled()), tostring(ADS_AIWorker.isRefusalEnabled()),
        tostring(ADS_AIWorker.getActiveAutomation(vehicle)), tostring(vehicle.propertyState == 4),
        tostring(shift ~= nil and shift.automation or nil), tostring(shift ~= nil and shift.refused == true),
        shift ~= nil and math.max((ADS_Config.AI_WORKER.SHIFT_CHECK_INTERVAL_MS or 0) - shift.checkTimer, 0) / 1000 or 0))
    for key in pairs(ADS_Consumables.LUBRICATION_KEYS) do
        local state = ADS_Consumables.getConsumableState(vehicle, key)
        if state ~= nil and ADS_Consumables.isConsumableApplicable(vehicle, key) then
            local tier = ADS_Consumables.getRecommendedGreaseType(key, vehicle)
            local grams = ADS_Consumables.getLubricationPointGrams(vehicle, key) * (1 - (state.level or 1))
            print(string.format("  grease %s: level=%.1f%% (service below %.0f%%) | recommended=%s | fill=%.0f g = %.2f",
                key, (state.level or 1) * 100, (config.LUBRICATION_LEVEL or 0) * 100, tostring(tier),
                grams, grams * (ADS_Maintenance.getGreasePricePerGram(tier) or 0)))
        end
    end
    local airFilter = ADS_Consumables.getConsumableState(vehicle, "airFilter")
    print(string.format("  air filter: clogging=%.1f%% | permanent=%.1f%% | removable=%.1f%% (blow above %.0f%%)",
        (airFilter ~= nil and airFilter.clogging or 0) * 100, (airFilter ~= nil and airFilter.permanentClogging or 0) * 100,
        ADS_Consumables.getRemovableAirFilterClogging(vehicle) * 100, (config.AIR_FILTER_CLOGGING or 0) * 100))
    print(string.format("  radiator=%.1f%% | airIntake=%.1f%% (blow above %.0f%%) | reversibleFan=%s",
        (spec.radiatorClogging or 0) * 100, (spec.airIntakeClogging or 0) * 100,
        (config.RADIATOR_CLOGGING or 0) * 100, tostring(ADS_Consumables.hasReversibleFan(vehicle))))
    local reasons = ADS_AIWorker.getRefusalReasons(vehicle)
    if #reasons == 0 then
        print("  refusal reasons: none")
    end
    for _, reason in ipairs(reasons) do
        print(string.format("  refusal reason: %s | operation=%s | severity=%.2f",
            reason.key, tostring(reason.operation), reason.severity))
    end
end

function AdvancedDamageSystem.ConsoleCommands:setConfigVar(rawArgs, rawValue)
    if forwardRemoteCommand(self, "setConfigVar", rawArgs, rawValue) then
        return
    end
    local path = nil
    local valueToken = nil

    if rawValue ~= nil then
        path = tostring(rawArgs)
        valueToken = tostring(rawValue)
    else
        local args = parseArguments(rawArgs)
        path = args and args[1] or nil
        valueToken = args and args[2] or nil
    end

    if path == nil or valueToken == nil then
        print("ADS Error: Usage: ads_setConfigVar <path> <value>")
        print("Example: ads_setConfigVar COMPONENTS.VEHICLE_LIFESPAN 200")
        return
    end

    local value, valueParsed = parseConsoleValue(valueToken)
    if not valueParsed then
        print("ADS Error: Failed to parse value.")
        return
    end

    local parent, key, _, err = resolvePathParent(ADS_Config, path)
    if parent == nil then
        print(string.format("ADS Error: Invalid ADS_Config path '%s': %s", path, tostring(err)))
        return
    end

    local oldValue = parent[key]
    parent[key] = value

    print(string.format("ADS: ADS_Config.%s changed: %s -> %s", path, tostring(oldValue), tostring(value)))
end

function AdvancedDamageSystem.ConsoleCommands:setSpecVar(rawArgs, rawValue)
    if forwardRemoteCommand(self, "setSpecVar", rawArgs, rawValue) then
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local path = nil
    local valueToken = nil

    if rawValue ~= nil then
        path = tostring(rawArgs)
        valueToken = tostring(rawValue)
    else
        local args = parseArguments(rawArgs)
        path = args and args[1] or nil
        valueToken = args and args[2] or nil
    end

    if path == nil or valueToken == nil then
        print("ADS Error: Usage: ads_setSpecVar <path> <value>")
        print("Example: ads_setSpecVar components.cylinderPistonCranktrain.resource 0.85")
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local value, valueParsed = parseConsoleValue(valueToken)
    if not valueParsed then
        print("ADS Error: Failed to parse value.")
        return
    end

    local parent, key, _, err = resolvePathParent(spec, path)
    if parent == nil then
        print(string.format("ADS Error: Invalid ADS spec path '%s': %s", path, tostring(err)))
        return
    end

    local oldValue = parent[key]
    parent[key] = value

    local syncedCloggingState = syncConsoleCloggingState(vehicle, spec, parent, key)

    print(string.format("ADS: spec_AdvancedDamageSystem.%s changed on '%s': %s -> %s", path, vehicle:getFullName(), tostring(oldValue), tostring(value)))
    if syncedCloggingState then
        print(string.format(
            "ADS: clogging state synced on '%s' (dirt=%.2f, radiator=%.2f, airIntake=%.2f).",
            vehicle:getFullName(),
            tonumber(vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount() or 0) or 0,
            tonumber(spec.radiatorClogging) or 0,
            tonumber(spec.airIntakeClogging) or 0
        ))
    end
end

function AdvancedDamageSystem.ConsoleCommands:printSpecVar(rawArgs)
    if forwardRemoteCommand(self, "printSpecVar", rawArgs, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local args = parseArguments(rawArgs)
    local path = args and args[1] or nil
    if path == nil then
        print("ADS Error: Usage: ads_printSpecVar <path>")
        print("Example: ads_printSpecVar components.cylinderPistonCranktrain")
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local parent, key, _, err = resolvePathParent(spec, path)
    if parent == nil then
        print(string.format("ADS Error: Invalid ADS spec path '%s': %s", path, tostring(err)))
        return
    end

    local value = parent[key]
    if value == nil then
        print(string.format("ADS: spec_AdvancedDamageSystem.%s = nil", path))
        return
    end

    if type(value) == "table" then
        print(string.format("ADS: spec_AdvancedDamageSystem.%s on '%s':", path, vehicle:getFullName()))
        printSpecValueRecursive("spec_AdvancedDamageSystem." .. path, value, {}, 0)
    else
        print(string.format(
            "ADS: spec_AdvancedDamageSystem.%s on '%s' = %s",
            path,
            vehicle:getFullName(),
            tostring(value)
        ))
    end
end





local function resolveInstalledComponent(spec, rawComponentId)
    if type(spec) ~= "table" or type(spec.components) ~= "table"
            or rawComponentId == nil or rawComponentId == "" then
        return nil, nil
    end

    if spec.components[rawComponentId] ~= nil then
        return rawComponentId, spec.components[rawComponentId]
    end

    local normalizedId = string.lower(tostring(rawComponentId))
    for componentId, state in pairs(spec.components) do
        if string.lower(tostring(componentId)) == normalizedId then
            return componentId, state
        end
    end
    return nil, nil
end

local function printAvailableComponents(spec)
    local componentIds = {}
    for componentId, _ in pairs((spec ~= nil and spec.components) or {}) do
        componentIds[#componentIds + 1] = tostring(componentId)
    end
    table.sort(componentIds)
    print("ADS: Available components: " .. table.concat(componentIds, ", "))
end

local function applyComponentConsoleChanges(vehicle, recalculateEffects)
    ADS_Components.recalculateSystemResources(vehicle)
    ADS_Components.raiseDirty(vehicle)
    if recalculateEffects then
        if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
            ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
        end
        if vehicle.reconcileEffectLifecycle ~= nil then
            vehicle:reconcileEffectLifecycle()
        end
    end
end

function AdvancedDamageSystem.ConsoleCommands:setComponentResource(rawArgs, rawArgTwo)
    if forwardRemoteCommand(self, "setComponentResource", rawArgs, rawArgTwo) then
        return
    end

    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local componentId, state = resolveInstalledComponent(spec, args[1])
    local tyre = spec.tyres ~= nil and spec.tyres.byId[args[1]] or nil
    if tyre ~= nil then
        componentId, state = tyre.id, tyre.state
    end
    if state == nil then
        print(string.format("ADS Error: Unknown or missing component '%s'.", tostring(args[1])))
        printAvailableComponents(spec)
        return
    end

    local value = tonumber(args[2])
    if value == nil or value < 0 or value > 1 then
        print("ADS Error: Invalid resource. Please provide a number between 0.0 and 1.0.")
        return
    end

    state.resource = value
    if tyre ~= nil then
        ADS_Components.raiseDirty(vehicle)
        print(string.format("[ADS Tyres] %s resource=%.6f", componentId, value))
        return
    end
    applyComponentConsoleChanges(vehicle, true)
    print(string.format(
        "ADS: Set resource for component '%s' on '%s' to %.3f (efficiency %.3f).",
        componentId,
        vehicle:getFullName(),
        state.resource,
        ADS_Components.getComponentEfficiency(vehicle, componentId)
    ))
end

function AdvancedDamageSystem.ConsoleCommands:setCondition(rawArgs)
    if forwardRemoteCommand(self, "setCondition", rawArgs, nil) then
        return
    end

    local args = parseArguments(rawArgs)
    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local targetCondition = tonumber(args and args[1] or nil)
    if targetCondition == nil or targetCondition < 0 or targetCondition > 1 then
        print("ADS Error: Invalid value. Please provide a number between 0.0 and 1.0.")
        return
    end

    local changedComponents = 0
    for _, state in pairs(spec.components or {}) do
        state.resource = targetCondition
        changedComponents = changedComponents + 1
    end

    if changedComponents == 0 then
        print("ADS Error: No installed components were found on the current vehicle.")
        return
    end

    applyComponentConsoleChanges(vehicle, true)
    print(string.format("ADS: Set resource for %d installed components on '%s' to %.3f. Final overall condition: %.3f.",
        changedComponents, vehicle:getFullName(), targetCondition, spec.conditionLevel or 0))
end

function AdvancedDamageSystem.ConsoleCommands:setComponentStress(rawArgs, rawArgTwo)
    if forwardRemoteCommand(self, "setComponentStress", rawArgs, rawArgTwo) then
        return
    end

    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local componentId, state = resolveInstalledComponent(spec, args[1])
    if state == nil then
        print(string.format("ADS Error: Unknown or missing component '%s'.", tostring(args[1])))
        printAvailableComponents(spec)
        return
    end

    local value = tonumber(args[2])
    if value == nil or value < 0 then
        print("ADS Error: Invalid stress. Please provide a number >= 0.0.")
        return
    end

    state.stress = value
    applyComponentConsoleChanges(vehicle, false)
    print(string.format("ADS: Set stress for component '%s' on '%s' to %.4f.", componentId, vehicle:getFullName(), value))
end

function AdvancedDamageSystem.ConsoleCommands:setComponentDefect(rawArgs, rawArgTwo)
    if forwardRemoteCommand(self, "setComponentDefect", rawArgs, rawArgTwo) then
        return
    end

    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local componentId, state = resolveInstalledComponent(spec, args[1])
    if state == nil then
        print(string.format("ADS Error: Unknown or missing component '%s'.", tostring(args[1])))
        printAvailableComponents(spec)
        return
    end

    local isDefective = args[2] == nil or tostring(args[2]):lower() ~= "false"
    ADS_Components.setComponentDefect(vehicle, componentId, isDefective)
    applyComponentConsoleChanges(vehicle, false)
    print(string.format(
        "ADS: Set defect of component '%s' on '%s' to %s.",
        componentId,
        vehicle:getFullName(),
        tostring(isDefective)
    ))
end

function AdvancedDamageSystem.ConsoleCommands:randomizeComponents()
    if forwardRemoteCommand(self, "randomizeComponents", nil, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local changedComponents = 0
    for _, state in pairs(spec.components or {}) do
        state.resource = math.random()
        state.stress = math.random() * state.resource
        changedComponents = changedComponents + 1
    end

    if changedComponents == 0 then
        print("ADS Error: No installed components were found on the current vehicle.")
        return
    end

    applyComponentConsoleChanges(vehicle, true)
    print(string.format(
        "ADS: Randomized resource and stress for %d installed components on '%s'.",
        changedComponents,
        vehicle:getFullName()
    ))
end

local function applyConsumableConsoleChanges(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    ADS_Consumables.normalizeState(vehicle)
    local effectiveFilterClogging = ADS_Consumables.isConsumableInstalled(vehicle, "airFilter")
        and (tonumber(spec.consumables.airFilter.clogging) or 0)
        or 0
    spec.engineAirSupplyLevel = math.clamp(
        1.0 - math.max(
            tonumber(spec.airIntakeClogging) or 0,
            effectiveFilterClogging
        ),
        0.0,
        1.0
    )
    if ADS_Electrical ~= nil and ADS_Electrical.rescaleBatteryChargeFromSoc ~= nil then
        ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
        ADS_Electrical.raiseDirty(vehicle)
    end
    ADS_Consumables.raiseDirty(vehicle)
    if vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
end

function AdvancedDamageSystem.ConsoleCommands:randomizeConsumables()
    if forwardRemoteCommand(self, "randomizeConsumables", nil, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local changedValues = 0
    for consumableKey, state in pairs(spec.consumables or {}) do
        local applicabilityKey = consumableKey == "engineDeposits" and "motorOil" or consumableKey
        if type(state) == "table"
                and ADS_Consumables.isConsumableApplicable(vehicle, applicabilityKey) then
            for _, fieldName in ipairs({ "level", "quality", "clogging", "health" }) do
                if state[fieldName] ~= nil then
                    local value = math.random()
                    if fieldName == "health" then
                        value = math.max(value, 0.0001)
                    end
                    state[fieldName] = value
                    changedValues = changedValues + 1
                end
            end
        end
    end

    if changedValues == 0 then
        print("ADS Error: No consumable state values were found on the current vehicle.")
        return
    end

    applyConsumableConsoleChanges(vehicle)

    print(string.format(
        "ADS: Randomized %d consumable state values on '%s'.",
        changedValues,
        vehicle:getFullName()
    ))
end


function AdvancedDamageSystem.ConsoleCommands:previewWelcome()
    if ADS_Tutorial == nil or not ADS_Tutorial:previewWelcome() then
        return "Load a game and close other menus before previewing the welcome dialog."
    end
    return "Welcome preview only. Changes will be discarded."
end

function AdvancedDamageSystem.ConsoleCommands:resetVehicle()
    if forwardRemoteCommand(self, "resetVehicle", nil, nil) then
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    
    local spec = vehicle.spec_AdvancedDamageSystem
    for _, componentState in pairs(spec.components or {}) do
        componentState.resource = 1.0
        componentState.stress = 0.0
    end
    ADS_Components.recalculateSystemResources(vehicle)
    ADS_Components.raiseDirty(vehicle)
    vehicle:removeBreakdown()
    ADS_VehiclePerformance.clearDebugEffects(vehicle)

    local currentHours = vehicle:getFormattedOperatingTime()
    local entry, wasCreated = ADS_Maintenance.resetLogCondition(vehicle, currentHours)
    if vehicle.isServer and entry ~= nil and not wasCreated then
        ADS_LogEntrySyncEvent.sendToClients(vehicle, entry)
    end

    print(string.format("ADS: Fully reset state for '%s'.", vehicle:getFullName()))
end

function AdvancedDamageSystem.ConsoleCommands:reinitializeVehicle(rawArgs, rawSeed)
    if forwardRemoteCommand(self, "reinitializeVehicle", rawArgs, rawSeed) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local args = parseArguments(rawArgs, rawSeed)
    local options = {pattern = args[1], seed = args[2]}
    local ok, _, reason, history = AdvancedDamageSystem.reinitializeVehicle(vehicle, options)
    if not ok then
        if reason == "BUSY" then
            print(string.format(
                "ADS Error: Cannot reinitialize '%s' while ADS service or inspection is active.",
                vehicle:getFullName()
            ))
        elseif reason == "EXCLUDED" then
            print(string.format("ADS Error: Vehicle '%s' is excluded from ADS.", vehicle:getFullName()))
        else
            print(string.format(
                "ADS Error: Failed to reinitialize '%s' (%s).",
                vehicle:getFullName(),
                tostring(reason or "UNKNOWN")
            ))
        end
        return
    end

    print(string.format(
        "ADS: Reinitialized '%s': history=%s, seed=%d, replacements=%d, failures=%d, overall condition=%.3f.",
        vehicle:getFullName(),
        history.pattern.id,
        history.seed,
        #history.replacements,
        #history.failures,
        vehicle.spec_AdvancedDamageSystem.conditionLevel or 0
    ))
end


function AdvancedDamageSystem.ConsoleCommands:harvestInfo()
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local capabilities = spec.adsVehicleCapabilities or {}
    local profile = capabilities.harvestProfile
    print(string.format("ADS Harvest: %s | type=%s | categories=%s", vehicle:getFullName(),
        tostring(capabilities.baseVehicleType or "unknown"), table.concat(capabilities.storeCategories or {}, ",")))
    if profile == nil then
        print("ADS Harvest: no self-propelled harvest profile.")
        return
    end
    print(string.format("Profile=%s (%s) | processing=%s | unloading=%s | integratedHeader=%s",
        profile.id, profile.source, profile.processing, profile.unloading, tostring(profile.hasIntegratedHeader)))
    print(string.format("FiniteHopper=%s | directDischarge=%s",
        tostring(profile.hasFiniteHopper == true), tostring(profile.isDirectDischarge == true)))
    if not vehicle.isServer then
        print("ADS Harvest: activity cache is server-only; check it on the host.")
        return
    end
    local state = spec.harvestState or {}
    print(string.format("Drive=%s | cropInput=%s | unloadingActive=%s | unloading=%s | excluded=%s",
        tostring(state.isDriveActive == true), tostring(state.isProcessing == true),
        tostring(state.isUnloadingActive == true),
        tostring(state.isUnloading == true), tostring(capabilities.isADSExcluded == true)))
end

local function printManualHydraulics(print, vehicle)
    local hasLinkage = ADS_Compat ~= nil and ADS_Compat.sampleManualLinkage ~= nil
    local hasTipping = ADS_Compat ~= nil and ADS_Compat.sampleManualTip ~= nil
    if not hasLinkage and not hasTipping then return end

    -- Read the last pump sample. A zero-dt update cannot register a VTC stroke.
    local state = ADS_Hydraulic.getState(vehicle)
    local registered = { JMZ = 0, VTC = 0 }
    for _, consumer in ipairs(state ~= nil and state.consumers or {}) do
        local source = consumer.manualSource
        if registered[source] ~= nil then registered[source] = registered[source] + 1 end
    end

    local linkage = ADS_Compat_ManualMachineHydraulicsControl
    local settings = linkage ~= nil and linkage.settings or nil
    print(string.format("manual hydraulics (last pump sample: %s)", state ~= nil and "available" or "unavailable"))
    print(string.format("  JMZ | available=%s | linkage enabled=%s | registered hitch strokes=%d",
        tostring(hasLinkage), hasLinkage and settings ~= nil and tostring(settings.linkageEnabled == true) or "-",
        registered.JMZ))
    print(string.format("  VTC | available=%s | registered tipping strokes=%d", tostring(hasTipping), registered.VTC))
    if not hasTipping then return end

    local function printTipControl(object)
        local control = object["spec_FS25_VariableTipControl.variableTipControl"]
        if control == nil or object.isDeleted == true then return false end
        print(string.format("    %s | manual tipping enabled=%s | active=%s", object:getFullName(),
            tostring(control.enabled == true), tostring(control.active == true)))
        return true
    end
    local found = printTipControl(vehicle)
    for _, object in ipairs(vehicle.spec_AdvancedDamageSystem.implementObjects or {}) do
        if object ~= vehicle and printTipControl(object) then found = true end
    end
    if not found then print("    no manual tipping controls on this vehicle or its attachments") end
end

-- Reads the same attachment snapshot and thermal debug data that drive the
-- hydraulic heat and wear, so a report shows which command source was active.
function AdvancedDamageSystem.ConsoleCommands:hydraulicInfo()
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local speed = vehicle.getLastSpeed ~= nil and (tonumber(vehicle:getLastSpeed()) or 0) or 0
    print(string.format("ADS Hydraulics: %s | speed=%.1f km/h", vehicle:getFullName(), speed))
    if not vehicle.isServer then
        print("ADS Hydraulics: the attachment snapshot is server-only; check it on the host.")
        return
    end
    print(string.format("operating=%s | operatingMass=%.3f t | lifted=%s | liftedMass=%.3f t | lowered=%s",
        tostring(spec.isImplementOperating == true), tonumber(spec.operatingMass) or 0,
        tostring(spec.isImplementLifted == true), tonumber(spec.liftedMass) or 0,
        tostring(spec.isImplementLowered == true)))
    for index, impl in ipairs(spec.implements or {}) do
        print(string.format(
            "  [%d] %s | head=%s lowered=%s wheels=%d mass=%.3f t hitch=%.0f%% (%s) | joint=%s fold=%s plow=%s cylinders=%s | source=%s stroke=%.1f s suppressed=%s",
            index, tostring(impl.name), tostring(impl.isHead == true), tostring(impl.isLowered == true),
            math.floor(tonumber(impl.supportWheelCount) or 0), tonumber(impl.mass) or 0,
            (tonumber(impl.hitchLoadShare) or 0) * 100, tostring(impl.hitchLoadSource or "-"),
            tostring(impl.moveSource or "-"), tostring(impl.isFoldMoving == true),
            tostring(impl.isPlowRotationMoving == true), tostring(impl.isCylinderedMoving == true),
            tostring(impl.workSource or "-"), (tonumber(impl.strokeDurationMs) or 0) / 1000,
            tostring(impl.isStrokeSuppressed == true)))
    end
    local separate = spec.hydraulicOilTemperature ~= nil
    local dbg = spec.debugData and (separate and spec.debugData.hydraulicOilTemp or spec.debugData.transmissionTemp)
    if dbg then
        print(string.format("%s oil %.1f C | heat %.3f (pump %.3f, spill %.3f, lowering %.3f) | cooling %.3f",
            separate and "hydraulic" or "transmission", spec.hydraulicOilTemperature or spec.transmissionTemperature or 0,
            dbg.totalHeat or 0, dbg.pumpHeat or 0, dbg.spillHeat or 0, dbg.loweringHeat or 0, dbg.totalCooling or 0))
    end
    local guard = ADS_Config.VEHICLE_STATE.HYDRAULIC_STROKE_GUARD or {}
    print(string.format("guard: max continuous stroke %.0f s above %.1f km/h",
        (tonumber(guard.MAX_CONTINUOUS_STROKE_MS) or 0) / 1000, tonumber(guard.MIN_SPEED_KMH) or 0))
    printManualHydraulics(print, vehicle)
end

-- Sum of the native tyre loads in tonnes, wheels in contact and all wheels.
local function getImplementTyreLoad(object)
    local load, touching, total = 0, 0, 0
    for _, wheel in ipairs((object.spec_wheels or {}).wheels or {}) do
        total = total + 1
        local physics = wheel.physics
        if physics ~= nil and physics.wheelShapeCreated ~= false and physics.hasGroundContact == true
            and physics.getTireLoad ~= nil then
            touching = touching + 1
            load = load + (tonumber(physics:getTireLoad()) or 0)
        end
    end
    return load, touching, total
end

local function printHitchLoad(print, index, object, row, parent, joint, consumer, relief)
    local share, source, massLever, couplingLever =
        ADS_VehicleState.getHitchLoadShare(object, joint, nil)
    local totalKg = (tonumber(object:getTotalMass(true)) or 0) * 1000
    local emptyKg = object.getDefaultMass ~= nil and (tonumber(object:getDefaultMass()) or 0) * 1000 or totalKg
    local tyreLoad, touching, wheels = getImplementTyreLoad(object)
    local isThreePoint = joint.jointType == ((AttacherJoints or {}).JOINTTYPE_IMPLEMENT or 1)
    print(string.format("  [%d] %s | on %s | %s | %s", index, tostring(row.name),
        parent ~= nil and parent.getFullName ~= nil and parent:getFullName() or "-",
        isThreePoint and "three-point" or "joint type " .. tostring(joint.jointType),
        joint.moveDown == true and "lowered" or "raised"))
    print(string.format("      mass: total %.0f kg | empty %.0f kg | load %.0f kg", totalKg, emptyKg,
        math.max(totalKg - emptyKg, 0)))
    print(string.format("      on the hitch: %.0f kg = %.0f%% (%s) | on own wheels: %.0f kg | wheels touching %d of %d",
        totalKg * share, share * 100, source, totalKg * (1 - share), touching, wheels))
    local _, isFoldable = ADS_VehicleState.getHasSupportedHitchLoad(object)
    if isFoldable then
        local function describe(isFolded)
            local value, valueSource = ADS_VehicleState.getSupportedHitchLoadShare(object, isFolded)
            return value ~= nil and string.format("%.0f%% (%s)", value * 100, valueSource) or "not measured yet"
        end
        print(string.format("      on its wheels: unfolded %s | folded %s", describe(false), describe(true)))
    end
    if massLever ~= nil then
        print(string.format("      lever: wheels to centre of mass %.2f m | wheels to coupling %.2f m | raw share %.0f%%",
            massLever, couplingLever, couplingLever ~= 0 and massLever / couplingLever * 100 or 0))
    end
    if touching > 0 and totalKg > 0 then
        local measuredKg = totalKg - tyreLoad * 1000
        print(string.format("      game physics: tyres carry %.0f kg, the rest %.0f kg = %.0f%% (compare standing still and raised; tools in the ground distort it)",
            tyreLoad * 1000, measuredKg, measuredKg / totalKg * 100))
    end
    if consumer ~= nil then
        local capacity = tonumber(consumer.capacityKg) or 0
        print(string.format("      lift: load %.0f / %.0f kg (%s) = %.0f%% | pressure to raise %.0f of %.0f bar | %s%s",
            consumer.loadKg or 0, capacity, tostring(consumer.capacitySource or "-"),
            capacity > 0 and (consumer.loadKg or 0) / capacity * 100 or 0,
            capacity > 0 and relief * (consumer.loadKg or 0) / capacity or 0, relief,
            consumer.isHolding and "held by the hitch" or "not held", consumer.isStalled and " | STALLED" or ""))
    end
end

-- Mass split of every attached implement between its hitch and its own wheels,
-- beside the tyre loads of the game physics to verify the calculated share.
function AdvancedDamageSystem.ConsoleCommands:hitchLoad()
    if forwardRemoteCommand(self, "hitchLoad", "", nil) then return end
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = ADS_Hydraulic.getState(vehicle)
    local consumers = {}
    for _, consumer in ipairs(state ~= nil and state.consumers or {}) do
        if consumer.functionId == ADS_Hydraulic.FUNCTIONS.LIFT and consumer.protectKey ~= nil then
            consumers[consumer.protectKey] = consumer
        end
    end
    print(string.format("ADS hitch load: %s | own mass %.0f kg", vehicle:getFullName(),
        (tonumber(vehicle:getTotalMass(true)) or 0) * 1000))
    if state ~= nil then
        local pump = state.pump
        print(string.format("  lift capacity: rear %.0f kg (%s) | front %.0f kg (%s) | relief %.0f bar",
            pump.rearLift, tostring(pump.sources.rearLift), pump.frontLift, tostring(pump.sources.frontLift), pump.relief))
    end
    local found = false
    for index, row in ipairs(spec.implements or {}) do
        local object, joint = (spec.implementObjects or {})[index], (spec.implementJointDescs or {})[index]
        if row.isHead ~= true and object ~= nil and object.isDeleted ~= true and joint ~= nil
            and object.getTotalMass ~= nil then
            found = true
            printHitchLoad(print, index, object, row, (spec.implementParents or {})[index], joint, consumers[joint],
                state ~= nil and (state.pump.nominalRelief or state.pump.relief) or 0)
        end
    end
    if not found then print("ADS hitch load: no implement attached.") end
end

-- Prints the hydraulic simulation with the source of every value. "set" stores
-- a transient manual value on the machine, or on an implement by its row index
-- from ads_hydraulicInfo; "reset" removes them. Server-only, like the snapshot.
local HYDRAULIC_SIM_USAGE = "ADS: Usage: ads_hydraulicSim [info | set <field> <value|clear> [implementIndex] | reset]"

local function parseHydraulicValue(kind, text)
    if text == nil then return nil, false end
    if string.lower(text) == "clear" then return nil, true end
    if kind == "number" then
        local value = tonumber(text)
        return value, value ~= nil
    elseif kind == "boolean" then
        local lowered = string.lower(text)
        if lowered == "true" or lowered == "false" then return lowered == "true", true end
        return nil, false
    end
    return text, true
end

local function getHydraulicCatalogStatus(object)
    ADS_VehicleProfile.getObjectCatalogValue(object, "hydraulics.pumpType")
    local spec = object.spec_AdvancedDamageSystem
    local profile = spec ~= nil and spec.vehicleProfile or object.adsCatalogProfile or {}
    return tostring(profile.catalogKey or ADS_VehicleProfile.getCatalogKey(object) or "no key"),
        profile.catalogMatched == true and "catalog" or "not in catalog"
end

-- Lists shop vehicles with their catalog keys so catalog data files can be prepared per category.
function AdvancedDamageSystem.ConsoleCommands:shopVehicleKeys(rawArgs, ...)
    local args = parseArguments(rawArgs, ...)
    local filter = args[1] ~= nil and string.lower(args[1]) or nil
    local rows, count = {"catalogKey\tcategory\tbrand\tname\tprice"}, 0
    for _, item in pairs(g_storeManager:getItems()) do
        local categories = item.categoryNames or {}
        local category = string.lower(tostring(categories[1] or ""))
        local key = item.xmlFilename ~= nil and ADS_VehicleProfile.getCatalogKey({
            configFileName = item.xmlFilename, baseDirectory = item.baseDir, customEnvironment = item.customEnvironment
        }) or nil
        if key ~= nil and (filter == nil or category:find(filter, 1, true) ~= nil or key:find(filter, 1, true) ~= nil) then
            local brand = g_brandManager ~= nil and g_brandManager:getBrandByIndex(item.brandIndex) or nil
            rows[#rows + 1] = string.format("%s\t%s\t%s\t%s\t%s", key, category, tostring(brand ~= nil and brand.name or ""),
                tostring(item.name), tostring(item.price))
            count = count + 1
        end
    end
    -- Written into the mod folder so a linked development session can read it; delete it afterwards.
    local path = (AdvancedDamageSystem.MOD_DIRECTORY or g_currentModDirectory or getUserProfileAppPath()) .. "ads_shopVehicleKeys.tsv"
    local file = io.open(path, "w")
    if file ~= nil then
        file:write(table.concat(rows, "\n"), "\n")
        file:close()
    end
    print(string.format("ADS shop vehicles: %d rows written to %s", count, path))
end

local function getHydraulicReportState(vehicle, action)
    -- A zero-time refresh would consume the motion sample and report no
    -- manual flow. Only force a new calculation when applying overrides.
    if action == "info" and ADS_Compat ~= nil
        and (ADS_Compat.sampleManualLinkage ~= nil or ADS_Compat.sampleManualTip ~= nil) then
        local state = ADS_Hydraulic.getState(vehicle)
        if state ~= nil then return state end
    end
    ADS_Hydraulic.update(vehicle, 0)
    return ADS_Hydraulic.getState(vehicle)
end

function AdvancedDamageSystem.ConsoleCommands:hydraulicSim(rawArgs, ...)
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    if not vehicle.isServer then
        print("ADS Hydraulic sim: the simulation is server-only; run the command on the host.")
        return
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local args = parseArguments(rawArgs, ...)
    local action = string.lower(args[1] or "info")
    local objects = spec.implementObjects or {}
    if action == "set" then
        local field = args[2]
        local kind = field ~= nil and ADS_VehicleProfile.HYDRAULIC_FIELDS[field] or nil
        local object = args[4] == nil and vehicle or objects[tonumber(args[4]) or -1]
        local value, parsed = parseHydraulicValue(kind, args[3])
        if kind == nil or object == nil or not parsed or not ADS_Hydraulic.setOverride(object, field, value) then
            local fields = {}
            for name in pairs(ADS_VehicleProfile.HYDRAULIC_FIELDS) do fields[#fields + 1] = name end
            table.sort(fields)
            print(HYDRAULIC_SIM_USAGE)
            print("Fields: " .. table.concat(fields, ", ") .. " | pumpType: gear|loadSensing | autoThrottle: none|proportional|stepped")
            return
        end
        print(string.format("ADS Hydraulic sim: %s = %s on %s (transient)", field, tostring(value),
            object.getFullName ~= nil and object:getFullName() or tostring(object)))
    elseif action == "reset" then
        ADS_Hydraulic.clearOverrides(vehicle)
        for _, object in ipairs(objects) do ADS_Hydraulic.clearOverrides(object) end
        print("ADS Hydraulic sim: manual values removed.")
    elseif action ~= "info" then
        print(HYDRAULIC_SIM_USAGE)
        return
    end

    local state = getHydraulicReportState(vehicle, action)
    if state == nil then
        print("ADS Hydraulic sim: no hydraulic pump on this vehicle, or the simulation is disabled.")
        return
    end
    local pump, sources = state.pump, state.pump.sources
    local key, catalog = getHydraulicCatalogStatus(vehicle)
    print(string.format("ADS Hydraulic sim: %s | %s (%s)", vehicle:getFullName(), key, catalog))
    print(string.format("pump: %s (%s) | %.0f l/min (%s) | relief %.0f bar (%s) | rated %.0f rpm (%s) | separate steering %s (%s) | power steering %s (%s)",
        pump.type, sources.type, pump.maxFlow, sources.maxFlow, pump.relief, sources.relief,
        pump.ratedRpm, sources.ratedRpm, tostring(pump.separateSteeringPump), sources.separateSteeringPump,
        tostring(pump.powerSteering), sources.powerSteering))
    print(string.format("lift: rear %.0f kg (%s) | front %.0f kg (%s) | boom %.0f kg (%s), %.0f l/min (%s)",
        pump.rearLift, sources.rearLift, pump.frontLift, sources.frontLift,
        pump.boomLift, sources.boomLift, pump.boomFlow, sources.boomFlow))
    print(string.format("operating: engine %s | rpm %.0f%% | oil %.1f C, viscosity x%.2f, pump fill %.0f%%%s | efficiency %.1f%% | pump wear %.1f%%",
        tostring(state.isRunning), state.rpmRatio * 100, state.oilTemperature, state.viscosityRatio,
        (state.suctionFill or 1) * 100, state.isColdLimited and " (cold oil limits a function)" or "",
        state.volumetricEfficiency * 100, state.pumpWear * 100))
    print(string.format("oil: level %.0f%% | quality %.0f%% (leakage x%.2f) | filter clogging %.0f%% | fill: cold x%.2f, air x%.2f, filter x%.2f",
        (state.oilLevel or 1) * 100, (state.oilQuality or 1) * 100, state.leakageFactor or 1,
        (state.filterClogging or 0) * 100, state.coldFill or 1, state.airFill or 1, state.filterFill or 1))
    if ADS_Hydraulic.getStarvationSoundDebug ~= nil then print(ADS_Hydraulic.getStarvationSoundDebug(vehicle)) end
    print(string.format("circuit: %.1f bar | pump %.1f l/min | available %.1f | demand %.1f | delivered %.1f | relief %s %.1f s, %.1f l/min",
        state.pressure, state.pumpFlow, state.availableFlow, state.demandFlow, state.deliveredFlow,
        state.isReliefOpen and "OPEN" or "closed", state.reliefSeconds, state.reliefFlow))
    local at = ADS_Hydraulic.getAutoThrottleState ~= nil and ADS_Hydraulic.getAutoThrottleState(vehicle) or nil
    if at ~= nil then
        print(string.format("auto-throttle: %s (%s) | reason %s | target %.0f rpm | current %.0f rpm | hold %.1f s",
            tostring(at.mode or "none"), tostring(at.source or "estimate"), tostring(at.reason or "-"),
            tonumber(at.targetRpm) or 0, tonumber(at.currentRpm) or 0, tonumber(at.holdSeconds) or 0))
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local separate = spec.hydraulicOilTemperature ~= nil
    local dbg = spec.debugData and (separate and spec.debugData.hydraulicOilTemp or spec.debugData.transmissionTemp)
    print(string.format("pump sample (fraction of reference cooling): pump %.3f | spill %.3f | lowering %.3f",
        state.pumpHeat, state.spillHeat, state.loweringHeat))
    if dbg ~= nil then
        print(string.format("%s oil: %.1f C | heat %.3f (pump %.3f, spill %.3f, lowering %.3f) | cooling %.3f",
            separate and "hydraulic" or "transmission", separate and spec.rawHydraulicOilTemperature or spec.rawTransmissionTemperature or 0,
            dbg.totalHeat or 0, dbg.pumpHeat or 0, dbg.spillHeat or 0, dbg.loweringHeat or 0, dbg.totalCooling or 0))
    end
    local steering = state.steering or {}
    print(string.format("steering: %.0f l/min at fast steering | asked %.2f axis/s | %.0f / %.0f bar | speed %s%s",
        steering.fullFlow or 0, steering.rate or 0, steering.pressure or 0, steering.relief or 0,
        steering.isDriveSteering and "drive" or tostring(steering.mode or "free"),
        steering.maxRate ~= nil and string.format(" (max %.2f axis/s)", steering.maxRate) or ""))
    local steeredAxle = ADS_Hydraulic.getSteeredAxle ~= nil and ADS_Hydraulic.getSteeredAxle(vehicle) or {}
    print(string.format("steered axle: %s (%s) | own mass share %.0f%% | load %.0f / %.0f kg rated",
        tostring(steeredAxle.position or "front"), tostring(steeredAxle.source or "estimate"),
        (steeredAxle.share or 0) * 100, steering.axleKg or 0, steering.ratedKg or 0))
    local ratios = state.flowRatios or {}
    print(string.format("speed from flow: lift %.0f%% | folding %.0f%% | turnover %.0f%% | cylinders %.0f%% | tipping %.0f%% | auxiliary %.0f%% | motor %.0f%% (max working speed x%.2f)",
        (ratios.lift or 1) * 100, (ratios.fold or 1) * 100, (ratios.plowRotation or 1) * 100,
        (ratios.cylinders or 1) * 100, (ratios.tipping or 1) * 100, (ratios.auxiliary or 1) * 100,
        (ratios.motor or 1) * 100, ADS_Hydraulic.getMotorSpeedFactor(ratios.motor or 1)))
    for _, consumer in ipairs(state.consumers) do
        print(string.format("  consumer %s | %s %s | %.1f / %.1f l/min (%s) | required %.0f bar | load %.0f / %.0f kg (%s)%s",
            tostring(consumer.name), consumer.functionId, consumer.direction, consumer.delivered, consumer.demand,
            tostring(consumer.flowSource), consumer.required, consumer.loadKg, consumer.capacityKg,
            tostring(consumer.capacitySource or "-"), consumer.isStalled and " | STALLED" or ""))
    end
    for index, object in ipairs(objects) do
        if object ~= vehicle and object.isDeleted ~= true then
            local objectKey, objectCatalog = getHydraulicCatalogStatus(object)
            local values = {}
            for _, field in ipairs({"strokeFlowLpm", "motorFlowLpm", "motorPressureBar", "liftCapacityKg",
                "hitchLoadShare", "hitchLoadShareFolded"}) do
                local value, source = ADS_Hydraulic.getDataValue(object, field)
                if value ~= nil then values[#values + 1] = string.format("%s=%s (%s)", field, tostring(value), source) end
            end
            print(string.format("  [%d] %s | %s (%s) | %s", index, object:getFullName(), objectKey, objectCatalog,
                #values > 0 and table.concat(values, ", ")
                    or (ADS_Hydraulic.getReelMotorFlow ~= nil and ADS_Hydraulic.getReelMotorFlow(object) ~= nil
                        and string.format("no data: strokes estimated, reel motor estimated %.0f l/min",
                            ADS_Hydraulic.getReelMotorFlow(object))
                    or "no data: strokes estimated, motors draw nothing")))
        end
    end
end

local HYDRAULIC_AUTO_THROTTLE_USAGE = "ADS: Usage: ads_hydraulicAutoThrottle [info | on | off | proportional | stepped | reset]"

function AdvancedDamageSystem.ConsoleCommands:hydraulicAutoThrottle(rawArgs, ...)
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    if not vehicle.isServer then
        print("ADS Hydraulic auto-throttle: server-only; run the command on the host.")
        return
    end
    local args = parseArguments(rawArgs, ...)
    local action = string.lower(args[1] or "info")
    if action == "on" or action == "proportional" then
        ADS_Hydraulic.setOverride(vehicle, "autoThrottle", ADS_Hydraulic.AUTO_THROTTLE_MODES.PROPORTIONAL)
    elseif action == "stepped" then
        ADS_Hydraulic.setOverride(vehicle, "autoThrottle", ADS_Hydraulic.AUTO_THROTTLE_MODES.STEPPED)
    elseif action == "off" or action == "none" then
        ADS_Hydraulic.setOverride(vehicle, "autoThrottle", ADS_Hydraulic.AUTO_THROTTLE_MODES.NONE)
    elseif action == "reset" or action == "clear" then
        ADS_Hydraulic.setOverride(vehicle, "autoThrottle", nil)
    elseif action ~= "info" then
        print(HYDRAULIC_AUTO_THROTTLE_USAGE)
        return
    end

    local state = getHydraulicReportState(vehicle, action)
    local at = ADS_Hydraulic.getAutoThrottleState ~= nil and ADS_Hydraulic.getAutoThrottleState(vehicle) or nil
    if state == nil or at == nil then
        print("ADS Hydraulic auto-throttle: no hydraulic pump on this vehicle, or the simulation is disabled.")
        return
    end
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local engineRpm = motor ~= nil and motor.getLastModulatedMotorRpm ~= nil
        and (tonumber(motor:getLastModulatedMotorRpm()) or 0) or 0
    print(string.format("ADS Hydraulic auto-throttle: %s | mode=%s (%s) | reason=%s",
        vehicle:getFullName(), tostring(at.mode), tostring(at.source), tostring(at.reason)))
    print(string.format("  rpm: engine %.0f | currentBoost %.0f | target %.0f | requested %.0f | hold %.1f s",
        engineRpm, tonumber(at.currentRpm) or 0, tonumber(at.targetRpm) or 0,
        tonumber(at.requestedRpm) or 0, tonumber(at.holdSeconds) or 0))
    print(string.format("  demand: work %.1f l/min | total %.1f l/min | caps: cold %.0f rpm | max %.0f rpm",
        tonumber(at.workDemand) or 0, tonumber(at.totalDemand) or 0,
        tonumber(at.coldCapRpm) or 0, tonumber(at.maxAllowedRpm) or 0))
end

-- Keep this local even in multiplayer so we can compare the actual metadata
-- on each peer. No wheel state, graphics nodes or network events are modified.
function AdvancedDamageSystem.ConsoleCommands:tyreInfo(label)
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local spec = vehicle.spec_wheels
    if spec == nil or spec.wheels == nil then
        print("[ADS Tyres] No wheel data for this vehicle.")
        return
    end

    local tag = tostring(label or "snapshot"):gsub("[^%w_-]", "_"):sub(1, 40)
    local config = spec.configItem or {}
    print(string.format("[ADS Tyres] BEGIN %s vehicle=%s server=%s client=%s config=%s saveId=%s brand=%s",
        tag, vehicle:getFullName(), tostring(vehicle.isServer), tostring(vehicle.isClient),
        tostring(spec.wheelConfigurationId), tostring(config.saveId), tostring(config.wheelBrandName)))

    local visuals, tyres = 0, 0
    local fitted = vehicle.spec_AdvancedDamageSystem.tyres
    for i, wheel in ipairs(spec.wheels) do
        local parts = wheel.visualWheels or {}
        print(string.format("[ADS Tyres] wheel=%d slot=%s mount=%s left=%s visuals=%d",
            i, tostring(wheel.wheelIndex), ADS_Tyres.getMount(vehicle, wheel) or "?", tostring(wheel.isLeft), #parts))
        for j, visual in ipairs(parts) do
            visuals = visuals + 1
            local hasTyre = false
            for _, part in ipairs(visual.visualParts or {}) do
                if ADS_Tyres.isTyrePart(part) then
                    hasTyre = true
                    print(string.format("[ADS Tyres] wheel=%d visual=%d asset=%s node=%s",
                        i, j, tostring(part.filename), tostring(part.indexPath)))
                end
            end
            if hasTyre then tyres = tyres + 1 end
            local tyre = fitted ~= nil and fitted.byVisual[visual] or nil
            if tyre ~= nil then
                print(string.format("[ADS Tyres] wheel=%d visual=%d component=%s resource=%.6f spec=%s",
                    i, j, tyre.id, ADS_Components.getComponentResource(vehicle, tyre.id), tyre.specification))
            end
            print(string.format("[ADS Tyres] wheel=%d visual=%d tyre=%s connected=%s offset=%s width=%s radius=%s variant=%s xml=%s",
                i, j, tostring(hasTyre), tostring(visual.connectedVisualWheel ~= nil),
                tostring(visual.connectedVisualWheelOffset), tostring(visual.width), tostring(visual.radius),
                tostring(visual.externalConfigId), tostring(visual.externalXMLFilename)))
        end
    end
    print(string.format("[ADS Tyres] END %s wheels=%d visuals=%d tyres=%d components=%d", tag, #spec.wheels, visuals, tyres,
        ADS_Components.getSystemComponentCount(vehicle, "tyres")))
end

function AdvancedDamageSystem.ConsoleCommands:vehicleProfileInfo()
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    local profile = spec ~= nil and spec.vehicleProfile or nil
    if profile == nil then return end
    ADS_VehicleProfile.getHasAirCompressor(vehicle)
    print(string.format("ADS Profile: %s | key=%s | catalog=%s | variants=%s", vehicle:getFullName(),
        tostring(profile.catalogKey or "unresolved"), tostring(profile.catalogMatched == true),
        table.concat(profile.catalogVariants or {}, ",")))
    local configurations = {}
    for key, index in pairs(vehicle.configurations or {}) do
        configurations[#configurations + 1] = tostring(key) .. "=" .. tostring(index)
    end
    table.sort(configurations)
    print("Configurations: " .. table.concat(configurations, ", "))
    local fields = {}
    for path in pairs(profile.featureValues or {}) do fields[#fields + 1] = path end
    table.sort(fields)
    for _, path in ipairs(fields) do
        print(string.format("  %s = %s [%s]", path, tostring(profile.featureValues[path]),
            tostring(profile.featureSources[path] or "unknown")))
    end
    for _, warning in ipairs(profile.warnings or {}) do print("  Warning: " .. warning) end
end

-- Vehicle setup (ADS_VehicleSetup) of the current vehicle's model. info and
-- list run locally; set/reset go through the same request as the setup window
-- (admin, engine off), so a client asks the server.
local function formatSetupValue(value)
    if type(value) == "number" then return string.format("%.6g", value) end
    return tostring(value)
end

local function parseSetupValue(field, rawValue)
    if field == nil or rawValue == nil then return nil end
    if field.kind == "boolean" then
        local lower = string.lower(tostring(rawValue))
        if lower == "true" then return true elseif lower == "false" then return false end
        return nil
    elseif field.kind == "number" or (field.kind == "enum" and type(field.values[1]) == "number") then
        return tonumber(rawValue)
    end
    return tostring(rawValue)
end

function AdvancedDamageSystem.ConsoleCommands:vehicleSetup(action, path, rawValue)
    action = string.lower(tostring(action or "info"))
    if action == "export" then
        if not ADS_VehicleSetup.isLocalAdmin() then return "ADS VehicleSetup: only an administrator can export settings." end
        if path ~= nil and string.lower(tostring(path)) ~= "current" then return "Usage: ads_vehicleSetup export" end
        local vehicle = self:getTargetVehicle()
        if vehicle == nil then return end
        local key = ADS_VehicleProfile.getCatalogKey(vehicle)
        if key == nil then return "ADS VehicleSetup: could not identify the current model." end
        if not ADS_VehicleSetup.canExport(key) then return "ADS VehicleSetup: no applied settings for this model." end
        local filename = ADS_VehicleSetup.export(key)
        return filename ~= nil and ("ADS VehicleSetup: " .. filename) or "ADS VehicleSetup: could not write the export."
    end
    if action == "list" then
        local keys = ADS_VehicleSetup.getModelKeys()
        print(string.format("ADS VehicleSetup: %d model(s) with player values", #keys))
        for _, key in ipairs(keys) do
            local paths = {}
            for fieldPath, value in pairs(ADS_VehicleSetup.getOverrides(key) or {}) do
                paths[#paths + 1] = fieldPath .. "=" .. formatSetupValue(value)
            end
            table.sort(paths)
            print("  " .. key .. ": " .. table.concat(paths, ", "))
        end
        return
    end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end

    if action == "open" then
        ADS_VehicleSetupDialog.open(vehicle)
        return
    end
    if action == "info" then
        local states, key = ADS_VehicleSetup.getFieldStates(vehicle)
        if states == nil then
            print("ADS VehicleSetup: the construction of this vehicle is not resolved")
            return
        end
        print(string.format("ADS VehicleSetup: %s | key=%s", vehicle:getFullName(), tostring(key)))
        for _, state in ipairs(states) do
            if path == nil or state.tab == path or state.path:find(path, 1, true) ~= nil then
                print(string.format("  %s%-13s %s = %s [%s] | default %s [%s]",
                    state.playerValue ~= nil and "*" or " ", state.tab, state.path,
                    formatSetupValue(state.value), tostring(state.source),
                    formatSetupValue(state.defaultValue), tostring(state.defaultSource)))
            end
        end
        print("  * = player value; 'ads_vehicleSetup info <tab|text>' filters")
        return
    end

    local result
    if action == "reset" then
        result = ADS_VehicleSetup.requestModelValues(vehicle, {})
    elseif action == "set" then
        if path == nil or not ADS_VehicleSetup.isEditablePath(path) then
            print("ADS VehicleSetup: unknown field '" .. tostring(path) .. "'; see ads_vehicleSetup info")
            return
        end
        local value
        if rawValue ~= nil and string.lower(tostring(rawValue)) ~= "clear" then
            local field = ADS_VehicleSetup.FIELDS_BY_PATH[path] or {kind = "boolean"}
            value = parseSetupValue(field, rawValue)
            if value == nil or not ADS_VehicleSetup.isValidValue(path, value) then
                local hint = field.kind == "number" and string.format(" (%s..%s)", formatSetupValue(field.minimum),
                    formatSetupValue(field.maximum)) or field.values ~= nil and " (" .. table.concat(field.values, "|") .. ")"
                    or " (true|false)"
                print("ADS VehicleSetup: invalid value '" .. tostring(rawValue) .. "' for " .. path .. hint)
                return
            end
        end
        result = ADS_VehicleSetup.requestValue(vehicle, path, value)
    else
        print("Usage: ads_vehicleSetup [open | info [tab|text] | set <field> <value|clear> | reset | list | export]")
        return
    end
    if result == nil then
        print("ADS VehicleSetup: request sent to the server")
    elseif result == ADS_VehicleSetup.RESULTS.OK then
        print("ADS VehicleSetup: applied to the model; check with ads_vehicleSetup info")
    end
end

function AdvancedDamageSystem.ConsoleCommands:getDebugVehicleInfo(rawArgs)
    local print = self.reportLine or print
    local args = parseArguments(rawArgs)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    
    local spec = vehicle.spec_AdvancedDamageSystem
    local motor = vehicle:getMotor()

    local capabilities = spec.adsVehicleCapabilities or {}
    local storeCategories = capabilities.storeCategories or {}
    local categoryLabel = #storeCategories > 0 and table.concat(storeCategories, ",") or "-"
    print("--- Vehicle Debug Info ---")
    local brand = g_brandManager:getBrandByIndex(vehicle:getBrand())
    print(string.format("RawBrand: %s", brand and brand.name or "-"))
    print(string.format("Name: %s", vehicle:getFullName()))
    print(string.format(
        "Type/Category/ADS: %s/%s/%s",
        tostring(capabilities.baseVehicleType or "unknown"),
        categoryLabel,
        tostring(capabilities.resolvedVehicleType or "unknown")
    ))
    print(string.format(
        "Traits: tracks=%s, wheels=%s, electric=%s, cvt=%s, cvtAddon=%s",
        tostring(capabilities.hasCrawlerTracks == true),
        tostring(capabilities.hasWheels == true),
        tostring(capabilities.isElectricVehicle == true),
        tostring(capabilities.hasCVTTransmission == true),
        tostring(capabilities.hasCVTAddon == true)
    ))
    print(string.format(
        "Mechanics: blowOut=%s, lubrication=%s, hydraulics=%s, workProcess=%s, ptoAngle=%s, truckMass=%s, trackBreakdowns=%s, wheelBreakdowns=%s, brakeBreakdowns=%s, steeringBreakdowns=%s",
        tostring(capabilities.requiresBlowOut == true),
        tostring(capabilities.requiresLubrication == true),
        tostring(capabilities.hydraulicsEnabled == true),
        tostring(capabilities.workProcessEnabled == true),
        tostring(capabilities.ptoSharpAngleWearEnabled == true),
        tostring(capabilities.usesTruckMassModel == true),
        tostring(capabilities.trackBreakdowns == true),
        tostring(capabilities.wheelBearingBreakdowns == true),
        tostring(capabilities.brakeBreakdowns == true),
        tostring(capabilities.steeringLinkageBreakdowns == true)
    ))
    print(string.format(
        "Lubrication points: workUnits=%s, frontAxleSteering=%s, loaderEquipment=%s, rearHitch=%s, ptoDriveshaft=%s",
        tostring(capabilities.workUnitLubricationEnabled == true),
        tostring(capabilities.frontAxleSteeringLubricationEnabled == true),
        tostring(capabilities.loaderEquipmentLubricationEnabled == true),
        tostring(capabilities.hitchLubricationEnabled == true),
        tostring(capabilities.ptoLubricationEnabled == true)
    ))
    print(string.format(
        "Exclusion: default=%s, player=%s, effective=%s",
        tostring(capabilities.isExcludedByDefault == true),
        tostring(spec.isExcludedByPlayer == true),
        tostring(capabilities.isADSExcluded == true)
    ))
    print(string.format("Property state: %s", tostring(vehicle.propertyState)))
    if motor then
        print(string.format("Transmission: %s, %s, %s", tostring(motor.minForwardGearRatio),
            tostring(motor.gearType), tostring(motor.groupType)))
    end
    print(string.format("ADS transmission type: %s", tostring(ADS_VehicleProfile.getTransmissionType(vehicle))))
    print(string.format("XML/shop transmission name: %s", tostring(ADS_VehicleProfile.getTransmissionNameFromXML(vehicle))))

    local horsepower, horsepowerSource = ADS_VehicleProfile.resolveHorsepower(vehicle)
    print(string.format(
        "Turbo: %s (%s) | hp=%s (%s) | type=%s | motorCfg=%s",
        tostring(capabilities.hasTurbocharger == true),
        tostring(capabilities.hasTurbochargerSource or "-"),
        tostring(horsepower or "-"),
        tostring(horsepowerSource or "-"),
        tostring(capabilities.resolvedVehicleType or capabilities.baseVehicleType or "-"),
        tostring(vehicle.configurations ~= nil and vehicle.configurations.motor or "-")
    ))
    local profile = spec.vehicleProfile or {}
    local gradeSources = profile.consumableGradeSources or {}
    print(string.format(
        "Consumable grades: airFilter=%s (%s), battery=%s (%s), batteryCapacity=%s Ah",
        tostring(ADS_VehicleProfile.getConsumableGrade(vehicle, "airFilter") or "-"),
        tostring(gradeSources.airFilter or "-"),
        tostring(ADS_VehicleProfile.getConsumableGrade(vehicle, "battery") or "-"),
        tostring(gradeSources.battery or "-"),
        tostring(spec.batteryCapacityAh or "-")
    ))

    for _, entry in ipairs(spec.maintenanceLog or {}) do
        for _, breakdown in pairs(entry.conditionData ~= nil and entry.conditionData.selectedBreakdowns or {}) do
            print(breakdown)
        end
    end

    if vehicle.spec_attacherJoints and vehicle.spec_attacherJoints.attachedImplements then
        for _, v in pairs(vehicle.spec_attacherJoints.attachedImplements) do
            if v.object.speedLimit ~= nil then
                print(v.object:getFullName() .. " " .. v.object.speedLimit)
            end
	    end
    end

    if args and args[1] then
        print("--------------------------")

        if vehicle.type and vehicle.type.specializationNames then
            local specNamesCopy = {}
            for _, specName in ipairs(vehicle.type.specializationNames) do
                table.insert(specNamesCopy, specName)
            end
            
            table.sort(specNamesCopy)
            
            print("Attached Specializations (" .. #specNamesCopy .. " total):")
            for i, specName in ipairs(specNamesCopy) do
                print(string.format("  %d. %s", i, specName))
            end
        else
            print("No specializations found for this vehicle type.")
        end
        
        print("--------------------------")
    end
end

function AdvancedDamageSystem.ConsoleCommands:setDirtAmount(rawArgs)
    if forwardRemoteCommand(self, "setDirtAmount", rawArgs, nil) then
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then
        print("ADS Error: No target vehicle found. Please enter a vehicle.")
        return 
    end

    if vehicle.spec_washable == nil then
        print(string.format("ADS Error: Vehicle '%s' is not washable.", vehicle:getFullName()))
        return
    end

    local args = parseArguments(rawArgs)
    
    if not args or not args[1] then
        print("ADS Error: Missing argument. Usage: ads_setDirtAmount <amount>")
        print("Please provide a dirt amount between 0.0 (clean) and 1.0 (fully dirty).")
        return
    end

    local value = tonumber(args[1])
    if value == nil or value < 0 or value > 1 then
        print("ADS Error: Invalid value. Please provide a number between 0.0 and 1.0.")
        return
    end
    
    vehicle:setDirtAmount(value)
    
    print(string.format("ADS: Set Dirt amount for '%s' to %.2f.", vehicle:getFullName(), value))
end

function AdvancedDamageSystem.ConsoleCommands:setFuelLevel(rawArgs)
    if forwardRemoteCommand(self, "setFuelLevel", rawArgs, nil) then
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setFuelLevel <value>")
        print("Value: 0.0..1.0 or 0..100 (percent)")
        print("Example: ads_setFuelLevel 0.25")
        print("Example: ads_setFuelLevel 25")
        return
    end

    local inputValue = tonumber(args[1])
    if inputValue == nil then
        print("ADS Error: Invalid value. Expected number.")
        return
    end

    if inputValue > 1 then
        if inputValue <= 100 then
            inputValue = inputValue / 100
        else
            print("ADS Error: Value must be 0.0..1.0 or 0..100.")
            return
        end
    end

    if inputValue < 0 or inputValue > 1 then
        print("ADS Error: Value must be between 0.0 and 1.0 (or 0..100%).")
        return
    end

    local fillUnitIndex, fillType = getPrimaryFuelConsumerInfo(vehicle)
    if fillUnitIndex == nil or fillType == nil then
        print(string.format("ADS Error: Fuel consumer not found for '%s'.", vehicle:getFullName()))
        return
    end

    local capacity = tonumber(vehicle:getFillUnitCapacity(fillUnitIndex)) or 0
    if capacity <= 0 then
        print(string.format("ADS Error: Invalid fuel capacity for '%s' (fillUnit %s).", vehicle:getFullName(), tostring(fillUnitIndex)))
        return
    end

    local currentLevel = tonumber(vehicle:getFillUnitFillLevel(fillUnitIndex)) or 0
    local targetLevel = math.clamp(capacity * inputValue, 0, capacity)
    local delta = targetLevel - currentLevel

    if math.abs(delta) > 0.0001 then
        vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), fillUnitIndex, delta, fillType, ToolType.UNDEFINED)
    end

    local resultLevel = tonumber(vehicle:getFillUnitFillLevel(fillUnitIndex)) or targetLevel
    local resultRatio = resultLevel / math.max(capacity, 0.0001)
    print(string.format(
        "ADS: Fuel level set on '%s' -> %.1f / %.1f L (%.1f%%), fillType=%s, fillUnit=%s",
        vehicle:getFullName(),
        resultLevel,
        capacity,
        resultRatio * 100,
        tostring(fillType),
        tostring(fillUnitIndex)
    ))
end

function AdvancedDamageSystem.ConsoleCommands:setHorsePower(rawArgs)
    if forwardRemoteCommand(self, "setHorsePower", rawArgs, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setHorsePower <hp>")
        return
    end

    local targetHp = tonumber(args[1])
    if targetHp == nil or targetHp <= 0 then
        print("ADS Error: Horsepower must be a positive number.")
        return
    end

    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor == nil or motor.torqueCurve == nil or motor.torqueCurve.keyframes == nil then
        print(string.format("ADS Error: Vehicle '%s' has no editable motor torque curve.", vehicle:getFullName()))
        return
    end

    local currentPeakKw = tonumber(motor.peakMotorPower) or 0
    if currentPeakKw <= 0 then
        print(string.format("ADS Error: Vehicle '%s' has invalid peak motor power.", vehicle:getFullName()))
        return
    end

    local targetPeakKw = targetHp / 1.36
    local scale = targetPeakKw / currentPeakKw
    local scaledKeys = 0

    for _, keyframe in ipairs(motor.torqueCurve.keyframes) do
        if type(keyframe) == "table" then
            if keyframe[1] ~= nil then
                keyframe[1] = keyframe[1] * scale
                scaledKeys = scaledKeys + 1
            elseif keyframe.value ~= nil then
                keyframe.value = keyframe.value * scale
                scaledKeys = scaledKeys + 1
            end
        end
    end

    if scaledKeys == 0 then
        print(string.format("ADS Error: Failed to scale torque curve for '%s'.", vehicle:getFullName()))
        return
    end

    motor.peakMotorTorque = motor.torqueCurve:getMaximum()
    motor.peakMotorPower = 0
    motor.peakMotorPowerRotSpeed = 0

    local numKeyFrames = #motor.torqueCurve.keyframes
    if numKeyFrames >= 2 then
        for i = 2, numKeyFrames do
            local v0 = motor.torqueCurve.keyframes[i - 1]
            local v1 = motor.torqueCurve.keyframes[i]
            local torque0 = motor.torqueCurve:getFromKeyframes(v0, v0, i - 1, i - 1, 0)
            local torque1 = motor.torqueCurve:getFromKeyframes(v1, v1, i, i, 0)
            local rpm
            local torque

            if math.abs(torque0 - torque1) > 0.0001 then
                rpm = (v1.time * torque0 - v0.time * torque1) / (2.0 * (torque0 - torque1))
                rpm = math.min(math.max(rpm, v0.time), v1.time)
                torque = motor.torqueCurve:getFromKeyframes(v0, v1, i - 1, i, (v1.time - rpm) / (v1.time - v0.time))
            else
                rpm = v0.time
                torque = torque0
            end

            local power = torque * rpm
            if power > motor.peakMotorPower then
                motor.peakMotorPower = power
                motor.peakMotorPowerRotSpeed = rpm
            end
        end

        motor.peakMotorPower = motor.peakMotorPower * math.pi / 30
        motor.peakMotorPowerRotSpeed = motor.peakMotorPowerRotSpeed * math.pi / 30
    elseif numKeyFrames == 1 then
        local v = motor.torqueCurve.keyframes[1]
        local rotSpeed = v.time * math.pi / 30
        local torque = motor.torqueCurve:getFromKeyframes(v, v, 1, 1, 0)
        motor.peakMotorPower = rotSpeed * torque
        motor.peakMotorPowerRotSpeed = rotSpeed
    end

    if vehicle.updateMotorProperties ~= nil then
        vehicle:updateMotorProperties()
    end

    local function refreshAttachedPeakPower(rootVehicle)
        if rootVehicle == nil or rootVehicle.getAttachedImplements == nil then
            return
        end

        local rootPeakMotorPower = rootVehicle.getMotor ~= nil and rootVehicle:getMotor().peakMotorPower or math.huge
        for _, implement in pairs(rootVehicle:getAttachedImplements()) do
            local object = implement ~= nil and implement.object or nil
            if object ~= nil then
                if object.spec_powerConsumer ~= nil then
                    object.spec_powerConsumer.sourceMotorPeakPower = rootPeakMotorPower
                end
                refreshAttachedPeakPower(object)
            end
        end
    end

    refreshAttachedPeakPower(vehicle)

    local specMotorized = vehicle.spec_motorized
    if specMotorized ~= nil and specMotorized.motorizedNode ~= nil and I3DUtil ~= nil and I3DUtil.wakeUpObject ~= nil then
        I3DUtil.wakeUpObject(specMotorized.motorizedNode)
    end

    print(string.format(
        "ADS: Set horsepower for '%s' to %.1f hp (was %.1f hp).",
        vehicle:getFullName(),
        (tonumber(motor.peakMotorPower) or 0) * 1.36,
        currentPeakKw * 1.36
    ))
end

function AdvancedDamageSystem.ConsoleCommands:setOperatingTime(rawArgs)
    if forwardRemoteCommand(self, "setOperatingTime", rawArgs, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setOperatingTime <hours>")
        print("Example: ads_setOperatingTime 22.1")
        return
    end

    local hours = tonumber(args[1])
    if hours == nil or hours < 0 then
        print("ADS Error: Operating time must be a number >= 0.")
        return
    end

    local operatingTimeMs = hours * 60 * 60 * 1000
    local previousOperatingTimeMs = vehicle.getOperatingTime ~= nil
        and (tonumber(vehicle:getOperatingTime()) or 0)
        or (tonumber(vehicle.operatingTime) or 0)
    ADS_VehicleState.setTrackedOperatingTime(vehicle, operatingTimeMs, false)

    ADS_VehicleState.raiseDirty(vehicle)

    print(string.format(
        "ADS: Operating time for '%s' changed: %.2f h -> %.2f h (%.0f ms).",
        vehicle:getFullName(),
        previousOperatingTimeMs / (60 * 60 * 1000),
        operatingTimeMs / (60 * 60 * 1000),
        operatingTimeMs
    ))
end

function AdvancedDamageSystem.ConsoleCommands:setPlowMaxForce(rawArgs)
    if forwardRemoteCommand(self, "setPlowMaxForce", rawArgs, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then
        return
    end

    local args = parseArguments(rawArgs)
    if not args or not args[1] then
        print("ADS Error: Usage: ads_setPlowMaxForce <kN>")
        return
    end

    local targetMaxForce = tonumber(args[1])
    if targetMaxForce == nil or targetMaxForce < 0 then
        print("ADS Error: Max force must be a number >= 0.")
        return
    end

    local implement = nil
    if vehicle.getSelectedImplement ~= nil then
        local selectedImplement = vehicle:getSelectedImplement()
        local selectedObject = selectedImplement ~= nil and selectedImplement.object or nil
        if selectedObject ~= nil and selectedObject.spec_powerConsumer ~= nil then
            implement = selectedObject
        end
    end

    if implement == nil and vehicle.getAttachedImplements ~= nil then
        for _, attachedImplement in pairs(vehicle:getAttachedImplements()) do
            local object = attachedImplement ~= nil and attachedImplement.object or nil
            if object ~= nil and object.spec_plow ~= nil and object.spec_powerConsumer ~= nil then
                implement = object
                break
            end
        end
    end

    if implement == nil and vehicle.getAttachedImplements ~= nil then
        for _, attachedImplement in pairs(vehicle:getAttachedImplements()) do
            local object = attachedImplement ~= nil and attachedImplement.object or nil
            if object ~= nil and object.spec_powerConsumer ~= nil then
                implement = object
                break
            end
        end
    end

    if implement == nil or implement.spec_powerConsumer == nil then
        print(string.format("ADS Error: No attached plow/implement with powerConsumer found for '%s'.", vehicle:getFullName()))
        return
    end

    local specPowerConsumer = implement.spec_powerConsumer
    local previousMaxForce = tonumber(specPowerConsumer.maxForce) or 0
    specPowerConsumer.maxForce = targetMaxForce
    if specPowerConsumer.maxForceOrig ~= nil then
        specPowerConsumer.maxForceOrig = targetMaxForce
    end

    print(string.format(
        "ADS: Set maxForce for '%s' to %.2f kN (was %.2f kN).",
        implement.getFullName ~= nil and implement:getFullName() or tostring(implement.configFileName or "implement"),
        specPowerConsumer.maxForce,
        previousMaxForce
    ))
end

local collectAttachedAdsImplements
local resolveTargetImplement

function AdvancedDamageSystem.ConsoleCommands:setExcluded(rawArgs, ...)
    local firstToken = parseArguments(rawArgs)[1]
    local forwardedArgs = rawArgs
    if firstToken ~= nil and string.lower(firstToken) == "impl" then
        forwardedArgs = table.concat(parseArguments(rawArgs, ...), " ")
    end
    if forwardRemoteCommand(self, "setExcluded", forwardedArgs, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local args = parseArguments(rawArgs, ...)
    if args[1] ~= nil and string.lower(tostring(args[1])) == "impl" then
        local target, err = resolveTargetImplement(vehicle, args[2])
        if target == nil then
            print("ADS Error: " .. tostring(err))
            return
        end

        local implSpec = target.spec_AdvancedDamageSystemImplement
        local supported = implSpec ~= nil and (
            ADS_ImplementState == nil
            or ADS_ImplementState.isSupportedImplementProfile(implSpec.implementCapabilities)
        )
        local displayName = (target.getFullName ~= nil and target:getFullName())
            or (target.getName ~= nil and target:getName())
            or tostring(target.uniqueId or "Implement")

        local rawImplValue = args[3] and string.lower(tostring(args[3])) or nil
        if rawImplValue == nil then
            local effectiveExcluded = target.getIsADSExcluded ~= nil and target:getIsADSExcluded()
                or (target.getIsADSImplementExcluded ~= nil and target:getIsADSImplementExcluded())
            print(string.format(
                "ADS: Implement '%s' exclusion state: player=%s, supported=%s, effective=%s. Usage: ads_setExcluded impl <index> <true|false>",
                displayName,
                tostring(implSpec ~= nil and implSpec.isExcludedByPlayer == true),
                tostring(supported),
                tostring(effectiveExcluded)
            ))
            return
        end

        if not supported then
            print(string.format("ADS: '%s' is not a supported ADS implement type and cannot be managed by this command.", displayName))
            return
        end

        local isExcluded
        if rawImplValue == "true" or rawImplValue == "1" or rawImplValue == "on" or rawImplValue == "yes" then
            isExcluded = true
        elseif rawImplValue == "false" or rawImplValue == "0" or rawImplValue == "off" or rawImplValue == "no" then
            isExcluded = false
        else
            print("ADS Error: Usage: ads_setExcluded impl <index> <true|false>")
            return
        end

        if target.setADSImplementPlayerExcluded == nil or not target:setADSImplementPlayerExcluded(isExcluded) then
            print(string.format("ADS: Implement '%s' is already %s by the user flag.", displayName, isExcluded and "excluded" or "included"))
            return
        end

        print(string.format("ADS: Implement '%s' is now %s.", displayName, isExcluded and "excluded from ADS" or "managed by ADS"))
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local rawValue = args and args[1] and string.lower(tostring(args[1])) or nil

    if rawValue == nil then
        print(string.format(
            "ADS: '%s' exclusion state: player=%s, default=%s, effective=%s. Usage: ads_setExcluded <true|false>",
            vehicle:getFullName(),
            tostring(spec.isExcludedByPlayer == true),
            tostring(AdvancedDamageSystem.getIsVehicleExcludedByDefault(vehicle)),
            tostring(vehicle:getIsADSExcluded())
        ))
        return
    end

    local isExcluded
    if rawValue == "true" or rawValue == "1" or rawValue == "on" or rawValue == "yes" then
        isExcluded = true
    elseif rawValue == "false" or rawValue == "0" or rawValue == "off" or rawValue == "no" then
        isExcluded = false
    else
        print("ADS Error: Usage: ads_setExcluded <true|false>")
        return
    end

    local changed, reason = vehicle:setADSPlayerExcluded(isExcluded)
    if reason == "default" then
        print(string.format("ADS: '%s' is excluded automatically and cannot be changed by this command.", vehicle:getFullName()))
        return
    end

    if not changed then
        print(string.format("ADS: '%s' is already %s by the user flag.", vehicle:getFullName(), isExcluded and "excluded" or "included"))
        return
    end

    print(string.format("ADS: '%s' is now %s.", vehicle:getFullName(), isExcluded and "excluded from ADS" or "managed by ADS"))
end

function AdvancedDamageSystem.ConsoleCommands:debug()
    if forwardRemoteCommand(self, "debug", nil, nil) then
        return
    end
    if ADS_Config.DEBUG then
        ADS_Config.DEBUG = false
    else
        ADS_Config.DEBUG = true
    end
end

-- ----------------------------------------------------------
--                    LOCAL HUD PREVIEW
-- ----------------------------------------------------------

local function getHudPreviewVehicle(commands)
    if ADS_Utils.isHeadlessServer() then return nil end
    local vehicle = commands:getTargetVehicle()
    if vehicle and not ADS_Hud.getIsSpeedMeterExtended(vehicle) then
        print("ADS: This vehicle is excluded from ADS.")
        return nil
    end
    return vehicle
end

function AdvancedDamageSystem.ConsoleCommands:toggleSpeedMeter()
    local vehicle = getHudPreviewVehicle(self)
    if not vehicle then return end
    if AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        print("ADS: Electric vehicles use the standard speedometer.")
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local preview = spec.hudPreview or {}
    local useStock = ADS_Config.getSpeedMeterIndex(spec) ~= 0
    preview.speedMeter = useStock and 0 or preview.era or 1
    spec.hudPreview = preview
    print(useStock and "ADS: Standard speedometer." or "ADS: Speedometer matched to the current era.")
end

function AdvancedDamageSystem.ConsoleCommands:nextDashboardEra(action)
    local vehicle = getHudPreviewVehicle(self)
    if not vehicle then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if action == "reset" then
        spec.hudPreview = nil
        print("ADS: Restored dashboard, speedometer and light settings.")
    elseif action == nil or action == "" then
        local panels = ADS_Config.HUD_DASHBOARDS
        local current = ADS_Config.getDashboardIndex(spec)
        if current == ADS_Config.DASHBOARD_INDEX.auto then
            current = ADS_Config.resolveHudStyle(vehicle, current)
        end
        local nextIndex = current < #panels and current + 1 or 2 -- Skip automatic selection.
        spec.hudPreview = {era = nextIndex, speedMeter = nextIndex}
        local panel = panels[nextIndex]
        print("ADS: " .. g_i18n:getText(panel.label) .. panel.suffix)
    else
        print("ADS: Usage: ads_nextDashboardEra [reset]")
        return
    end
    ADS_Main.hud:storeScaledValues()
end

-- ----------------------------------------------------------
--                  BREAKDOWN COMMANDS
-- ----------------------------------------------------------

function AdvancedDamageSystem.ConsoleCommands:breakdownsList()
    print("--- Available Breakdowns and States ---")

    local entries = {}
    for id, data in pairs(ADS_VehiclePerformance.ConditionRegistry) do
        if data.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
            local component = ADS_Components ~= nil
                and ADS_Components.getComponentDefinition ~= nil
                and ADS_Components.getComponentDefinition(data.componentId)
                or nil
            table.insert(entries, {
                registryId = data.registryId,
                name = id,
                ownerName = component ~= nil and component.name or data.componentId or "No component"
            })
        elseif data.kind == ADS_VehiclePerformance.CONDITION_KINDS.STATE then
            table.insert(entries, {
                registryId = data.registryId,
                name = id,
                ownerName = "state"
            })
        end
    end

    if #entries > 0 then
        table.sort(entries, function(left, right)
            return left.registryId < right.registryId
        end)
        for _, entry in ipairs(entries) do
            print(string.format(
                " - %d | %s | %s",
                entry.registryId,
                entry.name,
                entry.ownerName
            ))
        end
    else
        print("  No breakdowns found in the registry.")
    end
    print("----------------------------")
end

function AdvancedDamageSystem.ConsoleCommands:addBreakdown(rawArgs, rawArgTwo)
    if forwardRemoteCommand(self, "addBreakdown", rawArgs, rawArgTwo) then
        return
    end
    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    if not args or not args[1] then
        print("ADS: Specify a breakdown or state short ID or name. Use ads_breakdownsList to list IDs.")
        return
    end

    local breakdownId, registryEntry = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(args[1])
    local isComponent = registryEntry ~= nil
        and registryEntry.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
    local isState = registryEntry ~= nil
        and registryEntry.kind == ADS_VehiclePerformance.CONDITION_KINDS.STATE

    if not isComponent and not isState then
        print(string.format("ADS Error: Breakdown with ID or name '%s' not found.", tostring(args[1])))
        self:breakdownsList()
        return
    end

    -- These legacy fuel faults belong to the line, not a replaceable
    -- component. Allow explicit diesel tests without damaging the pump.
    local lineFault = (breakdownId == "FUEL_LINE_AIR_LEAK" or breakdownId == "FUEL_FILTER_CLOGGING")
        and ADS_VehicleProfile.getDieselInjectionType(vehicle) ~= nil
    if isComponent and not lineFault
        and (registryEntry.componentId == nil
            or ADS_Components == nil
            or ADS_Components.hasComponent == nil
            or not ADS_Components.hasComponent(vehicle, registryEntry.componentId)) then
        print(string.format("ADS Error: Breakdown with ID '%s' not applicable to %s", breakdownId, vehicle:getFullName()))
        return
    end

    if isState and registryEntry.state ~= nil
        and registryEntry.state.isApplicable ~= nil
        and not registryEntry.state.isApplicable(vehicle) then
        print(string.format("ADS Error: State with ID '%s' not applicable to %s", breakdownId, vehicle:getFullName()))
        return
    end

    -- A state has no telemetry to derive its progress from, so a state added
    -- without an explicit value starts fully applied.
    local breakdownProgress = tonumber(args[2])
    if breakdownProgress == nil then
        breakdownProgress = isState and 1.0 or 0.0
    end
    breakdownProgress = math.clamp(breakdownProgress, 0.0, 1.0)

    local wasAdded = vehicle:addBreakdown(breakdownId, { breakdownProgress = breakdownProgress })
    if not wasAdded then
        print(string.format(
            "ADS Error: Breakdown '%s' is already active or the vehicle reached its breakdown limit.",
            breakdownId
        ))
        return
    end
    if isComponent and registryEntry.componentId ~= nil then
        ADS_Components.setComponentBreakdownProgress(
            vehicle,
            registryEntry.componentId,
            breakdownProgress
        )
    end
    print(string.format(
        "ADS: Added breakdown '%s' at %.1f%% progress to '%s'.",
        breakdownId,
        breakdownProgress * 100,
        vehicle:getFullName()
    ))
end

function AdvancedDamageSystem.ConsoleCommands:hitchHoldDrift()
    if forwardRemoteCommand(self, "hitchHoldDrift", "", nil) then return end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local found = false
    for index in pairs((vehicle.spec_attacherJoints or {}).attacherJoints or {}) do
        local state = ADS_VehiclePerformance.getHitchHoldDriftState(vehicle, index)
        if state ~= nil then
            found = true
            print(string.format("ADS hitch hold: joint=%d, strength=%.3f, machine=%.3ft, payload=%.3ft, load including hitch=%.3ft, holding threshold=%.3ft, drift=%.2f%% of normal speed, implement support wheels touching=%d, effective load=%.0f%% (%s), ground clearance=%s, ground supported=%s, fold blocked=%s, vehicle wheel support lost=%s",
                index, state.strength, state.ownMassTons, state.payloadMassTons,
                state.loadMassTons, state.holdingMassTons, state.speedRatio * 100, state.supportWheelCount,
                state.supportedLoadRatio * 100, tostring(state.supportedLoadSource),
                state.groundClearance ~= nil and string.format("%.3fm", state.groundClearance) or "unknown",
                tostring(state.isGroundSupported), tostring(state.isFoldBlocked), tostring(state.isWheelSupportLost)))
        end
    end
    if not found then print("ADS: No implement on an applicable rear three-point hitch.") end
end

function AdvancedDamageSystem.ConsoleCommands:workEquipmentDrift()
    if forwardRemoteCommand(self, "workEquipmentDrift", "", nil) then return end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local state = ADS_VehiclePerformance.getWorkEquipmentHoldDriftState(vehicle)
    if state == nil then
        print("ADS: This machine has no applicable work equipment.")
        return
    end
    local liftTools = ADS_VehicleProfile.getWorkEquipmentLiftTools(vehicle)
    local limited = 0
    for _, tool in ipairs(liftTools) do
        local position = tool.curRot ~= nil and tool.curRot[tool.rotationAxis or 1] or nil
        if position ~= nil and ((tool.rotMin ~= nil and position <= tool.rotMin + 0.0001)
            or (tool.rotMax ~= nil and position >= tool.rotMax - 0.0001)) then limited = limited + 1 end
    end
    local probe = state.groundProbe
    local probeText = "none"
    if probe ~= nil then
        local name = getName ~= nil and getName(probe.node) or tostring(probe.node)
        probeText = string.format("%s (%s), bottom=%.3fm, surface=%.3fm",
            name, probe.reference, probe.y, probe.groundHeight)
    end
    print(string.format(
        "ADS boom hold: strength=%.3f, machine=%.3ft, payload=%.3ft, load including boom=%.3ft, holding threshold=%.3ft, drift=%.2f%% of normal speed, lift joints=%d, ground clearance=%s, ground supported=%s, limiting probe=%s, joints at limit=%d/%d, wheel support lost=%s, wheels without contact=%d/%d",
        state.strength, state.ownMassTons, state.payloadMassTons,
        state.loadMassTons, state.holdingMassTons, state.speedRatio * 100,
        #liftTools,
        state.groundClearance ~= nil and string.format("%.3fm", state.groundClearance) or "unknown",
        tostring(state.isGroundSupported), probeText, limited, #liftTools,
        tostring(state.isWheelSupportLost), state.missingSupportWheels, state.knownSupportWheels))
end

local function getVehicleDisplayName(vehicle)
    if vehicle == nil then
        return "unknown"
    end
    if vehicle.getFullName ~= nil then
        return tostring(vehicle:getFullName())
    end
    if vehicle.getName ~= nil then
        return tostring(vehicle:getName())
    end
    return tostring(vehicle.configFileName or vehicle.uniqueId or "implement")
end

function collectAttachedAdsImplements(rootVehicle)
    local result = {}
    local visited = {}

    local function visit(nodeVehicle)
        if nodeVehicle == nil or visited[nodeVehicle] then
            return
        end
        visited[nodeVehicle] = true
        if nodeVehicle ~= rootVehicle and nodeVehicle.spec_AdvancedDamageSystemImplement ~= nil then
            table.insert(result, nodeVehicle)
        end
        local attachedList = nil
        if nodeVehicle.getAttachedImplements ~= nil then
            attachedList = nodeVehicle:getAttachedImplements()
        elseif nodeVehicle.spec_attacherJoints ~= nil then
            attachedList = nodeVehicle.spec_attacherJoints.attachedImplements
        end
        for _, entry in pairs(attachedList or {}) do
            local obj = entry ~= nil and entry.object or nil
            if obj ~= nil then
                visit(obj)
            end
        end
    end

    visit(rootVehicle)
    return result
end

function resolveTargetImplement(vehicle, requestedIndex)
    local attached = collectAttachedAdsImplements(vehicle)
    if #attached == 0 then
        return nil, string.format("No attached ADS-supported implement found for '%s'.", getVehicleDisplayName(vehicle)), attached
    end

    local index = tonumber(requestedIndex)
    if index == nil or index < 1 or index ~= math.floor(index) then
        return nil, string.format("Invalid implement index '%s' (expected integer 1..%d).", tostring(requestedIndex), #attached), attached
    end

    local target = attached[index]
    if target == nil then
        return nil, string.format("Implement index %d is out of range (attached: 1..%d).", index, #attached), attached
    end
    return target, nil, attached
end

function AdvancedDamageSystem.ConsoleCommands:effectsList()
    print("--- Available Effects ---")

    local effects = {}
    for name, data in pairs(ADS_VehiclePerformance.EffectRegistry) do
        local schema = ADS_VehiclePerformance.getEffectParameterSchema(name)
        local paramText = schema ~= nil and table.concat(schema.positional, ", ") or "value"
        if data.domain == "implement" then
            paramText = paramText .. " [implement]"
        end
        table.insert(effects, {
            registryId = data.registryId,
            name = name,
            parameters = paramText
        })
    end

    if #effects > 0 then
        table.sort(effects, function(left, right)
            return left.registryId < right.registryId
        end)
        for _, effect in ipairs(effects) do
            print(string.format(
                " - %d | %s | %s",
                effect.registryId,
                effect.name,
                effect.parameters
            ))
        end
    else
        print("  No effects found in the registry.")
    end
    print("-------------------------")
end

local function printEffectUsage(effectName, schema, commandPrefix)
    local cmd = commandPrefix or "ads_addEffect"
    if effectName == nil or schema == nil then
        print(string.format("ADS: Usage: %s <shortId|name> <value> [parameters ...]", cmd))
        print(string.format("ADS: Named form: %s <shortId|name> value=<number> [parameter=<number> ...]", cmd))
        print("ADS: Use ads_effectsList to list effect IDs and parameters.")
        return
    end

    local positionalNames = {}
    local namedParameters = {}
    for _, parameterName in ipairs(schema.positional) do
        local isOptional = schema.optional[parameterName] == true
        local valueHint = effectName == "EXHAUST_SMOKE_EFFECT" and parameterName == "profile"
            and "<dark|blue|white>" or "<number>"
        table.insert(positionalNames, isOptional and ("[" .. parameterName .. "]") or ("<" .. parameterName .. ">"))
        local named = parameterName .. "=" .. valueHint
        table.insert(namedParameters, isOptional and ("[" .. named .. "]") or named)
    end
    print(string.format("ADS: Usage: %s %s %s", cmd, effectName, table.concat(positionalNames, " ")))
    print(string.format("ADS: Named form: %s %s %s", cmd, effectName, table.concat(namedParameters, " ")))
end

local function applyDebugEffectWithArgs(vehicle, args, commandPrefix, requireImplementDomain)
    if args[1] == nil then
        printEffectUsage(nil, nil, commandPrefix)
        return
    end

    local effectName, effectDefinition = ADS_VehiclePerformance.getEffectDefinition(args[1])
    if effectDefinition == nil then
        print(string.format("ADS Error: Effect '%s' not found.", tostring(args[1])))
        AdvancedDamageSystem.ConsoleCommands:effectsList()
        return
    end
    if requireImplementDomain and effectDefinition.domain ~= "implement" then
        print(string.format("ADS Error: Effect '%s' is for motorized vehicles, not implements.", effectName))
        return
    end

    local schema = ADS_VehiclePerformance.getEffectParameterSchema(effectName)
    local parameters = {}
    local positionalIndex = 1
    for index = 2, #args do
        local rawParameter = args[index]
        local rawName, rawValue = string.match(rawParameter, "^([^=]+)=(.+)$")
        local parameterName
        if rawName ~= nil then
            parameterName = schema.canonicalByLowerName[string.lower(rawName)]
            if parameterName == nil then
                print(string.format("ADS Error: Unknown parameter '%s' for effect '%s'.", rawName, effectName))
                printEffectUsage(effectName, schema, commandPrefix)
                return
            end
        else
            while schema.positional[positionalIndex] ~= nil
                and parameters[schema.positional[positionalIndex]] ~= nil do
                positionalIndex = positionalIndex + 1
            end
            parameterName = schema.positional[positionalIndex]
            rawValue = rawParameter
            positionalIndex = positionalIndex + 1
            if parameterName == nil then
                print(string.format("ADS Error: Too many positional parameters for effect '%s'.", effectName))
                printEffectUsage(effectName, schema, commandPrefix)
                return
            end
        end

        if parameters[parameterName] ~= nil then
            print(string.format("ADS Error: Parameter '%s' was specified more than once.", parameterName))
            return
        end
        local numericValue = tonumber(rawValue)
        if effectName == "EXHAUST_SMOKE_EFFECT" and parameterName == "profile" then
            local profile, id = ADS_ExhaustPuffs.getProfile(rawValue)
            if profile == nil then
                print("ADS Error: Unknown smoke profile. Use dark, blue or white.")
                return
            end
            numericValue = id
        end
        if numericValue == nil then
            print(string.format("ADS Error: Parameter '%s' must be numeric.", parameterName))
            return
        end
        parameters[parameterName] = numericValue
    end

    for _, parameterName in ipairs(schema.positional) do
        if parameters[parameterName] == nil and not schema.optional[parameterName] then
            print(string.format("ADS Error: Effect parameter '%s' is required.", parameterName))
            printEffectUsage(effectName, schema, commandPrefix)
            return
        end
    end

    local changed, reason = ADS_VehiclePerformance.setDebugEffect(vehicle, effectName, parameters)
    if not changed then
        print(string.format("ADS Error: Effect '%s' was not added (%s).", effectName, tostring(reason)))
        return
    end

    print(string.format(
        "ADS: Added effect %d | %s to '%s'.",
        effectDefinition.registryId,
        effectName,
        getVehicleDisplayName(vehicle)
    ))
end

function AdvancedDamageSystem.ConsoleCommands:addEffect(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "addEffect", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    if args[1] ~= nil then
        local effectName, effectDefinition = ADS_VehiclePerformance.getEffectDefinition(args[1])
        if effectDefinition ~= nil and effectDefinition.domain == "implement" then
            print(string.format(
                "ADS Error: Effect '%s' belongs to implements. Use: ads_implAddEffect <implIndex> %s <value> [parameters ...]",
                tostring(effectName),
                tostring(args[1])
            ))
            self:implEffects()
            return
        end
    end
    applyDebugEffectWithArgs(vehicle, args, "ads_addEffect", false)
end

function AdvancedDamageSystem.ConsoleCommands:removeEffect(rawArgs)
    local args = parseArguments(rawArgs)
    if forwardRemoteCommand(self, "removeEffect", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end
    local effectName, effectDefinition = ADS_VehiclePerformance.getEffectDefinition(args[1])
    if effectDefinition == nil then
        print(string.format("ADS Error: Effect '%s' not found.", tostring(args[1])))
        return
    end

    if effectDefinition.domain == "implement" then
        print(string.format(
            "ADS Error: Effect '%s' belongs to implements. Use: ads_implRemoveEffect <implIndex> %s",
            tostring(effectName),
            tostring(args[1])
        ))
        self:implEffects()
        return
    end

    if not ADS_VehiclePerformance.removeDebugEffect(vehicle, effectName) then
        print(string.format("ADS Error: Debug effect '%s' is not active.", effectName))
        return
    end

    print(string.format("ADS: Removed debug effect %d | %s from '%s'.", effectDefinition.registryId, effectName, getVehicleDisplayName(vehicle)))
end

function AdvancedDamageSystem.ConsoleCommands:implAddEffect(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "implAddEffect", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local implIndex = tonumber(args[1])
    if implIndex == nil or implIndex < 1 or implIndex ~= math.floor(implIndex) or args[2] == nil then
        print("ADS: Usage: ads_implAddEffect <implIndex> <shortId|name> <value> [parameters ...]")
        print("ADS: Use ads_effectsList to list implement effect IDs and parameters.")
        self:implEffects()
        return
    end

    local implTarget, errMsg = resolveTargetImplement(vehicle, implIndex)
    if implTarget == nil then
        print("ADS Error: " .. tostring(errMsg))
        self:implEffects()
        return
    end

    local effectArgs = {}
    for i = 2, #args do
        table.insert(effectArgs, args[i])
    end
    applyDebugEffectWithArgs(implTarget, effectArgs, "ads_implAddEffect " .. tostring(implIndex), true)
end

function AdvancedDamageSystem.ConsoleCommands:implRemoveEffect(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "implRemoveEffect", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local implIndex = tonumber(args[1])
    if implIndex == nil or implIndex < 1 or implIndex ~= math.floor(implIndex) or args[2] == nil then
        print("ADS: Usage: ads_implRemoveEffect <implIndex> <shortId|name|all>")
        self:implEffects()
        return
    end

    local implTarget, errMsg = resolveTargetImplement(vehicle, implIndex)
    if implTarget == nil then
        print("ADS Error: " .. tostring(errMsg))
        self:implEffects()
        return
    end

    if string.lower(tostring(args[2])) == "all" then
        if not ADS_VehiclePerformance.clearDebugEffects(implTarget) then
            print(string.format("ADS: No debug effects active on '%s'.", getVehicleDisplayName(implTarget)))
            return
        end
        print(string.format("ADS: Cleared all debug effects on '%s'.", getVehicleDisplayName(implTarget)))
        return
    end

    local effectName, effectDefinition = ADS_VehiclePerformance.getEffectDefinition(args[2])
    if effectDefinition == nil then
        print(string.format("ADS Error: Effect '%s' not found.", tostring(args[2])))
        return
    end
    if not ADS_VehiclePerformance.removeDebugEffect(implTarget, effectName) then
        print(string.format("ADS Error: Debug effect '%s' is not active on '%s'.", effectName, getVehicleDisplayName(implTarget)))
        return
    end
    print(string.format(
        "ADS: Removed debug effect %d | %s from '%s'.",
        effectDefinition.registryId,
        effectName,
        getVehicleDisplayName(implTarget)
    ))
end

local function parseAndResolveImplementTarget(self, vehicle, rawIndex, usageLine)
    local implIndex = tonumber(rawIndex)
    if implIndex == nil or implIndex < 1 or implIndex ~= math.floor(implIndex) then
        print(usageLine)
        self:implEffects()
        return nil, nil
    end

    local implTarget, errMsg = resolveTargetImplement(vehicle, implIndex)
    if implTarget == nil then
        print("ADS Error: " .. tostring(errMsg))
        self:implEffects()
        return nil, nil
    end
    return implTarget, implIndex
end

function AdvancedDamageSystem.ConsoleCommands:implSetComponentResource(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "implSetComponentResource", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local implTarget = parseAndResolveImplementTarget(
        self,
        vehicle,
        args[1],
        "ADS: Usage: ads_implSetComponentResource <implIndex> <componentId> <0.0-1.0>"
    )
    if implTarget == nil then return end

    if args[2] == nil or args[3] == nil then
        print("ADS: Usage: ads_implSetComponentResource <implIndex> <componentId> <0.0-1.0>")
        printAvailableComponents(implTarget.spec_AdvancedDamageSystemImplement)
        return
    end

    local implSpec = implTarget.spec_AdvancedDamageSystemImplement
    local componentId, state = resolveInstalledComponent(implSpec, args[2])
    if state == nil then
        print(string.format(
            "ADS Error: Unknown or missing component '%s' on '%s'.",
            tostring(args[2]),
            getVehicleDisplayName(implTarget)
        ))
        printAvailableComponents(implSpec)
        return
    end

    local value = tonumber(args[3])
    if value == nil or value < 0 or value > 1 then
        print("ADS Error: Invalid resource. Please provide a number between 0.0 and 1.0.")
        return
    end

    state.resource = value
    applyComponentConsoleChanges(implTarget, true)
    print(string.format(
        "ADS: Set resource for component '%s' on implement '%s' to %.3f.",
        componentId,
        getVehicleDisplayName(implTarget),
        state.resource
    ))
end

function AdvancedDamageSystem.ConsoleCommands:implAddBreakdown(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "implAddBreakdown", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local implTarget = parseAndResolveImplementTarget(
        self,
        vehicle,
        args[1],
        "ADS: Usage: ads_implAddBreakdown <implIndex> <shortId|name> [0.0-1.0]"
    )
    if implTarget == nil then return end

    if args[2] == nil then
        print("ADS: Usage: ads_implAddBreakdown <implIndex> <shortId|name> [0.0-1.0]")
        print("ADS: Use ads_breakdownsList to list breakdown IDs.")
        return
    end

    local breakdownId, registryEntry = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(args[2])
    if registryEntry == nil or registryEntry.kind ~= ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
        print(string.format("ADS Error: Component breakdown '%s' not found.", tostring(args[2])))
        self:breakdownsList()
        return
    end

    if registryEntry.componentId == nil
        or ADS_Components == nil
        or ADS_Components.hasComponent == nil
        or not ADS_Components.hasComponent(implTarget, registryEntry.componentId) then
        print(string.format(
            "ADS Error: Breakdown '%s' is not applicable to '%s'.",
            tostring(breakdownId),
            getVehicleDisplayName(implTarget)
        ))
        return
    end

    local breakdownProgress = math.clamp(tonumber(args[3]) or 0.0, 0.0, 1.0)
    local wasAdded = ADS_VehiclePerformance.addBreakdown(implTarget, breakdownId, {
        breakdownProgress = breakdownProgress
    })
    if not wasAdded then
        print(string.format(
            "ADS Error: Breakdown '%s' is already active or '%s' reached its breakdown limit.",
            tostring(breakdownId),
            getVehicleDisplayName(implTarget)
        ))
        return
    end
    ADS_Components.setComponentBreakdownProgress(implTarget, registryEntry.componentId, breakdownProgress)
    print(string.format(
        "ADS: Added breakdown '%s' at %.1f%% progress to '%s'.",
        breakdownId,
        breakdownProgress * 100,
        getVehicleDisplayName(implTarget)
    ))
end

function AdvancedDamageSystem.ConsoleCommands:implRemoveBreakdown(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "implRemoveBreakdown", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local implTarget = parseAndResolveImplementTarget(
        self,
        vehicle,
        args[1],
        "ADS: Usage: ads_implRemoveBreakdown <implIndex> [shortId|name]"
    )
    if implTarget == nil then return end

    local activeBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns(implTarget)
    local affectedComponentIds = {}
    local function collectAffectedComponent(id)
        local breakdown = activeBreakdowns[id]
        if type(breakdown) == "table" and breakdown.componentId ~= nil and breakdown.componentId ~= "" then
            affectedComponentIds[breakdown.componentId] = true
        end
    end

    if args[2] ~= nil then
        local breakdownId = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(args[2])
        if breakdownId == nil or breakdownId == "" then
            breakdownId = string.upper(tostring(args[2]))
        end
        if activeBreakdowns[breakdownId] == nil then
            print(string.format(
                "ADS Error: Breakdown '%s' is not active on '%s'.",
                tostring(breakdownId),
                getVehicleDisplayName(implTarget)
            ))
            return
        end
        collectAffectedComponent(breakdownId)
        ADS_VehiclePerformance.removeBreakdown(implTarget, breakdownId)
        print(string.format("ADS: Removed breakdown '%s' from '%s'.", breakdownId, getVehicleDisplayName(implTarget)))
    else
        for breakdownId in pairs(activeBreakdowns) do
            collectAffectedComponent(breakdownId)
        end
        ADS_VehiclePerformance.removeBreakdown(implTarget)
        print(string.format("ADS: Cleared all breakdowns on '%s'.", getVehicleDisplayName(implTarget)))
    end

    local resetCount = 0
    for componentId in pairs(affectedComponentIds) do
        local state = ADS_Components.getComponentState(implTarget, componentId)
        if state ~= nil then
            state.stress = 0.0
            resetCount = resetCount + 1
        end
    end
    if resetCount > 0 then
        applyComponentConsoleChanges(implTarget, false)
    end
end

function AdvancedDamageSystem.ConsoleCommands:implSetBreakdownProgress(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "implSetBreakdownProgress", table.concat(args, " "), nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local implTarget = parseAndResolveImplementTarget(
        self,
        vehicle,
        args[1],
        "ADS: Usage: ads_implSetBreakdownProgress <implIndex> [shortId|name] <0.0-1.0>"
    )
    if implTarget == nil then return end

    if args[2] == nil or args[4] ~= nil then
        print("ADS: Usage: ads_implSetBreakdownProgress <implIndex> [shortId|name] <0.0-1.0>")
        return
    end

    local rawBreakdownId = args[3] ~= nil and args[2] or nil
    local breakdownProgress = tonumber(args[3] ~= nil and args[3] or args[2])
    if breakdownProgress == nil or breakdownProgress < 0.0 or breakdownProgress > 1.0 then
        print("ADS Error: Invalid progress. Please provide a number between 0.0 and 1.0.")
        return
    end

    local activeBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns(implTarget)
    if next(activeBreakdowns) == nil then
        print(string.format("ADS Error: No active breakdowns found on '%s'.", getVehicleDisplayName(implTarget)))
        return
    end

    local breakdownIds = {}
    if rawBreakdownId ~= nil then
        local breakdownId, registryEntry = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(rawBreakdownId)
        if registryEntry == nil or registryEntry.kind ~= ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
            print(string.format("ADS Error: Breakdown with ID or name '%s' not found.", tostring(rawBreakdownId)))
            self:breakdownsList()
            return
        end
        if activeBreakdowns[breakdownId] == nil then
            print(string.format(
                "ADS Error: Breakdown '%s' is not active on '%s'.",
                breakdownId,
                getVehicleDisplayName(implTarget)
            ))
            return
        end
        breakdownIds[1] = breakdownId
    else
        for breakdownId in pairs(activeBreakdowns) do
            local _, registryEntry = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(breakdownId)
            if registryEntry ~= nil and registryEntry.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
                table.insert(breakdownIds, breakdownId)
            end
        end
        table.sort(breakdownIds)
    end

    if #breakdownIds == 0 then
        print(string.format("ADS Error: No active component breakdowns found on '%s'.", getVehicleDisplayName(implTarget)))
        return
    end

    local changedCount = 0
    for _, breakdownId in ipairs(breakdownIds) do
        if ADS_VehiclePerformance.setBreakdownProgress(implTarget, breakdownId, breakdownProgress, true) then
            changedCount = changedCount + 1
        end
    end
    print(string.format(
        "ADS: Set %d breakdown(s) on '%s' to %.1f%% progress (changed=%d).",
        #breakdownIds,
        getVehicleDisplayName(implTarget),
        breakdownProgress * 100,
        changedCount
    ))
end

function AdvancedDamageSystem.ConsoleCommands:stoneImpact(...)
    local args = parseArguments(...)
    local variant = tonumber(args[1])
    if variant ~= 1 and variant ~= 2 and variant ~= 3 then
        print("ADS: Usage: ads_stoneImpact <1|2|3> [implIndex]. Use ads_implEffects to list attached implements.")
        return
    end

    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end

    local implement, errorMessage = resolveTargetImplement(vehicle, args[2] or 1)
    if implement == nil then
        print("ADS Error: " .. errorMessage)
        return
    end

    if not ADS_Audio.playOperation(implement, ADS_Audio.STONE_IMPACT, variant, 1) then
        print("ADS: Stone impact did not play. Check that the implement is active in ADS and within listening range.")
    end
end

function AdvancedDamageSystem.ConsoleCommands:turnCreak(...)
    local args = parseArguments(...)
    local mode = args[1] or "info"
    local variant = tonumber(mode)
    if mode ~= "info" and (variant == nil or variant < 1 or variant > 4 or variant ~= math.floor(variant)) then
        print("ADS: Usage: ads_turnCreak <info|1|2|3|4> [implIndex]. Use ads_implEffects to list attached implements.")
        return
    end

    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end

    local implement, errorMessage = resolveTargetImplement(vehicle, args[2] or 1)
    if implement == nil then
        print("ADS Error: " .. errorMessage)
        return
    end

    if mode == "info" then
        local spec = implement.spec_AdvancedDamageSystemImplement
        local operatingState = spec.operatingState
        local factor = implement.isServer and string.format("%.3f", ADS_Factors.get(implement, "implementTurnInSoil")) or "server only"
        local drag = implement.isServer and string.format("%.3f", ADS_Factors.get(implement, "implementHardSurfaceDrag")) or "server only"
        local contact = implement.isServer and tostring(operatingState ~= nil and operatingState.hasWorkContact == true) or "server only"
        print(string.format("ADS: %s | TRN %s | PAV %s | work contact %s | sound %s level %d | sample %s",
            getVehicleDisplayName(implement), factor, drag, contact, spec.operationSoundCue or "none",
            spec.operationSoundLevel or 0, tostring(spec.operationSoundSample ~= nil)))
        return
    end

    if not ADS_Audio.playOperation(implement, ADS_Audio.TURN_IN_SOIL_CREAK, variant, 1) then
        print("ADS: Creak did not play. Check that the implement is active in ADS and within listening range.")
    end
end

function AdvancedDamageSystem.ConsoleCommands:implEffects()
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local attached = collectAttachedAdsImplements(vehicle)
    if #attached == 0 then
        print(string.format("ADS: No attached ADS-supported implements on '%s'.", getVehicleDisplayName(vehicle)))
        return
    end

    local frontLoader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
        and ADS_ImplementState.getAttachedFrontLoader(vehicle) or nil
    print(string.format("--- Attached ADS Implements on '%s' ---", getVehicleDisplayName(vehicle)))
    for index, implObj in ipairs(attached) do
        local implSpec = implObj.spec_AdvancedDamageSystemImplement or {}
        local caps = implSpec.implementCapabilities or {}
        local pc = implObj.spec_powerConsumer
        local maxForce = pc ~= nil and (tonumber(pc.maxForce) or 0) or 0
        print(string.format(
            "  [%d] %s (prof=%s, maxForce=%.1fkN, excluded=%s)",
            index,
            getVehicleDisplayName(implObj),
            implObj == frontLoader and "frontLoader" or (caps.seeding ~= nil and caps.seeding.method or tostring(caps.tillageProfile or "none")),
            maxForce,
            tostring(implSpec.isExcludedByPlayer == true)
        ))
        if implObj == frontLoader then
            local grease = ADS_Consumables.getConsumableState(implObj, "implementJointLubrication")
            if grease ~= nil then
                local points = implSpec.debugData ~= nil and implSpec.debugData.lubricationPoints or nil
                local point = points ~= nil and points.implementJoint or nil
                print(string.format("      [Grease] level=%.3f | %s", grease.level,
                    point ~= nil and point.mode or "-"))
            end
            for _, definition in ipairs(ADS_Components.getApplicableComponents(implObj)) do
                local state = ADS_Components.getComponentState(implObj, definition.id)
                if state ~= nil then
                    print(string.format("      [Component] %s = %.3f", definition.id, state.resource))
                end
            end
        end
        local hasAny = false
        for breakdownId, breakdown in pairs(implSpec.activeBreakdowns or {}) do
            if type(breakdown) == "table" then
                hasAny = true
                local def = ADS_VehiclePerformance.getConditionDefinition ~= nil
                    and ADS_VehiclePerformance.getConditionDefinition(breakdownId)
                    or nil
                local shortId = def ~= nil and tonumber(def.registryId) or 0
                print(string.format(
                    "      [Breakdown] %d | %s = %.1f%% (comp=%s)",
                    shortId,
                    tostring(breakdownId),
                    (tonumber(breakdown.breakdownProgress) or 0) * 100,
                    tostring(breakdown.componentId or "-")
                ))
            end
        end
        for effectName, def in pairs(ADS_VehiclePerformance.EffectRegistry or {}) do
            if def.domain == "implement" or (implObj == frontLoader
                and (ADS_VehiclePerformance.FRONT_LOADER_EFFECTS or {})[effectName]) then
                local resolved = ADS_VehiclePerformance.resolveEffect(implObj, effectName)
                local debugParams = type(implSpec.debugEffects) == "table" and implSpec.debugEffects[effectName] or nil
                if resolved ~= nil or debugParams ~= nil then
                    hasAny = true
                    local runtime = ADS_VehiclePerformance.getEffectRuntime(implObj, effectName)
                    local statusText = runtime ~= nil and tostring(runtime.status or "IDLE") or "-"
                    print(string.format(
                        "      %d | %s = %.3f (runtime=%s)",
                        def.registryId,
                        effectName,
                        tonumber(resolved ~= nil and resolved.value or (debugParams and debugParams.value)) or 0,
                        statusText
                    ))
                end
            end
        end
        if not hasAny then
            print("      (no active implement breakdowns or effects)")
        end
    end
end

function AdvancedDamageSystem.ConsoleCommands:removeBreakdown(rawArgs)
    if forwardRemoteCommand(self, "removeBreakdown", rawArgs, nil) then
        return
    end
    local args = parseArguments(rawArgs)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local activeBreakdowns = vehicle:getActiveBreakdowns()
    local affectedComponentIds = {}

    local function collectAffectedComponent(breakdownId)
        local breakdown = activeBreakdowns[breakdownId]
        if type(breakdown) == "table"
            and breakdown.componentId ~= nil
            and breakdown.componentId ~= "" then
            affectedComponentIds[breakdown.componentId] = true
        end
    end

    if args and args[1] then
        -- Accept short registry IDs (as printed by ads_breakdownsList) and names,
        -- exactly like ads_addBreakdown.
        local breakdownId = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(args[1])
        if breakdownId == nil or breakdownId == "" then
            breakdownId = string.upper(tostring(args[1]))
        end
        if activeBreakdowns[breakdownId] == nil then
            print(string.format("ADS Error: Breakdown '%s' is not active on %s.", tostring(breakdownId), vehicle:getFullName()))
            return
        end
        collectAffectedComponent(breakdownId)
        vehicle:removeBreakdown(breakdownId)
        print(string.format("ADS: Breakdown '%s' removed.", breakdownId))
    else
        for breakdownId in pairs(activeBreakdowns) do
            collectAffectedComponent(breakdownId)
        end
        vehicle:removeBreakdown()
    end

    local resetCount = 0
    for componentId in pairs(affectedComponentIds) do
        local state = ADS_Components.getComponentState(vehicle, componentId)
        if state ~= nil then
            state.stress = 0.0
            resetCount = resetCount + 1
        end
    end

    if resetCount > 0 then
        applyComponentConsoleChanges(vehicle, false)
    end
end

function AdvancedDamageSystem.ConsoleCommands:setBreakdownProgress(rawArgs, rawArgTwo)
    if forwardRemoteCommand(self, "setBreakdownProgress", rawArgs, rawArgTwo) then
        return
    end
    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    if args[1] == nil or args[3] ~= nil then
        print("ADS: Usage: ads_setBreakdownProgress [shortId|name] <0.0-1.0>")
        print("Example: ads_setBreakdownProgress 0.50")
        print("Example: ads_setBreakdownProgress 1 0.50")
        return
    end

    local rawBreakdownId = args[2] ~= nil and args[1] or nil
    local breakdownProgress = tonumber(args[2] ~= nil and args[2] or args[1])
    if breakdownProgress == nil or breakdownProgress < 0.0 or breakdownProgress > 1.0 then
        print("ADS Error: Invalid progress. Please provide a number between 0.0 and 1.0.")
        return
    end

    local activeBreakdowns = vehicle:getActiveBreakdowns()
    if next(activeBreakdowns) == nil then
        print(string.format("ADS Error: No active breakdowns found on '%s'.", vehicle:getFullName()))
        return
    end

    local breakdownIds = {}
    if rawBreakdownId ~= nil then
        local breakdownId, registryEntry = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(rawBreakdownId)
        if registryEntry == nil
            or registryEntry.kind ~= ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
            print(string.format("ADS Error: Breakdown with ID or name '%s' not found.", tostring(rawBreakdownId)))
            self:breakdownsList()
            return
        end
        if activeBreakdowns[breakdownId] == nil then
            print(string.format("ADS Error: Breakdown '%s' is not active on '%s'.", breakdownId, vehicle:getFullName()))
            return
        end
        breakdownIds[1] = breakdownId
    else
        for breakdownId in pairs(activeBreakdowns) do
            local _, registryEntry = ADS_VehiclePerformance.getConditionDefinitionByNameOrId(breakdownId)
            if registryEntry ~= nil
                and registryEntry.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT then
                table.insert(breakdownIds, breakdownId)
            end
        end
        table.sort(breakdownIds)
    end

    if #breakdownIds == 0 then
        print(string.format("ADS Error: No active component breakdowns found on '%s'.", vehicle:getFullName()))
        return
    end

    local changedCount = 0
    for _, breakdownId in ipairs(breakdownIds) do
        if vehicle:setBreakdownProgress(breakdownId, breakdownProgress, true) then
            changedCount = changedCount + 1
        end
    end

    if rawBreakdownId ~= nil then
        if changedCount == 0 then
            print(string.format("ADS: Breakdown '%s' is already at %.1f%% progress.", breakdownIds[1], breakdownProgress * 100))
            return
        end
        print(string.format("ADS: Set breakdown '%s' progress to %.1f%%.", breakdownIds[1], breakdownProgress * 100))
        return
    end

    if changedCount == 0 then
        print(string.format("ADS: All %d active breakdowns are already at %.1f%% progress.", #breakdownIds, breakdownProgress * 100))
        return
    end
    print(string.format(
        "ADS: Set progress to %.1f%% for %d of %d active breakdowns on '%s'.",
        breakdownProgress * 100,
        changedCount,
        #breakdownIds,
        vehicle:getFullName()
    ))
end

-- ----------------------------------------------------------
--                  MAINTENANCE COMMANDS
-- ----------------------------------------------------------

function AdvancedDamageSystem.ConsoleCommands:startMaintance(rawArgs, rawArgTwo)
    if forwardRemoteCommand(self, "startMaintance", rawArgs, rawArgTwo) then
        return
    end

    local args = parseArguments(rawArgs, rawArgTwo)
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.currentState ~= AdvancedDamageSystem.STATUS.READY then
        print(string.format(
            "ADS Error: Vehicle '%s' is already under service (%s).",
            vehicle:getFullName(),
            spec.currentState
        ))
        return
    end

    if args[1] == nil then
        print("ADS Error: Missing argument. Usage: ads_startService <type> [count]")
        print("Available types: inspection, maintenance, repair")
        return
    end

    local serviceType = string.lower(args[1])
    local isValidType = false
    for stateName, state in pairs(AdvancedDamageSystem.STATUS) do
        if string.lower(stateName) == serviceType then
            isValidType = true
            serviceType = state
            break
        end
    end

    if not isValidType
        or (serviceType ~= AdvancedDamageSystem.STATUS.INSPECTION
            and serviceType ~= AdvancedDamageSystem.STATUS.MAINTENANCE
            and serviceType ~= AdvancedDamageSystem.STATUS.REPAIR) then
        print("ADS Error: Invalid maintenance type '" .. serviceType .. "'")
        print("Available types: inspection, maintenance, repair")
        return
    end

    local breakdownCount = tonumber(args[2]) or 1
    local optionOne
    local optionTwo

    if serviceType == AdvancedDamageSystem.STATUS.INSPECTION then
        optionOne = AdvancedDamageSystem.INSPECTION_TYPES.STANDARD
        optionTwo = "NONE"
    elseif serviceType == AdvancedDamageSystem.STATUS.MAINTENANCE then
        optionOne = AdvancedDamageSystem.MAINTENANCE_TYPES.STANDARD
        optionTwo = AdvancedDamageSystem.PART_TYPES.OEM
    elseif serviceType == AdvancedDamageSystem.STATUS.REPAIR then
        optionOne = AdvancedDamageSystem.REPAIR_TYPES.MEDIUM
        optionTwo = AdvancedDamageSystem.PART_TYPES.OEM
        local visibleRepairableCount = 0
        local selectedCount = 0

        for _, breakdown in pairs(vehicle:getActiveBreakdowns()) do
            local isRepairable = breakdown ~= nil and breakdown.isVisible == true
            if isRepairable then
                visibleRepairableCount = visibleRepairableCount + 1
            end

            if selectedCount < breakdownCount and isRepairable then
                vehicle:setBreakdownSelectedForRepair(breakdownId, true)
                selectedCount = selectedCount + 1
            else
                vehicle:setBreakdownSelectedForRepair(breakdownId, false)
            end
        end

        if visibleRepairableCount == 0 then
            print(string.format(
                "ADS Error: Vehicle '%s' has no visible breakdowns for repair.",
                vehicle:getFullName()
            ))
            return
        end

        if selectedCount == 0 then
            print(string.format(
                "ADS Error: No breakdowns selected for repair on '%s'.",
                vehicle:getFullName()
            ))
            return
        end
    end

    vehicle:initService(
        serviceType,
        AdvancedDamageSystem.WORKSHOP.OWN,
        optionOne,
        optionTwo,
        false
    )

    if spec.currentState == serviceType and (spec.maintenanceTimer or 0) > 0 then
        local finishTime, days = vehicle:getServiceFinishTime()
        print(string.format(
            "ADS: Started '%s' for '%s'. Remaining time: %.1f sec. Finishes in %d day(s) at %.2f.",
            serviceType,
            vehicle:getFullName(),
            spec.maintenanceTimer / 1000,
            days or 0,
            finishTime or 0
        ))
    else
        print(string.format(
            "ADS Error: Failed to start '%s' for '%s'.",
            serviceType,
            vehicle:getFullName()
        ))
    end
end

function AdvancedDamageSystem.ConsoleCommands:finishMaintance()
    if forwardRemoteCommand(self, "finishMaintance", nil, nil) then
        return
    end

    local vehicle = self:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local currentState = vehicle.spec_AdvancedDamageSystem.currentState
    if currentState == AdvancedDamageSystem.STATUS.READY then
        print(string.format(
            "ADS: Vehicle '%s' is not under service.",
            vehicle:getFullName()
        ))
        return
    end

    if not ADS_Maintenance.forceFinishService(vehicle) then
        print(string.format(
            "ADS Error: Failed to force-finish service for '%s'.",
            vehicle:getFullName()
        ))
        return
    end

    print(string.format(
        "ADS: Service '%s' force-finished for '%s'.",
        currentState,
        vehicle:getFullName()
    ))
end

function AdvancedDamageSystem.ConsoleCommands:getServiceState()
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local progressPercent = 0
    if (spec.pendingProgressTotalTime or 0) > 0 then
        progressPercent = math.floor(math.clamp(
            (spec.pendingProgressElapsedTime or 0) / spec.pendingProgressTotalTime,
            0,
            1
        ) * 100)
    end

    local selectedForRepairCount = 0
    local activeBreakdownCount = 0
    for _, breakdown in pairs(spec.activeBreakdowns or {}) do
        activeBreakdownCount = activeBreakdownCount + 1
        if breakdown ~= nil and breakdown.isSelectedForRepair then
            selectedForRepairCount = selectedForRepairCount + 1
        end
    end

    print("--- ADS Service State ---")
    print(string.format("Vehicle: %s", vehicle:getFullName()))
    print(string.format(
        "State: current=%s planned=%s workshop=%s",
        tostring(spec.currentState),
        tostring(spec.plannedState),
        tostring(spec.workshopType)
    ))
    print(string.format(
        "Timer: maintenanceTimer=%.0fms elapsed=%.0fms total=%.0fms progress=%d%% stepIndex=%d",
        spec.maintenanceTimer or 0,
        spec.pendingProgressElapsedTime or 0,
        spec.pendingProgressTotalTime or 0,
        progressPercent,
        spec.pendingProgressStepIndex or 0
    ))
    print(string.format(
        "Options: optionOne=%s optionTwo=%s optionThree=%s price=%s",
        tostring(spec.serviceOptionOne),
        tostring(spec.serviceOptionTwo),
        tostring(spec.serviceOptionThree),
        tostring(spec.pendingServicePrice)
    ))
    print(string.format("Level: condition=%.4f", spec.conditionLevel or 0))
    print(string.format(
        "Queues: selected=%d inspection=%d repair=%d",
        #(spec.pendingSelectedBreakdowns or {}),
        #(spec.pendingInspectionQueue or {}),
        #(spec.pendingRepairQueue or {})
    ))
    print(string.format(
        "Breakdowns: active=%d selectedForRepair=%d",
        activeBreakdownCount,
        selectedForRepairCount
    ))

    if #(spec.pendingSelectedBreakdowns or {}) > 0 then
        print("pendingSelectedBreakdowns: " .. table.concat(spec.pendingSelectedBreakdowns, ", "))
    end
    if #(spec.pendingInspectionQueue or {}) > 0 then
        print("pendingInspectionQueue: " .. table.concat(spec.pendingInspectionQueue, ", "))
    end
    if #(spec.pendingRepairQueue or {}) > 0 then
        print("pendingRepairQueue: " .. table.concat(spec.pendingRepairQueue, ", "))
    end
end

function AdvancedDamageSystem.ConsoleCommands:showServiceLog(rawArgs)
    local print = self.reportLine or print
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then
        return
    end

    local maintenanceLog = vehicle.spec_AdvancedDamageSystem.maintenanceLog or {}
    local args = parseArguments(rawArgs)
    if #maintenanceLog == 0 then
        print("ADS: Service log is empty.")
        return
    end

    local function formatDate(date)
        if date == nil then
            return "n/a"
        end
        return string.format("%02d/%02d/%04d", date.day or 0, date.month or 0, date.year or 0)
    end

    local function formatList(value)
        if value == nil or #value == 0 then
            return "-"
        end
        return table.concat(value, ", ")
    end

    local function printLogEntry(index, entry, verbose)
        local condition = entry.conditionData or {}
        local selectedBreakdowns = condition.selectedBreakdowns or {}
        local activeBreakdownCount = 0
        for _, _ in pairs(condition.activeBreakdowns or {}) do
            activeBreakdownCount = activeBreakdownCount + 1
        end

        print(string.format(
            "[%d] id=%s type=%s date=%s price=%s visible=%s completed=%s",
            index,
            tostring(entry.id),
            tostring(entry.type),
            formatDate(entry.date),
            tostring(entry.price),
            tostring(entry.isVisible),
            tostring(entry.isCompleted ~= false)
        ))
        print(string.format(
            "    options: one=%s two=%s three=%s location=%s",
            tostring(entry.optionOne),
            tostring(entry.optionTwo),
            tostring(entry.optionThree),
            tostring(entry.location)
        ))

        if verbose then
            print(string.format(
                "    conditionData: year=%s opHours=%s age=%s condition=%s service=%s reliability=%s maintainability=%s",
                tostring(condition.year),
                tostring(condition.operatingHours),
                tostring(condition.age),
                tostring(condition.condition),
                tostring(condition.service),
                tostring(condition.reliability),
                tostring(condition.maintainability)
            ))
            print(string.format(
                "    conditionData: batterySoc=%s",
                tostring(condition.batterySoc)
            ))
            print(string.format(
                "    conditionData: activeBreakdowns=%d selectedBreakdowns=%d",
                activeBreakdownCount,
                #selectedBreakdowns
            ))
            print("    selectedBreakdowns: " .. formatList(selectedBreakdowns))
        end
    end

    if args[1] ~= nil then
        local index = tonumber(args[1])
        if index == nil or index < 1 or index > #maintenanceLog then
            print(string.format(
                "ADS Error: Invalid log index '%s'. Valid range: 1..%d",
                tostring(args[1]),
                #maintenanceLog
            ))
            return
        end

        print(string.format(
            "--- ADS Service Log Entry %d/%d ---",
            index,
            #maintenanceLog
        ))
        printLogEntry(index, maintenanceLog[index], true)
        return
    end

    print(string.format("--- ADS Service Log (%d entries) ---", #maintenanceLog))
    for index, entry in ipairs(maintenanceLog) do
        printLogEntry(index, entry, false)
    end
end

-- ----------------------------------------------------------
--                       REGISTRATION
-- ----------------------------------------------------------

function AdvancedDamageSystem.ConsoleCommands:workshopContext(rawArgs)
    local vehicle = self:getTargetVehicle()
    if vehicle == nil or ADS_Workshop == nil then
        return
    end

    local workshopType = nil
    if rawArgs ~= nil and rawArgs ~= "" then
        if not ADS_Workshop.isValidType(rawArgs) then
            print(string.format("ADS: Unknown workshop type '%s'.", tostring(rawArgs)))
            return
        end
        workshopType = rawArgs
    else
        local spec = vehicle.spec_AdvancedDamageSystem
        workshopType = (spec ~= nil and spec.workshopType)
            or AdvancedDamageSystem.WORKSHOP.DEALER
    end

    local ctx = ADS_Workshop.getContext(workshopType, vehicle)
    print(string.format(
        "--- Workshop context (%s) ---",
        tostring(ADS_Workshop.getTypeKey(ctx.type))
    ))
    for _, line in ipairs(ADS_Workshop.describeContext(ctx)) do
        print(line)
    end
end

-- Self-service workshop window of the current vehicle (ADS_PlayerWorkshop).
-- In play the window opens with the impact wrench and R (ADS_PlayerInput);
-- the command skips the wrench, tool box and distance checks for debugging.
function AdvancedDamageSystem.ConsoleCommands:selfRepair()
    local vehicle = self:getTargetVehicle()
    if vehicle == nil or ADS_WorkshopDialog == nil then
        return
    end
    if vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() then
        print("ADS: The vehicle is excluded from ADS.")
        return
    end
    ADS_WorkshopDialog.show(vehicle, AdvancedDamageSystem.WORKSHOP.PLAYER)
end

-- Registered workshop state modules and the records of the current farm and
-- vehicle scope, printed through the shared data codec.
function AdvancedDamageSystem.ConsoleCommands:warrantyInfo()
    local print = self.reportLine or print
    if ADS_Warranty == nil then
        print("ADS: ADS_Warranty is not loaded.")
        return
    end
    local vehicle = self:getTargetVehicle()
    if not vehicle then return end

    local record = ADS_Warranty.getRecord(vehicle)
    local status = ADS_Warranty.getVehicleStatus(vehicle)
    local operatingHours = (tonumber(vehicle:getOperatingTime()) or 0) / 3600000
    print(string.format(
        "--- ADS Warranty: %s (age %s months, %.2f h, now %.2f) ---",
        vehicle:getFullName(),
        tostring(vehicle.age),
        operatingHours,
        ADS_Workshop.getCalendarHours()
    ))
    print(string.format(
        "initialized=%s baselineOpHours=%s voided=%s",
        tostring(record.initialized),
        tostring(record.baselineOpHours),
        tostring(status.voided)
    ))
    local factory = record.factory
    if type(factory) == "table" then
        print(string.format(
            "factory: active=%s voided=%s expiresAt=%.2f opHoursLimit=%.2f",
            tostring(status.factoryActive),
            tostring(factory.voided),
            ADS_Warranty.getExpiryCalendarHours(factory) or 0,
            tonumber(factory.opHoursLimit) or 0
        ))
    else
        print("factory: none")
    end
    local records = record.components or {}
    local components = {}
    for componentId in pairs(records) do
        components[componentId] = true
    end
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        if ADS_Components.isComponentDefective(vehicle, definition.id) then
            components[definition.id] = true
        end
    end
    local ids = {}
    for componentId in pairs(components) do
        ids[#ids + 1] = componentId
    end
    table.sort(ids)
    for _, componentId in ipairs(ids) do
        local entry = records[componentId] or {}
        print(string.format(
            "part %s: %s workshop=%s covered=%s voided=%s expiresAt=%s opHoursLimit=%s defectRevealed=%s defective=%s",
            componentId,
            tostring(entry.partType),
            tostring(entry.workshop),
            tostring(entry.covered),
            tostring(entry.voided),
            tostring(ADS_Warranty.getExpiryCalendarHours(entry)),
            tostring(entry.opHoursLimit),
            tostring(ADS_Components.isPartDefectRevealed(vehicle, componentId)),
            tostring(ADS_Components.isComponentDefective(vehicle, componentId))
        ))
    end
end

local function printRepairContract(vehicle)
    local quote = ADS_RepairContracts.getQuote(vehicle)
    local status = ADS_RepairContracts.getStatus(vehicle)
    if quote == nil or status == nil then
        print("ADS: The current vehicle has no repair contract.")
        return
    end
    print(string.format("--- Repair contract %s (%s, ref %s) ---", tostring(quote.contractId),
        tostring(quote.kind), tostring(quote.ref)))
    print(string.format("state=%s operational=%s tampered=%s fieldService=%s operatingHours=%.1f (lifespan %s)",
        tostring(status.state), tostring(status.operational), tostring(status.tampered),
        tostring(quote.fieldService), tonumber(quote.operatingHours) or 0,
        tostring(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN)))
    print(string.format("estimate %s at %s (market %.2f, parts %.2f, labor %.2f h, tools %s)",
        tostring(quote.price), tostring(quote.workshopType), tonumber(quote.marketPrice) or 0,
        tonumber(quote.partsCost) or 0, tonumber(quote.laborHours) or 0,
        quote.tools ~= "" and tostring(quote.tools) or "hand"))
    print(string.format("service level %s, minimal tools %s", tostring(quote.serviceLevel),
        #quote.minTools > 0 and table.concat(quote.minTools, ",") or "hand"))
    local done = {}
    for _, item in ipairs(status.items) do
        done[item.id] = item.done
    end
    local record = ADS_RepairContracts.getContract(vehicle)
    local progress = {}
    for _, fault in ipairs(record.faults or {}) do
        progress[fault.id] = string.format(" progress=%.2f%s", fault.progress, fault.noStart and " noStart" or "")
    end
    for _, item in ipairs(quote.items or {}) do
        local options = {}
        for _, option in ipairs(item.toolOptions or {}) do
            options[#options + 1] = string.format("%s=%s", tostring(option.operation),
                #option.tools > 0 and table.concat(option.tools, "+") or "hand")
        end
        print(string.format("  %-10s %-40s %-18s %8.2f done=%s%s %s", tostring(item.kind), tostring(item.id),
            tostring(item.procedure), tonumber(item.price) or 0,
            done[item.id] == nil and "-" or tostring(done[item.id]), progress[item.id] or "",
            table.concat(options, " ")))
    end
    local farmCheck = ADS_RepairContracts.checkFarmTools(vehicle)
    if farmCheck ~= nil then
        local places = {}
        for _, place in ipairs(ADS_RepairContracts.getFarmTools(farmCheck.farmId).places) do
            places[#places + 1] = string.format("%s(%s)", place.id, #place.tools > 0 and table.concat(place.tools, "+") or "hand")
        end
        print(string.format("farm %s: canDo=%s missing=%s places=%s", tostring(farmCheck.farmId),
            tostring(farmCheck.canDo), #farmCheck.missing > 0 and table.concat(farmCheck.missing, ",") or "-",
            #places > 0 and table.concat(places, " ") or "none"))
    end
    local _, findings = ADS_RepairContracts.checkTampering(vehicle)
    for _, finding in ipairs(findings) do
        print(string.format("  tampered %s %s: accepted %s, now %s", tostring(finding.kind), tostring(finding.id),
            tostring(finding.accepted), tostring(finding.current)))
    end
end

--- Repair contracts of other mods on the current vehicle (ADS_RepairContracts).
-- The game passes every word of the command as its own argument.
function AdvancedDamageSystem.ConsoleCommands:contract(...)
    local args = parseArguments(...)
    if forwardRemoteCommand(self, "contract", table.concat(args, " "), nil) then
        return
    end
    local command = string.lower(args[1] or "status")
    local vehicle = self:getTargetVehicle()
    if vehicle == nil or ADS_RepairContracts == nil then
        return
    end
    if command == "prepare" then
        local request = {kind = args[2], severity = tonumber(args[3]), ref = "console"}
        for index = 4, #args do
            local value = args[index]
            if value == ADS_RepairContracts.FIELD_SERVICES.PLAYER or value == ADS_RepairContracts.FIELD_SERVICES.MOBILE then
                request.fieldService = value
            elseif tonumber(value) ~= nil then
                request.seed = tonumber(value)
            end
        end
        local ok, result = ADS_RepairContracts.prepareVehicle(vehicle, request)
        if not ok then
            print(string.format("ADS: Repair contract not prepared: %s", tostring(result)))
            return
        end
        printRepairContract(vehicle)
    elseif command == "release" then
        local ok, reason = ADS_RepairContracts.release(vehicle)
        print(ok and "ADS: Repair contract released." or string.format("ADS: Release failed: %s", tostring(reason)))
    elseif command == "clear" then
        -- Test reset: no contract, a new vehicle (ads_resetVehicle: components,
        -- breakdowns, log condition) with fresh consumables.
        local released = ADS_RepairContracts.release(vehicle)
        self:resetVehicle()
        ADS_Consumables.restoreAfterMaintenance(vehicle)
        print(released and "ADS: Repair contract released, vehicle restored as new."
            or "ADS: No repair contract; vehicle restored as new.")
    elseif command == "status" or command == "quote" or command == "tamper" then
        printRepairContract(vehicle)
    else
        print("ADS: Usage: ads_contract [status | prepare <breakdown|repair|maintenance> [severity 1-3] [player|mobile] [seed] | release | clear]")
    end
end

function AdvancedDamageSystem.ConsoleCommands:dealerQueueInfo()
    local print = self.reportLine or print
    if ADS_DealerQueue == nil then
        print("ADS: ADS_DealerQueue is not loaded.")
        return
    end
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    print(string.format(
        "ADS dealer queue: period=%s day=%s work=%.2f h inspection=%.2f h",
        tostring(environment ~= nil and environment.currentPeriod or "-"),
        tostring(environment ~= nil and environment.currentDay or "-"),
        ADS_DealerQueue.getQueueHours(ADS_DealerQueue.KIND_WORK),
        ADS_DealerQueue.getQueueHours(ADS_DealerQueue.KIND_INSPECTION)
    ))
end

-- Own workshop upgrades without the window: prints the farm record or puts
-- one item on the upgrade plan of the farm of the current vehicle. "finish"
-- ends the running plan items and "pay" runs the salary of one month, both on
-- the server only.
function AdvancedDamageSystem.ConsoleCommands:ownWorkshop(command, target)
    local O = ADS_OwnWorkshop
    if O == nil then
        print("ADS: ADS_OwnWorkshop is not loaded.")
        return
    end
    local vehicle = self:getTargetVehicle()
    local farmId = vehicle ~= nil and vehicle.getOwnerFarmId ~= nil
        and vehicle:getOwnerFarmId() or nil
    if vehicle == nil or farmId == nil then
        print("ADS: enter or target a vehicle of your farm first.")
        return
    end
    command = command ~= nil and string.lower(command) or "info"
    local isServer = g_currentMission ~= nil and g_currentMission:getIsServer()
    local function printResult(ok, reason)
        print(string.format("ADS own workshop: %s %s", ok and "ok" or "rejected",
            ok and "" or ADS_Workshop.formatReason(reason)))
    end
    if command == "info" then
        local record = O.getRecord(farmId)
        print(string.format("--- ADS own workshop of farm %s ---", tostring(farmId)))
        local siteType = O.getSiteWorkshopType(vehicle)
        print(string.format("site of the vehicle: %s, player location: %s",
            siteType ~= nil and tostring(ADS_Workshop.getTypeKey(siteType)) or "none",
            ADS_PlayerWorkshop ~= nil and tostring(ADS_PlayerWorkshop.getLocation(vehicle)) or "-"))
        for _, role in ipairs(O.getRoles()) do
            local level = O.getStaffLevel(record, role, farmId)
            print(string.format("staff %-14s level %d salary %d", role, level,
                O.isInternalStaffEnabled() and O.getSalary(role, level) or 0))
        end
        for _, equipmentId in ipairs(O.getEquipmentIds()) do
            print(string.format("equipment %-16s %s", equipmentId,
                O.hasEquipment(record, equipmentId) and "owned" or "-"))
        end
        local now = O.getPlanAbsoluteHours()
        for _, item in ipairs(record.plan or {}) do
            print(string.format("plan #%d %s %s level=%s cost=%d %s%s", item.id, item.kind,
                item.target, tostring(item.level), math.floor(tonumber(item.cost) or 0), item.status,
                item.untilHours ~= nil and string.format(" %.1f h left", item.untilHours - now) or ""))
        end
        print(string.format("monthly salary %d, paid month %s (now %s), bays %d/%d: %s",
            O.getMonthlySalary(record), tostring(record.paidMonth), tostring(O.getMonthIndex()),
            #(record.bays or {}), O.getBayCount(record, farmId), table.concat(record.bays or {}, ", ")))
    elseif command == "cancel" then
        O.requestCancelPlanItem(vehicle, tonumber(target), printResult)
    elseif command == "finish" or command == "pay" then
        if not isServer then
            print("ADS: this command runs on the server only.")
            return
        end
        ADS_WorkshopState.update(O.STATE_MODULE, farmId, function(data)
            if command == "finish" then
                for _, item in ipairs(data.plan or {}) do
                    if item.status == O.PLAN_STATUS.RUNNING then
                        item.untilHours = O.getPlanAbsoluteHours()
                    end
                end
            elseif O.getMonthIndex() ~= nil then
                data.paidMonth = O.getMonthIndex() - 1
            end
        end)
        O.processServer()
        print("ADS own workshop: done")
    else
        O.requestPlan(vehicle, {{kind = command, target = target}}, printResult)
    end
end

-- A mission-local provider exercises the public API without changing any
-- Contractor worker. It cannot replace a provider registered by another mod.
local staffTestProviderId = "adsConsoleStaff"
local staffTestAssignments = {}

function AdvancedDamageSystem.ConsoleCommands:staffProvider(rawArgs, ...)
    local O = ADS_OwnWorkshop
    if O == nil or g_currentMission == nil or g_currentMission.getFarmId == nil then
        print("ADS: staff API or current farm is unavailable.")
        return
    end
    local farmId = g_currentMission:getFarmId()
    if type(farmId) ~= "number" or farmId <= 0 or g_farmManager == nil
        or g_farmManager:getFarmById(farmId) == nil then
        print("ADS: join a farm before using staff test commands.")
        return
    end
    local args = parseArguments(rawArgs, ...)
    local command = args[1] or "info"
    if command == "info" then
        local info = O.getStaffProviderInfo(farmId)
        print(string.format("ADS staff API v%d: farm=%s enabled=%s provider=%s state=%s",
            info.version, tostring(farmId), tostring(info.enabled), info.providerId, info.state))
        for _, role in ipairs(O.getRoles()) do
            local worker, state = O.getExternalStaff(farmId, role)
            print(worker ~= nil and string.format("%s: %s (%s), level %d, %s",
                role, worker.name, worker.id, worker.level, worker.status) or (role .. ": " .. state))
        end
        return
    end
    if not g_currentMission:getIsServer() then
        print("ADS: staff test commands run on the host/server only.")
        return
    end
    if command == "stop" then
        local ok, reason = O.unregisterStaffProvider(staffTestProviderId)
        if ok then staffTestAssignments = {} end
        print(ok and "ADS: staff test provider disconnected." or ("ADS: " .. tostring(reason)))
        return
    end
    local role = args[2]
    if command ~= "clear" and command ~= "set" and command ~= "remove" then
        print("Usage: ads_staffProvider [info | set <role> <level> [available|working|sick|holiday|training|unavailable] [name...] | remove <role> | clear | stop]")
        return
    end
    if command ~= "clear" and O.getRoleConfig(role) == nil then
        print("ADS: role must be one of " .. table.concat(O.getRoles(), ", "))
        return
    end
    -- Fixture people live only while the fixture is connected; a new mission
    -- starts without the previous mission's test people.
    if O.getStaffProviderInfo(farmId).providerId ~= staffTestProviderId then
        staffTestAssignments = {}
    end
    local worker
    if command == "set" then
        local level, status = tonumber(args[3]), args[4] or O.STAFF_STATUSES.AVAILABLE
        local validStatus = false
        for _, value in pairs(O.STAFF_STATUSES) do
            if value == status then validStatus = true; break end
        end
        if level == nil or level ~= math.floor(level) or level < 1 or level > O.MAX_LEVEL or not validStatus then
            print("ADS: expected a level from 1 to 3 and a supported staff status (ads_staffProvider help).")
            return
        end
        local previous = (staffTestAssignments[farmId] or {})[role]
        local name = args[5] ~= nil and table.concat(args, " ", 5)
            or (previous ~= nil and previous.name or ("ADS " .. role))
        if #name > 128 then print("ADS: staff name must not exceed 128 bytes."); return end
        worker = {id = "adsTest:" .. tostring(farmId) .. ":" .. role, name = name, level = level, status = status}
    end
    local ok, reason = O.registerStaffProvider(staffTestProviderId, {
        version = O.STAFF_API_VERSION,
        getAssignments = function(id) return staffTestAssignments[id] or {} end
    })
    if not ok then print("ADS: " .. tostring(reason)); return end
    if command == "clear" then
        staffTestAssignments[farmId] = {}
    else
        staffTestAssignments[farmId] = staffTestAssignments[farmId] or {}
        staffTestAssignments[farmId][role] = worker
    end
    ok, reason = O.refreshStaffProvider(farmId)
    print(ok and "ADS: test staff updated; open the workshop staff cards."
        or ("ADS: " .. tostring(reason)))
end

function AdvancedDamageSystem.ConsoleCommands:workshopState()
    if ADS_WorkshopState == nil or ADS_WorkshopState.getModules == nil then
        print("ADS: ADS_WorkshopState is not loaded.")
        return
    end

    local vehicle = self:getTargetVehicle()
    local farmId = vehicle ~= nil and vehicle.getOwnerFarmId ~= nil
        and vehicle:getOwnerFarmId() or nil
    print(string.format(
        "--- ADS Workshop State (revision %s) ---",
        tostring(ADS_Workshop ~= nil and ADS_Workshop.getRevision() or 0)
    ))
    local modules = ADS_WorkshopState.getModules()
    if #modules == 0 then
        print("no state modules registered")
    end
    for _, module in ipairs(modules) do
        local scopeKey = "global"
        if module.scope == ADS_WorkshopState.SCOPES.VEHICLE then
            scopeKey = vehicle ~= nil and vehicle.uniqueId or nil
        elseif module.scope == ADS_WorkshopState.SCOPES.FARM then
            scopeKey = farmId
        end
        local data = ADS_WorkshopState.get(module.id, scopeKey)
        local payload = ADS_WorkshopState.serializeData(data) or "-"
        print(string.format(
            "module %s: scope=%s version=%d key=%s data=%s",
            module.id,
            module.scope,
            module.version,
            tostring(scopeKey),
            payload
        ))
    end
end

-- ==========================================================
--                    SPARE PARTS BOX PREVIEW
-- ==========================================================

function AdvancedDamageSystem.ConsoleCommands:previewPartsBoxes(rawArgs, ...)
    if g_server == nil then
        print("ADS: Run parts box commands on the host or in single player.")
        return
    end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local args = parseArguments(rawArgs, ...)
    local componentId = args[1] or "alternator"
    for i, sizeName in ipairs({"S", "M", "L"}) do
        local success, message = ADS_SparePartsBox.spawnPreview(vehicle, componentId, sizeName, (i - 2) * 1.2, args[2])
        if not success then
            print("ADS: " .. message)
            return
        end
    end
end

-- A real part for the current vehicle, free of charge: it carries the list
-- price as its purchase cost, so the sell-back and installation behave like
-- a bought part.
function AdvancedDamageSystem.ConsoleCommands:spawnPartsBox(rawArgs, ...)
    if g_server == nil then
        print("ADS: Run parts box commands on the host or in single player.")
        return
    end
    local vehicle = self:getTargetVehicle()
    if vehicle == nil then return end
    local args = parseArguments(rawArgs, ...)
    local componentId = args[1] or "alternator"
    local tier = string.upper(args[2] or "OEM")
    local partType = AdvancedDamageSystem.PART_TYPES[tier]
    if partType == nil then
        print("ADS: Unknown tier. Use OEM, AFTERMARKET, PREMIUM or USED.")
        return
    end
    local cost = tonumber(args[3]) or ADS_Maintenance.getPartPrice(vehicle, componentId, partType)
    local success, message = ADS_SparePartsBox.spawnBox(vehicle, componentId, tier, {cost = cost})
    if success then
        print(string.format("ADS: Parts box %s (%s, %s) for %s, cost %.2f",
            componentId, tier, ADS_SparePartsBox.getComponentSizeName(componentId),
            vehicle:getFullName(), cost))
    else
        print("ADS: " .. message)
    end
end

-- Nearest real parts box within reach of the local player.
local function findNearestPartsBox(maxDistance)
    local player = g_localPlayer
    if player == nil or player.getPosition == nil or g_currentMission == nil then
        return nil
    end
    local px, py, pz = player:getPosition()
    local nearest, nearestDistance = nil, maxDistance
    for _, object in pairs(g_currentMission.vehicleSystem.vehicles) do
        if ADS_SparePartsBox.isBox(object) and object.rootNode ~= nil then
            local x, y, z = getWorldTranslation(object.rootNode)
            local distance = MathUtil.vector3Length(x - px, y - py, z - pz)
            if distance <= nearestDistance then
                nearest, nearestDistance = object, distance
            end
        end
    end
    return nearest
end

-- Test helper until work orders reserve boxes themselves: holds the nearest
-- box for the given order id of the nearest ADS vehicle, or frees it.
function AdvancedDamageSystem.ConsoleCommands:reservePartsBox(rawArgs, ...)
    if g_server == nil then
        print("ADS: Run parts box commands on the host or in single player.")
        return
    end
    local box = findNearestPartsBox(5)
    if box == nil then
        print("ADS: Stand within 5 m of a parts box.")
        return
    end
    local args = parseArguments(rawArgs, ...)
    if args[1] == nil or string.lower(args[1]) == "clear" then
        ADS_SparePartsBox.release(box)
        print("ADS: Parts box released.")
        return
    end
    local bx, by, bz = getWorldTranslation(box.rootNode)
    local vehicle, vehicleDistance = nil, 30
    for _, candidate in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        if candidate.spec_AdvancedDamageSystem ~= nil and candidate.rootNode ~= nil and candidate.uniqueId ~= nil then
            local x, y, z = getWorldTranslation(candidate.rootNode)
            local distance = MathUtil.vector3Length(x - bx, y - by, z - bz)
            if distance <= vehicleDistance then
                vehicle, vehicleDistance = candidate, distance
            end
        end
    end
    if vehicle == nil then
        print("ADS: No ADS vehicle within 30 m of the box.")
        return
    end
    local success, reason = ADS_SparePartsBox.reserve(box, vehicle.uniqueId, tonumber(args[1]))
    print(success and string.format("ADS: Parts box reserved for work order #%d of %s",
        math.floor(tonumber(args[1])), vehicle:getFullName()) or ("ADS: Reservation failed: " .. tostring(reason)))
end

function AdvancedDamageSystem.ConsoleCommands:clearPartsBoxPreviews()
    if g_server == nil then
        print("ADS: Run parts box commands on the host or in single player.")
        return
    end
    local farmId = g_localPlayer ~= nil and g_localPlayer.farmId or nil
    print(string.format("ADS: Removed %d preview boxes.", ADS_SparePartsBox.clearPreviews(farmId)))
end

-- ==========================================================
--                       USED FLUIDS
-- ==========================================================

-- Read-only on clients too: keep failed pickup/handover reports useful even
-- when the object never entered the client's activatable registry.
function AdvancedDamageSystem.ConsoleCommands:handoverInfo(rawArgs, ...)
    local args = parseArguments(rawArgs, ...)
    local radius = math.clamp(tonumber(args[1]) or 10, 1, 100)
    local player, mission = g_localPlayer, g_currentMission
    if player == nil or player.getPosition == nil or mission == nil then
        print("ADS handover: No local player.")
        return
    end
    local px, py, pz = player:getPosition()
    local found = 0
    for _, object in pairs(mission.vehicleSystem.vehicles) do
        local state = ADS_SparePartsBox.getState(object)
        local stream = ADS_UsedFluids.getPalletStream(object)
        if not object.isDeleted and object.rootNode ~= nil and (state ~= nil or stream ~= nil or ADS_UsedFluids.isPart(object)) then
            local x, y, z = getWorldTranslation(object.rootNode)
            if MathUtil.vector3Length(x - px, y - py, z - pz) <= radius then
                found = found + 1
                local action = ADS_UsedFluids.getPartAction(object) or ADS_UsedFluids.getPalletAction(object)
                local fillUnit = object.spec_fillUnit ~= nil and object.spec_fillUnit.fillUnits[1] or nil
                local quote = action == ADS_UsedFluids.ACTION_DELIVER
                    and ADS_UsedFluids.getDeliveryQuote(object, {object}) or ADS_UsedFluids.getPickupQuote(object, {object})
                print(string.format("ADS handover: %s server=%s client=%s farm=%s registered=%s action=%s preview=%s reserved=%s pickup=%s mass=%.6ft physicsMass=%.6ft body=%s liters=%.9f fullSync=%s quote=%s",
                    tostring(object.configFileName), tostring(object.isServer), tostring(object.isClient),
                    tostring(object:getOwnerFarmId()), tostring(ADS_OilBarrels.pallets[object] == true), tostring(action),
                    tostring(state ~= nil and state.isPreview), tostring(state ~= nil and ADS_SparePartsBox.isReserved(object)),
                    tostring(object.supportsPickUp), object:getTotalMass(), getMass(object.rootNode),
                    tostring(getRigidBodyType(object.rootNode)), object.getFillUnitFillLevel ~= nil and object:getFillUnitFillLevel(1) or 0,
                    tostring(fillUnit ~= nil and fillUnit.synchronizeFullFillLevel),
                    quote ~= nil and ADS_UsedFluids.getQuoteSignature(quote) or "-"))
            end
        end
    end
    print(string.format("ADS handover: %d objects within %.0f m.", found, radius))
end

-- Nearest automatically spawned waste pallet within reach of the local player.
local function findNearestUsedFluidsPallet(maxDistance)
    local player = g_localPlayer
    if player == nil or player.getPosition == nil or g_currentMission == nil then
        return nil
    end
    local px, py, pz = player:getPosition()
    local nearest, nearestDistance = nil, maxDistance
    for _, object in pairs(g_currentMission.vehicleSystem.vehicles) do
        if ADS_UsedFluids.getPalletStream(object) ~= nil and object.rootNode ~= nil then
            local x, y, z = getWorldTranslation(object.rootNode)
            local distance = MathUtil.vector3Length(x - px, y - py, z - pz)
            if distance <= nearestDistance then
                nearest, nearestDistance = object, distance
            end
        end
    end
    return nearest
end

-- Test helper for the waste drums: spawns a used fluids pallet beside the
-- player, adds litres to the nearest one, collects litres next to the
-- current vehicle as a drain of that consumable would, or explains the spot
-- search (probe).
function AdvancedDamageSystem.ConsoleCommands:usedFluids(rawArgs, ...)
    if g_server == nil then
        print("ADS: Run used fluids commands on the host or in single player.")
        return
    end
    local usage = "ADS: Usage: ads_usedFluids [spawn [oil|coolant] [liters] | add <liters> | collect <motorOil|transmissionHydraulicOil|coolant> [liters] | probe]"
    local args = parseArguments(rawArgs, ...)
    local action = string.lower(args[1] or "spawn")

    if action == "spawn" then
        local stream = args[2] ~= nil and ADS_UsedFluids.STREAMS[string.lower(args[2])] ~= nil
            and string.lower(args[2]) or "oil"
        local liters = tonumber(args[3]) or tonumber(args[2]) or 150
        local player = g_localPlayer
        if player == nil or player.rootNode == nil or player.rootNode == 0 then
            print("ADS: Walk on foot to spawn a used fluids pallet.")
            return
        end
        local x, y, z = localToWorld(player.rootNode, 1.5, 0.3, 1.0)
        local started = ADS_UsedFluids.spawnPalletServer(stream, player.farmId, x, y, z, liters,
            function(_, pallet, added)
                if pallet ~= nil then
                    print(string.format("ADS: Used %s pallet spawned with %.1f l.", stream, added))
                end
            end, nil)
        if not started then
            print("ADS: Could not spawn a used " .. stream .. " pallet (fill type " ..
                ADS_UsedFluids.STREAMS[stream].fillTypeName .. " registered?).")
        end
    elseif action == "add" then
        local liters = tonumber(args[2])
        if liters == nil then
            print(usage)
            return
        end
        local pallet = findNearestUsedFluidsPallet(5)
        if pallet == nil then
            print("ADS: Stand within 5 m of a used fluids pallet.")
            return
        end
        local added = ADS_UsedFluids.addToPalletServer(pallet, liters)
        print(string.format("ADS: Added %.1f of %.1f l, %s pallet now %.1f / %.0f l.", added, liters,
            tostring(ADS_UsedFluids.getPalletStream(pallet)), pallet:getFillUnitFillLevel(1), pallet:getFillUnitCapacity(1)))
    elseif action == "collect" then
        local consumableKey = args[2]
        if ADS_UsedFluids.getStreamForConsumable(consumableKey) == nil then
            print(usage)
            return
        end
        local vehicle = self:getTargetVehicle()
        if vehicle == nil then return end
        local liters = tonumber(args[3]) or 50
        if not ADS_UsedFluids.isEnabled() then
            print("ADS: Used fluids collection is off in the settings.")
        end
        local placed = ADS_UsedFluids.collectServer(vehicle, consumableKey, liters)
        print(string.format("ADS: Collected %.1f of %.1f l of %s next to %s (pallets still loading: %d).",
            placed, liters, consumableKey, vehicle:getFullName(), #ADS_UsedFluids.pendingSpawns))
    elseif action == "probe" then
        local vehicle = self:getTargetVehicle()
        if vehicle == nil then return end
        local x, y, z, reasons = ADS_UsedFluids.findSpawnSpot(vehicle)
        if x ~= nil then
            print(string.format("ADS: Free spot at %.2f %.2f %.2f (rejected before: %s)",
                x, y, z, ADS_UsedFluids.formatReasons(reasons)))
        else
            print("ADS: No free spot (rejected: " .. ADS_UsedFluids.formatReasons(reasons) .. ")")
        end
    else
        print(usage)
    end
end

-- ==========================================================
--                  TENSION BELT DIAGNOSTICS
-- ==========================================================

-- g_currentModName exists only while the mod loads.
local PACK_SPEC_NAME = "spec_" .. tostring(g_currentModName) .. ".adsConsumablePack"

-- World bounds of a shape's vertices; nil when the engine cannot read them
-- (no CPU mesh data).
local function getShapeWorldBounds(node)
    if getShapeVertexPositions == nil then
        return nil
    end
    local ok, count, positions = pcall(getShapeVertexPositions, node)
    if not ok or type(count) ~= "number" or count == 0 or type(positions) ~= "table" then
        return nil
    end
    local lo, hi = {math.huge, math.huge, math.huge}, {-math.huge, -math.huge, -math.huge}
    for i = 1, count do
        local x, y, z = localToWorld(node, positions[i * 3 - 2], positions[i * 3 - 1], positions[i * 3])
        local p = {x, y, z}
        for a = 1, 3 do
            lo[a] = math.min(lo[a], p[a])
            hi[a] = math.max(hi[a], p[a])
        end
    end
    return count, lo, hi
end

-- Lists the meshes each nearby object hands to tension belts, with the
-- properties the belt geometry depends on.
function AdvancedDamageSystem.ConsoleCommands:beltMeshInfo(rawArgs, ...)
    local args = parseArguments(rawArgs, ...)
    local radius = tonumber(args[1]) or 10
    local player = g_localPlayer
    if player == nil or player.getPosition == nil or g_currentMission == nil then
        print("ADS: No local player.")
        return
    end
    local px, py, pz = player:getPosition()
    local found = 0
    for _, object in pairs(g_currentMission.vehicleSystem.vehicles) do
        if object.getMeshNodes ~= nil and object.rootNode ~= nil then
            local ox, oy, oz = getWorldTranslation(object.rootNode)
            if MathUtil.vector3Length(ox - px, oy - py, oz - pz) <= radius then
                found = found + 1
                local okNodes, nodes = pcall(object.getMeshNodes, object)
                local packSpec = object[PACK_SPEC_NAME]
                local mountedTo = object.dynamicMountObject
                if mountedTo == nil and object.getDynamicMountObject ~= nil then
                    mountedTo = object:getDynamicMountObject()
                end
                local supports = object.getSupportsTensionBelts ~= nil and object:getSupportsTensionBelts()
                print(string.format("ADS belt: %s (%s) root y=%.3f pack=%s isPallet=%s nodes=%s supportsBelts=%s dynamicMountedTo=%s mountType=%s mass=%.1fkg",
                    tostring(object.configFileName), tostring(object.typeName), oy, tostring(packSpec ~= nil),
                    tostring(packSpec ~= nil and packSpec.isPallet), okNodes and tostring(#nodes) or ("error " .. tostring(nodes)),
                    tostring(supports), mountedTo ~= nil and tostring(mountedTo.configFileName or mountedTo) or "-",
                    tostring(object.dynamicMountType), (object.getTotalMass ~= nil and object:getTotalMass() or 0) * 1000))
                local belts = object.spec_tensionBelts
                if belts ~= nil then
                    local jointed = 0
                    for _, data in pairs(belts.objectsToJoint or {}) do
                        jointed = jointed + 1
                        print(string.format("  belted: %s", tostring(data.object ~= nil and data.object.configFileName or data.physics)))
                    end
                    print(string.format("  tension belts: %d objects held", jointed))
                end
                if okNodes then
                    for i, node in ipairs(nodes) do
                        local isShape = getHasClassId(node, ClassIds.SHAPE)
                        local cpu = isShape and getShapeIsCPUMesh(node) or false
                        local count, lo, hi = nil, nil, nil
                        if isShape then
                            count, lo, hi = getShapeWorldBounds(node)
                        end
                        print(string.format("  %d %s parent=%s shape=%s cpu=%s visible=%s verts=%s bounds=%s",
                            i, getName(node), getName(getParent(node)), tostring(isShape), tostring(cpu),
                            tostring(getEffectiveVisibility(node)), tostring(count),
                            lo ~= nil and string.format("(%.3f %.3f %.3f)..(%.3f %.3f %.3f)",
                                lo[1] - ox, lo[2] - oy, lo[3] - oz, hi[1] - ox, hi[2] - oy, hi[3] - oz) or "n/a"))
                    end
                end
            end
        end
    end
    print(string.format("ADS belt: %d objects within %.0f m.", found, radius))
end

-- ==========================================================
--                       CABLE PROTOTYPE
-- ==========================================================

local CABLE_TEST_COLORS = {
    red = { 0.55, 0.02, 0.02 },
    black = { 0.03, 0.03, 0.03 },
    yellow = { 0.8, 0.55, 0.02 },
    blue = { 0.03, 0.12, 0.6 }
}

function AdvancedDamageSystem.ConsoleCommands:reelTest(rawArgs, ...)
    if ADS_Utils.isHeadlessServer() then return end
    local args = parseArguments(rawArgs, ...)
    local action = string.lower(args[1] or "start")
    local limit = tonumber(args[2] or "25")
    if limit == nil or not (limit >= 1 and limit <= 50) then
        print("ADS: Use ads_reelTest start [1-50 meters].")
        return
    end
    print(ADS_Cables.reelTest(action, limit))
end

--- Client-only visual test: one cable from a fixed point in front of the player
--- to the player's right hand area. Walk around to drag it.
function AdvancedDamageSystem.ConsoleCommands:cableTest(rawArgs, ...)
    local args = parseArguments(rawArgs, ...)
    local kind = string.lower(args[1] or "rope")
    if self.testCable ~= nil then
        ADS_Cables.deleteCable(self.testCable)
        self.testCable = nil
    end
    if kind == "off" then
        print("ADS: test cable removed.")
        return
    end
    if kind ~= ADS_Cables.KIND.ROPE and kind ~= ADS_Cables.KIND.COIL and kind ~= ADS_Cables.KIND.HOSE then
        print("ADS: Usage: ads_cableTest [rope|coil|hose|off] [length] [red|black|yellow|blue] [diameterScale]")
        return
    end

    local camera = getCamera()
    if camera == nil or camera == 0 then
        print("ADS: No active camera.")
        return
    end
    local ax, ay, az = localToWorld(camera, 0, -0.8, -1.5)
    local isCoil = kind == ADS_Cables.KIND.COIL
    local color = CABLE_TEST_COLORS[string.lower(args[3] or (isCoil and "blue" or "red"))] or CABLE_TEST_COLORS.red
    if kind == ADS_Cables.KIND.HOSE and args[3] == nil then
        color = ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.COLOR
    end
    self.testCable = ADS_Cables.createCable({
        kind = kind,
        length = tonumber(args[2]) or (isCoil and 1.5 or 4),
        color = color,
        diameterScale = tonumber(args[4]) or 1,
        getStart = function()
            return ax, ay, az
        end,
        getEnd = function()
            local cam = getCamera()
            if cam == nil or cam == 0 then
                return nil
            end
            return localToWorld(cam, 0.2, -0.35, -0.55)
        end
    })
    if self.testCable == nil then
        print("ADS: Cable could not be created (see log).")
        return
    end
    print(string.format("ADS: test %s cable created (%.1f m). ads_cableTest off removes it.", kind, self.testCable.length))
end

-- ==========================================================
--                    TEST VEHICLE SPAWNING
-- ==========================================================

local SPAWN_USAGE = "ADS: Usage: ads_spawn <category|model|xml path> | ads_spawn next | ads_spawn list [category] | ads_spawn clear"

local function findSpawnItems(query)
    local categories, categoryItems, exactItems, nameItems = {}, {}, {}, {}
    for _, item in pairs(g_storeManager:getItems()) do
        if StoreItemUtil.getIsVehicle(item) and item.showInStore and not item.isBundleItem
            and item.bundleInfo == nil and g_storeManager:getIsItemUnlocked(item) then
            local inCategory = false
            for _, categoryName in ipairs(item.categoryNames or {}) do
                local category = string.lower(categoryName)
                categories[category] = true
                inCategory = inCategory or query == category
            end

            local brand = g_brandManager:getBrandByIndex(item.brandIndex)
            local model = item.name or item.xmlFilename
            local label = brand ~= nil and string.format("%s %s", brand.title or brand.name, model) or model
            local name, filename = string.lower(label), string.lower(item.xmlFilename)
            local entry = {item = item, label = label, name = name}
            if inCategory then
                table.insert(categoryItems, entry)
            elseif query == name or query == string.lower(model) or query == filename then
                table.insert(exactItems, entry)
            elseif name:find(query, 1, true) or filename:find(query, 1, true) then
                table.insert(nameItems, entry)
            end
        end
    end

    local items = #categoryItems > 0 and categoryItems or (#exactItems > 0 and exactItems or nameItems)
    table.sort(items, function(a, b)
        if a.name == b.name then return a.item.xmlFilename < b.item.xmlFilename end
        return a.name < b.name
    end)
    return items, #categoryItems > 0, categories
end

local function isSpawnVehicleLive(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.markedForDeletion
end

local function isSpawnVehicleInUse(vehicle)
    return (vehicle.getAttacherVehicle ~= nil and vehicle:getAttacherVehicle() ~= nil)
        or (vehicle.getAttachedImplements ~= nil and next(vehicle:getAttachedImplements()) ~= nil)
        or (vehicle.getIsControlled ~= nil and vehicle:getIsControlled())
        or (vehicle.getIsEntered ~= nil and vehicle:getIsEntered())
        or vehicle:getIsInUse()
end

local function removeSpawnVehicle(vehicle)
    if isSpawnVehicleLive(vehicle) then
        -- Native deletion is deferred. Free the space for the next machine immediately.
        vehicle:removeFromPhysics()
        vehicle:delete()
    end
end

local function getTestSpawnPose(player, item)
    local x, _, z = player:getPosition()
    local dx, dz = player:getCurrentFacingDirection()
    local distance = math.max(12, (item.size and item.size.length or 0) * 0.5 + 4)
    return {x = x + dx * distance, z = z + dz * distance, yaw = MathUtil.getYRotationFromDirection(-dx, -dz)}
end

local function isTestSpawnPoseFree(mission, pose, size, previous, spawned)
    local mask = bit32.bor(CollisionFlag.STATIC_OBJECT, CollisionFlag.BUILDING, CollisionFlag.VEHICLE,
        CollisionFlag.TRAFFIC_VEHICLE, CollisionFlag.DYNAMIC_OBJECT, CollisionFlag.TREE, CollisionFlag.PLAYER,
        CollisionFlag.WATER)
    local halfHeight = math.max((size.height or 3) * 0.5, 0.5)
    local ground = getTerrainHeightAtWorldPos(g_terrainNode, pose.x, 0, pose.z)
    local probe = {}
    function probe:onHit(node)
        if node == 0 or getHasTrigger(node) then return true end
        local parent = node
        while parent ~= 0 do
            local object = mission:getNodeObject(parent)
            if object ~= nil then
                if object == previous or object == spawned then return true end
                break
            end
            parent = getParent(parent)
        end
        self.blocked = true
        return false
    end
    overlapBox(pose.x, ground + halfHeight + 0.2, pose.z, 0, pose.yaw, 0,
        (size.width or 3) * 0.5 + 0.2, halfHeight, (size.length or 6) * 0.5 + 0.2,
        "onHit", probe, mask, true, true, true, true)
    return not probe.blocked
end

local function startTestVehicleLoad(mission, state, player, entry, pose, sequence, index)
    local previous = sequence ~= nil and sequence.vehicle or nil
    if isSpawnVehicleLive(previous) and isSpawnVehicleInUse(previous) then
        print("ADS: Detach or leave the previous test vehicle first.")
        return
    end
    if not isTestSpawnPoseFree(mission, pose, entry.item.size or {}, previous) then
        print("ADS: Spawn area is blocked. Clear the area or start the category again from an open spot.")
        return
    end

    local data = VehicleLoadingData.new()
    data:setStoreItem(entry.item)
    data:setOwnerFarmId(player.farmId)
    data:setIsSaved(false)
    data:setIgnoreShopOffset(true)
    data:setPosition(pose.x, nil, pose.z)
    data:setRotation(0, pose.yaw, 0)

    state.loading = true
    if sequence ~= nil then state.sequence = sequence end
    data:load(function(_, vehicles, loadingState)
        state.loading = false
        if g_currentMission ~= mission then return end

        local vehicle = vehicles[1]
        if loadingState ~= VehicleLoadingState.OK or not isSpawnVehicleLive(vehicle) then
            for _, loaded in ipairs(vehicles) do removeSpawnVehicle(loaded) end
            if sequence ~= nil then sequence.index = index end
            print(string.format("ADS: Could not load %s (%s).", entry.label, entry.item.xmlFilename))
            return
        end
        if (isSpawnVehicleLive(previous) and isSpawnVehicleInUse(previous))
            or not isTestSpawnPoseFree(mission, pose, vehicle.size or entry.item.size or {}, previous, vehicle) then
            removeSpawnVehicle(vehicle)
            print("ADS: Spawn canceled. Free the area and detach or leave the previous test vehicle, then retry.")
            return
        end

        removeSpawnVehicle(previous)
        if previous ~= nil then state.vehicles[previous] = nil end
        state.vehicles[vehicle] = true
        if sequence ~= nil then
            sequence.vehicle, sequence.index = vehicle, index
            print(string.format("ADS: %d/%d - %s", index, #sequence.items, entry.label))
        else
            print("ADS: Spawned " .. entry.label)
        end
        ADS_ServicePoints.setDebugDraw(vehicle, true)
    end)
end

function AdvancedDamageSystem.ConsoleCommands:spawnTestVehicle(rawArgs, ...)
    local args = parseArguments(rawArgs, ...)
    local action = string.lower(args[1] or "")
    local query = string.lower(table.concat(args, " ", action == "list" and 2 or 1))
    query = query:gsub('^"(.*)"$', "%1")
    if action == "help" or (query == "" and action ~= "list") then
        print(SPAWN_USAGE)
        return
    end

    if g_storeManager == nil then
        print("ADS: Load a map to use ads_spawn.")
        return
    end

    if action == "list" then
        local items, _, categories = findSpawnItems(query)
        if query == "" then
            local names = {}
            for category in pairs(categories) do table.insert(names, category) end
            table.sort(names)
            print("ADS shop categories: " .. table.concat(names, ", "))
        else
            print(string.format("ADS: %d shop models matching %s.", #items, query))
            for _, entry in ipairs(items) do print(entry.label .. " | " .. entry.item.xmlFilename) end
        end
        return
    end

    local mission, player = g_currentMission, g_localPlayer
    if mission == nil or not mission:getIsServer() or player == nil or (player.farmId or 0) <= 0 then
        print("ADS: Spawning and clearing test vehicles requires a local host player on a farm.")
        return
    end

    local state = mission.adsTestVehicleSpawn
    if state == nil then
        state = {vehicles = setmetatable({}, {__mode = "k"})}
        mission.adsTestVehicleSpawn = state
    end
    if state.loading then
        print("ADS: A test vehicle is still loading. Retry when loading finishes.")
        return
    end

    if action == "clear" then
        local removed, inUse = 0, 0
        for vehicle in pairs(state.vehicles) do
            if isSpawnVehicleLive(vehicle) and isSpawnVehicleInUse(vehicle) then
                inUse = inUse + 1
            else
                if isSpawnVehicleLive(vehicle) then
                    removeSpawnVehicle(vehicle)
                    removed = removed + 1
                end
                state.vehicles[vehicle] = nil
            end
        end
        state.sequence = nil
        print(string.format("ADS: Removed %d test vehicles. Still attached or in use: %d.", removed, inUse))
        return
    end

    if action == "next" then
        local sequence = state.sequence
        if sequence == nil then
            print("ADS: Start a shop category first, e.g. ads_spawn cultivators.")
        elseif sequence.index >= #sequence.items then
            print("ADS: End of category. Use ads_spawn clear or start another category.")
        else
            local index = sequence.index + 1
            startTestVehicleLoad(mission, state, player, sequence.items[index], sequence.pose, sequence, index)
        end
        return
    end

    local items, isCategory = findSpawnItems(query)
    if #items == 0 then
        print("ADS: No shop category or model matches " .. query .. ". Try ads_spawn list.")
    elseif not isCategory and #items > 1 then
        print("ADS: More than one shop model matches. Use the full name or XML path:")
        for _, entry in ipairs(items) do print(entry.label .. " | " .. entry.item.xmlFilename) end
    elseif player:getIsInVehicle() then
        print("ADS: Stand on foot and face an open area to place a test vehicle.")
    else
        local pose = getTestSpawnPose(player, items[1].item)
        local sequence
        if isCategory then
            sequence = {items = items, pose = pose, index = 0,
                vehicle = state.sequence ~= nil and state.sequence.vehicle or nil}
        end
        startTestVehicleLoad(mission, state, player, items[1], pose, sequence, 1)
    end
end

local ROOM_USAGE = "ads_room [scan|off|list] | install [kW] [x y z] | show <id> | info [id] | power <kW> [id] | remove <id> | heater [kW] [gameTimeMultiplier] [outsideC]"

local function roomSourceCommand(mode, args)
    if not g_server or not ADS_RoomHeating then
        print("ADS room: manage installed heaters on the server.")
        return
    end
    if mode == "list" then
        ADS_RoomHeating.list()
        return
    end
    if mode == "install" then
        local power = tonumber(args[2] or ADS_Config.ROOM_PROBE.HEAT.DEFAULT_KW)
        local x, y, z
        if #args == 5 then
            x, y, z = tonumber(args[3]), tonumber(args[4]), tonumber(args[5])
        elseif #args <= 2 and not ADS_Utils.isHeadlessServer() and g_localPlayer and not g_localPlayer:getIsInVehicle() then
            x, y, z = g_localPlayer:getPosition()
        end
        if not x or not y or not z then
            print("ADS room: stand on foot in the building or use ads_room install <kW> <x> <y> <z>.")
            return
        end
        local id, reason = ADS_RoomHeating.install(x, y, z, power)
        if not id then print("ADS room: " .. reason) return end
        print(string.format("ADS room: heater %d, %g kW, live weather, mission only. ads_room off hides the view. ads_room remove %d removes it.", id, power, id))
        ADS_RoomProbe.show(ADS_RoomHeating.getHeater(id).site)
        return
    end
    local id = tonumber(mode == "power" and args[3] or args[2])
    local source = ADS_RoomHeating.getHeater(id)
    if not source then print("ADS room: unknown heater. Use ads_room list.") return end
    if source.owner and (mode == "power" or mode == "remove") then
        print("ADS room: use the wall switch or sell this heater in construction mode.")
        return
    end
    if mode == "show" and not ADS_Utils.isHeadlessServer() then
        ADS_RoomProbe.show(source.site)
    elseif mode == "info" or mode == "show" then
        ADS_RoomProbe.info(source.site)
    elseif mode == "remove" and #args == 2 then
        ADS_RoomHeating.remove(id)
        print(string.format("ADS room: heater %d removed. Residual heat will dissipate.", id))
    elseif mode == "power" and #args == 3 and ADS_RoomHeating.setPower(id, tonumber(args[2])) then
        print(string.format("ADS room: heater %d set to %g kW.", id, source.power))
    else
        print("Usage: " .. ROOM_USAGE)
    end
end

function AdvancedDamageSystem.ConsoleCommands:room(rawArgs, ...)
    local args = parseArguments(rawArgs, ...)
    local mode = string.lower(args[1] or "scan")
    if mode == "install" or mode == "list" or mode == "remove" or mode == "show"
            or (mode == "power" and args[3]) or (mode == "info" and args[2]) then
        roomSourceCommand(mode, args)
    elseif ADS_Utils.isHeadlessServer() or ADS_RoomProbe == nil then
        print("ADS room: run this command on a client.")
    elseif mode == "scan" then
        ADS_RoomProbe.start()
    elseif mode == "heater" then
        local cfg = ADS_Config.ROOM_PROBE.HEAT
        local power = tonumber(args[2] or cfg.DEFAULT_KW)
        local speed = tonumber(args[3] or cfg.DEFAULT_SPEED)
        local outside = tonumber(args[4] or cfg.OUTSIDE_C)
        if #args <= 4 and power and power > 0 and power <= 1000 and speed and speed >= 1 and speed <= 600
                and outside and outside >= -60 and outside < cfg.TARGET_C then
            ADS_RoomProbe.start(power, speed, outside)
        else
            print(string.format("Usage: ads_room heater [kW > 0 to 1000] [gameTimeMultiplier 1..600] [outsideC -60 to below %g]", cfg.TARGET_C))
        end
    elseif mode == "power" then
        local power = tonumber(args[2])
        if #args == 2 and power and power >= 0 and power <= 1000 then
            ADS_RoomProbe.setPower(power)
        else
            print("Usage: ads_room power <kW 0..1000>")
        end
    elseif mode == "info" then
        ADS_RoomProbe.info()
    elseif mode == "off" then
        ADS_RoomProbe.stop()
        print("ADS room: off.")
    else
        print("Usage: " .. ROOM_USAGE)
    end
end

local function isPointTarget(object)
    return object ~= nil
        and (object.spec_AdvancedDamageSystem ~= nil
            or (ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil
                and ADS_ImplementState.isSupportedImplement(object)))
end

-- Vehicle the player sits in, else the nearest ADS vehicle within maxDistance.
local function findInspectionPointsVehicle(maxDistance, accepts, targetFilter)
    local mission = g_currentMission
    if mission == nil then
        return nil
    end
    local player = g_localPlayer
    local current = player ~= nil and player.getCurrentVehicle ~= nil and player:getCurrentVehicle() or nil
    local isTarget = targetFilter or isPointTarget
    if isTarget(current) and (accepts == nil or accepts(current)) then
        return current
    end
    if player == nil or player.getPosition == nil or mission.vehicleSystem == nil then
        return nil
    end
    local px, py, pz = player:getPosition()
    local nearest, nearestDistance = nil, maxDistance
    for _, object in pairs(mission.vehicleSystem.vehicles) do
        if isTarget(object) and object.rootNode ~= nil
            and (accepts == nil or accepts(object)) then
            local x, y, z = getWorldTranslation(object.rootNode)
            local distance = MathUtil.vector3Length(x - px, y - py, z - pz)
            if distance <= nearestDistance then
                nearest, nearestDistance = object, distance
            end
        end
    end
    return nearest
end

-- Client-local: prints where every manual inspection point sits and why, or
-- toggles gizmos at those points. Each call rebuilds the cached geometry, so a
-- changed fallback value or catalog entry applies by running the command again.
-- The current vehicle, else the nearest tool box container: a vehicle or a
-- field service case.
local function findToolBoxContainer(maxDistance)
    local mission = g_currentMission
    local player = g_localPlayer
    if mission == nil or player == nil then
        return nil
    end
    local current = player.getCurrentVehicle ~= nil and player:getCurrentVehicle() or nil
    if current ~= nil and ADS_VehicleToolBox.isContainer(current) then
        return current
    end
    if player.getPosition == nil then
        return nil
    end
    local px, py, pz = player:getPosition()
    local nearest, nearestDistance = nil, maxDistance
    for _, object in pairs(mission.vehicleSystem.vehicles) do
        if object.rootNode ~= nil and ADS_VehicleToolBox.isContainer(object) then
            local x, y, z = getWorldTranslation(object.rootNode)
            local distance = MathUtil.vector3Length(x - px, y - py, z - pz)
            if distance <= nearestDistance then
                nearest, nearestDistance = object, distance
            end
        end
    end
    return nearest
end

function AdvancedDamageSystem.ConsoleCommands:vehicleToolBox(rawArgs, ...)
    local print = self.reportLine or print
    local args = parseArguments(rawArgs, ...)
    local mode = string.lower(args[1] or "info")
    local vehicle = findToolBoxContainer(15)
    if vehicle == nil then
        print("ADS tool box: sit in a vehicle or stand within 15 m of one or of a service case.")
        return
    end
    if mode == "drop" then
        if g_server == nil then
            print("ADS tool box: run 'drop' on the host or in single player.")
            return
        end
        print(string.format("ADS tool box: %d item(s) put beside %s.", ADS_VehicleToolBox.dropAllServer(vehicle),
            vehicle:getFullName()))
        return
    end
    if mode ~= "info" then
        print("ADS tool box: Usage: ads_vehicleToolBox [info|drop]")
        return
    end
    for _, line in ipairs(ADS_VehicleToolBox.getDebugLines(vehicle)) do print(line) end
    local player = g_localPlayer
    if player ~= nil then
        local item, tool, mode = ADS_VehicleToolBox.getHeldItem(player)
        local kind, reason = ADS_VehicleToolBox.getItemKind(item)
        print(string.format("  held: mode=%s item=%s kind=%s refusal=%s access=%s", tostring(mode),
            item ~= nil and ADS_VehicleToolBox.getItemLabel(item) or (tool ~= nil and tostring(tool.typeName) or "-"),
            tostring(kind), tostring(reason), tostring(ADS_VehicleToolBox.getAccessBlock(vehicle, player, 0) or "ok")))
    end
end

function AdvancedDamageSystem.ConsoleCommands:inspectionPoints(rawArgs, ...)
    local args = parseArguments(rawArgs, ...)
    local mode = string.lower(args[1] or "info")
    local vehicle = findInspectionPointsVehicle(15)
    if vehicle == nil then
        print("ADS inspection points: sit in a vehicle or stand within 15 m of one.")
        return
    end
    ADS_ServicePoints.resetGeometryCache(vehicle)

    if mode == "draw" then
        local enabled = string.lower(args[2] or "on") ~= "off"
        ADS_ServicePoints.setDebugDraw(vehicle, enabled)
        print(string.format("ADS inspection points: draw %s for %s.", enabled and "on" or "off", vehicle:getFullName()))
        return
    end
    if mode ~= "info" then
        print("ADS inspection points: Usage: ads_inspectionPoints [info|draw on|draw off]")
        return
    end

    print(string.format("ADS inspection points: %s", vehicle:getFullName()))
    local function describe(key, info)
        if info == nil then
            print(string.format("  %-24s not ready", key))
            return
        end
        local marker = info.marker
        if not info.applicable or marker == nil then
            print(string.format("  %-24s n/a source=%s", key, tostring(info.source)))
            return
        end
        local wx, wy, wz = ADS_ServicePoints.getOffsetPosition(vehicle, marker)
        local shifts = info.shifts or {}
        local line = string.format("  %-24s source=%s local=(%.2f, %.2f, %.2f) world=(%.2f, %.2f, %.2f) node=%s",
            key, tostring(info.source), marker[1], marker[2], marker[3], wx, wy, wz,
            marker.node ~= nil and "component" or "root")
        if next(shifts) ~= nil then
            line = line .. string.format(" shifts[w=%.2f h=%.2f l=%.2f sep=%.2f%s]",
                shifts.width or 0, shifts.height or 0, shifts.length or 0, shifts.separation or 0,
                shifts.separationFailed and " SEPARATION-FAILED" or "")
        end
        -- The grease gun uses these same points where the machine needs greasing.
        if ADS_ServicePoints.isLubricationPointKey(key) then
            line = line .. string.format(" greaseGun=%s",
                ADS_ServicePoints.getLubricationPointOffset(vehicle, key) ~= nil and "yes" or "no")
        end
        print(line)
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil and vehicle.spec_AdvancedDamageSystem == nil then
        local marker = ADS_ServicePoints.getInspectionOffset(vehicle)
        if marker ~= nil then
            local wx, wy, wz = ADS_ServicePoints.getOffsetPosition(vehicle, marker)
            print(string.format("  %-26s local=(%.2f, %.2f, %.2f) world=(%.2f, %.2f, %.2f) node=%s",
                "inspection", marker[1], marker[2], marker[3], wx, wy, wz,
                marker.node ~= nil and "component" or "root"))
        end
        for _, key in ipairs(ADS_Consumables.IMPLEMENT_LUBRICATION_KEYS
            or {"implementJointLubrication", "implementBearingLubrication"}) do
            local grease = ADS_ServicePoints.getLubricationPointOffset(vehicle, key)
            if grease == nil then
                print(string.format("  %-26s n/a", key))
            else
                local wx, wy, wz = ADS_ServicePoints.getOffsetPosition(vehicle, grease)
                print(string.format("  %-26s local=(%.2f, %.2f, %.2f) world=(%.2f, %.2f, %.2f) node=%s",
                    key, grease[1], grease[2], grease[3], wx, wy, wz,
                    grease.node ~= nil and "component" or "root"))
            end
        end
        local fasteners = ADS_ServicePoints.getImplementFastenersOffset ~= nil
            and ADS_ServicePoints.getImplementFastenersOffset(vehicle) or nil
        if fasteners == nil then
            print(string.format("  %-26s n/a", "implementFasteners"))
        else
            local wx, wy, wz = ADS_ServicePoints.getOffsetPosition(vehicle, fasteners)
            print(string.format("  %-26s local=(%.2f, %.2f, %.2f) world=(%.2f, %.2f, %.2f) node=%s",
                "implementFasteners", fasteners[1], fasteners[2], fasteners[3], wx, wy, wz,
                fasteners.node ~= nil and "component" or "root"))
        end
        return
    end
    for _, key in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        describe(key, ADS_ServicePoints.getFluidPointInfo(vehicle, key))
    end
    for _, key in ipairs(ADS_ServicePoints.INSPECTION_POINT_KEYS) do
        describe(key, ADS_ServicePoints.getPointInfo(vehicle, key))
    end
    -- Compressor blow-out zones (radiator also around the reversible fan's dust outlets).
    local zones = ADS_ServicePoints.getBlowOutZones(vehicle)
    for _, key in ipairs(ADS_ServicePoints.BLOW_OUT_ZONE_KEYS) do
        local spheres = zones ~= nil and zones[key] or nil
        if spheres == nil then
            print(string.format("  blowOut %-16s n/a", key))
        else
            for index, sphere in ipairs(spheres) do
                local wx, wy, wz = ADS_ServicePoints.getOffsetPosition(vehicle, sphere.offset)
                print(string.format("  blowOut %-16s #%d %-5s r=%.2f world=(%.2f, %.2f, %.2f)",
                    key, index, sphere.source, sphere.radius, wx, wy, wz))
            end
        end
    end
    -- Visual findings of the active component faults (add one with ads_addBreakdown to see it).
    for _, finding in ipairs(ADS_InspectionDialog.getVisualFindings(vehicle)) do
        local marker = ADS_ServicePoints.getFindingOffset(vehicle, finding.componentId)
        local anchor = ADS_Config.SERVICE_POINTS.FINDING_ANCHORS[finding.componentId]
        describe("finding " .. finding.componentId, marker ~= nil and {applicable = true, marker = marker,
            source = "anchor:" .. tostring(anchor ~= nil and anchor[1] or "DEFAULT")} or nil)
    end
end

function AdvancedDamageSystem.ConsoleCommands:testLab()
    if ADS_Utils.isHeadlessServer() or g_localPlayer == nil or g_gui == nil then
        return "ADS Test Lab: run this command in a game client."
    end
    if not ADS_TestLabEvent.canUse() then return "ADS Test Lab: administrator access required." end
    if g_gui:getIsGuiVisible() then return "ADS Test Lab: close the current menu first." end
    local vehicle = findInspectionPointsVehicle(15, nil, function(object)
        return ADS_TestLabEvent.isTargetAllowed(object, g_localPlayer)
    end)
    if vehicle == nil then return "ADS Test Lab: enter an ADS vehicle or stand within 15 m of one." end
    local targets = {vehicle}
    for _, implement in ipairs(collectAttachedAdsImplements(vehicle)) do
        if ADS_TestLabEvent.isTargetAllowed(implement, g_localPlayer) then
            targets[#targets + 1] = implement
        end
    end
    ADS_TestLabDialog.open(targets)
end

function AdvancedDamageSystem.ConsoleCommands:pointEditor()
    if g_dedicatedServer ~= nil or g_localPlayer == nil or ADS_PointEditor == nil then
        return "ADS point editor: run this command in a game client."
    end
    if not ADS_ServicePointOverrides.isLocalAdmin() then
        return "ADS point editor: only a server administrator can open the editor."
    end
    local vehicle = findInspectionPointsVehicle(15, ADS_PointEditor.isUsable)
    if vehicle == nil then return "ADS point editor: sit in an ADS vehicle or stand within 15 m of one." end
    if not ADS_PointEditor.open(vehicle) then
        return "ADS point editor: close the current menu and try again."
    end
end

-- Zones of the impact wrench inspection (ADS_Maintenance, FIELD ZONE
-- INSPECTION): their components, scan times per depth, why a depth is refused,
-- and what the confirmed data now shows for each component. "scan" records a
-- zone at once, without the wait (host or single player).
function AdvancedDamageSystem.ConsoleCommands:inspectionZones(rawArgs, ...)
    local print = self.reportLine or print
    local args = parseArguments(rawArgs, ...)
    local mode = string.lower(args[1] or "info")
    local vehicle = findInspectionPointsVehicle(15)
    if vehicle == nil then
        print("ADS inspection zones: sit in a vehicle or stand within 15 m of one.")
        return
    end
    if mode == "draw" then
        ADS_ServicePoints.resetGeometryCache(vehicle)
        local enabled = string.lower(args[2] or "on") ~= "off"
        ADS_ServicePoints.setDebugDraw(vehicle, enabled)
        print(string.format("ADS inspection zones: draw %s for %s (zones and manual points).",
            enabled and "on" or "off", vehicle:getFullName()))
        return
    end
    local levelNames = {"visual", "standard", "complete"}
    if mode == "scan" then
        if g_server == nil then
            print("ADS inspection zones: run 'scan' on the host or in single player.")
            return
        end
        local zoneId = args[2]
        local level = math.floor(tonumber(args[3]) or ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES)
        local count = tonumber(args[4])
        local zones = {}
        for _, zone in ipairs(ADS_Maintenance.getInspectionZones(vehicle)) do
            if zoneId == "all" or zone.id == zoneId then zones[#zones + 1] = zone end
        end
        if #zones == 0 or levelNames[level] == nil then
            print("ADS inspection zones: Usage: ads_inspectionZones scan <zoneId|all> [1|2|3] [componentCount]")
            return
        end
        for _, zone in ipairs(zones) do
            local blockKey, quote = ADS_Maintenance.getInspectionZoneBlock(vehicle, level)
            local entry = ADS_Maintenance.applyInspectionZone(vehicle, zone.id, level, count)
            if entry == true then
                print(string.format("  %-14s %s scan retained; the sweep is incomplete, no log record yet", zone.id, levelNames[level]))
            elseif entry ~= nil then
                print(string.format("  %-14s %s scan recorded in log record %s", zone.id, levelNames[level],
                    tostring(entry.id)))
            else
                print(string.format("  %-14s refused: %s", zone.id, tostring(blockKey
                    or (quote ~= nil and ADS_Workshop.formatReason(quote.reason, quote.reasonArgs)) or "unknown")))
            end
        end
        return
    end
    if mode ~= "info" then
        print("ADS inspection zones: Usage: ads_inspectionZones [info|draw on|draw off|scan <zoneId|all> [1|2|3] [componentCount]]")
        return
    end

    print(string.format("ADS inspection zones: %s", vehicle:getFullName()))
    local quotes = {}
    for level, name in ipairs(levelNames) do
        local blockKey, quote = ADS_Maintenance.getInspectionZoneBlock(vehicle, level)
        quotes[level] = ADS_Maintenance.getInspectionZoneQuote(vehicle, level)
        print(string.format("  depth %d %-9s %s", level, name, blockKey ~= nil and ("blocked: " .. blockKey)
            or (quote ~= nil and ("refused: " .. tostring(ADS_Workshop.formatReason(quote.reason, quote.reasonArgs))))
            or "available"))
    end
    local report = ADS_Maintenance.getConfirmedData(vehicle)
    for _, zone in ipairs(ADS_Maintenance.getInspectionZones(vehicle)) do
        local times = {}
        for level = 1, 3 do
            local scan = ADS_Maintenance.getInspectionZoneScan(vehicle, zone.id, level, quotes[level])
            times[level] = scan ~= nil and string.format("%.1f", scan.duration / 1000) or "-"
        end
        local marker = ADS_ServicePoints.getInspectionZoneOffset(vehicle, zone.id)
        print(string.format("  zone %-14s weight=%.2f scan s (v/s/c)=%s/%s/%s point=%s", zone.id, zone.weight,
            times[1], times[2], times[3], marker ~= nil
                and string.format("(%.2f, %.2f, %.2f)%s", marker[1], marker[2], marker[3],
                    marker.node ~= nil and " component" or "") or "none"))
        for _, component in ipairs(zone.components) do
            local statusId = ADS_Maintenance.getConfirmedComponentStatus(report, component.id)
            local covering = ADS_Maintenance.getConfirmedComponentCoverage(report, component.id)
            print(string.format("    %-34s status=%-18s covered=%s%s", component.id, tostring(statusId),
                covering ~= nil and tostring(covering.level) or "-",
                covering ~= nil and covering.freshness ~= nil and covering.freshness.stale and " stale" or ""))
        end
    end
    -- Components of the registry no zone covers would never be inspected by zones.
    for _, component in ipairs(ADS_Components.ORDERED_COMPONENTS) do
        if ADS_Maintenance.getInspectionZoneId(component.id) == nil then
            print("  WARNING: no zone covers component " .. component.id)
        end
    end
end

-- ----------------------------------------------------------
--                   TEST SERVICE HISTORY
-- ----------------------------------------------------------
-- ads_fillServiceLog builds a readable log for reviewing the log window. The
-- machine really ages between the visits and the works go through the workshop
-- procedures, so prices, readings and statuses agree with each other. Nothing
-- is charged. The final diagnosis leaves a fault, a worn part and a stressed
-- one, so every status is on screen.

local SERVICE_LOG_DEFAULT_VISITS, SERVICE_LOG_MAX_VISITS = 12, 40

local function randomRange(minimum, maximum)
    return minimum + math.random() * (maximum - minimum)
end

local function setServiceLogHours(vehicle, hours)
    -- The loading flag keeps a leased machine from being billed for the hours.
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        ADS_VehicleState.setTrackedOperatingTime(vehicle, hours * 3600000, true)
    else
        vehicle:setOperatingTime(hours * 3600000, true)
    end
end

local function wearServiceLogVehicle(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    for _, state in pairs(spec.components or {}) do
        if state.installed ~= false then
            state.resource = math.max(state.resource - randomRange(0.01, 0.07), 0.15)
            state.stress = math.min(state.stress + randomRange(0, 0.10), state.resource * 0.7)
        end
    end
    for key, state in pairs(spec.consumables or {}) do
        if type(state) == "table" and state.installed ~= false
            and ADS_Consumables.isConsumableApplicable(vehicle, key) then
            if state.level ~= nil then state.level = math.max(state.level - randomRange(0.12, 0.35), 0.3) end
            if state.quality ~= nil then state.quality = math.max(state.quality - randomRange(0.15, 0.40), 0.15) end
            if state.clogging ~= nil then state.clogging = math.min(state.clogging + randomRange(0.10, 0.35), 0.9) end
            if state.health ~= nil then state.health = math.max(state.health - randomRange(0.01, 0.06), 0.5) end
        end
    end
    ADS_Components.recalculateSystemResources(vehicle)
end

-- Installed components a workshop can do the operation on, the most worn first.
local function getServiceLogComponents(vehicle, ruleName)
    local result = {}
    for componentId, state in pairs(ADS_Maintenance.getVehicleSpec(vehicle).components or {}) do
        local definition = ADS_Components.getComponentDefinition(componentId)
        local workshop = definition ~= nil and definition.workshop or nil
        if state.installed ~= false and workshop ~= nil and workshop[ruleName] ~= false
            and (ruleName ~= "repairAllowed" or workshop.repairAllowed == true) then
            result[#result + 1] = {id = componentId, state = state}
        end
    end
    table.sort(result, function(first, second)
        if first.state.resource ~= second.state.resource then
            return first.state.resource < second.state.resource
        end
        return first.id < second.id
    end)
    return result
end

-- Adds a hidden fault that an inspection can find and a workshop can repair.
local function addServiceLogFault(vehicle)
    local repairable, faults = {}, {}
    for _, component in ipairs(getServiceLogComponents(vehicle, "repairAllowed")) do
        repairable[component.id] = component.state
    end
    for breakdownId, definition in pairs(ADS_VehiclePerformance.ConditionRegistry) do
        if definition.kind == ADS_VehiclePerformance.CONDITION_KINDS.COMPONENT
            and repairable[definition.componentId] ~= nil then
            faults[#faults + 1] = {id = breakdownId, componentId = definition.componentId}
        end
    end
    if #faults == 0 then return nil end
    table.sort(faults, function(first, second) return first.id < second.id end)
    local fault = faults[math.random(#faults)]
    -- A part below the repair limit could only be replaced.
    local state = repairable[fault.componentId]
    local repairLimit = tonumber(ADS_Config.MAINTENANCE.COMPONENT_MIN_REPAIR_RESOURCE) or 0.40
    state.resource = math.max(state.resource, repairLimit + 0.1)
    -- Restored rather than added: a new fault would play its sound now.
    ADS_VehiclePerformance.restoreComponentBreakdowns(vehicle, fault.componentId, {
        [fault.id] = {breakdownProgress = randomRange(0.3, 0.7), isVisible = false,
            isSelectedForRepair = true, componentId = fault.componentId}
    })
    return fault.componentId
end

local function getServiceLogPackage(vehicle, packageId, quality)
    if ADS_Maintenance.supportsServicePackages(vehicle) then
        return ADS_Maintenance.getServicePackageDescriptors(packageId, quality)
    end
    local types, result = ADS_Maintenance.PROCEDURE_TYPES, {}
    for _, key in ipairs(ADS_Consumables.IMPLEMENT_CONSUMABLE_KEYS) do
        local procedureType = types.REPLACE_CONSUMABLE
        if ADS_Consumables.LUBRICATION_KEYS[key] then
            procedureType = types.LUBRICATE
        elseif ADS_Consumables.FASTENERS_KEYS[key] then
            procedureType = types.TIGHTEN_FASTENERS
        elseif ADS_Consumables.FLUID_KEYS[key] then
            procedureType = types.REPLACE_FLUID
        end
        result[#result + 1] = {type = procedureType, targetId = key, consumableQuality = quality}
    end
    return result
end

-- Top-ups, greasing and tightening beside the machine, by the player or by the
-- hired worker. The worker also blows out the filter and the radiator.
local function recordServiceLogFieldWork(vehicle, isWorker)
    local types, count = ADS_Maintenance.PROCEDURE_TYPES, 0
    local function record(procedureType, key, tier, price, liters)
        if isWorker then
            ADS_Maintenance.recordWorkerService(vehicle, procedureType, key, tier, price)
        else
            ADS_Maintenance.recordManualService(vehicle, procedureType, key, tier, price, liters)
        end
        count = count + 1
    end
    local spec, keys = ADS_Maintenance.getVehicleSpec(vehicle), {}
    for key in pairs(spec.consumables or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local state = spec.consumables[key]
        if type(state) == "table" and state.level ~= nil and ADS_Consumables.isConsumableApplicable(vehicle, key) then
            local previousLevel = state.level
            if ADS_Consumables.LUBRICATION_KEYS[key] then
                if ADS_Consumables.lubricatePoint(vehicle, key) then
                    record(types.LUBRICATE, key, state.tier, randomRange(2, 8))
                end
            elseif ADS_Consumables.FASTENERS_KEYS[key] then
                if ADS_Consumables.tightenFasteners(vehicle, key) then
                    record(types.TIGHTEN_FASTENERS, key, nil, 0)
                end
            elseif ADS_Consumables.topUpFluid(vehicle, key, state.tier) then
                local liters = (state.level - previousLevel) * ADS_Consumables.getFluidCapacity(vehicle, key)
                record(types.TOP_UP_FLUID, key, state.tier,
                    liters * (ADS_Maintenance.getFluidPricePerLiter(key, state.tier) or 0), liters)
            end
        end
    end
    if isWorker and vehicle.spec_AdvancedDamageSystem ~= nil then
        for _, targetId in ipairs({"airFilter", "radiator"}) do
            record(ADS_Maintenance.BLOW_OUT_LOG_PROCEDURE_TYPE, targetId, nil, 0)
        end
    end
    return count
end

local function getServiceLogInspection(levelName)
    return {type = ADS_Maintenance.PROCEDURE_TYPES.INSPECTION,
        inspectionLevel = ADS_Maintenance.INSPECTION_LEVELS[levelName]}
end

local function recordServiceLogRepair(vehicle, levelName)
    local componentId = addServiceLogFault(vehicle)
    local works = {getServiceLogInspection(levelName)}
    if componentId ~= nil then
        works[2] = {type = ADS_Maintenance.PROCEDURE_TYPES.REPAIR_COMPONENT, targetId = componentId}
    end
    return ADS_Maintenance.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER, works)
end

local function recordServiceLogService(vehicle, packageId, quality, levelName)
    local works = getServiceLogPackage(vehicle, packageId, quality)
    if levelName ~= nil then table.insert(works, 1, getServiceLogInspection(levelName)) end
    local count = ADS_Maintenance.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER, works)
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        ADS_Maintenance.updateServiceInterval(vehicle, nil, false, true)
    end
    return count
end

local function recordServiceLogReplacement(vehicle, partTypes)
    local works = {getServiceLogInspection("COMPONENTS")}
    local components = getServiceLogComponents(vehicle, "replacementAllowed")
    for index, partType in ipairs(partTypes) do
        if components[index] ~= nil then
            works[#works + 1] = {type = ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT,
                targetId = components[index].id, partType = AdvancedDamageSystem.PART_TYPES[partType]}
        end
    end
    return ADS_Maintenance.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER, works)
end

-- The visits repeat in this order; the last one is always the diagnosis.
local SERVICE_LOG_VISITS = {
    function(vehicle) return recordServiceLogService(vehicle, "basic", "ORIGINAL") end,
    function(vehicle) return recordServiceLogFieldWork(vehicle, false) end,
    function(vehicle)
        local works = getServiceLogPackage(vehicle, "basic", "ORIGINAL")
        table.insert(works, 1, getServiceLogInspection("BREAKDOWNS"))
        return ADS_Maintenance.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.MOBILE, works)
    end,
    function(vehicle) return recordServiceLogRepair(vehicle, "CONSUMABLES") end,
    function(vehicle) return recordServiceLogFieldWork(vehicle, true) end,
    function(vehicle) return recordServiceLogService(vehicle, "seasonal", "ORIGINAL", "CONSUMABLES") end,
    function(vehicle) return recordServiceLogReplacement(vehicle, {"AFTERMARKET", "OEM"}) end,
    function(vehicle)
        return ADS_Maintenance.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER,
            {{type = ADS_Maintenance.PROCEDURE_TYPES.ADDITIONAL_WORK, targetId = "fullRepaint"}})
    end,
    function(vehicle) return recordServiceLogRepair(vehicle, "COMPONENTS") end,
    function(vehicle) return recordServiceLogReplacement(vehicle, {"PREMIUM", "USED"}) end,
    function(vehicle) return recordServiceLogService(vehicle, "full", "PREMIUM", "COMPONENTS") end
}

local function recordServiceLogDiagnosis(vehicle)
    local faultyId = addServiceLogFault(vehicle)
    local marked = 0
    for _, component in ipairs(getServiceLogComponents(vehicle, "replacementAllowed")) do
        if component.id ~= faultyId and marked < 2 then
            marked = marked + 1
            local state = component.state
            state.resource = marked == 1 and 0.12 or math.max(state.resource, 0.6)
            state.stress = state.resource * (marked == 1 and 0.3 or 0.9)
        end
    end
    ADS_Components.recalculateSystemResources(vehicle)
    return ADS_Maintenance.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER,
        {getServiceLogInspection("COMPONENTS")})
end

local function getServiceLogDate(monthsAgo)
    local environment = g_currentMission.environment
    local month = environment.currentYear * 12 + environment.currentPeriod - 1 - monthsAgo
    return {day = math.random(math.max(environment.daysPerPeriod or 1, 1)),
        month = month % 12 + 1, year = math.floor(month / 12)}
end

local function generateServiceLog(vehicle, visitCount)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    -- Unwritten parked wear belongs to the state before the generated history.
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        AdvancedDamageSystemImplement.flushInactiveSimulation(vehicle)
    else
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end

    -- Installed upgrades are states, not faults, and stay on the machine.
    local faultIds = {}
    for breakdownId in pairs(vehicle:getActiveBreakdowns() or {}) do
        if ADS_VehiclePerformance.isComponentBreakdown(breakdownId) then faultIds[#faultIds + 1] = breakdownId end
    end
    if #faultIds > 0 then vehicle:removeBreakdown(unpack(faultIds)) end
    for _, state in pairs(spec.components or {}) do
        if state.installed ~= false then
            state.resource, state.stress = randomRange(0.80, 1), randomRange(0, 0.10)
        end
    end
    ADS_Components.recalculateSystemResources(vehicle)

    local monthsAgo = {[visitCount] = 1}
    for index = visitCount - 1, 0, -1 do monthsAgo[index] = monthsAgo[index + 1] + math.random(1, 2) end
    ADS_Maintenance.runAtLogDate(getServiceLogDate(monthsAgo[0]), function()
        ADS_LogEntrySyncEvent.replaceOnClients(vehicle, ADS_Maintenance.resetLogWithBaseline(vehicle))
    end)

    local interval = ADS_Config.getConsumablesWearIntervalHours()
    local startHours = ADS_Utils.getOperatingHours(vehicle)
    local hours = startHours
    for index = 1, visitCount do
        hours = hours + interval * randomRange(0.6, 1.1)
        setServiceLogHours(vehicle, hours)
        wearServiceLogVehicle(vehicle)
        local visit = index == visitCount and recordServiceLogDiagnosis
            or SERVICE_LOG_VISITS[(index - 1) % #SERVICE_LOG_VISITS + 1]
        ADS_Maintenance.runAtLogDate(getServiceLogDate(monthsAgo[index]), function()
            -- A machine without the works of a visit is inspected instead.
            if visit(vehicle) == 0 then
                ADS_Maintenance.recordPastWorkOrder(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER,
                    {getServiceLogInspection("CONSUMABLES")})
            end
        end)
    end
    hours = hours + interval * randomRange(0.1, 0.3)
    setServiceLogHours(vehicle, hours)

    applyComponentConsoleChanges(vehicle, true)
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        applyConsumableConsoleChanges(vehicle)
        ADS_VehicleState.raiseDirty(vehicle)
    else
        ADS_Consumables.raiseDirty(vehicle)
    end
    ADS_Maintenance.raiseLifecycleDirtyFlags(vehicle)
    return hours - startHours, hours
end

function AdvancedDamageSystem.ConsoleCommands:fillServiceLog(rawArgs)
    local vehicle = self._overrideVehicle or findInspectionPointsVehicle(15)
    if vehicle == nil then
        print("ADS Error: Sit in an ADS machine or stand within 15 m of one.")
        return
    end
    if not g_currentMission:getIsServer() then
        ADS_ConsoleCommandEvent.sendToServer("fillServiceLog", rawArgs, nil, vehicle)
        return
    end

    local requested = parseArguments(rawArgs)[1]
    local visitCount = tonumber(requested or SERVICE_LOG_DEFAULT_VISITS)
    if visitCount == nil or visitCount < 1 or visitCount > SERVICE_LOG_MAX_VISITS then
        print(string.format("ADS Error: Usage: ads_fillServiceLog [visits 1-%d]", SERVICE_LOG_MAX_VISITS))
        return
    end
    visitCount = math.floor(visitCount)

    local name = getVehicleDisplayName(vehicle)
    if not ADS_Maintenance.isWorkshopVehicle(vehicle) then
        print(string.format("ADS Error: '%s' is excluded from ADS or attached as a header or front loader. Detach it first.", name))
        return
    elseif ADS_Maintenance.isVehicleSaleBlocked(vehicle) then
        print(string.format("ADS Error: '%s' is being serviced or inspected.", name))
        return
    elseif (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        or (ADS_RepairContracts ~= nil and ADS_RepairContracts.isContractVehicle(vehicle)) then
        print(string.format("ADS Error: '%s' is for sale or belongs to a repair contract.", name))
        return
    end

    local addedHours, hours = generateServiceLog(vehicle, visitCount)
    print(string.format("ADS: Replaced the service log of '%s' with %d test visits: +%.1f h, %.1f h in total.",
        name, visitCount, addedHours, hours))
    if self._overrideVehicle == nil and not ADS_Utils.isHeadlessServer()
        and g_gui ~= nil and not g_gui:getIsGuiVisible() then
        ADS_MaintenanceLogDialog.show(vehicle)
    end
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

addConsoleCommand("ads_reelTest", "Lay a visual cable on foot. Usage: ads_reelTest start [1-50 meters] | stop | resume | rewind | status | off", "reelTest", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_cableTest", "Visual cable prototype from a point in front of you to your hand. Usage: ads_cableTest [rope|coil|hose|off] [length] [red|black|yellow|blue] [diameterScale]", "cableTest", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_beltMeshInfo", "Lists the meshes nearby objects hand to tension belts. Usage: ads_beltMeshInfo [radius]", "beltMeshInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_previewPartsBoxes", "Creates S/M/L preview boxes beside the current vehicle. Usage: ads_previewPartsBoxes [componentId] [OEM|AFTERMARKET|PREMIUM|USED]", "previewPartsBoxes", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_spawnPartsBox", "Creates a real spare part for the current vehicle (free; carries the list price). Usage: ads_spawnPartsBox [componentId] [OEM|AFTERMARKET|PREMIUM|USED] [cost]", "spawnPartsBox", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_reservePartsBox", "Reserves the nearest parts box for a work order id of the nearest vehicle, or frees it. Usage: ads_reservePartsBox <orderId|clear>", "reservePartsBox", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_clearPartsBoxPreviews", "Removes only this farm's spare parts preview boxes.", "clearPartsBoxPreviews", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_usedFluids", "Waste drums: spawns a pallet beside you, fills the nearest one, collects litres next to the current vehicle as a drain would, or explains the spot search. Usage: ads_usedFluids [spawn [oil|coolant] [liters] | add <liters> | collect <motorOil|transmissionHydraulicOil|coolant> [liters] | probe]", "usedFluids", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_handoverInfo", "Logs nearby parts/waste handover state and mass on this client or host. Usage: ads_handoverInfo [radius]", "handoverInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_vehicleToolBox", "Tool box of the current or nearest vehicle: slots, stored items, what you hold and why it is refused; drop puts everything beside the vehicle. Usage: ads_vehicleToolBox [info|drop]", "vehicleToolBox", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_inspectionZones", "Impact wrench inspection zones of the current or nearest vehicle: components, scan times, depth availability and confirmed status; draw shows the zone points; scan records a zone at once (host). Usage: ads_inspectionZones [info|draw on|draw off|scan <zoneId|all> [1|2|3] [componentCount]]", "inspectionZones", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_spawn", "Spawns temporary shop vehicles for testing and shows their service points. " .. SPAWN_USAGE, "spawnTestVehicle", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_room", "Install a server heater or run the separate local heater test. Usage: " .. ROOM_USAGE, "room", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_inspectionPoints", "Lists where the manual inspection points sit (source, coordinates, shifts) or draws them as gizmos. Usage: ads_inspectionPoints [info|draw on|draw off]", "inspectionPoints", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_pointEditor", "Opens a temporary service-point editor for the current or nearest ADS vehicle.", "pointEditor", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_testLab", "Opens the ADS Test Lab for the current or nearest machine (admin only).", "testLab", AdvancedDamageSystem.ConsoleCommands)

addConsoleCommand("ads_setCondition", "Sets resource for all installed components. Usage: ads_setCondition [0.0-1.0]", "setCondition", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_aiWorker", "Hired-worker shift rules of the current vehicle: what self-service would do and why the worker would refuse; service applies self-service now. Usage: ads_aiWorker [status|service]", "aiWorker", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_blockHeater", "Host test supply for a fitted engine block heater. Usage: ads_blockHeater [on|off|status]", "blockHeater", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_generatorLoad", "Host preview of connected loads and estimated DG7500 fuel use. No fuel is consumed.", "generatorLoad", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_electricity", "Host grid load, monthly energy and cost by tariff, and lifetime kWh per farm.", "electricity", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_starterTrace", "Logs starter attempts, motor state changes and starter wear of the current vehicle (on), every vehicle (all) or stops (off). Usage: ads_starterTrace [on|all|off]", "starterTrace", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_startDebug", "Host HUD for diesel cranking, last attempt and combustion after starting. Usage: ads_startDebug [on|off]", "startDebug", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_startSim", "Physical diesel start bench. Usage: ads_startSim cold -20 soc=60 injector=40 | repeat | status | reset | help", "startSim", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_startTest", "Preview diesel starting faults in the current cab. Usage: ads_startTest soc <0-100> [seconds] | air+injector [seconds] [engineC] | clicks | stall | depleted | help | status | reset", "startTest", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_reverseFan","Starts, stops or shows the reversible-fan blow-out of the installed upgrade. Usage: ads_reverseFan [start|stop|status]", "reverseFan", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setComponentResource", "Sets component resource. Usage: ads_setComponentResource [componentId] [0.0-1.0]", "setComponentResource", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setComponentStress", "Sets component stress. Usage: ads_setComponentStress [componentId] [>=0.0]", "setComponentStress", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setComponentDefect", "Marks the installed part of a component as defective. Usage: ads_setComponentDefect [componentId] [true|false]", "setComponentDefect", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_dealerQueueInfo", "Prints the current dealer queue for work and inspections.", "dealerQueueInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_ownWorkshop", "Own workshop upgrades of the farm of the current vehicle. Usage: ads_ownWorkshop [info | hire|train|fire <mechanic|diagnostician|receptionist|storekeeper|bodyworker> | buy|sell <lift|crane|diagnosticBench|partsStorage|paintBooth> | cancel <planId> | finish | pay]", "ownWorkshop", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_staffProvider", "Test the external staff API without editing Contractor. Usage: ads_staffProvider [info | set <role> <level> [status] [name...] | remove <role> | clear | stop]", "staffProvider", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_warrantyInfo", "Prints the warranty record of the current vehicle.", "warrantyInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_contract", "Repair contract of the current vehicle (The Contractor API). Usage: ads_contract [status | prepare <breakdown|repair|maintenance> [severity 1-3] [player|mobile] [seed] | release | clear (contract off, vehicle as new)]", "contract", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_randomizeComponents", "Randomizes resource and stress for all installed components.", "randomizeComponents", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_randomizeConsumables", "Randomizes all consumable state values.", "randomizeConsumables", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_resetVehicle", "Resets vehicle state.", "resetVehicle", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_previewWelcome", "Previews the first-run dialog without changing settings or vehicles.", "previewWelcome", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_reinitializeVehicle", "Generates ownership history and resets the log. Usage: ads_reinitializeVehicle [random|normal|careful|economical|neglected] [seed]", "reinitializeVehicle", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_fillServiceLog", "Test tool: replaces the service log of the current or nearest machine with a generated history, adds operating hours, wears components and opens the log. Usage: ads_fillServiceLog [visits 1-40]", "fillServiceLog", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_getDebugVehicleInfo", "Vehicle debug info", "getDebugVehicleInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_vehicleSetup", "Vehicle setup of the current vehicle's model: default and effective construction values with sources; set/reset change the model (admin, engine off). Usage: ads_vehicleSetup [open | info [tab|text] | set <field> <value|clear> | reset | list | export]", "vehicleSetup", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_tyreInfo", "Prints wheel mounts and tyre assets of the current ADS vehicle. Usage: ads_tyreInfo [label]", "tyreInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_vehicleProfileInfo", "Prints construction features, catalog identity, configurations and resolution sources.", "vehicleProfileInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_harvestInfo", "Prints harvest profile and cached drive/crop/unloading activity on the host.", "harvestInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_hydraulicInfo", "Prints implement hydraulic strokes, their command source, the stroke guard and hydraulic heat on the host.", "hydraulicInfo", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_hydraulicSim", "Hydraulic pump/consumer simulation on the host: data sources, circuit state, transient manual values. Usage: ads_hydraulicSim [info | set <field> <value|clear> [implementIndex] | reset]", "hydraulicSim", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_hydraulicAutoThrottle", "Transient hydraulic auto-throttle test mode on the host. Usage: ads_hydraulicAutoThrottle [info | on | off | proportional | stepped | reset]", "hydraulicAutoThrottle", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_shopVehicleKeys", "Writes shop vehicle catalog keys, categories and names to ads_shopVehicleKeys.tsv in the mod folder. Usage: ads_shopVehicleKeys [category or key part]", "shopVehicleKeys", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setDirtAmount", "Sets vehicle dirt amount. Usage: ads_setDirtAmount [0.0-1.0]", "setDirtAmount", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setFuelLevel", "Sets vehicle fuel level. Usage: ads_setFuelLevel [0.0-1.0 or 0..100]", "setFuelLevel", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setHorsePower", "Sets horsepower on current vehicle. Usage: ads_setHorsePower [hp]", "setHorsePower", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setOperatingTime", "Sets operating time on current vehicle. Usage: ads_setOperatingTime [hours]", "setOperatingTime", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setPlowMaxForce", "Sets maxForce on selected/attached plow. Usage: ads_setPlowMaxForce [kN]", "setPlowMaxForce", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setExcluded", "Excludes or includes the current vehicle in ADS. Usage: ads_setExcluded <true|false>", "setExcluded", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_debug", "Enables or disables ADS debug.", "debug", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_toggleSpeedMeter", "Toggle the stock and era-specific ADS speedometers until you exit the vehicle.", "toggleSpeedMeter", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_nextDashboardEra", "Preview the next dashboard, speedometer and lights until exit. Usage: ads_nextDashboardEra [reset]", "nextDashboardEra", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setConfigVar", "Sets ADS_Config variable. Usage: ads_setConfigVar <path> <value>", "setConfigVar", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setSpecVar", "Sets ADS specialization variable on current vehicle. Usage: ads_setSpecVar <path> <value>", "setSpecVar", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_printSpecVar", "Prints ADS specialization variable on current vehicle. Usage: ads_printSpecVar <path>", "printSpecVar", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_breakdownsList", "Lists all component breakdown short IDs and names.", "breakdownsList", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_effectsList", "Lists all effect short IDs, names and parameters.", "effectsList", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_workEquipmentDrift", "Prints boom payload, holding threshold and passive drift speed.", "workEquipmentDrift", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_hitchLoad", "Prints how the mass of each attached implement splits between its hitch and its own wheels, with lift load and tyre loads.", "hitchLoad", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_hitchHoldDrift", "Prints rear hitch load, holding threshold and actual support wheel contact.", "hitchHoldDrift", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_addBreakdown", "Adds a breakdown or runtime state. Usage: ads_addBreakdown <shortId|name> [progress]", "addBreakdown", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_addEffect", "Adds a debug effect. Usage: ads_addEffect <shortId|name> <value> [parameters ...]", "addEffect", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_removeEffect", "Removes a debug effect. Usage: ads_removeEffect <shortId|name>", "removeEffect", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_implAddEffect", "Adds a debug effect to an attached implement. Usage: ads_implAddEffect <implIndex> <shortId|name> <value> [param=val ...]", "implAddEffect", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_implRemoveEffect", "Removes a debug effect (or all) from an attached implement. Usage: ads_implRemoveEffect <implIndex> <shortId|name|all>", "implRemoveEffect", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_implEffects", "Lists attached ADS implements, breakdowns, debug effects and front loader components.", "implEffects", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_stoneImpact", "Previews a stone impact locally on an attached implement. Usage: ads_stoneImpact <1|2|3> [implIndex]", "stoneImpact", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_turnCreak", "Previews a soil-turn creak or shows its current input. Usage: ads_turnCreak <info|1|2|3|4> [implIndex]", "turnCreak", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_implSetComponentResource", "Sets component resource on an attached implement. Usage: ads_implSetComponentResource <implIndex> <componentId> <0.0-1.0>", "implSetComponentResource", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_implAddBreakdown", "Adds a breakdown to an attached implement. Usage: ads_implAddBreakdown <implIndex> <shortId|name> [0.0-1.0]", "implAddBreakdown", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_implRemoveBreakdown", "Removes a breakdown (or all) from an attached implement. Usage: ads_implRemoveBreakdown <implIndex> [shortId|name]", "implRemoveBreakdown", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_implSetBreakdownProgress", "Sets breakdown progress on an attached implement. Usage: ads_implSetBreakdownProgress <implIndex> [shortId|name] <0.0-1.0>", "implSetBreakdownProgress", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_removeBreakdown", "Removes a breakdown, or all breakdowns without an argument. Usage: ads_removeBreakdown [shortId|name]", "removeBreakdown", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_setBreakdownProgress", "Sets active breakdown progress. Usage: ads_setBreakdownProgress [shortId|name] <0.0-1.0>", "setBreakdownProgress", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_startService", "Starts service. Usage: ads_startService <type> [count]", "startMaintance", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_finishService", "Instantly finishes current service.", "finishMaintance", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_getServiceState", "Prints current service/workshop state variables.", "getServiceState", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_showServiceLog", "Shows service log. Usage: ads_showServiceLog [index]", "showServiceLog", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_workshopContext", "Prints the resolved workshop context for the current vehicle. Usage: ads_workshopContext [type]", "workshopContext", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_selfRepair", "Opens the self-service workshop window for the current vehicle.", "selfRepair", AdvancedDamageSystem.ConsoleCommands)
addConsoleCommand("ads_workshopState", "Prints the registered workshop state modules and the records of the current farm and vehicle.", "workshopState", AdvancedDamageSystem.ConsoleCommands)
