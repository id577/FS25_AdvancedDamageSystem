-- Shop delivery places (ADS_Utils): with every place taken the game marks
-- the loading data as having no valid location and refuses to load it even
-- at a position set afterwards; setStoreDeliveryPlace clears that mark so a
-- fallback position loads.

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")

local warnings = 0
Logging = {warning = function() warnings = warnings + 1 end}

-- The game's loading data as documented: a failed setLoadingPlace sets
-- validLocation false, setPosition does not touch it, and the load fails
-- while it is false.
local freePlaces = 0
VehicleLoadingData = {new = function()
    local data = {position = {0, 0, 0}, rotation = {0, 0, 0}, validLocation = true}
    function data:setFilename(name) self.filename = name end
    function data:setLoadingPlace(places, usedPlaces)
        if freePlaces <= 0 then
            self.validLocation = false
            return false
        end
        freePlaces = freePlaces - 1
        usedPlaces[#usedPlaces + 1] = true
        self.position[1], self.position[2], self.position[3] = 50, 1, 60
        self.rotation[2] = self.rotation[2] + 0.5
        return true
    end
    function data:setPosition(x, y, z) self.position[1], self.position[2], self.position[3] = x, y, z end
    function data:loads() return self.validLocation == true end
    return data
end}
g_currentMission = {storeSpawnPlaces = {{}}}

local data = VehicleLoadingData.new()
equal(ADS_Utils.setStoreDeliveryPlace(data), false, "no free place")
data:setPosition(1, 2, 3)
equal(data:loads(), true, "the fallback position loads after a full shop")

freePlaces = 1
local placed = VehicleLoadingData.new()
equal(ADS_Utils.setStoreDeliveryPlace(placed), true, "a free place is taken")
equal(#g_currentMission.usedStorePlaces, 1, "the place is marked used")

print("ADS_Utils: store delivery place passed")
