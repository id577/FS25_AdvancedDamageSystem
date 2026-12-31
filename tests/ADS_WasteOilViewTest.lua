-- Client-side WO-8. Exercise the real segment masks, switch, door and audio transitions.
g_currentModDirectory, g_currentModName = "", "ADS"
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_FarmGeneration.lua")
dofile("scripts/items/ADS_WasteOilView.lua")
local view = ADS_WasteOilView
local playerX, farm, writes, reads, changes = 1, 1, 0, 0, 0
local lamp, angles, lcd, sound = {}, {}, {}, {}
local reading = {kw = 2, generatedKW = 10}
g_currentMission = {getFarmId = function() return farm end}
g_localPlayer = {rootNode = "player"}
function getWorldTranslation(node) return node == "player" and playerX or 0, 0, 0 end
function setVisibility(node, active) lamp[node] = active end
function setRotation(node, x, y, z) angles[node] = {x, y, z} end
function setTranslation() end
function setShaderParameter(node, key, a, b, c, d)
    assert(node == "lcd")
    lcd[key], writes = {a,b,c,d}, writes + 1
end
ADS_Audio = {
    playAt = function() end,
    play = function(_, id) sound.stop = id end,
    loadToolSamples = function() assert(not sound.loaded) sound.loaded = true end,
    releaseToolSamples = function() sound.loaded = false end,
    updateLoop = function(_, _, options) sound.intro, sound.load = options.introId, options.load end,
    resetLoop = function() sound.load = nil end
}
ADS_WasteOilRefill = {updatePresentation = function() changes = changes + 1 end}
ADS_Electricity = {getFarmReading = function(id) assert(id == 1) reads = reads + 1 return reading end}
local function station()
    return {rootNode = "generator", getOwnerFarmId = function() return 1 end}
end
local item, other = station(), station()
local state = {visual = true, liters = 286, running = false, outputKW = 0, hatchOpen = false,
    display = "lcd", lampNode = "lamp", hatchNode = "hatch", switchNode = "switch",
    fanNode = "fan", flapNode = "flap", visualNode = "body"}
local units = {[item] = state, [other] = {visual = false}}
view.initialize(item, state)
view.sync(item, state, true)
assert(not lamp.lcd and not lamp.lamp and not sound.loaded and changes == 1)
state.running, state.outputKW = true, 8
view.refresh(units)
assert(lamp.lcd and lamp.lamp and sound.loaded and sound.intro == "tool.dieselGenerator.start")
assert(sound.load == 1 and lcd.lcdState[1] == 1 and lcd.lcdState[4] == 2)
assert(table.concat(lcd.loadDigits, ",") == "0,6,91,63") -- 12.0 kW
assert(table.concat(lcd.genDigits, ",") == "0,0,127,63") -- 8.0 kW
assert(table.concat(lcd.gridDigits, ",") == "0,0,91,63") -- 2.0 kW
assert(table.concat(lcd.sumDigits, ",") == "0,6,63,63") -- 10.0 kW
assert(table.concat(lcd.rateDigits, ",") == "0,0,79,125") -- 3.6 L/h
view.refresh(units)
assert(writes == 7 and changes == 1, "unchanged readings leave shader parameters alone")
units[other], state.hatchOpen = nil, true
state.outputKW, state.liters, reading.kw, reading.generatedKW = 0, 20, 0, 0
view.refresh(units)
view.update(ADS_Config.WASTE_OIL_GENERATOR.HATCH_MS)
assert(angles.hatch[2] == math.rad(-105) and state.turning and changes == 2)
assert(lcd.lcdState[1] == 0 and lcd.lcdState[3] == 1 and lcd.lcdState[4] == 1)
assert(table.concat(lcd.rateDigits, ",") == "0,0,63,102") -- idle burns 0.4 L/h
state.running, state.liters = false, 0
view.refresh(units)
assert(not lamp.lamp and not state.turning and sound.stop == "tool.dieselGenerator.stop")
assert(lcd.lcdState[3] == 2 and lcd.lcdState[4] == 0 and lcd.rateDigits[4] == 63)
farm = 2
view.refresh(units)
assert(not lamp.lcd and reads == 4, "no local readings of another farm")
farm, playerX = 1, 100
view.refresh(units)
assert(not lamp.lcd and not state.nearby and reads == 4)
view.release(item, state)
assert(not sound.loaded)
