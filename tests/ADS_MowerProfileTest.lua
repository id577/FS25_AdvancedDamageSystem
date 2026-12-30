-- Stock and custom mower construction, independent ownership, wear, failures and job control.
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory, g_currentModName = "", "FS25_AdvancedDamageSystem"
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {time = 1000}
AttacherJoints = {JOINTTYPE_CUTTER = 3, JOINTTYPE_CUTTERHARVESTER = 4}
Logging = {warning = function() end}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_ImplementSpecialization.lua")
WorkAreaType = {MOWER = 1, AUXILIARY = 2}
g_i18n = {getText = function(_, key) return key end}
local P, L = ADS_VehiclePerformance, ADS_Consumables
local C, F, S = ADS_Components, ADS_Factors, ADS_ImplementState

local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function mower(path, tractor, powered, xml)
    local spec = {}
    local area = {index = 1, type = WorkAreaType.MOWER, workWidth = 3}
    local v = {
        configFileName = "data/vehicles/" .. path .. ".xml",
        xmlFile = xml,
        type = {name = powered and "selfPropelledMower" or "mower"},
        spec_mower = {workAreas = {area}}, spec_workArea = {workAreas = {area}},
        isServer = true, speed = 0, speedLimit = 20, attacher = tractor,
        getName = function(self) return self.configFileName end,
        getBrand = function() return 1 end,
        getIsTurnedOn = function(self) return self.on == true end,
        setIsTurnedOn = function(self, on) self.on = on end,
        getIsLowered = function(self) return self.lowered == true end,
        getIsUnfolded = function(self) return not self.folded end,
        getAttacherVehicle = function(self) return self.attacher end,
        getRootVehicle = function(self) return self.attacher or self end,
        getLastSpeed = function(self) return self.speed end,
        getRawSpeedLimit = function(self) return self.speedLimit end,
        getIsADSImplementExcluded = function() return spec.isExcludedByPlayer end,
        getIsADSExcluded = function() return spec.isExcludedByPlayer end,
        getIsMotorStarted = function() return true end,
        addBreakdown = P.addBreakdown, hasBreakdown = P.hasBreakdown, getActiveBreakdowns = P.getActiveBreakdowns
    }
    if powered then
        v.spec_motorized, v.spec_enterable, v.spec_AdvancedDamageSystem = {}, {}, spec
        AdvancedDamageSystem.initializeVehicleCapabilities(v)
        L.initializeState(v)
    else
        v.spec_AdvancedDamageSystemImplement = spec
        v.spec_attachable = {inputAttacherJoints = {{jointType = 1}}}
        S.initializeState(v)
        ADS_VehicleProfile.resolveImplementProfile(v)
        S.detectCapabilities(v)
        L.initializeImplementState(v)
    end
    C.initializeState(v)
    C.initializeFromOperatingHours(v, 0)
    return v, spec, ADS_Mowers.getProfile(v)
end

for _, id in ipairs({"mowerBar", "mowerKnife", "mowerDrive", "mowerMerger", "mowerConditioner", "mowerSuspension"}) do
    local path = "images/icons/service/components/" .. id .. ".dds"
    equal(C.getComponentIconPath(id), path, "component art")
    local file = assert(io.open(path, "rb"))
    equal(file:read(4), "DDS ", "component texture")
    file:close()
end

