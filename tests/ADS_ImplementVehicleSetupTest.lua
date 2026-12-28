-- Verifies implement vehicle setup (ADS_VehicleSetup, ADS_VehicleProfile,
-- ADS_ImplementState, ADS_VehicleSetupDialog) and radial setup submenu
-- (ADS_ServicePointHud), including front hopper meter drive overrides.

local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function approx(actual, expected, label)
    checks = checks + 1
    assert(math.abs((tonumber(actual) or 0) - expected) <= 1e-6,
        label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_modsDirectory = "C:/Mods/"
g_baseDirectory = "C:/Game/"
FillType = {ELECTRICCHARGE = 777, DIESEL = 1, METHANE = 2, DEF = 3, PETROL = 4, GASOLINE = 5}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 1}}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
WorkAreaType = {AUXILIARY = 99, CULTIVATOR = 2, PLOW = 1, ROLLER = 3}
Logging = {warning = function() end}
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end}
HandToolHands = {onDraw = function() end}
InfoDialog = {show = function() end}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}

local files = {}
local function newXml(data, filename)
    local xml = {data = data}
    function xml:hasProperty(path)
        for key in pairs(self.data) do
            if key == path or key:sub(1, #path + 1) == path .. "." or key:sub(1, #path + 1) == path .. "#" then
                return true
            end
        end
        return false
    end
    function xml:getString(path) return self.data[path] end
    function xml:getBool(path) return self.data[path] end
    function xml:getFloat(path) return self.data[path] end
    xml.getInt = xml.getFloat
    function xml:setString(path, value) self.data[path] = value end
    xml.setValue = xml.setString
    function xml:getValue(path, fallback)
        if self.data[path] == nil then return fallback end
        return self.data[path]
    end
    xml.setBool, xml.setFloat, xml.setInt = xml.setString, xml.setString, xml.setString
    function xml:save() files[filename] = self.data end
    function xml:delete() end
    return xml
end
XMLFile = {
    create = function(_, path) return newXml({}, path) end,
    loadIfExists = function(_, path) return files[path] ~= nil and newXml(files[path]) or nil end
}
fileExists = function(path) return files[path] ~= nil end
getUserProfileAppPath = function() return "C:/profile/" end
createFolder = function() end

local isServerMission = true
local isMasterUser = true
local missionVehicles = {}
g_currentMission = {
    time = 0,
    isMasterUser = false,
    missionInfo = {savegameDirectory = "C:/save1"},
    missionDynamicInfo = {isMultiplayer = false},
    getIsServer = function() return isServerMission end,
    vehicleSystem = {vehicles = missionVehicles}
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_ImplementState.lua")

local broadcasts = {}
ADS_VehicleSetupEvent = {
    broadcastModel = function(key, values)
        broadcasts[#broadcasts + 1] = {key = key, values = values}
    end
}
ADS_Main = {vehicles = {}}

local resetGeometryCalls = 0
ADS_ServicePoints = {
    resetGeometryCache = function() resetGeometryCalls = resetGeometryCalls + 1 end
}

local storeItems = {}
g_storeManager = {getItemByXMLFilename = function(_, filename) return storeItems[filename] end}

local cultivKey = "basegame:data/vehicles/test/cultivator_mod.xml"
local trailerKey = "basegame:data/vehicles/test/trailer_mod.xml"
storeItems["data/vehicles/test/cultivator_mod.xml"] = {specs = {year = 2018}}
storeItems["data/vehicles/test/trailer_mod.xml"] = {specs = {year = 2019}}

local function makeImplement(configPath, category, opts)
    opts = opts or {}
    local spec = {}
    local v = {
        uniqueId = opts.uniqueId or "impl_1",
        isServer = true,
        isDeleted = false,
        configFileName = configPath,
        configurations = opts.configurations,
        spec_fillUnit = opts.fillUnit,
        speedKmh = opts.speedKmh or 0,
        underService = opts.underService == true,
        dirtyRaised = 0,
        spec_AdvancedDamageSystemImplement = spec,
        spec_cultivator = opts.isCultivator ~= false and {} or nil,
        spec_sowingMachine = opts.seeder and {} or nil,
        spec_roller = opts.roller and {} or nil,
        spec_weeder = opts.weeder and {} or nil,
        spec_wheels = opts.trailed and {wheels = {{radius = 0.4}}} or nil,
        spec_workArea = opts.workAreas and {workAreas = opts.workAreas} or opts.seeder and {workAreas = {{type = WorkAreaType.SOWINGMACHINE}}}
            or opts.isCultivator ~= false and {workAreas = {{type = WorkAreaType.CULTIVATOR}}} or nil,
        spec_trailer = opts.isTrailer == true and {tipSides = {{}}} or nil,
        spec_connectionHoses = opts.hasLines == true and {hoseNodes = {{type = "hydraulicIn"}}} or nil,
        spec_foldable = opts.hasFoldable == true and {hasFoldingParts = true, foldingParts = {{}}} or nil,
        spec_attachable = {inputAttacherJoints = {{jointType = opts.trailed and AttacherJoints.JOINTTYPE_TRAILER or opts.isFrontLoader
            and AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER or AttacherJoints.JOINTTYPE_IMPLEMENT}}},
        spec_attacherJoints = opts.isFrontLoader and {attacherJoints = {{jointType = 9}}} or nil,
        spec_cylindered = opts.isFrontLoader
            and {movingTools = {{axis = "AXIS_FRONTLOADER_ARM", rotSpeed = 1}}} or nil,
        getName = function() return opts.modelName or "TEST_MOD" end,
        getFullName = function() return opts.fullName or "Test Cultivator" end,
        getBrand = function() return 1 end,
        getLastSpeed = function(self) return self.speedKmh end,
        getTotalMass = function() return opts.massTonnes or 4.0 end,
        isUnderService = function(self) return self.underService == true end,
        raiseDirtyFlags = function(self) self.dirtyRaised = self.dirtyRaised + 1 end
    }
    spec.dirtyFlag = 1
    spec.isExcludedByPlayer = false
    ADS_ImplementState.initializeState(v)
    ADS_VehicleProfile.resolveImplementProfile(v)
    ADS_ImplementState.detectCapabilities(v)
    if opts.initComponents ~= false then
        spec.components = {}
        spec.failures = {}
        ADS_Components.finalizeLoadedState(v)
        ADS_Consumables.normalizeImplementState(v)
        ADS_Main.vehicles[v.uniqueId] = v
    end
    missionVehicles[v.uniqueId] = v
    return v
end

local S = ADS_VehicleSetup
local D = nil
dofile("scripts/ADS_Units.lua")
dofile("gui/dialogs/ADS_VehicleSetupDialog.lua")
D = ADS_VehicleSetupDialog

-- Catalog and per-model construction must agree with the installed components.
do
    local function check(value, label) equal(value, true, label) end
    WorkAreaType.SOWINGMACHINE = 91
    local function drill(path)
        local file = "data/vehicles/" .. path .. ".xml"
        storeItems[file] = {categoryName = "SEEDERS"}
        return makeImplement(file, "SEEDERS", {uniqueId = path, isCultivator = false, seeder = true})
    end
    local function installed(v, id)
        return ADS_Components.hasComponent(v, id)
    end
    local versa = drill("horsch/versa3KR/versa")
    local espro = drill("kuhn/espro6000RC/espro6000RC")
    local matrix = drill("grimme/matrix1800/matrix1800")
    local bar = drill("kuhn/btfr6030/btfr6030")
    local caps = versa.spec_AdvancedDamageSystemImplement.implementCapabilities
    equal(caps.seeding.meterDrive, "electric", "mechanical drill can have electric metering")
    check(installed(versa, "seedMeter") and not installed(versa, "seedMechanicalFan")
        and not installed(versa, "seedHydraulicFan")
        and not installed(versa, "seedDistribution") and not installed(versa, "cultivatorTines"),
        "Versa excludes the separate Kredo and blower")
    check(installed(espro, "seedHydraulicFan") and not installed(espro, "seedMechanicalFan")
        and installed(espro, "seedDistribution")
        and installed(espro, "harrowDiscs") and not installed(espro, "implementRunningGear"),
        "combined drill adds pneumatic delivery and soil tools")
    check(installed(bar, "seedDistribution") and installed(bar, "cultivatorTines")
        and not installed(bar, "seedMeter") and not installed(bar, "seedMechanicalFan")
        and not installed(bar, "seedHydraulicFan"), "remote hopper owns meter and fan")
    equal(matrix.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.method, "precision", "precision")
    check(not installed(matrix, "seedMechanicalFan") and not installed(matrix, "seedHydraulicFan"),
        "precision does not imply a blower")
    local fields = {}
    for _, state in ipairs(S.getFieldStates(versa)) do fields[state.path] = state.value end
    equal(fields["seeding.delivery"], "gravity", "delivery setup field")
    equal(fields["tillage.hasTransportChassis"], nil, "no running gear selector")
    equal(fields["tillage.profile"], nil, "no duplicate tillage selector")
    check(not S.isValidValue("seeding.preparation", "plow"), "invalid soil tool rejected")
end

local cultiv = makeImplement("data/vehicles/test/cultivator_mod.xml", "CULTIVATORS", {
    uniqueId = "cultiv_1",
    fullName = "CultiMod 400",
    massTonnes = 4.0,
    hasFoldable = false,
    hasLines = false
})
local trailer = makeImplement("data/vehicles/test/trailer_mod.xml", "TRAILERS", {
    uniqueId = "trailer_1",
    fullName = "TipperMod 1200",
    isCultivator = false,
    isTrailer = true,
    initComponents = false
})

-- 1. Field states: supported implement gets general + tillage + hydraulics tabs (10 fields), unsupported rejected
equal(S.getFieldStates(trailer), nil, "unsupported trailer has no setup field states")
local states, modelKey = S.getFieldStates(cultiv)
equal(modelKey, cultivKey, "implement catalog key resolved")
equal(#states, 10, "implement has 10 setup fields")

local byPath = {}
for _, state in ipairs(states) do byPath[state.path] = state end
equal(byPath["year"].value, 2018, "store year resolved as default")
equal(byPath["tillage.profile"].value, "cultivator", "detected cultivator profile")
equal(byPath["tillage.hasRotatingSoilBearings"].value, false, "cultivator default has no soil bearings")
equal(byPath["tillage.hasJointLubrication"].value, false, "rigid cultivator default has no joint grease point")
equal(byPath["tillage.hasTransportChassis"].value, false, "mounted cultivator default has no transport chassis")
equal(byPath["hydraulics.hasHydraulicLines"].value, false, "default hydraulic lines false")
equal(byPath["hydraulics.hasHydraulicCylinders"].value, false, "default hydraulic cylinders false")
approx(byPath["hydraulics.strokeFlowLpm"].value, 120, "strokeFlowLpm estimated from mass (4t * 2.5 / 5 * 60)")
equal(byPath["hydraulics.strokeFlowLpm"].field.labelKey, "ads_vs_field_hydraulics_implementStrokeFlowLpm",
    "implement strokeFlowLpm uses cylinder flow label")

-- 2. Dialog block reasons & validation
isServerMission = false
g_currentMission.isMasterUser = false
equal(D.getBlockReason(cultiv), S.RESULTS.NO_ACCESS, "dialog blocks non-admin")
equal(D.getBlockReason(trailer), S.RESULTS.NO_ACCESS, "dialog checks access first")
g_currentMission.isMasterUser = true
equal(D.getBlockReason(trailer), S.RESULTS.NO_VEHICLE, "dialog rejects unsupported implement")
cultiv.speedKmh = 1.0
equal(D.getBlockReason(cultiv), S.RESULTS.MOVING, "dialog blocks moving implement at 1.0 km/h")
cultiv.speedKmh = 0.99
equal(D.getBlockReason(cultiv), nil, "dialog allows implement below 1.0 km/h")

isServerMission = true
equal(S.handleRequest(cultiv, {["tillage.profile"] = "discHarrow"}, false), S.RESULTS.NO_ACCESS, "server rejects non-admin")
cultiv.speedKmh = 1.5
equal(S.handleRequest(cultiv, {["tillage.profile"] = "discHarrow"}, true), S.RESULTS.MOVING, "server rejects moving implement")
cultiv.speedKmh = 0.0
cultiv.underService = true
equal(S.handleRequest(cultiv, {["tillage.profile"] = "discHarrow"}, true), S.RESULTS.MODEL_IN_SERVICE, "server rejects implement in service")
cultiv.underService = false

-- 3. Live apply: reclassifying cultivator -> discHarrow + enabling chassis, hydraulics & joint grease
local geomBefore = resetGeometryCalls
local dirtyBefore = cultiv.dirtyRaised
local res = S.handleRequest(cultiv, {
    year = 2005,
    reliability = 1.45,
    maintainability = 0.85,
    ["tillage.profile"] = "discHarrow",
    ["tillage.hasJointLubrication"] = true,
    ["tillage.hasTransportChassis"] = true,
    ["hydraulics.hasHydraulicLines"] = true,
    ["hydraulics.hasHydraulicCylinders"] = true,
    ["hydraulics.strokeFlowLpm"] = 65
}, true)
equal(res, S.RESULTS.OK, "valid implement setup request succeeds")
equal(#broadcasts, 1, "model change broadcasts to peers")
assert(resetGeometryCalls > geomBefore, "geometry cache reset on implement setup apply")
assert(cultiv.dirtyRaised > dirtyBefore, "implement dirty flag raised after refresh")

local cap = cultiv.spec_AdvancedDamageSystemImplement.implementCapabilities
equal(cap.tillageProfile, "discHarrow", "implement profile overridden to discHarrow")
equal(cap.hasRotatingSoilBearings, true, "discHarrow enables rotating soil bearings")
equal(cap.hasJointLubrication, true, "joint lubrication enabled")
equal(cap.hasTransportChassis, true, "transport chassis enabled")
equal(cap.hasHydraulicLines, true, "hydraulic lines enabled")
equal(cap.hasHydraulicCylinders, true, "hydraulic cylinders enabled")

local spec = cultiv.spec_AdvancedDamageSystemImplement
equal(spec.year, 2005, "implement year updated")
approx(spec.reliability, 1.45, "implement reliability updated")
approx(spec.maintainability, 0.85, "implement maintainability updated")
equal(spec.components.cultivatorTines, nil, "old cultivatorTines removed on profile change")
assert(spec.components.harrowDiscs ~= nil, "new harrowDiscs installed")
assert(spec.components.implementToolBearings ~= nil, "new implementToolBearings installed")
assert(spec.components.implementHydraulicHoses ~= nil, "new implementHydraulicHoses installed")
assert(spec.components.implementHydraulicCylinders ~= nil, "new implementHydraulicCylinders installed")
-- Note: implementRunningGear component is currently deferred in ADS_Components.lua, so hasTransportChassis updates capability cleanly without spawning a component yet.

local flowVal, flowSource = ADS_Hydraulic.getDataValue(cultiv, "strokeFlowLpm")
approx(flowVal, 65, "ADS_Hydraulic reads player-configured implement strokeFlowLpm")
equal(flowSource, ADS_VehicleProfile.PLAYER_SOURCE, "ADS_Hydraulic reports player source")

-- 4. Dialog locking rule: strokeFlowLpm locks only when both cylinders and lines are false
local dialog = D.new()
dialog:setVehicle(cultiv)
local flowState, cylState, linesState
for _, st in ipairs(dialog.states) do
    if st.path == "hydraulics.strokeFlowLpm" then flowState = st
    elseif st.path == "hydraulics.hasHydraulicCylinders" then cylState = st
    elseif st.path == "hydraulics.hasHydraulicLines" then linesState = st end
end
assert(flowState ~= nil and cylState ~= nil and linesState ~= nil, "hydraulics states present in dialog")

local function makeMockCell()
    local attrs = {
        fieldName = {setText = function(s, t) s.text = t end, setTextColor = function() end},
        fieldDefault = {setText = function() end},
        fieldValue = {setTexts = function() end, setState = function() end, setDisabled = function(s, d) s.disabled = d end},
        fieldReset = {setVisible = function() end},
        fieldResetIcon = {setImageFilename = function() end},
        sourceBadge = {},
        sourceBadgeText = {setText = function() end}
    }
    return {attrs = attrs, getAttribute = function(self, name) return self.attrs[name] end}
end

dialog.sections = {{items = {flowState}}}
local cellOpen = makeMockCell()
dialog:populateCellForItemInSection(nil, 1, 1, cellOpen)
equal(cellOpen.attrs.fieldValue.disabled, false, "strokeFlowLpm editable while hydraulics fitted")

dialog.draft["hydraulics.hasHydraulicCylinders"] = false
dialog.draft["hydraulics.hasHydraulicLines"] = false
local cellLocked = makeMockCell()
dialog:populateCellForItemInSection(nil, 1, 1, cellLocked)
equal(cellLocked.attrs.fieldValue.disabled, true, "strokeFlowLpm disabled when both cylinders and lines are false")

do
    local loaderFile = "data/vehicles/test/loader.xml"
    storeItems[loaderFile] = {specs = {year = 2023}}
    local loader = makeImplement(loaderFile, "FRONTLOADERS",
        {uniqueId = "loader", isCultivator = false, isFrontLoader = true, massTonnes = 0.8})
    equal(D.getBlockReason(loader), nil, "admin can configure a detached loader")
    local loaderFields = {}
    for _, state in ipairs(S.getFieldStates(loader)) do loaderFields[state.path] = state.value end
    equal(loaderFields["year"], 2023, "loader model year is exposed")
    equal(loaderFields["tillage.profile"], nil, "loader has no tillage profile selector")
    approx(loaderFields["hydraulics.liftCapacityKg"], ADS_Hydraulic.getImplementLiftCapacityKg(loader), "loader lift uses simulation value")
    approx(loaderFields["hydraulics.strokeFlowLpm"], ADS_Hydraulic.getImplementCylinderFlowLpm(loader), "loader flow uses simulation value")
    isServerMission = true
    equal(S.handleRequest(loader, {["hydraulics.liftCapacityKg"] = 1800, ["hydraulics.strokeFlowLpm"] = 42}, true),
        S.RESULTS.OK, "server saves the settings for the loader model")
    approx(ADS_Hydraulic.getImplementLiftCapacityKg(loader), 1800, "configured capacity is used")
    approx(ADS_Hydraulic.getImplementCylinderFlowLpm(loader), 42, "configured flow is used")
    function loader:getAttacherVehicle() return {} end
    equal(D.getBlockReason(loader), S.RESULTS.NO_VEHICLE, "mounted loader cannot open separate setup")
    equal(S.validateRequest(loader, true), S.RESULTS.NO_VEHICLE, "server refuses stale setup on mounting")
end

do
    local drill = ADS_Main.vehicles["kuhn/espro6000RC/espro6000RC"]
    local meter = ADS_Components.getComponentState(drill, "seedMeter")
    meter.resource = 0.63
    equal(S.handleRequest(drill, {["seeding.delivery"] = "gravity", ["seeding.fanDrive"] = "none",
        ["seeding.preparation"] = "none"}, true), S.RESULTS.OK, "apply seeder override")
    equal(ADS_Components.hasComponent(drill, "seedDistribution"), false, "gravity removes distribution")
    equal(ADS_Components.hasComponent(drill, "seedHydraulicFan"), false, "no hydraulic fan after override")
    equal(ADS_Components.hasComponent(drill, "seedMechanicalFan"), false, "no mechanical fan after override")
    equal(ADS_Components.hasComponent(drill, "harrowDiscs"), false, "no disc harrow after override")
    approx(ADS_Components.getComponentState(drill, "seedMeter").resource, 0.63, "meter condition retained")
    equal(S.handleRequest(drill, {}, true), S.RESULTS.OK, "restore catalog")
    equal(ADS_Components.hasComponent(drill, "seedDistribution"), true, "catalog restores distribution")
end

dofile("gui/hud/ADS_ServicePointHud.lua")
local hud = ADS_ServicePointHud
do
    local file = "data/vehicles/unia/fenix3000/fenix3000.xml"
    storeItems[file] = {categoryName = "SEEDERS"}
    local drill = makeImplement(file, "SEEDERS", {uniqueId = "fenix", isCultivator = false, seeder = true})
    equal(hud.getPointIconPath("inspection", drill), "images/icons/vehicles/seeder.dds", "drill radial icon")
    equal(hud.getPointIconPath("inspection", cultiv), "images/icons/vehicles/tillagePlow.dds", "soil tool radial icon")
    local function flows(vehicle)
        local fields = {}
        for _, state in ipairs(S.getFieldStates(vehicle)) do fields[state.path] = state.value end
        return fields["hydraulics.motorFlowLpm"], fields["hydraulics.strokeFlowLpm"]
    end
    local function motorLocked(vehicle, fanDrive)
        local setup = D.new()
        setup:setVehicle(vehicle)
        if fanDrive ~= nil then setup.draft["seeding.fanDrive"] = fanDrive end
        for _, field in ipairs(setup.states) do
            if field.path == "hydraulics.motorFlowLpm" then
                local cell = makeMockCell()
                setup.sections = {{items = {field}}}
                setup:populateCellForItemInSection(nil, 1, 1, cell)
                return cell.attrs.fieldValue.disabled
            end
        end
    end
    equal(motorLocked(drill), false, "hydraulic fan flow is editable")
    equal(motorLocked(ADS_Main.vehicles["horsch/versa3KR/versa"]), true, "no motor demand on a gravity drill")
    local legacy = makeImplement("data/vehicles/test/legacyDrill.xml", "SEEDERS",
        {uniqueId = "legacyDrill", isCultivator = false, seeder = true})
    legacy.adsHydraulicXmlValues = {motorFlowLpm = 17}
    equal(flows(legacy), 17, "legacy mod retains its explicit XML hydraulic drive")
    equal(legacy.spec_AdvancedDamageSystemImplement.implementCapabilities.hasHydraulicLines, true,
        "hydraulic meter requires supply lines")
    equal(S.handleRequest(legacy, {["seeding.meterDrive"] = "electric"}, true), S.RESULTS.OK, "override legacy drive")
    equal(flows(legacy), 0, "explicit electric drive suppresses legacy flow")
    equal(ADS_Components.hasComponent(legacy, "seedElectricMeterDrive"), true, "electric override installs electric drive")
    equal(ADS_Components.hasComponent(legacy, "seedHydraulicMeterDrive"), false, "electric override removes hydraulic drive")
    local motor, cylinder = flows(drill)
    equal(motor, 30, "Fenix motor demand")
    equal(cylinder, 25, "Fenix cylinder flow")
    equal(flows(cultiv), nil, "no motor selector on ordinary cultivator")
    equal(flows(ADS_Main.vehicles["horsch/versa3KR/versa"]), 0, "Versa has no continuous load")
    equal(S.handleRequest(drill, {["hydraulics.motorFlowLpm"] = 24}, true), S.RESULTS.OK, "set working flow")
    equal(ADS_Hydraulic.getDataValue(drill, "motorFlowLpm"), 24, "simulation uses working flow")
    equal(ADS_Hydraulic.getDataValue(drill, "strokeFlowLpm"), 25, "stroke flow unchanged")
    equal(motorLocked(drill, "mechanical"), true, "draft drive type locks a configured flow")
    equal(S.handleRequest(drill, {["hydraulics.motorFlowLpm"] = 24, ["seeding.fanDrive"] = "mechanical"}, true),
        S.RESULTS.OK, "switch to mechanical fan")
    equal(ADS_Components.hasComponent(drill, "seedMechanicalFan"), true, "mechanical fan installed after setup change")
    equal(ADS_Components.hasComponent(drill, "seedHydraulicFan"), false, "hydraulic fan removed after setup change")
    equal(flows(drill), 0, "stored flow does not override mechanical drive")
    equal(ADS_Hydraulic.getDataValue(drill, "motorFlowLpm"), nil, "no motor after setup refresh")
    equal(motorLocked(drill, "hydraulic"), false, "draft drive change reopens rating")
    equal(S.handleRequest(drill, {}, true), S.RESULTS.OK, "reset working flow")
    equal(flows(drill), 30, "reset restores Fenix profile")
end

-- Front hoppers have no sowing work area, even when fitted with a packer.
do
    local function hopper(path, wheel, client)
        local file = "data/vehicles/" .. path .. ".xml"
        storeItems[file] = {categoryName = "SEEDTANKS"}
        return makeImplement(file, "SEEDTANKS", {uniqueId = path .. wheel .. (client and "_client" or ""), isCultivator = false,
            fillUnit = {}, configurations = {wheel = wheel}, hasLines = true})
    end
    local state, components = ADS_ImplementState, ADS_Components
    equal(state.isSupportedImplement(hopper("test/plainTank", 1)), false, "unknown supply tank")
    local consumables = ADS_Consumables
    local chain = "implementChainLubrication"
    local function write(stream, value)
        stream[#stream + 1] = value
        return value
    end
    local function read(stream)
        stream.index = stream.index + 1
        assert(stream[stream.index] ~= nil)
        return stream[stream.index]
    end
    streamWriteFloat32, streamWriteBool = write, write
    streamReadFloat32, streamReadBool = read, read
    bitAND = function(mask, flag) return mask == flag and flag or 0 end
    local plain = {index = 0}
    consumables.writeImplementStream(hopper("test/plainTank", 1), plain)
    equal(#plain, 12, "plain supply tank keeps the two-point layout")
    for _, model in ipairs({
        {"kuhn/tf1512/tf1512", 1, true, true, 30},
        {"horsch/partner1600FT/partner1600FT", 1, false, false, 45},
        {"horsch/partner1600FT/partner1600FT", 2, true, false, 45},
        {"horsch/partner1600FT/partner1600FT", 3, true, false, 45},
        {"sola/aura/aura", 1, false, false, 15},
        {"sola/aura/aura", 2, true, true, 15},
    }) do
        local path, wheel, packer, pivot, flow = unpack(model)
        local v = hopper(path, wheel)
        local spec = v.spec_AdvancedDamageSystemImplement
        local label = v.uniqueId .. " "
        equal(state.isSupportedImplement(v), true, label .. "supported")
        equal(spec.implementCapabilities.hasWorkAreas, false, label .. "no sowing area")
        local expected = {implementFrame = true, implementHydraulicHoses = true,
            seedMeter = true, seedElectricMeterDrive = true, seedHydraulicFan = true,
            rollerDrums = packer, implementToolBearings = packer}
        for id, installed in pairs(expected) do
            equal(components.hasComponent(v, id), installed, label .. id)
        end
        for id in pairs(spec.components) do equal(expected[id], true, label .. "unexpected " .. id) end
        local function available(key) return ADS_Consumables.getConsumableState(v, key) ~= nil end
        equal(available("implementFasteners"), true, label .. "fasteners")
        equal(available("implementBearingLubrication"), packer, label .. "bearings")
        equal(available("implementJointLubrication"), pivot, label .. "pivot")
        equal(available("implementChainLubrication"), false, label .. "no chain")
        local fields = {}
        for _, field in ipairs(S.getFieldStates(v)) do fields[field.path] = field.value end
        equal(fields["seeding.method"], nil, label .. "no sowing method")
        equal(fields["seeding.preparation"], nil, label .. "packer follows purchase")
        equal(fields["seeding.meterDrive"], "electric", label .. "meter")
        equal(fields["seeding.fanDrive"], "hydraulic", label .. "fan")
        equal(ADS_Hydraulic.getDataValue(v, "motorFlowLpm"), flow, label .. "fan flow")

        local hitch = spec.hitchContext
        hitch.isAttached, hitch.isLowered = true, true
        hitch.rootVehicle = {spec_motorized = {}, getIsMotorStarted = function() return true end}
        local level, powered, physics = 500, true, {hasGroundContact = true}
        v.speedKmh = 8
        v.getIsOnField = function() return true end
        v.getIsTurnedOn = function() return powered end
        v.getFillUnitFillLevel = function(_, index) assert(index == 1) return level end
        v.spec_wheels = {wheels = {{physics = physics}}}
        local function sample(now, meter, fan, contact)
            state.updateOperatingState(v, now)
            equal(components.isComponentActive(v, "seedMeter"), meter, label .. "meter " .. now)
            equal(components.isComponentActive(v, "seedElectricMeterDrive"), meter, label .. "drive " .. now)
            equal(components.isComponentActive(v, "seedHydraulicFan"), fan, label .. "fan " .. now)
            equal(spec.operatingState.hasWorkContact, contact, label .. "ground " .. now)
            if packer then equal(components.isComponentActive(v, "rollerDrums"), contact, label .. "roller " .. now) end
        end
        sample(1000, false, true, packer)
        level, hitch.isLowered = 499, false
        sample(1250, true, true, false)
        hitch.isLowered, physics.hasGroundContact = true, false
        sample(1500, false, true, false)
        level, powered = 498, false
        sample(1750, false, false, false)
        powered, v.speedKmh, level = true, 0, 490
        sample(2000, false, true, false)
        hitch.isAttached = false
        sample(2250, false, false, false)
        hitch.isAttached, v.speedKmh, level = true, 8, 400
        sample(2500, false, true, false)
        level, physics.hasGroundContact, physics.wheelShapeCreated = 501, true, false
        sample(2750, false, true, false)
        level = 500
        hitch.rootVehicle.getIsMotorStarted = function() return false end
        sample(3000, false, false, false)

        -- A joining client may still have the factory electric drive when the
        -- server sends the chain oil level for the player's mechanical drive.
        v.speedKmh, hitch.isAttached = 0, false
        local client = hopper(path, wheel, true)
        client.isServer = false
        ADS_Main.vehicles[client.uniqueId], missionVehicles[client.uniqueId] = nil, nil
        equal(S.handleRequest(v, {["seeding.meterDrive"] = "mechanical"}, true), S.RESULTS.OK, label .. "chain drive")
        local point = consumables.getConsumableState(v, chain)
        point.level = 0.43
        consumables.loadImplementState(v, newXml({}), "impl")
        equal(point.level, 1, label .. "legacy hopper without chain data")
        point.level, point.lastReplacementOperatingHours = 0.17, 4.5
        local xml = newXml({})
        consumables.saveImplementState(v, xml, "impl")
        local chainPath = "impl.consumables." .. chain
        equal(xml.data[chainPath .. "#level"], 0.17, label .. "saved chain oil")
        equal(xml.data[chainPath .. "#greasePremium"], nil, label .. "chain saves no blend")
        xml.data[chainPath .. "#greaseLizard"], xml.data[chainPath .. "#greasePremium"] = 0.25, 0.75
        point.level, point.lastReplacementOperatingHours = 1, nil
        consumables.loadImplementState(v, xml, "impl")
        approx(consumables.getLowestSupportedLubricationLevel(v), 0.17, label .. "chain included in inspection")
        local join = {index = 0}
        consumables.writeImplementStream(v, join)
        -- Legacy hopper stream: two grease points, chain level, three shares,
        -- service hours, then the two fastener fields.
        equal(#join, 17, label .. "legacy hopper stream size")
        equal(join[12], 0, label .. "reserved Lizard slot")
        equal(join[14], 1, label .. "reserved Premium slot")
        join[12], join[14] = 0.25, 0.75
        consumables.readImplementStream(client, join)
        equal(join.index, #join, label .. "join stream alignment")
        local remote = client.spec_AdvancedDamageSystemImplement.consumables[chain]
        approx(remote.level, 0.17, label .. "joined chain level")
        equal(remote.greaseShares, nil, label .. "legacy blend ignored on join")
        equal(remote.tier, nil, label .. "chain has no grease grade")
        approx(remote.lastReplacementOperatingHours, 4.5, label .. "joined service hours")
        equal(consumables.getConsumableState(client, chain), nil, label .. "electric drive hides chain")
        spec.adsDirtyFlag_consumables = 2
        consumables.initializeImplementSyncState(v)
        point.level = 0.62
        equal(consumables.markImplementDirty(v), true, label .. "chain-only update")
        equal(consumables.markImplementDirty(v), false, label .. "unchanged chain stays clean")
        local update = {index = 0}
        consumables.writeImplementUpdateStream(v, update, spec.adsDirtyFlag_consumables)
        consumables.readImplementUpdateStream(client, update)
        equal(update.index, #update, label .. "update stream alignment")
        approx(remote.level, 0.62, label .. "updated chain level")
        equal(S.handleRequest(v, {}, true), S.RESULTS.OK, label .. "restore factory drive")
        equal(available(chain), false, label .. "no chain after reset")
    end
end

-- The seed kit must leave the base machine intact. Finer uses a separate front tank.
do
    WorkAreaType.WEEDER = 92
    for _, model in ipairs({
        {"dalbo/powerchain800", "DISCHARROWS", "discHarrow", "harrowDiscs", 30},
        {"dalbo/maxiroll630Greenline", "GRASSLANDCARE", "roller", "rollerDrums", 30},
        {"horsch/finer6SL", "CULTIVATORS", "cultivator", "cultivatorTines", nil},
        {"vaderstad/topDown600", "CULTIVATORS", "cultivator", "cultivatorTines", 30},
        {"einboeck/pneumaticstarPro1200", "WEEDERS", "cultivator", "cultivatorTines", 35}
    }) do
        local path, category, profile, tool, flow = unpack(model)
        local file = "data/vehicles/" .. path .. "/" .. path:match("/(.+)$") .. ".xml"
        storeItems[file] = {categoryName = category}
        local weeder, roller = category == "WEEDERS", profile == "roller"
        for variant = weeder and 2 or 1, 2 do
            local fitted = variant == 2
            local trailed = roller or profile == "discHarrow"
            local label = path .. " " .. variant .. " "
            local areas = {{type = weeder and WorkAreaType.WEEDER or roller and WorkAreaType.ROLLER or WorkAreaType.CULTIVATOR}}
            if fitted then areas[2] = {type = WorkAreaType.SOWINGMACHINE} end
            local v = makeImplement(file, category, {uniqueId = label, seeder = fitted, workAreas = areas,
                isCultivator = not roller and not weeder, roller = roller, weeder = weeder, trailed = trailed,
                hasLines = true, fillUnit = {}, configurations = not weeder and {vehicleType = variant} or nil})
            local caps = v.spec_AdvancedDamageSystemImplement.implementCapabilities
            equal(caps.tillageProfile, profile, label .. "soil profile")
            equal(caps.seeding ~= nil, fitted, label .. "seed kit")
            equal(caps.hasTransportChassis, trailed, label .. "original chassis")
            local ownMeter = fitted and flow ~= nil
            for id, present in pairs({[tool] = true, seedMeter = ownMeter, seedElectricMeterDrive = ownMeter,
                seedHydraulicFan = ownMeter, seedDistribution = fitted, seedRowUnits = false, seedOpeners = false}) do
                equal(ADS_Components.hasComponent(v, id), present, label .. id)
            end
            local fields = {}
            for _, field in ipairs(S.getFieldStates(v)) do fields[field.path] = field.value end
            equal(fields["tillage.profile"], profile, label .. "soil setup")
            equal(fields["seeding.method"], nil, label .. "fixed delivery")
            equal(fields["seeding.opener"], nil, label .. "no separate openers")
            equal(fields["seeding.meterDrive"], ownMeter and "electric" or nil, label .. "meter setup")
            equal(fields["seeding.fanDrive"], ownMeter and "hydraulic" or nil, label .. "fan setup")
            equal(fields["hydraulics.motorFlowLpm"], ownMeter and flow or nil, label .. "flow setup")
            equal(ADS_Hydraulic.getDataValue(v, "motorFlowLpm"), ownMeter and flow or nil, label .. "motor demand")
        end
    end
end

-- Hitch share of a wheeled three-point implement.
do
    dofile("scripts/core/ADS_VehicleState.lua")
    localToLocal = function(node, root) return 0, 0, node.z - root.z end
    worldToLocal = function(root, x, y, z) return x, y, z - root.z end
    local path = "hydraulics.hitchLoadShare"
    local v = makeImplement("data/vehicles/test/wheeledDrill.xml", "SEEDERS",
        {uniqueId = "wheeledDrill", isCultivator = false, seeder = true})
    local function state(wanted)
        for _, entry in ipairs(S.getFieldStates(v)) do
            if entry.path == (wanted or path) then return entry end
        end
    end
    equal(state(), nil, "no hitch share without wheels")
    v.rootNode = {z = 0}
    v.spec_wheels = {wheels = {{driveNode = {z = -2}, physics = {hasGroundContact = true}}}}
    v.spec_attachable = {inputAttacherJoints = {{jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, node = {z = 4}}}}
    v.getOverallCenterOfMass = function() return 0, 0, -0.9 end
    v.getTotalMass = function() return 10 end
    local entry = state()
    approx(entry.value, 0.18, "calculated hitch share")
    equal(entry.source, "geometry", "calculated source")

    local dialog = D.new()
    dialog:setVehicle(v)
    dialog.fieldList = {reloadData = function() end}
    dialog.activeTab = "hydraulics"
    dialog:reloadFields()
    local cells = {}
    local function element(name)
        cells[name] = cells[name] or {setText = function(self, text) self.text = text end,
            setTexts = function(self, texts) self.texts = texts end, setState = function(self, index) self.state = index end,
            setDisabled = function(self, value) self.disabled = value end, setVisible = function() end,
            setImageFilename = function() end}
        return cells[name]
    end
    for index, item in ipairs(dialog.sections[1].items) do
        if item.path == path then
            dialog:populateCellForItemInSection(nil, 1, index, {getAttribute = function(_, name) return element(name) end})
        end
    end
    local option = cells.fieldValue
    equal(option.disabled, false, "hitch share is editable")
    equal(option.texts[option.state], "18 % (1800 kg)", "share with its mass")
    equal(cells.fieldDefault.text, "18 % (1800 kg)", "default with its mass")
    equal(#option.texts, 96, "5 to 100 percent in steps of one")
    local hud, i18n = ADS_Config.HUD, g_i18n
    ADS_Config.HUD = {UNIT_SYSTEM = 2}
    g_i18n = {hasText = function() return false end, getText = function(_, key) return key end}
    for index, item in ipairs(dialog.sections[1].items) do
        if item.path == path then
            dialog:populateCellForItemInSection(nil, 1, index, {getAttribute = function(_, name) return element(name) end})
        end
    end
    equal(option.texts[option.state], "18 % (3968 ads_unit_lb)", "share with its mass in pounds")
    equal(cells.fieldDefault.text, "18 % (3968 ads_unit_lb)", "default with its mass in pounds")
    ADS_Config.HUD, g_i18n = hud, i18n
    dialog:onClickValue(option.state + 12, option)
    approx(dialog.draft[path], 0.30, "chosen share")

    equal(S.handleRequest(v, dialog.draft, true), S.RESULTS.OK, "apply hitch share")
    entry = state()
    approx(entry.value, 0.30, "applied hitch share")
    approx(entry.defaultValue, 0.18, "default stays calculated")
    local share, source = ADS_VehicleState.getHitchLoadShare(v)
    approx(share, 0.30, "simulation uses the applied share")
    equal(source, ADS_VehicleProfile.PLAYER_SOURCE, "player source")
    equal(S.handleRequest(v, {[path] = 1.2}, true), S.RESULTS.INVALID_VALUE, "share above one is refused")
    equal(S.handleRequest(v, {}, true), S.RESULTS.OK, "reset hitch share")
    v.spec_attachable.attacherJoint = v.spec_attachable.inputAttacherJoints[1]
    approx((ADS_VehicleState.getHitchLoadShare(v)), 1.1 / 6, "reset returns to the calculation")

    -- Folding: two rows; the unseen position is "auto" but can be set.
    local foldedPath = path .. "Folded"
    equal(state(foldedPath), nil, "one row without folding parts")
    v.spec_foldable = {hasFoldingParts = true, turnOnFoldDirection = -1, foldAnimTime = 0}
    equal(state().field.labelKey, "ads_vs_field_hydraulics_hitchLoadShareUnfolded", "unfolded label")
    equal(state(foldedPath).value, "auto", "unseen folded position")
    dialog:setVehicle(v)
    dialog:reloadFields()
    for index, item in ipairs(dialog.sections[1].items) do
        if item.path == foldedPath then
            dialog:populateCellForItemInSection(nil, 1, index, {getAttribute = function(_, name) return element(name) end})
        end
    end
    equal(option.disabled, false, "unseen position is editable")
    equal(option.adsChoices[option.state], "auto", "auto is selected")
    dialog:onClickValue(40, option)
    approx(dialog.draft[foldedPath], 0.43, "folded share chosen")
    equal(S.handleRequest(v, dialog.draft, true), S.RESULTS.OK, "apply folded share")
    approx((ADS_VehicleState.getHitchLoadShare(v)), 1.1 / 6, "unfolded stays calculated")
    v.spec_foldable.foldAnimTime = 1
    approx((ADS_VehicleState.getHitchLoadShare(v)), 0.43, "folded share applies when folded")
    dialog:setVehicle(v)
    dialog:reloadFields()
    option.adsPath, option.adsChoices = foldedPath, {"auto"}
    dialog.draft[foldedPath] = nil
    equal(S.handleRequest(v, dialog.draft, true), S.RESULTS.OK, "reset folded share")
    approx((ADS_VehicleState.getHitchLoadShare(v)), 1.1 / 6, "folded returns to the calculation")
end

print("Assertions: " .. checks)
