-- Portable drain pan paint slot binding and held proxy color propagation.
g_currentModName = "ADS"
g_currentModDirectory = "/mod/"

SpecializationUtil = {
    hasSpecialization = function() return true end,
    registerEventListener = function() end
}
FillUnit = {}
I3DUtil = {
    indexToObject = function(_, key, mappings) return mappings[key] end
}

local slotCalls = {}
setMaterialSlotName = function(node, index, name)
    slotCalls[node] = {index = index, name = name}
end

dofile("scripts/items/ADS_DrainPan.lua")

local pan = {
    components = {},
    i3dMappings = {visual = 10},
    ["spec_ADS.adsDrainPan"] = {}
}
ADS_DrainPan.onLoad(pan)
assert(slotCalls[10] ~= nil and slotCalls[10].index == 0 and slotCalls[10].name == "adsDrainPanPaint",
    "drain pan visual binds adsDrainPanPaint on slot 0")

-- Held drain pan proxy copies colorScale from the parked pan body to bodyCopy.
ADS_Config = {
    HAND_TOOLS = {
        DRAIN_PAN = {
            OFFSET = {0, 0, 0},
            ROTATION = {0, 0, 0},
            LIFT_PHASE = 0.5,
            LIFT_OFFSET = {0, 0, 0},
            TILT_DEGREES = 30,
            POUR_POSE_DURATION_MS = 300,
            RETURN_DURATION_MS = 300,
            STREAM_START_PROGRESS = 0.8,
            STREAM_RADIUS = 0.01,
            FLUID_REFRESH_MS = 100
        }
    }
}
ADS_OilDrainCart = {
    getWasteFluid = function() return 0, 0, 18 end,
    getWasteVisualKey = function() return nil end
}
adsCanisterHandTool = {
    createPourStream = function() return {} end,
    resetPourStream = function() end,
    updatePourStream = function() return false end,
    deletePourStream = function() end
}
ADS_Audio = {
    loadToolSamples = function() end,
    releaseToolSamples = function() end
}

local nodeProps = {
    [10] = {colorScale = {0.178, 0.059, 0.061, 1}}
}
local nextId = 100
createTransformGroup = function()
    nextId = nextId + 1
    return nextId
end
clone = function(src)
    nextId = nextId + 1
    nodeProps[nextId] = {colorScale = {0.043, 0.047, 0.051, 1}, clonedFrom = src}
    return nextId
end
link = function() end
setTranslation = function() end
setRotation = function() end
setScale = function() end
setVisibility = function() end
getTranslation = function() return 0, 0, 0 end
getRotation = function() return 0, 0, 0 end
getScale = function() return 1, 1, 1 end
getVisibility = function() return false end
getMaterial = function() return 1 end
setMaterial = function() end
getChild = function() return 0 end
entityExists = function() return true end
delete = function() end
getHasShaderParameter = function(node, param, index)
    return param == "colorScale" and index == 0 and nodeProps[node] ~= nil and nodeProps[node].colorScale ~= nil
end
getShaderParameter = function(node, _, index)
    assert(index == 0)
    return unpack(nodeProps[node].colorScale)
end
setShaderParameter = function(node, param, r, g, b, a, shared, index)
    assert(param == "colorScale" and not shared and index == 0)
    nodeProps[node].colorScale = {r, g, b, a}
end

dofile("scripts/items/ADS_DrainPanHandTool.lua")

local handTool = {
    isClient = true,
    components = {},
    i3dMappings = {panPivot = 20, panGrip = 21},
    ["spec_ADS.adsCanisterHandTool"] = {vehicle = pan},
    ["spec_ADS.adsDrainPanHandTool"] = {},
    getNextDirtyFlag = function() return 1 end,
    getCarryingPlayer = function() return nil end,
    getIsHeld = function() return true end,
    raiseActive = function() end
}
ADS_DrainPanHandTool.onLoad(handTool)
ADS_DrainPanHandTool.onUpdate(handTool, 16)

local copiedBody
for id, props in pairs(nodeProps) do
    if props.clonedFrom == 10 then
        copiedBody = id
        break
    end
end
assert(copiedBody ~= nil, "bodyCopy was cloned from the drain pan visual")
local c = nodeProps[copiedBody].colorScale
assert(c[1] == 0.178 and c[2] == 0.059 and c[3] == 0.061, "held drain pan proxy inherits body colorScale")

print("ADS_DrainPanColorTest: PASS")
