-- The former shared hitch grease migrates to two independent points and stays separate on disk and over the wire.
math.clamp = function(x, lo, hi) return math.max(lo, math.min(hi, x)) end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, lo, hi)
        return math.clamp(tonumber(value) or fallback or 0, lo or -math.huge, hi or math.huge)
    end,
    getVehicleCapability = function(v, key) return v.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] end,
    getIsElectricVehicle = function() return false end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
local C = ADS_Consumables
local DIRTY_FLAG = 2
local HITCH_PATH = "ads.consumables.hitchLubrication"
local PTO_PATH = "ads.consumables.ptoLubrication"

local function machine(hasPto, isServer, saved)
    local spec = {adsVehicleCapabilities = {}, adsDirtyFlag_consumables = DIRTY_FLAG}
    local v = {spec_AdvancedDamageSystem = spec, isServer = isServer, dirtyMask = 0, flagsRaised = 0}
    function v:raiseDirtyFlags(flag)
        assert(flag == DIRTY_FLAG)
        self.dirtyMask = flag
        self.flagsRaised = self.flagsRaised + 1
    end
    C.initializeState(v)
    spec.adsVehicleCapabilities.hitchLubricationEnabled = true
    spec.adsVehicleCapabilities.ptoLubricationEnabled = hasPto
    if saved ~= nil then
        C.loadState(v, saved, "ads")
    end
    C.finalizeLoadedState(v)
    C.initializeSyncState(v)
    return v, spec.consumables
end

local function xml(values)
    local file = {values = values or {}}
    function file:getValue(key, default)
        local value = self.values[key]
        if value == nil then return default end
        return value
    end
    function file:setValue(key, value) self.values[key] = value end
    function file:hasProperty(key) return self.values[key] ~= nil end
    function file:removeProperty(key) self.values[key] = nil end
    return file
end

local function near(actual, expected, field)
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.000001,
        field .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function verifyPoint(point, level, hours, tier, lizard, original, premium)
    assert(point ~= nil, "missing grease point")
    near(point.level, level, "level")
    if hours ~= nil then
        near(point.lastReplacementOperatingHours, hours, "replacement hours")
    else
        assert(point.lastReplacementOperatingHours == nil)
    end
    assert(point.tier == tier, "expected " .. tier .. " grease, got " .. tostring(point.tier))
    near(point.greaseShares.LIZARD, lizard, "LIZARD share")
    near(point.greaseShares.ORIGINAL, original, "ORIGINAL share")
    near(point.greaseShares.PREMIUM, premium, "PREMIUM share")
end

local tractor, fresh = machine(true, true)
verifyPoint(fresh.hitchLubrication, 1, nil, "ORIGINAL", 0, 1, 0)
verifyPoint(fresh.ptoLubrication, 1, nil, "PREMIUM", 0, 0, 1)

-- Single-point grease gun strokes change only the selected mixture.
fresh.ptoLubrication.level, fresh.hitchLubrication.level = 0.5, 0.25
near(C.addGrease(tractor, {"ptoLubrication"}, 2.5, "LIZARD"), 2.5, "shaft stroke")
verifyPoint(fresh.ptoLubrication, 0.75, nil, "PREMIUM", 1/3, 0, 2/3)
verifyPoint(fresh.hitchLubrication, 0.25, nil, "ORIGINAL", 0, 1, 0)
near(C.addGrease(tractor, {"hitchLubrication"}, 5, "ORIGINAL"), 5, "hitch stroke")
verifyPoint(fresh.hitchLubrication, 0.5, nil, "ORIGINAL", 0, 1, 0)
verifyPoint(fresh.ptoLubrication, 0.75, nil, "PREMIUM", 1/3, 0, 2/3)
assert(C.lubricatePoint(tractor, "ptoLubrication"))
verifyPoint(fresh.ptoLubrication, 1, nil, "PREMIUM", 0, 0, 1)
verifyPoint(fresh.hitchLubrication, 0.5, nil, "ORIGINAL", 0, 1, 0)

