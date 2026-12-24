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
    end,
    -- Same division as the native function: 0 / 0 when both sag angles are zero.
    getCenterPointAngleRegulation = function(vehicle, node, cX, cY, cZ, eX, eY, eZ, angle1, angle2, targetAngle, useWorldSpace)
        return cX, angle1 / (angle1 + angle2), cZ, targetAngle, useWorldSpace
    end
}
dofile("scripts/compat/ADS_Compat.lua")
local update = ConnectionHoses.updateConnectionHose
local regulate = ConnectionHoses.getCenterPointAngleRegulation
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

-- Coinciding or vertically aligned hose ends on any vehicle.
equal(ConnectionHoses.getCenterPointAngleRegulation, regulate, "center point guard is installed once")
local x, y, z = regulate(otherVehicle, 20, 1, 2, 3, 4, 5, 6, 0, 0, 1.5, true)
equal(x, 1, "zero sag angles keep the center point X")
equal(y, 2, "zero sag angles keep the center point Y")
equal(z, 3, "zero sag angles keep the center point Z")
local rx, ry, rz, target, worldSpace = regulate(otherVehicle, 20, 1, 2, 3, 4, 5, 6, 0.25, 0.75, 1.5, true)
equal(rx, 1, "regular hoses get the native X")
equal(ry, 0.25, "regular hoses use the native regulation")
equal(rz, 3, "regular hoses get the native Z")
equal(target, 1.5, "native regulation gets the target angle")
equal(worldSpace, true, "native regulation gets the space flag")
