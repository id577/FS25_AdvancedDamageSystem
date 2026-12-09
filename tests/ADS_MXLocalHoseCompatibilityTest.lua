-- MX Pack declares local hoses even for coupler groups scaled to zero.
local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

Utils = {
    overwrittenFunction = function(original, overwrite)
        return function(self, ...) return overwrite(self, original, ...) end
    end
}
local nativeCalls, conversions = 0, 0
local coordinates = {0, 0.25, 0.5}
function localToLocal(from, to, x, y, z)
    equal(from, 10, "the target node is the source of the conversion")
    equal(to, 20, "conversion uses local hose coordinates")
    equal(x + y + z, 0, "conversion samples the target origin")
    conversions = conversions + 1
    return unpack(coordinates)
end
ConnectionHoses = {
    updateConnectionHose = function(vehicle, hose, index)
        nativeCalls = nativeCalls + 1
        return vehicle, hose, index
    end
}
dofile("scripts/compat/ADS_Compat.lua")
local update = ConnectionHoses.updateConnectionHose
dofile("scripts/compat/ADS_Compat.lua")
equal(ConnectionHoses.updateConnectionHose, update, "compatibility hook is installed once")

local loader = {customEnvironment = "FS25_MX_Pack", configFileName = "u410.xml",
    spec_AdvancedDamageSystemImplement = {isExcludedByPlayer = true}}
local hose = {connectedObject = loader, targetNode = 10, hoseNode = 20}
for _, badCoordinate in ipairs({math.huge, -math.huge, 0 / 0}) do
    coordinates[2] = badCoordinate
    update(loader, hose, 0)
    update(loader, hose, 1)
end
equal(nativeCalls, 0, "invalid geometry skips both save loading and interpolation on excluded loaders")
equal(loader.adsReportedInvalidMxLocalHose, true, "invalid local hose is reported")

coordinates[2] = 0.25
local owner, subject, index = update(loader, hose, 2)
equal(nativeCalls, 1, "normal rendering resumes once the hose has a valid transform")
equal(owner, loader, "native rendering gets the original owner")
equal(subject, hose, "native rendering gets the original hose")
equal(index, 2, "native rendering gets the original index")

local checkedConversions = conversions
hose.connectedObject = {}
update(loader, hose, 3)
local otherVehicle = {customEnvironment = "FS25_OtherMod"}
hose.connectedObject = otherVehicle
update(otherVehicle, hose, 3)
equal(nativeCalls, 3, "external hoses and other mods use the native function")
equal(conversions, checkedConversions, "the guard does not compute transforms for unrelated hoses")
