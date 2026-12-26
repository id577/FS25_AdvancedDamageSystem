-- Daily and SU-400 tools route their live hoses from the authored reel tangent on each client.
g_currentModName, g_currentModDirectory = "ADS", "mod/"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_OilGunHandTool.lua")

local oilSpec = "spec_ADS.adsOilGunHandTool"
local airSpec = "spec_ADS.adsHandTools"
local material = "objects/cables/serviceHoseMaterial.i3d"
local parked, inlet = {}, {}
local station = { daily = true }
local created
local headless = false
ADS_Utils = { isHeadlessServer = function() return headless end }
ADS_Cables = {
    KIND = { HOSE = "hose" },
    createCable = function(params) created = params return params end,
    deleteCable = function() end
}
ADS_OilBarrels = { getGunTrolley = function() end, getGunFluid = function() return nil, 0 end, showMeter = function() end }
ADS_FieldServiceSkid = {
    isStation = function(object) return object == station end,
    isDailyServiceStation = function(object) return object.daily end,
    isServiceBody = function(object) return object.bed end,
    getToolSupply = function(tool)
        return station, tool.outlet, 1, tool.diesel, not station.daily and parked or nil
    end
}
function setVisibility() end
function entityExists(node) return node ~= nil end
function getWorldTranslation(node) return unpack(node.position) end
function localDirectionToWorld(node, x, y, z)
    assert(x == 0 and y == 0 and z == 1, "the outlet's +Z defines the payout tangent")
    return unpack(node.direction)
end

local function gun(holderType, x, y, z, direction)
    return {
        [oilSpec] = { hoseEndNode = inlet },
        [airSpec] = { toolKind = "airBlower", airHoseEnd = inlet },
        isClient = true,
        outlet = { position = { x, y, z }, direction = direction },
        spec_tethered = { attachedHolder = { parent = station, holderType = holderType } },
        getCarryingPlayer = function() end,
        getIsHeld = function() return true end,
        raiseActive = function() end
    }
end

local colors = {
    { "MOTOROIL", 0.60970130, 0.02122, 0.02624, 0.02519 },
    { "UTTO", 0.26930222, 0.34670, 0.02416, 0.01681 },
    { "HYDRAULIC", -0.07109674, 0.43966, 0.46778, 0.50289 },
    { "COOLANT", -0.41149563, 0.03190, 0.19462, 0.43966 },
    { "DIESEL", -0.75189465, 0.05286, 0.25016, 0.07227 }
}
for _, reel in ipairs(colors) do
    local tool = gun("ADSSKIDGUN_" .. reel[1], reel[2], 2.1825743, -4.962, { -0.0197, 0, -0.9998 })
    tool.diesel = reel[1] == "DIESEL"
    ADS_OilGunHandTool.onUpdate(tool, 16)
    assert(created.retractable and created.materialFilename == material and created.diameterScale == 1)
    assert(created.color[1] == reel[3] and created.color[2] == reel[4] and created.color[3] == reel[5])
    local x, y, z = created.getStart()
    local _, dy, dz = created.getStartDirection()
    assert(x == reel[2] and y == 2.1825743 and dy == 0 and dz < -0.99 and created.startLeadLength == 0.11)
end

local air = gun("ADSAIRGUN", 0.7963752, 1.6734873, -1.9816568, { 0.9988, 0.0436, -0.0194 })
adsHandTools.onUpdate(air, 16)
assert(created.adaptive and created.materialFilename == material and created.diameterScale == 1)
assert(created.color[1] < 0.02 and created.color[2] < 0.02 and created.color[3] < 0.02)
assert(created.getStartDirection() > 0.99 and created.startLeadLength == 0.10)

headless, created = true, nil
local tool = gun("ADSSKIDGUN_MOTOROIL", 0, 0, 0, { 0, 0, -1 })
ADS_OilGunHandTool.onUpdate(tool, 16)
adsHandTools.onUpdate(gun("ADSAIRGUN", 0, 0, 0, { 1, 0, 0 }), 16)
assert(created == nil, "the dedicated host allocates no Daily hose visuals")

station.daily, station.bed = false, true
local bedAir = gun("ADSAIRGUN", 0, 0, 0, { 1, 0, 0 })
adsHandTools.onUpdate(bedAir, 16)
assert(created == nil, "the dedicated host allocates no SU-400 hose visuals")
headless = false
adsHandTools.onUpdate(bedAir, 16)
assert(created.adaptive and created.materialFilename == material and created.getStartDirection() == 1)
station.bed = false
ADS_OilGunHandTool.onUpdate(tool, 16)
assert(created.materialFilename == nil and created.color == ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.COLOR)
assert(created.diameterScale == ADS_Config.FIELD_SERVICE_SKID.ROLLER_HOSE_DIAMETER_SCALE)
adsHandTools.onUpdate(gun("ADSAIRGUN", 0, 0, 0, { 1, 0, 0 }), 16)
assert(created.materialFilename == nil and created.startLeadLength == ADS_Config.HAND_TOOLS.AIR_GUN.HOSE_START_LEAD_LENGTH)
