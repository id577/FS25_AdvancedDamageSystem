-- Vehicle hub tests: the characteristics show construction data without marks
-- of their source, tuned values carry a mark, the settings apply without a
-- button, and the buttons follow the rules of the machine.
-- Run from the mod root with a Lua 5.1+ host.

local function equal(actual, expected, message)
    assert(actual == expected, string.format("%s: expected %s, got %s",
        message, tostring(expected), tostring(actual)))
end

-- ==========================================================
--                           STUBS
-- ==========================================================

g_currentModDirectory = ""
Class = function(class, super)
    class.superClass = function() return super end
    return {__index = class}
end
MessageDialog = {new = function(_, mt) return setmetatable({}, mt) end,
    onOpen = function() end, onClose = function() end, update = function() end}
MathUtil = {round = function(value) return math.floor(value + 0.5) end}
FillType = {DIESEL = 1, ELECTRICCHARGE = 2, METHANE = 3}
getNormalizedScreenValues = function(x, y) return x, y end
g_i18n = {
    hasText = function() return true end,
    getText = function(_, key) return key == "shop_neededPowerValue" and "%d kW / %d hp" or key end,
    formatNumber = function(_, value, decimals) return string.format("%." .. (decimals or 0) .. "f", value) end,
    getPower = function(_, hp) return hp, hp / 1.36 end,
    getSpeed = function(_, kph) return kph end,
    getSpeedMeasuringUnit = function() return "km/h" end
}
local infoText, shown, guiClosed
InfoDialog = {show = function(text) infoText = text end}
g_gui = {showDialog = function() end, showGui = function() guiClosed = true end}
getWorldTranslation = function() return 0, 0, 0 end

local values
ADS_VehicleProfile = {
    PLAYER_SOURCE = "player",
    getCatalogValue = function(_, path) return unpack(values[path] or {}) end,
    getBatteryGradeCapacityAh = function() return 110 end,
    isRearHitchJoint = function(_, joint) return joint.isRear end
}
AdvancedDamageSystem = {getVehicleCapability = function() return false end}
ADS_Components = {
    APPLICABILITY = {DIESEL_ENGINE = "diesel"},
    isApplicable = function() return true end,
    hasComponent = function(_, id) return id == "glowPlugSet" end
}
ADS_Hydraulic = {
    hasWorkHydraulics = function() return true end,
    hasSeparateCircuit = function() return false end,
    hasOwnBoom = function() return false end,
    getOwnHitches = function() return {rear = true, front = false} end
}
ADS_Electrical = {getNominalAlternatorCurrent = function() return 75 end}
local tuning = {}
ADS_VehiclePerformance = {
    getTuningValue = function(_, effectId) return tuning[effectId] or 0 end,
    getEngineTorqueScale = function(effect) return 1 + effect.value end,
    getTunedMaximumSpeed = function(_, speed) return speed * (1 + (tuning.speed or 0)) end
}
local fuelType = FillType.DIESEL
ADS_VehicleState = {getFullLoadFuelUsage = function()
    return 28, {fillUnitIndex = 1, fillType = fuelType}
end}
ADS_Utils = {formatReliability = function() return "budget" end, formatMaintainability = function() return "high" end,
    getDistanceToVehicleBounds = function(vehicle) return vehicle.distance end}
ADS_Config = {SERVICE_POINTS = {INSPECTION_USE_DISTANCE = 1.5}}
Wheels = {getSpecValueWheels = function() return "TM800" end}
Vehicle = {getSpecValueWorkingWidth = function() return "3 m" end, getSpecValueSpeedLimit = function() return nil end}
PowerConsumer = {getSpecValueNeededPower = function() return nil end}
g_storeManager = {getItemByXMLFilename = function() return {specs = {}} end}