local legacy = xml({
    [HITCH_PATH .. "#level"] = 0.67,
    [HITCH_PATH .. "#replacementHours"] = 17.25,
    [HITCH_PATH .. "#greaseLizard"] = 0.2,
    [HITCH_PATH .. "#greaseOriginal"] = 0.5,
    [HITCH_PATH .. "#greasePremium"] = 0.3
})
local migrated, points = machine(true, true, legacy)
local hitch, pto = points.hitchLubrication, points.ptoLubrication
verifyPoint(hitch, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)
verifyPoint(pto, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)
assert(hitch ~= pto and hitch.greaseShares ~= pto.greaseShares)
pto.level, pto.lastReplacementOperatingHours = 0, 23.75
pto.greaseShares.LIZARD, pto.greaseShares.ORIGINAL, pto.greaseShares.PREMIUM = 0.15, 0.25, 0.6
pto.tier = "PREMIUM"
verifyPoint(hitch, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)

local saved = xml()
C.saveState(migrated, saved, "ads")
assert(saved:getValue(PTO_PATH .. "#level") == 0)
local server, reloaded = machine(true, true, saved)
verifyPoint(reloaded.hitchLubrication, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)
verifyPoint(reloaded.ptoLubrication, 0, 23.75, "PREMIUM", 0.15, 0.25, 0.6)

local hitchOnly, hitchOnlyPoints = machine(false, true, legacy)
verifyPoint(hitchOnlyPoints.hitchLubrication, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)
assert(hitchOnlyPoints.ptoLubrication == nil)
local hitchOnlySave = xml()
C.saveState(hitchOnly, hitchOnlySave, "ads")
for path in pairs(hitchOnlySave.values) do
    assert(path:sub(1, #PTO_PATH) ~= PTO_PATH, "unexpected PTO save field " .. path)
end

-- Typed stream doubles check that optional state leaves the reader aligned for the next vehicle.
local stream = {pos = 0}
for _, kind in ipairs({"Bool", "UInt8", "Float32"}) do
    _G["streamWrite" .. kind] = function(s, value)
        assert(type(value) == (kind == "Bool" and "boolean" or "number"))
        s[#s + 1] = {kind, value}
        return value
    end
    _G["streamRead" .. kind] = function(s)
        s.pos = s.pos + 1
        local entry = s[s.pos]
        assert(entry and entry[1] == kind, "invalid stream field at " .. s.pos)
        return entry[2]
    end
end
bitAND = function(mask, flag) return mask == flag and mask or 0 end

local client, received = machine(true, false)
local hitchOnlyClient, receivedHitchOnly = machine(false, false)
C.writeStream(server, stream)
C.writeStream(hitchOnly, stream)
C.writeStream(migrated, stream)
C.readStream(client, stream)
verifyPoint(received.hitchLubrication, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)
verifyPoint(received.ptoLubrication, 0, 23.75, "PREMIUM", 0.15, 0.25, 0.6)
C.readStream(hitchOnlyClient, stream)
verifyPoint(receivedHitchOnly.hitchLubrication, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)
assert(receivedHitchOnly.ptoLubrication == nil)
C.readStream(client, stream)
verifyPoint(received.ptoLubrication, 0, 23.75, "PREMIUM", 0.15, 0.25, 0.6)
assert(stream.pos == #stream)

local function syncUpdate(expectedDirty)
    local before = server.flagsRaised
    server.dirtyMask = 0
    assert(C.markDirty(server) == expectedDirty)
    assert(server.flagsRaised == before + (expectedDirty and 1 or 0))
    C.writeUpdateStream(server, stream, server.dirtyMask)
    assert(C.readUpdateStream(client, stream) == expectedDirty)
    assert(stream.pos == #stream)
end

syncUpdate(false)
reloaded.ptoLubrication.level = 0.501
syncUpdate(true)
reloaded.ptoLubrication.level = 0.5008
syncUpdate(false)
near(received.ptoLubrication.level, 0.501, "unchanged client level")
reloaded.ptoLubrication.level = 0.499
syncUpdate(true)
verifyPoint(received.ptoLubrication, 0.499, 23.75, "PREMIUM", 0.15, 0.25, 0.6)
syncUpdate(false)
reloaded.ptoLubrication.lastReplacementOperatingHours = 27.5
syncUpdate(true)
reloaded.ptoLubrication.greaseShares.ORIGINAL = 0.35
reloaded.ptoLubrication.greaseShares.PREMIUM = 0.5
syncUpdate(true)
verifyPoint(received.ptoLubrication, 0.499, 27.5, "PREMIUM", 0.15, 0.35, 0.5)
verifyPoint(received.hitchLubrication, 0.67, 17.25, "ORIGINAL", 0.2, 0.5, 0.3)
syncUpdate(false)
