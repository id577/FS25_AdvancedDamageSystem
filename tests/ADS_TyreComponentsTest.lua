-- Fitted tyres share the component record format but have vehicle-local slots.
-- Run: python tests/run_tests.py ADS_TyreComponentsTest.lua
math.clamp = function(v, lo, hi) return math.min(hi, math.max(lo, v)) end
AdvancedDamageSystem = {
    getVehicleCapability = function(v, name) return v[name] == true end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_Tyres.lua")
dofile("scripts/core/ADS_Components.lua")
local M = ADS_Components
local mounts = {"axisFrontLeft", "axisFrontRight", "wheelBackLeft", "wheelBackRight"}
local resources = {0.91, 0.83, 0.42, 0.27}

local function tractor(twins, brand)
    local v = {
        isServer = true, spec_AdvancedDamageSystem = {
            vehicleProfile = {fluidCapacityCalculation = {family = "heavyTractor"}},
            adsDirtyFlag_components = 4
        },
        getFullName = function() return "7R 270" end,
        raiseDirtyFlags = function(self, flag) self.dirty = flag end,
        spec_wheels = {wheels = {}, wheelConfigurationId = 8, configurationIndexToParentConfigIndex = {[8] = 1}},
        xmlFile = {getString = function(_, path)
            if path:find("wheelConfiguration(0)", 1, true) then
                return mounts[tonumber(path:match("wheel%((%d+)%)")) + 1]
            end
        end}
    }
    for i = 1, 4 do
        local filename = "data/shared/wheels/tires/" .. (brand or "bkt/agrimaxVFlecto")
            .. (i < 3 and "/600_65R34.xml" or "/710_75R42.xml")
        local function visual(inner)
            return {externalXMLFilename = filename, externalConfigId = inner and "dual" or "jd3",
                connectedVisualWheel = inner, visualParts = {{name = "tire"}, {name = "outerRim"}}}
        end
        local visuals = {visual()}
        if i > 4 - twins then visuals[2] = visual(visuals[1]) end
        v.spec_wheels.wheels[i] = {wheelIndex = i, visualWheels = visuals}
    end
    M.initializeState(v)
    M.initializeTyres(v)
    return v
end

local function count(v) return M.getSystemComponentCount(v, "tyres") end
local id = "tyre_wheelBackLeft_inner"
local outer = "tyre_wheelBackLeft_outer"
local v = tractor(2)
assert(count(v) == 6 and count(tractor(4)) == 8 and count(tractor(0)) == 4)
assert(M.getComponentDefinition(id, v).role == "inner" and M.getComponentDefinition(id) == nil)
assert(M.hasComponent(v, outer) and not M.hasComponent(tractor(0), outer))
for i, mount in ipairs(mounts) do
    local state = M.getComponentState(v, "tyre_" .. mount .. "_inner")
    assert(state.resource == 1 and state.installed and state.stress == 0 and not state.defect)
    state.resource = resources[i]
end
assert(not M.setComponentDefect(v, id, true))
assert(not M.replaceComponent(v, id, "OEM"))
assert(M.getComponentResource(v, outer) == 1)
assert(M.getComponentResource(tractor(2), id) == 1)
local wheels = v.spec_wheels.wheels
wheels[3].visualWheels[1].externalConfigId = "jd2_1"
wheels[1], wheels[3] = wheels[3], wheels[1]
M.initializeTyres(v)
assert(M.getComponentResource(v, id) == 0.42, "original mount survives weights and reordering")

-- Isolate the ordinary component catalogue from unrelated vehicle capabilities.
local registry = M.REGISTRY
M.REGISTRY = {}
assert(#M.getApplicableComponents(v) == 0 and #M.getApplicableComponents(v, true) == 6)
M.REGISTRY = registry
M.getApplicableComponents = function() return {M.getComponentDefinition("alternator")} end
local xml = {
    setValue = function(self, key, value) self[key] = value end,
    getValue = function(self, key, default) return self[key] or default end
}
v.spec_AdvancedDamageSystem.components.alternator = {resource = 0.33}
M.saveState(v, xml, "ads")
local restored = tractor(4)
M.loadState(restored, xml, "ads")
M.finalizeLoadedState(restored)
assert(math.abs(restored.spec_AdvancedDamageSystem.conditionLevel - 0.33) < 0.00001)
for i, mount in ipairs(mounts) do
    assert(M.getComponentResource(restored, "tyre_" .. mount .. "_inner") == resources[i])
end
assert(M.getComponentResource(restored, "tyre_axisFrontLeft_outer") == 1)
local different = tractor(2, "trelleborg/TM1000")
M.loadState(different, xml, "ads")
assert(M.getComponentResource(different, id) == 1, "same dimensions, different asset")
local legacy = tractor(0)
xml["ads#componentsState"] = xml["ads#componentsState"]:match("^[^;]+")
M.loadState(legacy, xml, "ads")
assert(M.getComponentResource(legacy, id) == 1 and M.getComponentResource(legacy, "alternator") == 0.33)

local function write(t, x) t[#t+1] = x return x end
local function read(t) t.i = (t.i or 0) + 1 return t[t.i] end
streamWriteUInt8, streamWriteString, streamWriteBool = write, write, write
streamReadUInt8, streamReadString, streamReadBool = read, read, read
bitAND = function(a,b) return a == b and a or 0 end
local client, initial, update = tractor(2), {}, {}
client.isServer = false
M.writeStream(v, initial)
M.readStream(client, initial)
assert(initial.i == 2 and #initial == 2 and M.getComponentResource(client, id) == 0.42)

function addConsoleCommand() end
g_localPlayer = {getCurrentVehicle = function() return v end}
g_currentMission = {getIsServer = function() return true end}
dofile("scripts/ADS_ConsoleCommands.lua")
AdvancedDamageSystem.ConsoleCommands:setComponentResource(outer, "0.68")
assert(v.dirty == 4 and M.getComponentResource(v, outer) == 0.68)
M.writeUpdateStream(v, update, v.dirty)
M.readUpdateStream(client, update)
assert(update.i == 3 and #update == 3 and M.getComponentResource(client, outer) == 0.68)
assert(M.getComponentResource(client, id) == 0.42)
AdvancedDamageSystem.ConsoleCommands:tyreInfo("check")

assert(not M.markDirty(v), "unchanged fitted tyres must not resend a snapshot")
M.getComponentState(v, outer).resource = 0.39
assert(M.markDirty(v) and not M.markDirty(v), "detect a tread change exactly once")

-- CLAAS Axion 800 uses axisBackLeft instead of the 7R's wheelBackLeft.
-- Medium and medium 2 have identical fronts and different rear specifications.
mounts[3], mounts[4] = "axisBackLeft", "axisBackRight"
local axion = tractor(0)
local frontId, backId = "tyre_axisFrontLeft_inner", "tyre_axisBackLeft_inner"
local function fitAxion(rear)
    for i, wheel in ipairs(axion.spec_wheels.wheels) do
        wheel.visualWheels[1].externalXMLFilename = "$data/shared/wheels/tires/trelleborg/"
            .. (i < 3 and "TM1000/600_70R30.xml" or rear)
    end
    M.initializeTyres(axion)
end
fitAxion("TM1000/710_70R42.xml")
M.getComponentState(axion, frontId).resource = 0.54
M.getComponentState(axion, backId).resource = 0.76
fitAxion("TM900/800_70R38.xml")
assert(M.getComponentResource(axion, frontId) == 0.54 and M.getComponentResource(axion, backId) == 1)
assert(not M.hasComponent(axion, id) and M.getComponentResource(v, id) == 0.42)
mounts[3], mounts[4] = "wheelBackLeft", "wheelBackRight"

local invalid = tractor(2)
local slots = invalid.spec_wheels.wheels
slots[1].wheelIndex = 2
slots[3].visualWheels[1].visualParts = {{name = "outerRim"}}
invalid.spec_wheels.configurationIndexToParentConfigIndex[8] = 8
assert(ADS_Tyres.discover(invalid) == nil)
invalid.spec_wheels.configurationIndexToParentConfigIndex[8] = 1
M.initializeTyres(invalid)
assert(count(invalid) == 2 and not M.hasComponent(invalid, id) and not M.hasComponent(invalid, outer))
invalid.hasCrawlerTracks = true
assert(ADS_Tyres.discover(invalid) == nil)
invalid.hasCrawlerTracks = false
invalid.propertyState = "SHOP_CONFIG"
assert(ADS_Tyres.discover(invalid) == nil)
invalid.propertyState = nil
invalid.spec_AdvancedDamageSystem.vehicleProfile.fluidCapacityCalculation.family = "truck"
assert(ADS_Tyres.discover(invalid) == nil)
