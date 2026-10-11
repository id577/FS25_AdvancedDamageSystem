-- Trailer chassis/payload must not become hydraulic lift or motion loads.
-- Exercise the real attachment sampler and wear factors with engine APIs mocked.
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
-- Nonstandard IDs catch hardcoded exclusions; 3 is a liftable loader coupling.
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 17,
    JOINTTYPE_TRAILER = 23,
    JOINTTYPE_TRAILERLOW = 29,
    JOINTTYPE_TRAILERCAR = 37,
    JOINTTYPE_WHEELLOADER = 3
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

-- Access the loaded closure without exposing a new production API for a test.
local sampleImplements
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_VehicleState.updateVehicleStateSnapshot, index)
    if name == nil then break end
    if name == "updateImplementChainState" then
        sampleImplements = value
        break
    end
end
assert(sampleImplements ~= nil, "attachment sampler not found")

local function makeObject(mass, groundContact)
    return {
        mass = mass,
        lowered = false,
        spec_cylindered = {movingToolNeedsSound = false},
        spec_foldable = {foldMoveDirection = 0},
        spec_wheels = {wheels = {{physics = {hasGroundContact = groundContact}}}},
        getTotalMass = function(self) return self.mass end,
        getIsLowered = function(self) return self.lowered end
    }
end
local function makeVehicle(object, jointType)
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = {},
        spec_attacherJoints = {
            attacherJoints = {{jointType = jointType, moveAlpha = 0.5}},
            attachedImplements = {{object = object, jointDescIndex = 1}}
        },
        getAttachedImplements = function(self) return self.spec_attacherJoints.attachedImplements end,
        getTotalMass = function() return 10 end,
        getIsMotorStarted = function() return true end,
        getIsADSExcluded = function() return false end,
        getLastSpeed = function() return 0 end
    }
    ADS_VehicleState.initializeState(vehicle)
    ADS_Factors.initializeState(vehicle)
    return vehicle
end
local function checkNoTrailerLoad(vehicle, label)
    sampleImplements(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    equal(spec.liftedMass, 0, label .. " lifted mass")
    equal(spec.operatingMass, 0, label .. " operating mass")
    equal(spec.isImplementLifted, false, label .. " lifted flag")
    local frame
    for _ = 1, 40 do frame = ADS_Factors.update(vehicle, 250) end
    equal(frame.values.hydraulicMotionLoad, 0, label .. " motion wear after 10 seconds")
    equal(frame.values.heavyLift, 0, label .. " holding wear")
    -- The tutorial reads this same cached mass, so neither load warning qualifies.
    equal(spec.operatingMass / 10 > ADS_Config.FACTORS.HYDRAULIC_MOTION_LOAD.MASS_RATIO_THRESHOLD,
        false, label .. " motion tutorial mass threshold")
    equal(spec.liftedMass / 10 > ADS_Config.FACTORS.HEAVY_LIFT.MASS_RATIO_THRESHOLD,
        false, label .. " lift tutorial mass threshold")
end

for _, jointType in ipairs({AttacherJoints.JOINTTYPE_TRAILER, AttacherJoints.JOINTTYPE_TRAILERLOW,
        AttacherJoints.JOINTTYPE_TRAILERCAR}) do
    for _, contact in ipairs({true, false}) do
        local trailer = makeObject(8.3, contact)
        local vehicle = makeVehicle(trailer, jointType)
        local label = "trailer " .. jointType .. " contact=" .. tostring(contact)
        checkNoTrailerLoad(vehicle, label .. " stationary")
        trailer.spec_cylindered.movingToolNeedsSound = true
        checkNoTrailerLoad(vehicle, label .. " cylinders")
        equal(vehicle.spec_AdvancedDamageSystem.isImplementOperating, true,
            "actual trailer hydraulics still signal activity")
        trailer.mass = 30
        checkNoTrailerLoad(vehicle, label .. " loaded cylinders")
        trailer.spec_cylindered.movingToolNeedsSound = false
        trailer.spec_foldable.foldMoveDirection = 1
        checkNoTrailerLoad(vehicle, label .. " folding")
        trailer.spec_foldable.foldMoveDirection = 0
        vehicle.spec_attacherJoints.attacherJoints[1].moveAlpha = 0.7
        checkNoTrailerLoad(vehicle, label .. " coupling motion")
        equal(vehicle.spec_AdvancedDamageSystem.isImplementOperating, false,
            "trailer coupling movement is not hydraulic tool activity")
        equal(vehicle.spec_AdvancedDamageSystem.implements[2].mass, 30,
            "trailer remains in the attachment snapshot with its full mass")
        trailer.getIsPowerTakeOffActive = function() return true end
        sampleImplements(vehicle)
        equal(vehicle.spec_AdvancedDamageSystem.isPtoActive, true, "trailer PTO activity is retained")
    end
end

for _, jointType in ipairs({AttacherJoints.JOINTTYPE_IMPLEMENT, AttacherJoints.JOINTTYPE_WHEELLOADER}) do
    local implement = makeObject(8, false)
    implement.spec_cylindered.movingToolNeedsSound = true
    local vehicle = makeVehicle(implement, jointType)
    sampleImplements(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    equal(spec.liftedMass, 8, "liftable equipment mass retained")
    equal(spec.operatingMass, 8, "liftable equipment motion mass retained")
    equal(spec.isImplementLifted, true, "liftable equipment raised flag retained")
    local frame = ADS_Factors.update(vehicle, 10000)
    equal(frame.values.hydraulicMotionLoad > 0, true, "heavy equipment motion wear retained")
    equal(frame.values.heavyLift > 0, true, "heavy equipment holding wear retained")
    implement.lowered = true
    sampleImplements(vehicle)
    equal(spec.liftedMass, 0, "lowered equipment is not held aloft")
    equal(spec.isImplementLowered, true, "lowered equipment flag retained")
    implement.spec_wheels.wheels[1].physics.hasGroundContact = true
    sampleImplements(vehicle)
    equal(spec.operatingMass, 4, "ground-supported equipment motion load retained")
end

local trailer = makeObject(30, false)
trailer.spec_cylindered.movingToolNeedsSound = true
local vehicle = makeVehicle(trailer, AttacherJoints.JOINTTYPE_TRAILERCAR)
local implement = makeObject(8, false)
implement.spec_cylindered.movingToolNeedsSound = true
vehicle.spec_attacherJoints.attacherJoints[2] = {jointType = AttacherJoints.JOINTTYPE_IMPLEMENT}
vehicle.spec_attacherJoints.attachedImplements[2] = {object = implement, jointDescIndex = 2}
sampleImplements(vehicle)
equal(vehicle.spec_AdvancedDamageSystem.liftedMass, 8, "mixed chain only lifts actual equipment")
equal(vehicle.spec_AdvancedDamageSystem.operatingMass, 8, "mixed chain excludes trailer mass")
vehicle.spec_attacherJoints.attachedImplements = {}
sampleImplements(vehicle)
equal(vehicle.spec_AdvancedDamageSystem.liftedMass, 0, "detach clears lifted mass")
equal(vehicle.spec_AdvancedDamageSystem.operatingMass, 0, "detach clears operating mass")
equal(vehicle.spec_AdvancedDamageSystem.isImplementOperating, false, "detach clears hydraulic activity")
print("ADS_ImplementHydraulicLoadTest: " .. checks .. " checks passed")
