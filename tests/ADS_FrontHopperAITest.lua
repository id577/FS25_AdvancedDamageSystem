-- Front hopper delivery failures are handled only by the seeder using that source.
-- Run: python tests/run_tests.py ADS_FrontHopperAITest.lua

local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

function Class(class, base)
    setmetatable(class, {__index = base})
    return {__index = class}
end

AIMessage = {new = function(mt) return setmetatable({}, mt) end}
AIMessageErrorVehicleBroken = {new = function() return "vehicle broken" end}

local warnings, sideNotifications = {}, {}
local warningsEnabled = true
local translations = {
    ads_front_hopper_seed_delivery_failed = "Seed delivery stopped at %s (%s).",
    ads_front_hopper_fertilizer_delivery_failed = "Fertilizer delivery stopped at %s (%s).",
    ads_ai_front_hopper_seed_delivery_failed = "AI worker %s stopped because the front hopper cannot deliver seed.",
    ads_ai_front_hopper_fertilizer_delivery_failed =
        "AI worker %s stopped because the front hopper cannot deliver fertilizer.",
    ads_implement_work_missing_component = "Missing %s",
    seedMeter = "Metering unit"
}
g_i18n = {getText = function(_, key) return translations[key] or key end}
g_currentMission = {
    getFarmId = function() return 1 end,
    hud = {addSideNotification = function(_, _, text) table.insert(sideNotifications, text) end},
    showBlinkingWarning = function(_, text) table.insert(warnings, text) end
}
AdvancedDamageSystem = {getWarningMessagesEnabled = function() return warningsEnabled end}