-- Field values the profile holds: {value, source}.
values = {
    ["engine.fuelType"] = {"diesel", "store"}, ["engine.turbocharger"] = {false, "power"},
    ["engine.electronicControl"] = {true, "catalog:model"}, ["cooling.thermostatType"] = {"electronic", "year"},
    ["transmission.type"] = {"unknown", "default"}, ["consumableGrades.battery"] = {"S", "catalog:model"},
    ["electrical.nominalVoltage"] = {12, "catalog:model"},
    ["fluidCapacities.motorOilLiters"] = {8, "estimate"}, ["fluidCapacities.hydraulicOilLiters"] = {40, "estimate"},
    ["hydraulics.pumpFlowLpm"] = {50, "catalog:model"}, ["hydraulics.rearLiftCapacityKg"] = {2700, "catalog:model"},
    ["hydraulics.frontLiftCapacityKg"] = {1300, "estimate"}, ["hydraulics.powerSteering"] = {false, "construction"},
    reliability = {0.9, "config:brand"}, maintainability = {1.1, "default"}, year = {2000, "default"}
}
ADS_VehicleSetup = {
    FIELDS_BY_PATH = setmetatable({}, {__index = function(fields, path)
        local field = {path = path, kind = "number", unit = path:match("Kg$") and "kg" or nil}
        if type((values[path] or {})[1]) == "boolean" then field.kind = "boolean" end
        if type((values[path] or {})[1]) == "string" or path == "electrical.nominalVoltage" then field.kind = "enum" end
        rawset(fields, path, field)
        return field
    end}),
    readValue = function(_, field) return unpack(values[field.path] or {}) end,
    getImplementFields = function()
        return {{path = "tillage.profile", tab = "tillage", kind = "enum", read = nil},
            {path = "hydraulics.motorFlowLpm", tab = "hydraulics", kind = "number"}}
    end,
    isLocalAdmin = function() return ADS_VehicleSetup.isAdmin end
}
values["tillage.profile"], values["hydraulics.motorFlowLpm"] = {"plow", "store"}, {0, "default"}

dofile("scripts/ADS_Units.lua")
dofile("gui/dialogs/ADS_VehicleSetupDialog.lua")
dofile("gui/dialogs/ADS_VehicleHubDialog.lua")
local M = ADS_VehicleHubDialog

local function newTractor(isExcluded)
    return {
        spec_AdvancedDamageSystem = {externalPtoOutputs = {[{attacherJointIndices = {[1] = true}}] = true}},
        spec_attacherJoints = {attacherJoints = {{isRear = true}}},
        spec_wheels = {wheels = {{}, {}, {}, {}}},
        spec_motorized = {differentials = {
            {diffIndex1 = 1, diffIndex1IsWheel = true, diffIndex2 = 2, diffIndex2IsWheel = true},
            {diffIndex1 = 3, diffIndex1IsWheel = true, diffIndex2 = 4, diffIndex2IsWheel = true},
            {diffIndex1 = 1, diffIndex1IsWheel = false, diffIndex2 = 2, diffIndex2IsWheel = false}}},
        getMotor = function() return {peakMotorPower = 51.47, minRpm = 850, maxRpm = 2200,
            maxForwardSpeed = 5, maxForwardSpeedOrigin = 42 / 3.6} end,
        getFillUnitByIndex = function() return {capacity = 80, unitText = "l"} end,
        getDefaultMass = function() return 2.9 end,
        getIsADSExcluded = function() return isExcluded == true end
    }
end

local function collect(columns)
    local rows, titles = {}, {}
    for _, sections in ipairs(columns) do
        for _, section in ipairs(sections) do
            titles[section.title] = true
            for _, row in ipairs(section.rows) do rows[row.label] = row end
        end
    end
    return rows, titles
end

-- ==========================================================
--                      CHARACTERISTICS
-- ==========================================================