local tractor = {
    spec_AdvancedDamageSystem = {components = {}, consumables = {}}, spec_motorized = {},
    getIsMotorStarted = function() return true end,
    getIsAIActive = function(self) return self.ai end,
    getIsFieldWorkActive = function(self) return self.field end,
    getIsCpFieldWorkActive = function(self) return self.cp end,
    stopCurrentAIJob = function(self) self.ai = false end
}
local frontPath, rearPath = "kuhn/gmd3123F/gmd3123F", "samasz/kdd941STH/kdd941STH"
local poweredPath = "krone/bigM450/bigM450"
for _, model in ipairs({
    {frontPath}, {"kuhn/gmd8730/gmd8730"}, {"samasz/kdf341S/kdf341S", true},
    {"samasz/xt390/xt390"}, {rearPath, true, true}, {"elho/duett7300/duett7300", true},
    {"vermeer/tm1410/tm1410", false, false, true}, {poweredPath, true, true}
}) do
    local path = model[1]
    local powered = path == poweredPath
    local v, spec, profile = mower(path, tractor, powered)
    assert(profile and profile.kind == "disc", path)
    local parts = spec.components
    for id, installed in pairs({
        mowerDrive = true, mowerBar = true, mowerKnife = false, mowerSuspension = powered,
        mowerConditioner = model[2] == true, mowerMerger = model[3] == true,
        implementFrame = not powered, implementRunningGear = model[4] == true,
        headerDrive = false, headerFeed = false
    }) do
        equal(parts[id] ~= nil, installed, path .. " " .. id)
    end
    equal(profile.hasOwnHydraulicDrive, path == rearPath, path .. " isolated drive")
    assert(L.getConsumableState(v, "gearOil"))
    if not powered then
        equal(S.isStandaloneServiceImplement(v), true, path .. " remains independent")
        equal(ADS_Headers.getProfile(v), nil, path .. " header detection")
        v.attacher = nil
        equal(S.isStandaloneServiceImplement(v), true, path .. " detached service")
    end
end

-- The profile requires real mowing areas. A cutter, a hand tool and
-- a configuration which only keeps auxiliary drops must not acquire parts.
local V = ADS_VehicleProfile
equal(V.detectMowerProfile({spec_cutter = {}}), nil, "swather header")
local auxiliary = {spec_mower = {}, spec_workArea = {workAreas = {{type = 2}}}}
equal(V.detectMowerProfile(auxiliary), nil, "drop areas only")
auxiliary.spec_pushHandTool, auxiliary.spec_workArea.workAreas[1].type = {}, 1
equal(V.detectMowerProfile(auxiliary), nil, "walk-behind mower")
local options = {
    ["vehicle.advancedDamageSystem.mower#kind"] = "sickle",
    ["vehicle.advancedDamageSystem.mower#hasJoints"] = false,
    ["vehicle.advancedDamageSystem.mower#hasChains"] = true
}
local custom, customState = mower("custom/sickle", tractor, false,
    {getValue = function(_, key, default) if options[key] ~= nil then return options[key] end return default end})
assert(customState.components.mowerKnife and not customState.components.mowerBar)
equal(L.isConsumableApplicable(custom, "implementJointLubrication"), false, "joint override")
equal(L.isConsumableApplicable(custom, "implementChainLubrication"), true, "chain override")
equal(L.isConsumableApplicable(custom, "gearOil"), false, "no invented gearbox")
local function setup(v)
    local result = {}
    for _, row in ipairs(ADS_VehicleSetup.getFieldStates(v)) do
        assert(result[row.path] == nil, row.path)
        result[row.path] = row.value
    end
    return result
end
local customFields = setup(custom)
equal(customFields["mower.kind"], "sickle", "XML construction")
equal(customFields["mower.hydraulicOilLiters"], 0, "inactive reservoir default")
equal(customFields["mower.hasHydraulicFilter"], false, "inactive filter default")
equal(customFields["header.kind"], nil, "no header options")
local front, fs = mower(frontPath, tractor)
local rear, rs = mower(rearPath, tractor)
tractor.spec_attacherJoints = {attachedImplements = {{object = front}, {object = rear}}}
equal(ADS_Maintenance.getWorkshopHeader(tractor), nil, "no common workshop order")
equal(S.getAttachedFrontLoader(tractor), nil, "no loader service link")
equal(setup(rear)["mower.hydraulicOilLiters"], 33, "catalog oil capacity")
equal(rs.consumables.hydraulicOil ~= nil, true, "conveyor reservoir")
equal(rs.consumables.hydraulicOilFilter ~= nil, true, "conveyor filter")
equal(fs.consumables.hydraulicOil, nil, "tractor supplied lift only")
local function step(v, dt, load)
    g_currentMission.time = g_currentMission.time + dt
    local state = v.spec_mower.adsMowerState or {}
    v.spec_mower.adsMowerState = state
    state.sampleTime, state.load = g_currentMission.time, load
    S.updateHitchContext(v)
    S.updateOperatingState(v)
    F.updateImplement(v, dt, false)
    C.update(v, dt, {inactive = false})
