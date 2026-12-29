-- Service availability must agree across the Float32 join and update streams,
-- even when wear is smaller than the normal consumables replication delta.
math.clamp = function(x, lo, hi) return math.max(lo, math.min(hi, x)) end
AdvancedDamageSystem = {
    getVehicleCapability = function(v, key) return v.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] end,
    getIsElectricVehicle = function() return false end
}
ADS_Components = {hasComponentSystem = function() return true end}
ADS_Hydraulic = {hasSeparateCircuit = function() return true end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
local M = ADS_Consumables

local function machine(server, harvest)
    local caps = {}
    local spec = {adsVehicleCapabilities = caps, adsDirtyFlag_consumables = 2}
    local v = {isServer = server, spec_AdvancedDamageSystem = spec, flags = 0}
    function v:raiseDirtyFlags(flag)
        assert(self.isServer and flag == spec.adsDirtyFlag_consumables)
        self.flags, self.mask = self.flags + 1, flag
    end
    M.initializeState(v)
    caps.ptoLubricationEnabled, caps.hitchLubricationEnabled = true, true
    caps.workUnitLubricationEnabled = true
    caps.frontAxleSteeringLubricationEnabled, caps.loaderEquipmentLubricationEnabled = true, true
    if harvest then caps.harvestProfile = {id = "grain", unloading = "auger", hasHarvestDrive = true} end
    M.finalizeLoadedState(v)
    M.initializeSyncState(v)
    return v, spec.consumables
end

bitAND = function(mask, flag) return mask == flag and flag or 0 end
for _, kind in ipairs({"Bool", "UInt8", "Float32"}) do
    _G["streamWrite" .. kind] = function(s, value)
        s[#s + 1] = {kind, kind == "Float32" and ADS_Utils.toFloat32(value) or value}
        return value
    end
    _G["streamRead" .. kind] = function(s)
        s.pos = s.pos + 1
        assert(s[s.pos][1] == kind)
        return s[s.pos][2]
    end
end

local server, source = machine(true)
local client, received = machine(false)
local function transition(key, from, to, dirty)
    local point = source[key]
    local function verify(level)
        local actual = received[key].level
        local limit = M.LUBRICATION_KEYS[key] and M.LUBRICATION_LEVEL_FULL or ADS_Config.CONSUMABLES.FLUID_TOP_UP_MAX_LEVEL
        assert(math.abs(actual - level) < 1e-7, key .. " level")
        assert((actual == limit) == (level == limit), key .. " exact service limit")
        if M.LUBRICATION_KEYS[key] then
            assert((actual < 1) == (point.level < 1), key .. " workshop")
            assert(M.canAcceptGrease(client, {key}, point.tier) == (point.level < M.LUBRICATION_LEVEL_FULL),
                key .. " grease gun")
        else
            assert(M.canTopUpFluid(client, key) == M.canTopUpFluid(server, key), key .. " top-up")
            if key == "motorOil" then
                assert(M.getMaintenanceCondition(client, key, true).lowLevel == (level < 0.65), "oil operating limit")
                for _, t in ipairs({0.8, 0.75, 0.69, 0.65, 0.35}) do
                    assert((actual < t) == (level < t) and (actual > t) == (level > t), "oil warning " .. t)
                end
            end
        end
    end
    local stream = {pos = 0}
    point.level = from
    M.initializeSyncState(server)
    M.writeStream(server, stream)
    M.readStream(client, stream)
    assert(stream.pos == #stream and point.level == from)
    verify(from)
    local count = server.flags
    server.mask, point.level = 0, to
    assert(M.markDirty(server) == dirty, key .. " " .. from .. " -> " .. to)
    assert(not M.markDirty(server) and server.flags == count + (dirty and 1 or 0))
    M.writeUpdateStream(server, stream, server.mask)
    assert(M.readUpdateStream(client, stream) == dirty)
    assert(stream.pos == #stream and point.level == to)
    verify(dirty and to or from)
end
local function bothWays(key, a, b, dirty)
    transition(key, a, b, dirty)
    transition(key, b, a, dirty)
end

local delta = 1e-9
for _, key in ipairs({"motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil"}) do
    assert(M.isConsumableApplicable(server, key))
    bothWays(key, 0.901, 0.899, true)
    bothWays(key, 0.9 - delta, 0.9, true)
    bothWays(key, 0.9, 0.9 + delta, false)
    bothWays(key, 0.899, 0.898, false)
    bothWays(key, 1.1, 1.102, false)
end
for _, level in ipairs({0.8, 0.75, 0.65}) do
    bothWays("motorOil", level - delta, level, true)
end
bothWays("motorOil", 0.65 - 1e-12, 0.65, true)
bothWays("motorOil", 0.65, 0.65 + delta, false)
bothWays("motorOil", 0.699, 0.701, false)
bothWays("coolant", 0.65 - delta, 0.65, false)
for _, level in ipairs({0.69, 0.35}) do
    bothWays("motorOil", level, level + delta, true)
end
ADS_Config.CONSUMABLES.FLUID_TOP_UP_MAX_LEVEL = 0.8
bothWays("motorOil", 0.8 - delta, 0.8, true)
bothWays("motorOil", 0.901, 0.899, false)
ADS_Config.CONSUMABLES.FLUID_TOP_UP_MAX_LEVEL = 0.9

local function checkGrease(key)
    local full = M.LUBRICATION_LEVEL_FULL
    bothWays(key, 1, 0.998, true)
    bothWays(key, 1, 1 - delta, true)
    bothWays(key, full - delta, full, true)
    bothWays(key, full, full + delta, false)
    bothWays(key, 0.998, 0.997, false)
end
for _, key in ipairs({"workUnitLubrication", "chassisLubrication", "loaderLubrication",
    "hitchLubrication", "ptoLubrication"}) do
    checkGrease(key)
end

-- A full point can still take a different grease. The two mixtures below
-- become identical after naive Float32 rounding of the individual shares.
for _, key in ipairs({"chassisLubrication", "ptoLubrication"}) do
    local point = source[key]
    local function mix(share)
        point.level, point.tier = 1, "ORIGINAL"
        point.greaseShares = {LIZARD = 1 - share, ORIGINAL = share, PREMIUM = 0}
    end
    local function verify(expected)
        assert(M.canAcceptGrease(server, {key}, "ORIGINAL") == expected)
        assert(M.canAcceptGrease(client, {key}, "ORIGINAL") == expected, key .. " mixture")
        assert(M.canAcceptGrease(client, {key}, "PREMIUM"))
    end
    local stream = {pos = 0}
    mix(0.9999 - 1e-12)
    M.initializeSyncState(server)
    M.writeStream(server, stream)
    M.readStream(client, stream)
    verify(true)
    for _, share in ipairs({0.9999, 0.9999 - 1e-12}) do
        mix(share)
        assert(M.markDirty(server) and not M.markDirty(server))
        M.writeUpdateStream(server, stream, server.mask)
        assert(M.readUpdateStream(client, stream) and stream.pos == #stream)
        verify(share < 0.9999)
        assert(point.greaseShares.ORIGINAL == share)
    end
end

server, source = machine(true, true)
client, received = machine(false, true)
for _, key in ipairs(M.HARVEST_LUBRICATION_KEYS) do checkGrease(key) end

source.coolant.level = 0.85
M.initializeSyncState(server)
for i = 1, 6 do
    source.coolant.level = source.coolant.level - 0.0009
    assert(M.markDirty(server) == (i == 6), "small changes accumulate from the last update")
end
for i = 1, 300 do assert(not M.markDirty(server)) end
assert(not M.markDirty(client) and client.flags == 0)