local orderedComponents = {{id = "seedMeter"}, {id = "implementRunningGear"}, {id = "implementPtoDrive"}}
ADS_Components = {
    ORDERED_COMPONENTS = orderedComponents,
    getComponentDefinition = function(id) return {name = id} end,
    getComponentState = function(vehicle, id) return vehicle.spec_AdvancedDamageSystemImplement.components[id] end,
    getFirstDismantledComponent = function(vehicle)
        for _, definition in ipairs(orderedComponents) do
            local state = vehicle.spec_AdvancedDamageSystemImplement.components[definition.id]
            if state ~= nil and state.installed == false then return definition.id end
        end
        return nil
    end,
    hasDismantledComponent = function(vehicle)
        return ADS_Components.getFirstDismantledComponent(vehicle) ~= nil
    end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_AIWorker.lua")

local performance = ADS_VehiclePerformance
local tractor = {
    isServer = true,
    spec_AdvancedDamageSystem = {},
    aiActive = true,
    autoDriveActive = true,
    stopCurrentAIJob = function(self, message) self.aiActive, self.aiMessage = false, message end,
    stopAutoDrive = function(self) self.autoDriveActive = false end,
    getIsAIActive = function(self) return self.aiActive end,
    getIsActiveForInput = function(self) return g_currentMission.controlledVehicle == self end
}
tractor.ad = {stateModule = {isActive = function() return tractor.autoDriveActive end}}
local hopper = {
    isServer = true,
    isClient = true,
    spec_AdvancedDamageSystemImplement = {
        components = {seedMeter = {}, implementRunningGear = {}, implementPtoDrive = {}},
        activeBreakdowns = {},
        implementCapabilities = {seeding = {isFrontHopper = true}}
    },
    getRootVehicle = function() return tractor end,
    getFullName = function() return "FTender 2200" end
}
local drill = {isClient = true, getRootVehicle = function() return tractor end}
tractor.spec_attacherJoints = {attachedImplements = {{object = hopper}, {object = drill}}}
local hopperSpec = hopper.spec_AdvancedDamageSystemImplement

local deliveryFailures = {
    SEED_METER_FAILURE = "seedMeter",
    SEED_MECHANICAL_METER_DRIVE_FAILURE = "seedMechanicalMeterDrive",
    SEED_ELECTRIC_METER_DRIVE_FAILURE = "seedElectricMeterDrive",
    SEED_HYDRAULIC_METER_DRIVE_FAILURE = "seedHydraulicMeterDrive",
    SEED_MECHANICAL_FAN_FAILURE = "seedMechanicalFan",
    SEED_HYDRAULIC_FAN_FAILURE = "seedHydraulicFan"
}
for breakdownId, componentId in pairs(deliveryFailures) do
    equal(performance.isFrontHopperDeliveryComponent(componentId), true, "delivery part " .. componentId)
    -- Older state can carry a condition ID without an explicit component ID.
    hopperSpec.activeBreakdowns = {[breakdownId] = {breakdownProgress = 1}}
    hopperSpec.resolvedEffectCache = nil
    performance.syncDisableAiWorkers(tractor)
    performance.syncDisableAiWorkersForImplement(hopper)
    equal(tractor.aiActive, true, "attachment alone leaves an AI job active for " .. breakdownId)
    equal(tractor.autoDriveActive, true, "attachment alone leaves AutoDrive active for " .. breakdownId)
    equal(performance.getImplementWarningMessage(tractor), nil, "no generic warning for " .. breakdownId)
    performance.syncImplementNotifications(hopper, false)
    equal(#sideNotifications, 0, "no generic side notification for " .. breakdownId)
end

hopperSpec.activeBreakdowns = {}
hopperSpec.resolvedEffectCache = nil
hopperSpec.components.seedMeter.installed = false
equal(performance.getMissingFrontHopperComponent(hopper), "seedMeter", "expose missing delivery part to the seeder")
equal(performance.getImplementDismantledWorkWarning(hopper), nil, "remaining work does not require the hopper meter")
equal(performance.hasImplementDismantledWorkBlock(hopper), false, "missing hopper meter leaves other work available")
equal(performance.getImplementDismantledBlockWarning(hopper), nil, "no generic warning for missing hopper meter")
performance.syncDisableAiWorkers(tractor)
performance.syncDisableAiWorkersForImplement(hopper)
equal(tractor.aiActive, true, "missing hopper meter does not stop unrelated AI")
equal(tractor.autoDriveActive, true, "missing hopper meter does not stop AutoDrive")

hopperSpec.components.implementPtoDrive.installed = false
local _, missingComponent = performance.getImplementDismantledBlockWarning(hopper)
equal(missingComponent, "implementPtoDrive", "a separate missing part remains visible after a missing meter")
performance.syncDisableAiWorkers(tractor)
equal(tractor.aiMessage, "vehicle broken", "unrelated removed part retains generic AI stop")
equal(tractor.autoDriveActive, false, "unrelated removed part retains AutoDrive stop")
hopperSpec.components.implementPtoDrive.installed = true
hopperSpec.components.seedMeter.installed = true
hopperSpec.components.implementRunningGear.installed = false
equal(performance.hasImplementDismantledAttachBlock(hopper), true, "running gear still blocks attachment")
hopperSpec.components.implementRunningGear.installed = true

hopperSpec.activeBreakdowns = {
    SEED_METER_FAILURE = {breakdownProgress = 1},
    IMPLEMENT_HYDRAULIC_HOSES_FAILURE = {breakdownProgress = 1}
}
hopperSpec.resolvedEffectCache = nil
equal(performance.getImplementWarningMessage(tractor), "ads_breakdowns_hydraulic_hose_burst_message",
    "unrelated critical failure remains visible alongside delivery failure")
tractor.aiActive, tractor.autoDriveActive = true, true
performance.syncDisableAiWorkersForImplement(hopper)
equal(tractor.aiActive, false, "unrelated critical failure still stops AI")
equal(tractor.autoDriveActive, false, "unrelated critical failure still stops AutoDrive")

hopperSpec.activeBreakdowns.IMPLEMENT_HYDRAULIC_HOSES_FAILURE = nil
hopperSpec.debugEffects = {IMPLEMENT_WORK_AREA_SKIP = {value = 0.8, message = "independent warning", disableAi = true}}
hopperSpec.resolvedEffectCache = nil
equal(performance.getImplementWarningMessage(tractor), "independent warning",
    "delivery fault does not hide an independent response on the same effect channel")
tractor.aiActive = true
performance.syncDisableAiWorkers(tractor)
equal(tractor.aiActive, false, "independent AI stop on the same effect channel is preserved")
hopperSpec.debugEffects = nil
hopperSpec.resolvedEffectCache = nil
hopperSpec.implementCapabilities.seeding.isFrontHopper = false
equal(performance.getImplementWarningMessage(tractor), "ads_breakdowns_seed_meter_jammed_message",
    "integrated seeder keeps its generic delivery warning")
tractor.aiActive = true
performance.syncDisableAiWorkers(tractor)
equal(tractor.aiActive, false, "integrated seeder delivery breakdown still stops AI")
hopperSpec.components.seedMeter.installed = false
equal(performance.hasImplementDismantledWorkBlock(hopper), true, "missing meter blocks an integrated seeder")
hopperSpec.components.seedMeter.installed = true
hopperSpec.implementCapabilities.seeding.isFrontHopper = true

local registered, indexes = {}, {}
g_currentMission.aiMessageManager = {
    nameToIndex = indexes,
    registerMessage = function(_, name, class)
        indexes[name] = #registered + 1
        table.insert(registered, class)
    end
}
ADS_AIWorker.installMissionHooks()
ADS_AIWorker.installMissionHooks()
equal(#registered, 4, "all AI messages are registered once")

for _, isFertilizer in ipairs({false, true}) do
    tractor.aiActive, tractor.autoDriveActive = true, true
    local product = isFertilizer and "fertilizer" or "seed"
    local name = "ADS_ERROR_FRONT_HOPPER_" .. product:upper() .. "_DELIVERY"
    equal(performance.stopFrontHopperWorker(drill, hopper, isFertilizer, "seedMeter"), true,
        "selected source can stop a seeding AI job")
    equal(tractor.aiActive, false, "seeding AI job stopped")
    equal(tractor.autoDriveActive, true, "source-specific stop leaves AutoDrive alone")
    local receiverMessage = registered[indexes[name]].new()
    equal(getmetatable(tractor.aiMessage), getmetatable(receiverMessage), "native event identifies AI message class")
    equal(string.format(receiverMessage:getI18NText(), "A"),
        "AI worker A stopped because the front hopper cannot deliver " .. product .. ".",
        "receiving peer formats AI job stop reason")
end

tractor.isServer, tractor.aiActive = false, true
equal(performance.stopFrontHopperWorker(drill, hopper, false, "seedMeter"), false, "client cannot stop AI")
equal(tractor.aiActive, true, "client leaves AI running")

performance.notifyFrontHopperFailure(drill, hopper, false, "seedMeter")
equal(#warnings, 0, "no local warning for an unoccupied vehicle")
g_currentMission.controlledVehicle = tractor
performance.notifyFrontHopperFailure(drill, hopper, false, "seedMeter")
equal(warnings[1], "Seed delivery stopped at FTender 2200 (Metering unit).", "driver sees source and component")
tractor.isServer = true
performance.notifyFrontHopperFailure(drill, hopper, true, "seedMeter")
equal(warnings[2], "Fertilizer delivery stopped at FTender 2200 (Metering unit).", "listen host sees fertilizer warning")
g_isDedicatedServer = true
performance.notifyFrontHopperFailure(drill, hopper, true, "seedMeter")
equal(#warnings, 2, "dedicated host performs no presentation")
g_isDedicatedServer = false
warningsEnabled = false
performance.notifyFrontHopperFailure(drill, hopper, true, "seedMeter")
equal(#warnings, 2, "driver's warning setting is respected")

print(string.format("ADS_FrontHopperAITest passed (%d checks)", checks))