end
front.on, rear.on, rear.speed = true, true, 30
local area = rear.spec_mower.workAreas[1]
area.dropWindrow, area.dropAreaIndex = true, 3
rear.spec_workArea.workAreas = {area, {type = 2}, {type = 2}}
rear.spec_workMode = {state = 2, workModes = {
    {name = "action_workMode_broad", workAreas = {{workAreaIndex = 1, dropAreaIndex = 2}}},
    {name = "swath", workAreas = {{workAreaIndex = 1, dropAreaIndex = 3}}}
}}
rs.consumables.hydraulicOil.quality, rs.consumables.gearOil.quality = 0.1, 0.1
step(rear, 250, 1)
equal(rs.operatingState.mowerDriveActive, true, "drive")
equal(rs.operatingState.mowerLoad, 1, "full throughput")
assert(F.get(rear, "implementWorkOverspeed") > 0)
assert(F.get(rear, "mowerMergerHydraulicLubricationDeficit") > 0)
assert(F.get(rear, "gearOilLubricationDeficit") > 0)
assert(C.isComponentActive(rear, "mowerMerger"))
rear.spec_workMode.state = 1
step(rear, 250, 0)
equal(F.get(rear, "mowerMergerHydraulicLubricationDeficit"), 0, "inactive belts")
equal(C.isComponentIdle(rear, "mowerBar"), true, "spinning empty")
equal(C.isComponentIdle(rear, "mowerMerger"), false, "broad discharge")
step(rear, 250, 1)
rear.attacher = nil
ADS_Mowers.resetActivity(rear)
equal(ADS_Mowers.getActivity(rear), false, "detached with stale turn-on state")
rear.attacher = tractor
local _, newLoad = ADS_Mowers.getActivity(rear)
equal(newLoad, 0, "cut sample cleared for new carrier")
rear.on = false
step(rear, 250, 0)
equal(C.isComponentIdle(rear, "mowerDrive"), false, "transport")

front:addBreakdown("MOWER_DRIVE_FAILURE", {breakdownProgress = 0.75})
local function limit(speed)
    return AdvancedDamageSystemImplement.getSpeedLimit(front, function() return speed, true end, true)
end
assert(limit(20) < 20 and limit(20) > 8)
equal(limit(8), 8, "downstream limit applied once")
P.removeBreakdown(front, "MOWER_DRIVE_FAILURE")
equal(limit(20), 20, "repaired speed")
front:addBreakdown("MOWER_BAR_FAILURE", {breakdownProgress = 0.99999})
local copy, cs = mower(frontPath, tractor)
P.deserializeImplementState(copy, P.serializeImplementState(fs))
equal(ADS_Mowers.isBlocked(copy), false, "network rounding does not jam the machine")
assert(P.resolveEffect(copy, "MOWER_CUT_FAILURE").value > 0.99)
cs.adsDirtyFlag_effects, copy.sent = 1, 0
copy.raiseDirtyFlags = function(self, flag) equal(flag, 1, "mower effect group") self.sent = self.sent + 1 end
local fault = cs.activeBreakdowns.MOWER_BAR_FAILURE
for _, threshold in ipairs({0.05, 0.25, 0.75, 1}) do
    fault.breakdownProgress = threshold - 0.00001
    P.initializeSyncState(copy)
    local before = copy.sent
    for _ = 1, 100 do P.markDirty(copy) end
    equal(copy.sent, before, "no duplicate packets")
    fault.breakdownProgress = threshold
    P.markDirty(copy)
    equal(copy.sent, before + 1, "notify transition " .. threshold)