local rows, titles = collect(M.buildColumns(newTractor()))
equal(rows.ads_hub_power.value, "51 kW / 70 hp", "engine power")
equal(rows.ads_hub_engine_speed.value, "850 – 2200 ads_vs_unit_rpm", "engine speed range")
equal(rows.ads_hub_fuel.value, "ads_vs_value_diesel · 80 l", "fuel and tank")
equal(rows.ads_hub_full_load_consumption.value, "28 ads_hud_fuel_unit_hour", "consumption")
equal(rows.ads_hub_cold_start.value, "ads_component_glow_plug_set", "starting aid")
equal(rows.ads_vs_field_engine_turbocharger ~= nil, true, "a recognised value has its row")
equal(rows.ads_vs_field_fluidCapacities_motorOilLiters.value:find("~", 1, true), nil, "estimates are not marked here")
equal(rows.ads_vs_field_transmission_type, nil, "an unknown value has no row")
equal(rows.ads_hub_drive.value, "ads_hub_drive_all", "all wheels are on a differential")
equal(rows.ads_hub_max_speed.value, "42 km/h", "the factory speed, not the reduced one")
equal(rows.ads_hub_weight.value, "2900 ads_vs_unit_kg", "own weight")
equal(rows.ads_hub_pto.value, "ads_hub_pto_rear", "power take-off")
equal(rows.ads_ws_consumable_battery.value, "S · 110 ads_unit_ampere_hour · ads_vs_value_12", "battery and bus voltage")
equal(rows.ads_vs_field_fluidCapacities_hydraulicOilLiters, nil, "no separate oil on a shared circuit")
equal(rows.ads_vs_field_hydraulics_rearLiftCapacityKg.value, "2700 ads_vs_unit_kg", "the hitch it has")
equal(rows.ads_vs_field_hydraulics_frontLiftCapacityKg, nil, "not the one it has not")
equal(rows.ads_vs_field_hydraulics_separateSteeringPump, nil, "no steering pump without power steering")
equal(rows.ads_vs_field_year, nil, "an unknown year is left out")
for label, row in pairs(rows) do equal(row.mark, nil, label .. ": a factory value carries no mark") end
values["electrical.nominalVoltage"] = {24, "player"}
rows = collect(M.buildColumns(newTractor()))
equal(rows.ads_ws_consumable_battery.value, "S · 110 ads_unit_ampere_hour · ads_vs_value_24", "voltage alone changes")
equal(rows.ads_ws_consumable_battery.mark, "player", "mark a voltage override on the battery row")
values["electrical.nominalVoltage"] = {12, "catalog:model"}

tuning = {ENGINE_TORQUE_MODIFIER = 0.1, FUEL_CONSUMPTION_MODIFIER = 0.1, speed = 0.08}
rows = collect(M.buildColumns(newTractor()))
equal(rows.ads_hub_power.value, "57 kW / 77 hp", "power with the firmware")
equal(rows.ads_hub_full_load_consumption.value, "31 ads_hud_fuel_unit_hour", "and its consumption")
equal(rows.ads_hub_max_speed.value, "45 km/h", "speed with the transmission tuning")
for _, key in ipairs({"power", "full_load_consumption", "max_speed"}) do
    equal(rows["ads_hub_" .. key].mark, "tuning", key .. ": a tuned value is marked")
end
equal(rows.ads_hub_weight.mark, nil, "the others are not")
rows = collect(M.buildColumns(newTractor(true)))
equal(rows.ads_hub_power.value, "51 kW / 70 hp", "ADS does not tune an excluded machine")
tuning = {}

values["equipment.hasFrontDrivenAxle"] = {false, "player"}
rows = collect(M.buildColumns(newTractor()))
equal(rows.ads_hub_drive.value, "ads_hub_drive_two", "a player value corrects the drive")
equal(rows.ads_hub_drive.mark, "player", "and is marked as changed by a player")
values["equipment.hasFrontDrivenAxle"] = {false, "catalog:model"}
rows = collect(M.buildColumns(newTractor()))
equal(rows.ads_hub_drive.mark, nil, "a catalog value is not")
values["equipment.hasFrontDrivenAxle"] = nil

-- Every value a player can set is marked, whatever row shows it.
local changed = {
    ["engine.fuelType"] = "ads_hub_fuel", ["engine.electronicControl"] = "ads_vs_field_engine_electronicControl",
    ["components.intakeAirHeater"] = "ads_hub_cold_start", ["components.glowPlugSet"] = "ads_hub_cold_start",
    ["consumableGrades.battery"] = "ads_ws_consumable_battery", ["hydraulics.pumpFlowLpm"] = "ads_vs_field_hydraulics_pumpFlowLpm",
    reliability = "ads_ws_label_brand_quality", maintainability = "ads_ws_label_maintainability", year = "ads_vs_field_year"
}
for path, label in pairs(changed) do
    local factory = values[path]
    values[path] = {factory ~= nil and factory[1] or factory == nil, "player"}
    rows = collect(M.buildColumns(newTractor()))
    for key, row in pairs(rows) do
        equal(row.mark, key == label and "player" or nil, path .. ": mark of " .. key)
    end
    values[path] = factory
end

rows, titles = collect(M.buildColumns(newTractor(true)))
equal(rows.ads_hub_power ~= nil and rows.ads_hub_weight ~= nil, true, "an excluded machine keeps the game's data")
equal(rows.ads_hub_cold_start, nil, "but nothing of ADS")
equal(titles.ads_vs_tab_hydraulics, nil, "and no empty sections")

