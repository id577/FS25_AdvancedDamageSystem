-- Gun stroke size: small points keep GREASE_STROKE_GRAMS strokes, big points
-- take bigger strokes so filling an empty point needs at most MAX_STROKES.
g_currentModName, g_currentModDirectory = "ADS", "/mod/"
dofile("scripts/ADS_Config.lua")
ADS_Config.DEBUG = false
Class = function(class) return { __index = class } end
Event = { new = function(mt) return setmetatable({}, mt) end }
InitEventClass = function() end
dofile("scripts/events/ADS_HandToolSyncEvent.lua")
dofile("scripts/items/ADS_HandTools.lua")
local M = adsHandTools
local base = ADS_Config.HAND_TOOLS.GREASE_STROKE_GRAMS
local function strokes(grams) return math.ceil(grams / M.getGreaseStrokeGrams(grams) - 1e-6) end
assert(M.getGreaseStrokeGrams(nil) == base, "unknown point size keeps the base stroke")
assert(M.getGreaseStrokeGrams(18) == base and strokes(18) == 3, "small points unchanged")
assert(M.getGreaseStrokeGrams(24) == base and strokes(24) == 3)
assert(M.getGreaseStrokeGrams(30) == base and strokes(30) == 4, "a stroke is never smaller than the base")
assert(math.abs(M.getGreaseStrokeGrams(40) - base) < 1e-9 and strokes(40) == 5, "a medium tractor point is unchanged")
assert(strokes(80) == 7 and strokes(100) == 8)
assert(strokes(60 * 3 * math.sqrt(20 / 8)) == 14, "20 t combine work unit")
assert(strokes(360) == 15, "big combine work unit stops at MAX_STROKES")
assert(strokes(1000) == 15)
local last = 0
for grams = 1, 400 do
    local n = strokes(grams)
    assert(n >= last, "more grease never takes fewer strokes")
    last = n
end
print("ADS_GreaseStrokeScalingTest: PASS")