end
P.setBreakdownProgress(front, "MOWER_BAR_FAILURE", 1, true)
equal(ADS_Mowers.isBlocked(front), true, "jam")
rear.on, tractor.ai, tractor.field = true, true, true
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, false, "stop active job")
equal(front.on, false, "stop broken deck")
equal(ADS_Mowers.getWorkingWarning(front), "ads_mower_work_blocked", "operator sees jam after stop")
g_currentMission.time = g_currentMission.time + 1200
equal(ADS_Mowers.getWorkingWarning(front), nil, "no persistent warning while parked")
equal(rear.on, true, "rear mower still available")
equal(ADS_Mowers.isBlocked(rear), false, "independent failure")
tractor.ai, front.folded, front.lowered = true, true, true
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, true, "stowed tool does not prevent other work")
front.folded, tractor.field, tractor.cp = false, false, true
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, false, "lowered mower blocks CP pass")
tractor.ai, tractor.ad = true, {stateModule = {isActive = function() return true end}}
P.syncDisableAiWorkersForImplement(front)
equal(tractor.ai, true, "AutoDrive transfer")
P.removeBreakdown(front, "MOWER_BAR_FAILURE")
equal(ADS_Mowers.isBlocked(front), false, "repair restores work")

local big, bs = mower(poweredPath, nil, true)
local poweredSetup = setup(big)
equal(poweredSetup["mower.hydraulicOilLiters"], nil, "no second tank option")
equal(poweredSetup["mower.gearOilLiters"], 18, "working gear oil option")
big.on, big.speed = true, 30
big.spec_mower.adsMowerState = {sampleTime = g_currentMission.time, load = 1}
bs.consumables.gearOil.quality = 0.1
bs.consumables.implementFasteners.level = 0
F.update(big, 250, false)
assert(F.get(big, "gearOilLubricationDeficit") > 0)
assert(F.get(big, "implementWorkOverspeed") > 0)
assert(F.get(big, "implementLooseFasteners") > 0)
C.update(big, 250, {inactive = false})
assert(C.isComponentActive(big, "mowerBar"))
big:addBreakdown("MOWER_CONDITIONER_FAILURE", {breakdownProgress = 1})
equal(ADS_Mowers.isBlocked(big), true, "conditioner jam on motorized owner")
P.removeBreakdown(big, "MOWER_CONDITIONER_FAILURE")
equal(ADS_Mowers.isBlocked(big), false, "working units available after repair")
bs.components.mowerBar.installed = false
equal(C.hasDismantledComponent(big), true, "missing cutting unit")
equal(C.hasDismantledComponent(big, true), false, "drive home with removed bar")
equal(ADS_Mowers.isBlocked(big), true, "cannot cut without bar")
local xml = {
    setValue = function(self, key, value) self[key] = value end,
    getValue = function(self, key, default) if self[key] ~= nil then return self[key] end return default end
}
C.saveState(big, xml, "ads")
local loaded, ls = mower(poweredPath, nil, true)
C.loadState(loaded, xml, "ads")
equal(ls.components.mowerBar.installed, false, "saved component state")
equal(ADS_Mowers.isBlocked(loaded), true, "saved work interlock")
local display = {}
for _, entry in ipairs(F.getDisplayEntries(big)) do display[entry.id] = true end
equal(display.gearOilLubricationDeficit, true, "self-propelled drive diagnostic")
equal(display.mowerMergerHydraulicLubricationDeficit, nil, "no additional oil circuit")
-- Simulate a pre-mower save: existing parts retain their state, new
-- components take the machine condition instead of resetting the whole unit.
for id, state in pairs(bs.components) do
    if id:match("^mower") then bs.components[id] = nil else state.resource = 0.62 end
end
C.saveState(big, xml, "old")
C.loadState(loaded, xml, "old")
assert(math.abs(ls.components.mowerDrive.resource - 0.62) < 0.001)
equal(ls.components.mowerBar.installed, true, "older save adds cutting mechanism")
print(string.format("Mower integration: %d checks", checks))