local plow = {spec_AdvancedDamageSystemImplement = {}, configFileName = "plow.xml",
    getIsADSExcluded = function() return false end}
rows, titles = collect(M.buildColumns(plow))
equal(rows.ads_hub_working_width.value, "3 m", "implement width")
equal(rows.ads_vs_field_tillage_profile.value, "ads_vs_value_plow", "implement construction")
equal(titles.ads_vs_tab_hydraulics, nil, "a zero flow is no drive")

do
    ADS_Config.HUD = {UNIT_SYSTEM = 2}
    local tractor = newTractor()
    rows = collect(M.buildColumns(tractor))
    equal(rows.ads_hub_fuel.value, "ads_vs_value_diesel · 21.1 ads_unit_gal", "diesel tank in US gallons")
    equal(rows.ads_hub_full_load_consumption.value, "7.40 ads_unit_gal_hour", "diesel rated consumption in US gallons")
    equal(rows.ads_hub_weight.value, "6393 ads_unit_lb", "vehicle mass in pounds")

    fuelType = FillType.METHANE
    values["engine.fuelType"] = {"methane", "store"}
    tractor.getFillUnitByIndex = function() return {capacity = 80, unitText = "kg"} end
    rows = collect(M.buildColumns(tractor))
    equal(rows.ads_hub_fuel.value, "ads_vs_value_methane · 176 ads_unit_lb", "methane tank in pounds")
    equal(rows.ads_hub_full_load_consumption.value, "62 ads_unit_lb_hour", "methane rated consumption in pounds per hour")

    fuelType = FillType.ELECTRICCHARGE
    values["engine.fuelType"] = {"electric", "store"}
    tractor.getFillUnitByIndex = function() return {capacity = 80, unitText = "kWh"} end
    rows = collect(M.buildColumns(tractor))
    equal(rows.ads_hub_fuel.value, "ads_vs_value_electric · 80 kWh", "electric capacity keeps its native units")
    equal(rows.ads_hub_full_load_consumption, nil, "electric vehicles omit the rated fuel row")

    local getItem = g_storeManager.getItemByXMLFilename
    g_storeManager.getItemByXMLFilename = function() return {specs = {workingWidth = {minWidth = 3, width = 6}}} end
    rows = collect(M.buildColumns(plow))
    equal(rows.ads_hub_working_width.value, "9.8–19.7 ads_unit_ft", "implement width range in feet")
    g_storeManager.getItemByXMLFilename = getItem

    values["engine.fuelType"], fuelType = {"diesel", "store"}, FillType.DIESEL
    ADS_Config.HUD = nil
end

-- ==========================================================
--                          BUTTONS
-- ==========================================================

local elements = {}
local dialog = setmetatable({}, {__index = function(self, key)
    if M[key] ~= nil then return M[key] end
    if type(key) ~= "string" or key:sub(1, 3) ~= "hub" then return nil end
    local element = {
        setDisabled = function(e, value) e.disabled = value end, setVisible = function(e, value) e.visible = value end,
        setText = function(e, value) e.text = value end, setPosition = function(e, value) e.x = value end,
        setImageFilename = function(e, value) e.image = value end,
        setTexts = function(e, value) e.texts = value end, setState = function(e, value) e.state = value end,
        setIsChecked = function(e, value) e.checked = value end, getIsChecked = function(e) return e.checked end
    }
    elements[key] = element
    rawset(self, key, element)
    return element
end})
local calls = {}
local actions = {isManaged = true, canOrderParts = true, canEvacuate = false, canShowOnMap = true, canEnter = false, canSell = true,
    sellTextKey = "ui_returnThis", canChangeExclusion = true, exclusionTextKey = "ads_fleet_exclude", exclusionIcon = "x"}
dialog.owner = {
    getVehicleActionStates = function() return actions end,
    sellVehicle = function(_, vehicle) calls.sell = vehicle end,
    showVehicleOnMap = function(_, vehicle) calls.map = vehicle end,
    enterVehicle = function(_, vehicle) calls.enter = vehicle end
}
dialog.close = function(self) self.vehicle, self.owner = nil, nil end
dialog.vehicle = newTractor()
local tractor, owner = dialog.vehicle, dialog.owner
ADS_Maintenance = {isWorkshopVehicle = function() return true end}
ADS_ImplementState = {isStandaloneServiceImplement = function() return true end}
ADS_RadiatorFanSettingsEvent = {getLocalBlockReason = function() return "notInstalled" end}

