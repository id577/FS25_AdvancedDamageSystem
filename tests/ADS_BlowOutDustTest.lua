-- Compressor blow-out dust: fan dust puffs at the hit point that leave sideways across the
-- air jet (with a little rebound), while filter dust keeps leaving along the surface normal.
-- Run: python tests/run_tests.py ADS_BlowOutDustTest.lua
g_currentModName, g_currentModDirectory = "ADS", "/"
g_i18n = {getText = function(_, k) return k end}
math.clamp = math.clamp or function(v, a, b) return math.max(a, math.min(b, v)) end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
local C = ADS_Consumables
local emitted = {}
local seed = 7
ADS_ExhaustPuffs = {
    createPuffLayer = function(_, label) return {active = {}, clockMs = 0, randomSeed = 1, label = label} end,
    updatePuffLayer = function(state, dt) state.clockMs = state.clockMs + dt end,
    randomUnit = function() seed = (seed * 48271) % 2147483647; return seed / 2147483647 end,
    getLaunchDirection = function(_, dx, dy, dz) return dx, dy, dz end,
    emitPuff = function(_, puff) emitted[#emitted + 1] = puff; return true end,
    releasePuffLayer = function() end
}
local function unit(x, y, z) local l = math.sqrt(x * x + y * y + z * z); return x / l, y / l, z / l end

-- Air jet straight along -z into a grille whose normal is +z.
local state = C.updateAirFilterDustPresentation(nil, 100, 0.8, 0, 1, 0, 0, 0, 1, {0, 0, -1})
assert(state ~= nil and state.label == "Blow-out dust" and #emitted > 0, "blow-out dust is emitted")
assert(math.abs(state.sizeScale - ADS_Config.HAND_TOOLS.AIR_GUN.BLOW_OUT_DUST_SCALE) < 1e-9)
local side, back = ADS_Config.HAND_TOOLS.AIR_GUN.BLOW_OUT_DUST_SIDE, ADS_Config.HAND_TOOLS.AIR_GUN.BLOW_OUT_DUST_BACK
local expectedBack = back / math.sqrt(side * side + back * back)
local spread = {}
for _, puff in ipairs(emitted) do
    local x, y, z = unit(puff.jetX, puff.jetY, puff.jetZ)
    assert(math.abs(z - expectedBack) < 1e-6, "each puff rebounds a little against the jet")
    spread[#spread + 1] = {x, y}
end
local minX, maxX = 1, -1
for _ = 1, 20 do C.updateAirFilterDustPresentation(state, 100, 0.8, 0, 1, 0, 0, 0, 1, {0, 0, -1}) end
for _, puff in ipairs(emitted) do
    local x = unit(puff.jetX, puff.jetY, puff.jetZ)
    minX, maxX = math.min(minX, x), math.max(maxX, x)
end
assert(minX < -0.5 and maxX > 0.5, "puffs fan out to both sides of the jet")

-- Filter dust (no airflow) still leaves along the normal.
emitted = {}
local filter = C.updateAirFilterDustPresentation(nil, 100, 0.8, 0, 1, 0, 0, 1, 0)
assert(filter.label == "Air filter dust" and #emitted > 0)
for _, puff in ipairs(emitted) do
    local _, y = unit(puff.jetX, puff.jetY, puff.jetZ)
    assert(math.abs(y - 1) < 1e-6, "filter dust follows the surface normal")
end
-- Without demand the layer only fades and is released when empty.
assert(C.updateAirFilterDustPresentation(filter, 100, nil) == nil)
print("ADS_BlowOutDustTest: PASS")