ADS_VehicleSetup.isAdmin = false
dialog:updateButtons()
equal(elements.hubSetupButton.visible, false, "players do not see the setup")
equal(elements.hubExclusionButton.x, 1041, "the exclusion takes the free place")
equal(elements.hubEvacuateButton.disabled, true, "the fleet rules apply")
equal(elements.hubEnterButton.disabled, true, "also for getting in")
equal(elements.hubTuningButton.disabled, false, "a vehicle can be tuned")
dialog.isImplement = true
dialog:updateButtons()
equal(elements.hubTuningButton.disabled, true, "an implement cannot")
dialog.isImplement = nil
dialog:updateButtons()
equal(elements.hubSellText.text, "ui_returnThis", "a leased machine is returned")
ADS_VehicleSetup.isAdmin = true
dialog:updateButtons()
equal(elements.hubSetupButton.visible, true, "admins see the setup")
equal(elements.hubExclusionButton.x, 1263, "the exclusion stands last")

-- ==========================================================
--                         SETTINGS
-- ==========================================================

do
    dialog.pendingSettings, dialog.settingsTimer = {}, 0
    local interval, sent, headers, terminalsSent = 5, {}, 0, nil
    local terminals = {installed = true, disconnected = false}
    local fanReason, farmId, isHolding = "notInstalled", 1, false
    tractor.distance = 1
    tractor.getOwnerFarmId = function() return 1 end
    tractor.getServiceInterval = function() return interval end
    tractor.getServiceIntervalElapsedHours = function() return 5.5 end
    g_currentMission = {getFarmId = function() return farmId end}
    g_localPlayer = {rootNode = 1, getIsInVehicle = function() return false end,
        getIsHoldingHandTool = function() return isHolding end, getAreHandsHoldingObject = function() return false end}
    ADS_Utils.getServiceIntervalDisplayScale = function() return 1 end
    ADS_Config.CONSUMABLES = {RADIATOR_FAN_REVERSAL = {AUTO_INTERVAL_STEP_MINUTES = 5, AUTO_INTERVAL_MAX_MINUTES = 60}}
    ADS_Config.getConsumablesWearIntervalHours = function() return 5 end
    ADS_InspectionDialog = {updateVehicleSummary = function() headers = headers + 1 end}
    ADS_ServiceIntervalRequestEvent = {send = function(_, hours, isInterval, isReset)
        sent[#sent + 1] = isReset and "reset" or isInterval and hours
        if isInterval then interval = hours end
    end}
    ADS_RadiatorFanSettingsEvent = {getLocalBlockReason = function() return fanReason end,
        send = function(_, minutes) tractor.spec_AdvancedDamageSystem.radiatorFanAutoIntervalMinutes = minutes end}
    ADS_Electrical.hasBatteryTerminals = function() return terminals.installed end
    ADS_Electrical.areBatteryTerminalsDisconnected = function() return terminals.disconnected end
    ADS_Electrical.getBatteryTerminalsBlockKey = function()
        return (isHolding or tractor.distance > 1.5) and "ads_service_point_unavailable" or terminals.blockKey
    end
    ADS_BatteryTerminalsEvent = {send = function(_, value)
        terminalsSent = value
        if terminals.refuses then return false end
        terminals.disconnected = value
        return true
    end}

    local values = M.INTERVAL_VALUES
    dialog:updateSettings()
    equal(elements.hubSettingsBox.visible, true, "a managed machine has settings")
    equal(values[elements.hubIntervalOption.state], 5, "the current interval is selected")
    equal(#elements.hubIntervalOption.texts, #values, "every interval has its text")
    equal(headers, 1, "the header follows the counter")
    equal(elements.hubFanOption.disabled, true, "no fan, no blow-out")
    equal(elements.hubFanText.text, "ads_fan_reversal_notInstalled", "with the reason")
    equal(elements.hubFanOption.state, 1, "and it is off")
    equal(elements.hubTerminalsOption.checked, true, "the terminals are connected")
    equal(elements.hubTerminalsOption.disabled, false, "and can be switched next to the machine")

    -- Clicking through values sends the last one and keeps it until the answer.
    dialog:onClickIntervalOption(elements.hubIntervalOption.state + 1)
    dialog:updatePendingSettings(100)
    dialog:onClickIntervalOption(elements.hubIntervalOption.state + 2)
    dialog:updatePendingSettings(300)
    equal(#sent, 0, "nothing is sent between the clicks")
    dialog:updatePendingSettings(100)
    equal(#sent == 1 and sent[1], 6, "only the last value is sent")
    interval = 5
    elements.hubIntervalOption.state = 11
    dialog:updateSettings()
    equal(elements.hubIntervalOption.state, 11, "an old value does not jump back meanwhile")
    dialog:updatePendingSettings(2000)
    dialog:updateSettings()
    equal(values[elements.hubIntervalOption.state], 5, "afterwards the state of the server counts")
    dialog:onClickIntervalReset()
    equal(sent[2], "reset", "the counter can be reset")

    equal(values[1] == 1 and values[#values], 1000, "from one hour to a thousand")
    local headersBefore, screens = headers, 0
    ADS_InspectionDialog.INSTANCE = {vehicle = tractor, updateVehicleSummary = ADS_InspectionDialog.updateVehicleSummary}
    ADS_WorkshopDialog = {INSTANCE = {vehicle = {}, updateScreen = function() screens = screens + 1 end}}
    M.onServiceIntervalChanged(tractor)
    equal(headers - headersBefore == 1 and screens, 0, "only the windows of this machine follow the counter")

    fanReason = nil
    dialog:onClickFanOption(3)
    dialog:updatePendingSettings(400)
    equal(tractor.spec_AdvancedDamageSystem.radiatorFanAutoIntervalMinutes, 10, "the blow-out interval is set")

    elements.hubTerminalsOption.checked = false
    dialog:onClickTerminalsOption()
    equal(terminalsSent, true, "the terminals are disconnected at once")
    dialog:updatePendingSettings(2000)
    dialog:updateSettings()
    equal(elements.hubTerminalsOption.checked, false, "and stay so")
    terminals.refuses, elements.hubTerminalsOption.checked = true, true
    dialog:onClickTerminalsOption()
    equal(elements.hubTerminalsOption.checked, false, "a refused click returns to the real state")

    isHolding = true
    dialog:updateSettings()
    equal(elements.hubTerminalsText.text, "ads_hub_terminals_hands", "full hands cannot switch them")
    tractor.distance = 20
    dialog:updateSettings()
    equal(elements.hubTerminalsText.text, "ads_hub_terminals_away", "nor can a player far away")
    equal(elements.hubTerminalsOption.disabled, true, "so the switch is locked")
    terminals.installed = false
    dialog:updateSettings()
    equal(elements.hubTerminalsText.text, "ads_jumper_cables_no_battery", "a removed battery says so")

    farmId = 2
    dialog:updateSettings()
    equal(elements.hubIntervalOption.disabled, true, "another farm changes nothing")
    dialog.isImplement = true
    dialog:updateSettings()
    equal(elements.hubSettingsBox.visible, false, "an implement has no settings")
    equal(elements.hubNoSettingsText.visible, true, "and says so")
    dialog.isImplement = nil
end

-- A model edit from another client does not cover the open hub.
do
    local reloads = 0
    for _, list in ipairs({dialog.hubListLeft, dialog.hubListMiddle, dialog.hubListRight}) do
        list.setDataSource, list.setDelegate = function() end, function() end
        list.reloadData = function() reloads = reloads + 1 end
    end
    local oldTooltip = ADS_VehicleSummaryTooltip
    ADS_VehicleSummaryTooltip = {update = function() end}
    dialog.isDialogOpen, dialog.sectionsByList = true, {}
    g_gui.currentListener = {target = dialog}
    tractor.spec_AdvancedDamageSystem.vehicleProfile = {catalogValues = {}}
    dialog:updateScreen()
    dialog:update(250)
    equal(reloads, 3, "stable model leaves all three columns alone")
    tractor.spec_AdvancedDamageSystem.vehicleProfile.catalogValues = {["electrical.nominalVoltage"] = 24}
    values["electrical.nominalVoltage"] = {24, "player"}
    dialog:update(250)
    dialog:update(250)
    equal(reloads, 6, "one model edit refreshes each column once")
    local updated = collect({dialog.sectionsByList[dialog.hubListLeft], dialog.sectionsByList[dialog.hubListMiddle],
        dialog.sectionsByList[dialog.hubListRight]})
    equal(updated.ads_ws_consumable_battery.value, "S · 110 ads_unit_ampere_hour · ads_vs_value_24", "remote voltage")
    values["electrical.nominalVoltage"] = {12, "catalog:model"}
    ADS_VehicleSummaryTooltip = oldTooltip
    dialog.isDialogOpen, g_gui.currentListener = false, nil
end

ADS_Workshop = {getWorkshopSite = function() return nil end, getSiteType = function() return "own" end}
local viewOnly, page
AdvancedDamageSystem.WORKSHOP = {DEALER = "dealer"}
ADS_WorkshopDialog = {show = function(_, siteType, point, options)
    shown, viewOnly, page = siteType .. (point or ""), options.viewOnly == true, options.page
end}
dialog:onClickTuning()
equal(page, "additionalWorks", "tuning opens on its page")
equal(viewOnly, true, "outside a workshop only to be read")
dialog:onClickWorkshop()
equal(shown, "dealer", "outside a workshop the dealer's prices are shown")
equal(viewOnly and page == nil, true, "and nothing can be ordered")
ADS_Workshop.getWorkshopSite = function() return {}, "Point" end
dialog:onClickWorkshop()
equal(shown, "ownPoint", "in a workshop its own window opens")
equal(viewOnly, false, "with all its actions")

local started
ADS_ServicePointHud = {getHandsEnabled = function() return true end,
    startPreShiftAutoInspect = function(vehicle) started = vehicle end}
g_localPlayer = {rootNode = 1, getIsInVehicle = function() return false end}
tractor.distance = 20
dialog:onClickPreShift()
equal(infoText, "ads_hub_preshift_away", "no report from a distance")
equal(started, nil, "and no inspection")
tractor.distance = 1
dialog:onClickPreShift()
equal(started, tractor, "at the machine the inspection starts")
equal(guiClosed, true, "in the world, with the menu closed")

dialog.vehicle, dialog.owner = tractor, owner
dialog:onClickSell()
equal(calls.sell, tractor, "the fleet page sells the machine")
dialog:onClickMap()
equal(calls.map, tractor, "and shows it on the map after the hub closed")
dialog.vehicle, dialog.owner = tractor, owner
dialog:onClickEnter()
equal(calls.enter, tractor, "and lets the player get in")

-- The wheel at the machine opens the hub while the menu is closed.
ADS_Maintenance.getVehicleSpec = function() return {} end
M.INSTANCE, ADS_Main = dialog, {shopMenuFrame = owner}
dialog.updateScreen = function() end
M.show(tractor)
equal(dialog.vehicle == tractor and dialog.owner == owner, true, "the hub finds the fleet page itself")

-- The windows with a Vehicle button: none of them is ever opened twice.
do
    local closed = {}
    local function window(name, vehicle)
        return {vehicle = vehicle, isDialogOpen = true, close = function() closed[#closed + 1] = name end,
            onClickNavigation = function(_, button) page = button.name end}
    end
    dialog.isDialogOpen, dialog.vehicle = false, nil
    M.showFrom(window("report", tractor))
    equal(dialog.vehicle == tractor and #closed, 0, "the hub opens over the report")
    dialog.isDialogOpen = true
    M.showFrom(window("workshop", tractor))
    equal(closed[1], "workshop", "a hub below is returned to")

    shown, page = nil, nil
    ADS_WorkshopDialog.INSTANCE = window("workshop", tractor)
    dialog.close = function(self) self.vehicle, self.owner = nil, nil; closed[#closed + 1] = "hub" end
    dialog:onClickTuning()
    equal(closed[2], "hub", "a workshop below is returned to")
    equal(shown == nil and page, "additionalWorks", "on the page of the tuning")

    -- A machine sold in the hub takes the window below with it, once it is on top.
    local report = window("report", tractor)
    g_gui.currentListener = {target = dialog}
    equal(M.closeWithMachine(report), false, "a machine in use keeps its windows")
    tractor.isDeleted = true
    equal(M.closeWithMachine(report), true, "a sold one stops them")
    equal(#closed, 2, "but nothing closes below another window")
    g_gui.currentListener = {target = report}
    M.closeWithMachine(report)
    equal(closed[3], "report", "then it closes")
    tractor.isDeleted = nil
end

print("ADS_VehicleHubTest passed")
