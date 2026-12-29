-- ==========================================================
--                       VEHICLE HUB
-- ==========================================================
-- The main window of one machine: the shared vehicle header, its construction
-- data in three columns, its settings on the right and every window and action
-- of the machine below.
-- Windows opened from here lie on top of the hub, so Back returns to it. The
-- pre-shift report and the workshop have a Vehicle button of their own: the hub
-- opens over them and Back returns there. A window that is already open below
-- is never opened twice; going to it closes what lies on top.
--
-- The characteristics describe how the machine is built, never its state:
-- faults and wear stay with the inspections. Values come from the owners of
-- the data (ADS_VehicleSetup fields, the motor, the store item). Which of them
-- are estimates is told by the setup window, not here. An excluded machine
-- shows only the game's data. Values changed by an installed tuning include it
-- and carry a green mark; those a player set in the setup window carry a blue one.
-- The battery row includes the nominal bus voltage alongside size and capacity.
--
-- The settings apply at once, without a button. They are read again while the
-- hub is open, because the server and other players change them too.
--
-- The rules and confirmations of the fleet actions stay with the fleet page
-- (ADS_InGameMenuFrame). The hub opens from there and from the wheel at the
-- machine (ADS_ServicePointHud), with the same actions in both places.
-- Inspecting needs the player at the machine: the hub starts the inspection
-- there and does not show the report from a distance. The workshop opens
-- everywhere, but away from one only to be read.
ADS_VehicleHubDialog = ADS_VehicleHubDialog or {}
local M = ADS_VehicleHubDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory

local WORKSHOP_ICONS = "images/icons/workshop/"
local RADIAL_ICONS = "images/icons/service/radial/"
local WINDOW_ICONS = {
    hubHeaderIcon = RADIAL_ICONS .. "vehicle.dds",
    hubLogIcon = WORKSHOP_ICONS .. "workshop_service_log_entry.dds",
    hubPreShiftIcon = RADIAL_ICONS .. "manualInspection.dds",
    hubWorkshopIcon = WORKSHOP_ICONS .. "summary/workshop_repair.dds",
    hubTuningIcon = WORKSHOP_ICONS .. "summary/workshop_visit_tuning.dds",
    hubPartsIcon = RADIAL_ICONS .. "parts.dds",
    hubEvacuateIcon = RADIAL_ICONS .. "evacuation.dds",
    hubMapIcon = WORKSHOP_ICONS .. "fleet_map.dds",
    hubEnterIcon = WORKSHOP_ICONS .. "workshop_performance_steering.dds",
    hubSellIcon = WORKSHOP_ICONS .. "own_plan_sell.dds",
    hubSettingsIcon = WORKSHOP_ICONS .. "workshop_components.dds",
    hubSetupIcon = WORKSHOP_ICONS .. "workshop_components.dds",
    hubPointsIcon = RADIAL_ICONS .. "servicePointEditor.dds"
}
local COLUMN_LISTS = {"hubListLeft", "hubListMiddle", "hubListRight"}

-- The admin buttons stand first in their group; without them the exclusion
-- button takes the first place.
local ADMIN_GROUP_X, ADMIN_BUTTON_STEP = 1041, 111

-- Geometry of a characteristic row in pixels: the label gives way to the value and its mark.
local ROW_WIDTH, ROW_PADDING, ROW_GAP, MARK_PADDING = 339, 12, 8, 6
local VALUE_COLOR = {0.8513, 0.8513, 0.8513, 1}
-- Who changed a value: the color of the value and of its mark.
local MARKS = {
    tuning = {textKey = "ads_ws_additional_title", color = {0.4878, 0.7893, 0.0564, 1},
        surface = {0.0362, 0.0592, 0.0143, 1}},
    player = {textKey = "ads_vs_source_player", color = {0.1500, 0.4793, 1, 1},
        surface = {0.0137, 0.0452, 0.1022, 1}}
}

-- Clicking through an option sends only the value it stops at. The answer of the
-- server takes a moment, so the option keeps that value meanwhile.
local SETTING_SEND_DELAY_MS, SETTING_HOLD_MS = 400, 1500
local SETTINGS_REFRESH_MS = 250

--- The selectable service intervals in hours: fine steps up to 100, then hundreds.
M.INTERVAL_VALUES = {}
for hours = 1, 100, 0.5 do table.insert(M.INTERVAL_VALUES, hours) end
for hours = 200, 1000, 100 do table.insert(M.INTERVAL_VALUES, hours) end

-- ==========================================================
--                      CHARACTERISTICS
-- ==========================================================

local function getText(key)
    return g_i18n:getText(key)
end

local function formatAmount(value, unitKey, decimals)
    return g_i18n:formatNumber(value, decimals or 0) .. " " .. getText(unitKey)
end

local function newSection(titleKey, icon)
    return {title = getText(titleKey), icon = icon, rows = {}}
end

-- mark: a key of MARKS, nil for a value nobody changed.
local function addRow(section, label, value, mark)
    if value == nil or value == "" then return end
    section.rows[#section.rows + 1] = {label = label, value = value, mark = mark}
end

local function getSourceMark(source)
    return ADS_VehicleSetupDialog.getSourceKind(source) == "player" and "player" or nil
end

local function getTuningValue(context, effectId)
    return context.isManaged and ADS_VehiclePerformance.getTuningValue(context.vehicle, effectId) or 0
end

-- One construction field in the wording of the setup window.
local function addField(context, section, field)
    local value, source = ADS_VehicleSetup.readValue(context.vehicle, field, context)
    -- Zero stands for a part the machine does not have.
    if value == nil or value == "unknown" or value == "auto" or value == 0 then return end
    addRow(section, ADS_VehicleSetupDialog.getFieldLabel(field, context.vehicle),
        ADS_VehicleSetupDialog.formatValue(field, value, context.vehicle), getSourceMark(source))
end

local function addFields(context, section, paths)
    for _, path in ipairs(paths) do
        addField(context, section, ADS_VehicleSetup.FIELDS_BY_PATH[path])
    end
end

local function readPath(context, path)
    return ADS_VehicleSetup.readValue(context.vehicle, ADS_VehicleSetup.FIELDS_BY_PATH[path], context)
end

local function addPower(context, section)
    local vehicle = context.vehicle
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local power = motor ~= nil and tonumber(motor.peakMotorPower) or nil
    if power ~= nil and power > 0 then
        local tuning = getTuningValue(context, "ENGINE_TORQUE_MODIFIER")
        local hp, kw = g_i18n:getPower(power * 1.36 * ADS_VehiclePerformance.getEngineTorqueScale({value = tuning}))
        addRow(section, getText("ads_hub_power"),
            string.format(getText("shop_neededPowerValue"), MathUtil.round(kw), MathUtil.round(hp)),
            tuning ~= 0 and "tuning" or nil)
    end
    if motor ~= nil and (tonumber(motor.maxRpm) or 0) > 0 then
        addRow(section, getText("ads_hub_engine_speed"), string.format("%s – %s",
            g_i18n:formatNumber(motor.minRpm or 0, 0), formatAmount(motor.maxRpm, "ads_vs_unit_rpm")))
    end
end

local function addFuel(context, section)
    local vehicle = context.vehicle
    local usage, consumer = ADS_VehicleState.getFullLoadFuelUsage(vehicle)
    local fillUnitIndex = consumer ~= nil and consumer.fillUnitIndex or nil
    local fillUnit = fillUnitIndex ~= nil and vehicle.getFillUnitByIndex ~= nil
        and vehicle:getFillUnitByIndex(fillUnitIndex) or nil
    local fillType = consumer ~= nil and consumer.fillType or nil
    local isElectric = fillType == FillType.ELECTRICCHARGE
    local isMethane = FillType.METHANE ~= nil and fillType == FillType.METHANE

    local parts, mark = {}, nil
    if context.isManaged then
        local fuel, source = readPath(context, "engine.fuelType")
        mark = getSourceMark(source)
        if fuel ~= nil and fuel ~= "unknown" then parts[1] = getText("ads_vs_value_" .. fuel) end
    end
    if fillUnit ~= nil and (tonumber(fillUnit.capacity) or 0) > 0 then
        local unit = fillUnit.unitText
        if unit == nil or unit == "" then
            unit = getText(isElectric and "unit_kw" or (isMethane and "ads_vs_unit_kg" or "ads_vs_unit_l"))
        end
        local capacity = isElectric and (g_i18n:formatNumber(fillUnit.capacity, 0) .. " " .. unit)
            or ADS_Units.format(fillUnit.capacity, isMethane and "kg" or "l", unit, 0)
        parts[#parts + 1] = capacity
    end
    addRow(section, getText("ads_hub_fuel"), table.concat(parts, " · "), mark)
    if usage > 0 and not isElectric then
        local tuning = getTuningValue(context, "FUEL_CONSUMPTION_MODIFIER")
        local usageUnit = isMethane and "kg/h" or "l/h"
        local metricLabel = not isMethane and getText("ads_hud_fuel_unit_hour") or nil
        addRow(section, getText("ads_hub_full_load_consumption"),
            ADS_Units.format(usage * (1 + tuning), usageUnit, metricLabel, 0), tuning ~= 0 and "tuning" or nil)
    end
end

-- One row for both starting aids: a diesel has at most one of them.
local function addColdStartAid(context, section)
    local vehicle = context.vehicle
    if not ADS_Components.isApplicable(vehicle, ADS_Components.APPLICABILITY.DIESEL_ENGINE) then return end
    local value = "ads_vs_value_none"
    if ADS_Components.hasComponent(vehicle, "intakeAirHeater") then
        value = "ads_component_intake_air_heater"
    elseif ADS_Components.hasComponent(vehicle, "glowPlugSet") then
        value = "ads_component_glow_plug_set"
    end
    -- Switching one aid also decides about the other.
    local _, glowSource = ADS_VehicleProfile.getCatalogValue(vehicle, "components.glowPlugSet")
    local _, heaterSource = ADS_VehicleProfile.getCatalogValue(vehicle, "components.intakeAirHeater")
    addRow(section, getText("ads_hub_cold_start"), getText(value),
        getSourceMark(glowSource) or getSourceMark(heaterSource))
end

-- The differentials tell which wheels are driven; a catalog or player value of
-- the front axle comes first, because it corrects them. Returns the text key and
-- the mark of the value.
local function getDriveKey(context)
    local vehicle = context.vehicle
    if context.isManaged then
        local hasFrontAxle, source = readPath(context, "equipment.hasFrontDrivenAxle")
        local kind = ADS_VehicleSetupDialog.getSourceKind(source)
        if kind == "player" or kind == "catalog" then
            return hasFrontAxle and "ads_hub_drive_all" or "ads_hub_drive_two", getSourceMark(source)
        end
        if AdvancedDamageSystem.getVehicleCapability(vehicle, "hasCrawlerTracks") then return "ads_hub_drive_tracks" end
    end
    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or {}
    local differentials = vehicle.spec_motorized ~= nil and vehicle.spec_motorized.differentials or {}
    local driven, count = {}, 0
    for _, differential in pairs(differentials) do
        for side = 1, 2 do
            local index = differential["diffIndex" .. side]
            if differential["diffIndex" .. side .. "IsWheel"] and index ~= nil and not driven[index] then
                driven[index], count = true, count + 1
            end
        end
    end
    if #wheels < 4 or count < 2 then return nil end
    return count >= 4 and "ads_hub_drive_all" or "ads_hub_drive_two"
end

local function getMass(vehicle)
    local mass = vehicle.getDefaultMass ~= nil and tonumber(vehicle:getDefaultMass()) or 0
    return mass > 0 and ADS_Units.format(mass * 1000, "kg", getText("ads_vs_unit_kg"), 0) or nil
end

local function getTyres(vehicle)
    return vehicle.spec_wheels ~= nil and Wheels.getSpecValueWheels(nil, vehicle) or nil
end

local function addMaxSpeed(context, section)
    local vehicle = context.vehicle
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    -- From the factory value: faults change maxForwardSpeed as well.
    local factorySpeed = motor ~= nil and tonumber(motor.maxForwardSpeedOrigin or motor.maxForwardSpeed) or 0
    if factorySpeed <= 0 then return end
    local speed = context.isManaged and ADS_VehiclePerformance.getTunedMaximumSpeed(vehicle, factorySpeed)
        or factorySpeed
    addRow(section, getText("ads_hub_max_speed"), string.format("%d %s",
        MathUtil.round(g_i18n:getSpeed(speed * 3.6)), g_i18n:getSpeedMeasuringUnit()),
        speed ~= factorySpeed and "tuning" or nil)
end

local function getPtoKey(vehicle)
    local outputs = vehicle.spec_AdvancedDamageSystem.externalPtoOutputs
    if outputs == nil then return "ads_vs_value_none" end
    local joints = vehicle.spec_attacherJoints ~= nil and vehicle.spec_attacherJoints.attacherJoints or {}
    local hasFront, hasRear = false, false
    for output in pairs(outputs) do
        for index in pairs(output.attacherJointIndices or {}) do
            if joints[index] ~= nil then
                local isRear = ADS_VehicleProfile.isRearHitchJoint(vehicle, joints[index])
                hasFront, hasRear = hasFront or not isRear, hasRear or isRear
            end
        end
    end
    if hasFront and hasRear then return "ads_hub_pto_both" end
    return hasFront and "ads_hub_pto_front" or hasRear and "ads_hub_pto_rear" or "ads_vs_value_true"
end

local function addBrand(context, section)
    local reliability, reliabilitySource = readPath(context, "reliability")
    local maintainability, maintainabilitySource = readPath(context, "maintainability")
    if reliability ~= nil then
        addRow(section, getText("ads_ws_label_brand_quality"), ADS_Utils.formatReliability(reliability),
            getSourceMark(reliabilitySource))
    end
    if maintainability ~= nil then
        addRow(section, getText("ads_ws_label_maintainability"), ADS_Utils.formatMaintainability(maintainability),
            getSourceMark(maintainabilitySource))
    end
    -- A machine without a known year reports the default one: no fact to show.
    local year, source = readPath(context, "year")
    local kind = ADS_VehicleSetupDialog.getSourceKind(source)
    if year ~= nil and kind ~= "default" and kind ~= "estimate" then
        addRow(section, getText("ads_vs_field_year"), string.format("%d", year), getSourceMark(source))
    end
end

local function buildMotorizedColumns(context, icons)
    local vehicle = context.vehicle
    local engine = newSection("ads_vs_tab_engine", icons.engine)
    local electrical = newSection("ads_vs_tab_electrical", icons.electrical)
    local transmission = newSection("ads_vs_tab_transmission", icons.transmission)
    local fluids = newSection("ads_vs_tab_fluids", icons.fluids)
    local hydraulics = newSection("ads_vs_tab_hydraulics", icons.hydraulics)
    local brand = newSection("ads_hub_section_brand", icons.general)

    addPower(context, engine)
    addFuel(context, engine)
    if context.isManaged and not AdvancedDamageSystem.getVehicleCapability(vehicle, "isElectricVehicle") then
        addFields(context, engine, {"engine.turbocharger", "engine.electronicControl"})
        addColdStartAid(context, engine)
        addFields(context, engine, {"cooling.thermostatType", "cooling.fanDrive"})
    end

    if context.isManaged then
        addFields(context, transmission, {"transmission.type"})
    end
    local driveKey, driveMark = getDriveKey(context)
    addRow(transmission, getText("ads_hub_drive"), driveKey ~= nil and getText(driveKey) or nil, driveMark)
    addMaxSpeed(context, transmission)
    addRow(transmission, getText("ads_hub_weight"), getMass(vehicle))
    addRow(transmission, getText("ads_hub_tyres"), getTyres(vehicle))

    if context.isManaged then
        addRow(transmission, getText("ads_hub_pto"), getText(getPtoKey(vehicle)))

        local grade, source = readPath(context, "consumableGrades.battery")
        if grade ~= nil then
            local voltageField = ADS_VehicleSetup.FIELDS_BY_PATH["electrical.nominalVoltage"]
            local voltage, voltageSource = ADS_VehicleSetup.readValue(vehicle, voltageField, context)
            addRow(electrical, getText("ads_ws_consumable_battery"), string.format("%s · %s · %s", grade,
                formatAmount(ADS_VehicleProfile.getBatteryGradeCapacityAh(grade), "ads_unit_ampere_hour"),
                ADS_VehicleSetupDialog.formatValue(voltageField, voltage, vehicle)),
                getSourceMark(source) or getSourceMark(voltageSource))
        end
        addRow(electrical, getText("ads_hub_alternator"),
            formatAmount(ADS_Electrical.getNominalAlternatorCurrent(vehicle), "ads_unit_ampere"))

        addFields(context, fluids, {"fluidCapacities.motorOilLiters", "fluidCapacities.transmissionHydraulicOilLiters"})
        if ADS_Hydraulic.hasSeparateCircuit(vehicle) then
            addFields(context, fluids, {"fluidCapacities.hydraulicOilLiters"})
        end
        addFields(context, fluids, {"fluidCapacities.coolantLiters", "consumableGrades.airFilter",
            "equipment.hasAirCompressor"})

        if ADS_Hydraulic.hasWorkHydraulics(vehicle) then
            addFields(context, hydraulics, {"hydraulics.pumpType", "hydraulics.pumpFlowLpm",
                "hydraulics.reliefPressureBar"})
            local hitches = ADS_Hydraulic.getOwnHitches(vehicle)
            if hitches.rear then addFields(context, hydraulics, {"hydraulics.rearLiftCapacityKg"}) end
            if hitches.front then addFields(context, hydraulics, {"hydraulics.frontLiftCapacityKg"}) end
            if ADS_Hydraulic.hasOwnBoom(vehicle) then
                addFields(context, hydraulics, {"hydraulics.boomLiftCapacityKg"})
            end
            addFields(context, hydraulics, {"hydraulics.powerSteering"})
            if readPath(context, "hydraulics.powerSteering") == true then
                addFields(context, hydraulics, {"hydraulics.separateSteeringPump"})
            end
            addFields(context, hydraulics, {"hydraulics.sharedTransmissionCircuit"})
        end
        addBrand(context, brand)
    end
    return {{engine, electrical}, {transmission, fluids}, {hydraulics, brand}}
end

local IMPLEMENT_SECTIONS = {
    {tab = "seeding", column = 2}, {tab = "tillage", column = 2}, {tab = "harvest", column = 2},
    {tab = "hydraulics", column = 3}, {tab = "fluids", column = 3}
}

local function getWorkingWidth(storeItem, vehicle)
    local width = storeItem.specs.workingWidth
    if not ADS_Units.isMetric() and type(width) == "table" and type(width.width) == "number" then
        local maximum = ADS_Units.format(width.width, "m", nil, 1)
        if type(width.minWidth) == "number" and width.minWidth ~= width.width then
            return ADS_Units.number(width.minWidth, "m", 1) .. "–" .. maximum
        end
        return maximum
    end
    return Vehicle.getSpecValueWorkingWidth(storeItem, vehicle)
end

local function buildImplementColumns(context, icons)
    local vehicle = context.vehicle
    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    local general = newSection("ads_vs_tab_general", icons.general)
    local brand = newSection("ads_hub_section_brand", icons.general)
    if storeItem ~= nil then
        if storeItem.specs == nil then StoreItemUtil.loadSpecsFromXML(storeItem) end
        addRow(general, getText("ads_hub_working_width"), getWorkingWidth(storeItem, vehicle))
        addRow(general, getText("ads_hub_needed_power"), PowerConsumer.getSpecValueNeededPower(storeItem, vehicle))
        addRow(general, getText("ads_hub_working_speed"), Vehicle.getSpecValueSpeedLimit(storeItem, vehicle))
    end
    addRow(general, getText("ads_hub_weight"), getMass(vehicle))
    addRow(general, getText("ads_hub_tyres"), getTyres(vehicle))

    local columns = {{general, brand}, {}, {}}
    if context.isManaged then
        addBrand(context, brand)
        local fields = ADS_VehicleSetup.getImplementFields(vehicle)
        for _, definition in ipairs(IMPLEMENT_SECTIONS) do
            local section = newSection("ads_vs_tab_" .. definition.tab, icons[definition.tab])
            for _, field in ipairs(fields) do
                if field.tab == definition.tab then addField(context, section, field) end
            end
            local column = columns[definition.column]
            column[#column + 1] = section
        end
    end
    return columns
end

--- Construction data of a machine in three columns of sections:
--- {title, icon, rows = {{label, value, mark}, ...}}. Empty sections are left out.
function M.buildColumns(vehicle)
    local context = {vehicle = vehicle, isManaged = not vehicle:getIsADSExcluded()}
    local icons = ADS_VehicleSetupDialog.TAB_ICONS
    local columns = vehicle.spec_AdvancedDamageSystem ~= nil and buildMotorizedColumns(context, icons)
        or buildImplementColumns(context, icons)
    local result = {}
    for index, sections in ipairs(columns) do
        result[index] = {}
        for _, section in ipairs(sections) do
            if #section.rows > 0 then table.insert(result[index], section) end
        end
    end
    return result
end

-- ==========================================================
--                         LIFECYCLE
-- ==========================================================

function M.new(target, customMt)
    local self = MessageDialog.new(target, customMt or dialogMt)
    self.isBackAllowed = true
    self.isDialogOpen = false
    self.sectionsByList = {}
    self.pendingSettings = {}
    return self
end

function M.register()
    local dialog = M.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_VehicleHubDialog.xml", "ADS_VehicleHubDialog", dialog)
    ADS_VehicleSummaryTooltip.loadIcons(dialog)
    for id, filename in pairs(WINDOW_ICONS) do
        dialog[id]:setImageFilename(modDirectory .. filename)
    end
    M.INSTANCE = dialog
end

--- Opens the hub over the menu or the world. The fleet page runs the shared fleet
--- actions; it exists from the mission start, open or not.
function M.show(vehicle)
    local owner = ADS_Main.shopMenuFrame
    if owner == nil or vehicle == nil or vehicle.isDeleted or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return
    end
    if rawget(M, "INSTANCE") == nil then M.register() end
    local dialog = M.INSTANCE
    dialog.vehicle, dialog.owner = vehicle, owner
    dialog.isImplement = vehicle.spec_AdvancedDamageSystem == nil
    dialog.pendingSettings, dialog.settingsTimer = {}, 0
    dialog:updateScreen()
    g_gui:showDialog("ADS_VehicleHubDialog")
end

--- The Vehicle button of another window of the machine.
function M.showFrom(dialog)
    local hub = rawget(M, "INSTANCE")
    if hub ~= nil and hub.isDialogOpen then
        dialog:close()
    else
        M.show(dialog.vehicle)
    end
end

--- True once the machine of a window below the hub is gone from ADS: sold or
--- excluded in the hub. The window closes as soon as nothing lies on top of it.
function M.closeWithMachine(dialog)
    local vehicle = dialog.vehicle
    if vehicle == nil or not (vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion
        or vehicle:getIsADSExcluded()) then
        return false
    end
    if g_gui.currentListener ~= nil and g_gui.currentListener.target == dialog then dialog:close() end
    return true
end

function M:onOpen()
    ADS_VehicleSummaryTooltip.hide(self, true)
    M:superClass().onOpen(self)
    self.isDialogOpen, self.isCovered = true, false
end

function M:onClose()
    ADS_VehicleSummaryTooltip.hide(self, true)
    self.isDialogOpen = false
    self:updatePendingSettings(SETTING_SEND_DELAY_MS)
    self.vehicle, self.owner, self.sectionsByList = nil, nil, {}
    self.displayedCatalog = nil
    M:superClass().onClose(self)
end

function M:update(dt)
    M:superClass().update(self, dt)
    local vehicle = self.vehicle
    if not self.isDialogOpen or vehicle == nil then return end
    if vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion then
        self:close()
        return
    end
    -- A window on top may have changed the machine; on a client the exclusion
    -- arrives from the server only after its question was closed.
    local isCovered = g_gui.currentListener == nil or g_gui.currentListener.target ~= self
    if not isCovered and (self.isCovered or self.wasExcluded ~= vehicle:getIsADSExcluded()) then
        self:updateScreen()
    end
    self.isCovered = isCovered
    self:updatePendingSettings(dt)
    self.settingsTimer = self.settingsTimer + dt
    if self.settingsTimer >= SETTINGS_REFRESH_MS then
        -- A remote Vehicle Setup edit replaces the model's resolved catalog
        -- even when this player has kept the hub open the entire time.
        local spec = vehicle.spec_AdvancedDamageSystem
        local profile = spec ~= nil and spec.vehicleProfile or nil
        if not isCovered and profile ~= nil and self.displayedCatalog ~= profile.catalogValues then
            self:updateScreen()
        else
            self:updateSettings()
        end
    end
    ADS_VehicleSummaryTooltip.update(self, dt)
end

-- ==========================================================
--                          CONTENT
-- ==========================================================

function M:updateScreen()
    self.wasExcluded = self.vehicle:getIsADSExcluded()
    -- The same header as in the pre-shift report, with confirmed data only.
    ADS_InspectionDialog.updateVehicleSummary(self)

    local columns = M.buildColumns(self.vehicle)
    local spec = self.vehicle.spec_AdvancedDamageSystem
    self.displayedCatalog = spec and spec.vehicleProfile and spec.vehicleProfile.catalogValues
    for index, id in ipairs(COLUMN_LISTS) do
        local list = self[id]
        self.sectionsByList[list] = columns[index]
        list:setDataSource(self)
        list:setDelegate(self)
        list:reloadData()
    end
    self:updateButtons()
    self:updateSettings()
end

function M:updateButtons()
    local vehicle = self.vehicle
    local actions = self.owner.getVehicleActionStates(vehicle)
    local isManaged = actions.isManaged
    local canInspect = isManaged
        and (not self.isImplement or ADS_ImplementState.isStandaloneServiceImplement(vehicle))
    self.hubLogButton:setDisabled(not isManaged)
    self.hubPreShiftButton:setDisabled(not canInspect)
    local isWorkshopVehicle = ADS_Maintenance.isWorkshopVehicle(vehicle)
    self.hubWorkshopButton:setDisabled(not isWorkshopVehicle)
    self.hubTuningButton:setDisabled(self.isImplement or not isWorkshopVehicle)
    self.hubPartsButton:setDisabled(not actions.canOrderParts)
    self.hubEvacuateButton:setDisabled(not actions.canEvacuate)
    self.hubMapButton:setDisabled(not actions.canShowOnMap)
    self.hubEnterButton:setDisabled(not actions.canEnter)
    self.hubSellButton:setDisabled(not actions.canSell)
    self.hubSellText:setText(getText(actions.sellTextKey))

    local isAdmin = ADS_VehicleSetup.isLocalAdmin()
    self.hubAdminTitle:setVisible(isAdmin)
    self.hubSetupButton:setVisible(isAdmin)
    self.hubSetupButton:setDisabled(not canInspect)
    self.hubPointsButton:setVisible(isAdmin)
    self.hubPointsButton:setDisabled(ADS_PointEditor == nil or not ADS_PointEditor.isUsable(vehicle))
    self.hubExclusionButton:setDisabled(not actions.canChangeExclusion)
    self.hubExclusionButton:setPosition(getNormalizedScreenValues(
        ADMIN_GROUP_X + (isAdmin and 2 * ADMIN_BUTTON_STEP or 0), 0), nil)
    self.hubExclusionDangerBorder:setVisible(isManaged)
    self.hubExclusionDangerSurface:setVisible(isManaged)
    self.hubExclusionText:setText(getText(actions.exclusionTextKey))
    self.hubExclusionIcon:setImageFilename(modDirectory .. actions.exclusionIcon)
end

-- ----------------------------------------------------------
--                           LISTS
-- ----------------------------------------------------------

function M:getNumberOfSections(list)
    return #(self.sectionsByList[list] or {})
end

function M:getTitleForSectionHeader(list, section)
    local data = (self.sectionsByList[list] or {})[section]
    return data ~= nil and data.title or nil
end

function M:getNumberOfItemsInSection(list, section)
    local data = (self.sectionsByList[list] or {})[section]
    return data ~= nil and #data.rows or 0
end

function M:getCellTypeForItemInSection()
    return "hubRowTemplate"
end

function M:populateSectionHeader(list, section, cell)
    local data = (self.sectionsByList[list] or {})[section]
    if data == nil then return end
    cell:getAttribute("sectionTitle"):setText(data.title)
    cell:getAttribute("sectionIcon"):setImageFilename(modDirectory .. data.icon)
end

function M:populateCellForItemInSection(list, section, index, cell)
    local data = (self.sectionsByList[list] or {})[section]
    local row = data ~= nil and data.rows[index] or nil
    if row == nil then return end
    local label, value, surface = cell:getAttribute("rowLabel"), cell:getAttribute("rowValue"), cell:getAttribute("rowMark")
    local mark = MARKS[row.mark]
    value:setText(row.value)
    value:setTextColor(unpack(mark ~= nil and mark.color or VALUE_COLOR))
    surface:setVisible(mark ~= nil)

    local gap = getNormalizedScreenValues(ROW_GAP, 0)
    local padding = getNormalizedScreenValues(ROW_PADDING, 0)
    local x = getNormalizedScreenValues(ROW_WIDTH - ROW_PADDING, 0) - math.min(value:getTextWidth(), value.size[1]) - gap
    if mark ~= nil then
        local markText = cell:getAttribute("rowMarkText")
        markText:setText(getText(mark.textKey))
        markText:setTextColor(unpack(mark.color))
        surface.color, surface.colorDisabled, surface.colorFocused = mark.surface, mark.surface, mark.surface
        surface.colorHighlighted, surface.colorSelected, surface.colorPressed = mark.surface, mark.surface, mark.surface
        local width = markText:getTextWidth() + 2 * getNormalizedScreenValues(MARK_PADDING, 0)
        x = x - width
        surface:setSize(width, nil)
        markText:setSize(width, nil)
        surface:setPosition(x, nil)
        x = x - gap
    end
    label:setSize(x - padding, nil)
    label:setText(row.label)
end

local function isPlayerAtVehicle(vehicle)
    local player = g_localPlayer
    if player == nil or player:getIsInVehicle() or player.rootNode == nil or player.rootNode == 0 then return false end
    local x, y, z = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    return distance ~= nil and distance <= ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE
end

-- ==========================================================
--                         SETTINGS
-- ==========================================================

-- Why the terminals cannot be switched from here: they are work at the machine.
local function getTerminalsBlockKey(vehicle)
    if not ADS_Electrical.hasBatteryTerminals(vehicle) then return "ads_jumper_cables_no_battery" end
    local player = g_localPlayer
    local key = ADS_Electrical.getBatteryTerminalsBlockKey(vehicle, player)
    if key == "ads_service_point_unavailable" then
        if not isPlayerAtVehicle(vehicle) then return "ads_hub_terminals_away" end
        if player:getIsHoldingHandTool() or player:getAreHandsHoldingObject() then return "ads_hub_terminals_hands" end
    end
    return key
end

local function canChangeInterval(vehicle)
    return g_currentMission:getFarmId() == vehicle:getOwnerFarmId()
        and (ADS_UsedVehicles == nil or not ADS_UsedVehicles.isVehicleForSale(vehicle))
end

-- The selectable interval closest to the one the machine has.
local function getIntervalIndex(vehicle)
    local interval, closest = vehicle:getServiceInterval(), 1
    for index, hours in ipairs(M.INTERVAL_VALUES) do
        if math.abs(hours - interval) < math.abs(M.INTERVAL_VALUES[closest] - interval) then closest = index end
    end
    return closest
end

--- The windows below the hub show the service counter in their header.
function M.onServiceIntervalChanged(vehicle)
    local report, workshop = ADS_InspectionDialog.INSTANCE, ADS_WorkshopDialog.INSTANCE
    if report ~= nil and report.vehicle == vehicle then report:updateVehicleSummary() end
    if workshop ~= nil and workshop.vehicle == vehicle then workshop:updateScreen() end
end

-- Sends the last chosen value once the player stops clicking.
function M:queueSetting(id, send)
    self.pendingSettings[id] = {time = 0, send = send}
end

function M:updatePendingSettings(dt)
    for id, setting in pairs(self.pendingSettings) do
        setting.time = setting.time + dt
        if setting.send ~= nil and setting.time >= SETTING_SEND_DELAY_MS then
            setting.send()
            setting.send = nil
        end
        if setting.time >= SETTING_HOLD_MS then self.pendingSettings[id] = nil end
    end
end

function M:updateSettings()
    local vehicle = self.vehicle
    self.settingsTimer = 0
    local hasSettings = not self.isImplement and not vehicle:getIsADSExcluded()
    self.hubSettingsBox:setVisible(hasSettings)
    self.hubNoSettingsText:setVisible(not hasSettings)
    if not hasSettings then return end

    self:updateIntervalSetting()
    self:updateFanSetting()
    self:updateTerminalsSetting()
end

-- Hours follow the display scale of the header next to them.
function M:updateIntervalSetting()
    local vehicle, scale = self.vehicle, ADS_Utils.getServiceIntervalDisplayScale()
    local function formatHours(hours)
        return string.format("%.1f %s", hours * scale, getText("ads_ws_hours_unit"))
    end
    if self.intervalTextScale ~= scale then
        local texts = {}
        for index, hours in ipairs(M.INTERVAL_VALUES) do texts[index] = formatHours(hours) end
        self.hubIntervalOption:setTexts(texts)
        self.intervalTextScale = scale
    end

    local canChange = canChangeInterval(vehicle)
    self.hubIntervalOption:setDisabled(not canChange)
    self.hubIntervalResetButton:setDisabled(not canChange)
    if self.pendingSettings.interval == nil then
        self.hubIntervalOption:setState(getIntervalIndex(vehicle))
    end
    self.hubIntervalText:setText(string.format(getText("ads_hub_counter"),
        formatHours(vehicle:getServiceIntervalElapsedHours())))

    -- The header shows the same counter.
    local signature = string.format("%.2f/%.2f", vehicle:getServiceIntervalElapsedHours(), vehicle:getServiceInterval())
    if self.intervalSignature ~= signature then
        self.intervalSignature = signature
        ADS_InspectionDialog.updateVehicleSummary(self)
    end
end

function M:updateFanSetting()
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL
    if not self.hasFanTexts then
        local texts = {getText("ads_fan_reversal_settings_off")}
        for minutes = config.AUTO_INTERVAL_STEP_MINUTES, config.AUTO_INTERVAL_MAX_MINUTES, config.AUTO_INTERVAL_STEP_MINUTES do
            texts[#texts + 1] = string.format("%d %s", minutes, getText("ads_ws_minutes_unit"))
        end
        self.hubFanOption:setTexts(texts)
        self.hasFanTexts = true
    end

    local reason = ADS_RadiatorFanSettingsEvent.getLocalBlockReason(self.vehicle)
    self.hubFanOption:setDisabled(reason ~= nil)
    if self.pendingSettings.fan == nil then
        local minutes = reason == nil and self.vehicle.spec_AdvancedDamageSystem.radiatorFanAutoIntervalMinutes or 0
        self.hubFanOption:setState(minutes / config.AUTO_INTERVAL_STEP_MINUTES + 1)
    end
    self.hubFanText:setText(getText(reason == nil and "ads_fan_reversal_settings_hint" or "ads_fan_reversal_" .. reason))
end

function M:updateTerminalsSetting()
    local vehicle = self.vehicle
    if not self.hasTerminalsTexts then
        self.hubTerminalsOption:setTexts({getText("ads_hub_terminals_off"), getText("ads_hub_terminals_on")})
        self.hasTerminalsTexts = true
    end
    local blockKey = getTerminalsBlockKey(vehicle)
    self.hubTerminalsOption:setDisabled(blockKey ~= nil)
    if self.pendingSettings.terminals == nil then
        local isConnected = ADS_Electrical.hasBatteryTerminals(vehicle)
            and not ADS_Electrical.areBatteryTerminalsDisconnected(vehicle)
        if self.hubTerminalsOption:getIsChecked() ~= isConnected then
            self.hubTerminalsOption:setIsChecked(isConnected, true)
        end
    end
    self.hubTerminalsText:setText(getText(blockKey or "ads_hub_terminals_hint"))
end

function M:onClickIntervalOption(state)
    local vehicle, hours = self.vehicle, M.INTERVAL_VALUES[state]
    self:queueSetting("interval", function()
        ADS_ServiceIntervalRequestEvent.send(vehicle, hours, true, false)
    end)
end

function M:onClickIntervalReset()
    ADS_ServiceIntervalRequestEvent.send(self.vehicle, 0, false, true)
    self:updateSettings()
end

function M:onClickFanOption(state)
    local vehicle = self.vehicle
    local minutes = (state - 1) * ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.AUTO_INTERVAL_STEP_MINUTES
    self:queueSetting("fan", function()
        ADS_RadiatorFanSettingsEvent.send(vehicle, minutes)
    end)
end

-- The clamp has its own sound, so it switches without a delay.
function M:onClickTerminalsOption()
    if ADS_BatteryTerminalsEvent.send(self.vehicle, not self.hubTerminalsOption:getIsChecked()) then
        self:queueSetting("terminals", nil)
    end
    self:updateSettings()
end

-- ==========================================================
--                       WORLD ACTIONS
-- ==========================================================

-- Closes the hub and the menu below it.
local function returnToWorld(dialog)
    dialog:close()
    g_gui:showGui("")
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function M:onClickBack()
    self:close()
end

function M:onClickLog()
    ADS_MaintenanceLogDialog.show(self.vehicle)
end

-- The report belongs to an inspection at the machine, so it is started there;
-- the inspection itself explains a running engine or work in progress.
function M:onClickPreShift()
    local vehicle = self.vehicle
    -- An attached header is inspected together with its combine.
    local target = ADS_Headers ~= nil and ADS_Headers.getCombine(vehicle) or vehicle
    if not isPlayerAtVehicle(target) and not isPlayerAtVehicle(vehicle) then
        InfoDialog.show(getText("ads_hub_preshift_away"))
        return
    end
    returnToWorld(self)
    if ADS_ServicePointHud.getHandsEnabled() then
        ADS_ServicePointHud.startPreShiftAutoInspect(target, g_localPlayer)
    else
        ADS_PlayerInput.startInspection(target)
    end
end

-- A workshop open below keeps its own type and the work already chosen there.
local function openWorkshop(self, page)
    local workshop = ADS_WorkshopDialog.INSTANCE
    if workshop ~= nil and workshop.isDialogOpen then
        self:close()
        if page ~= nil then workshop:onClickNavigation({name = page}) end
        return
    end

    local vehicle = self.vehicle
    local site, point = ADS_Workshop.getWorkshopSite(vehicle)
    if site == nil then
        ADS_WorkshopDialog.show(vehicle, AdvancedDamageSystem.WORKSHOP.DEALER, nil, {viewOnly = true, page = page})
        return
    end
    ADS_WorkshopDialog.show(vehicle, ADS_Workshop.getSiteType(site, point), point, {page = page})
end

function M:onClickWorkshop()
    openWorkshop(self)
end

function M:onClickTuning()
    openWorkshop(self, "additionalWorks")
end

function M:onClickParts()
    self.owner:orderVehicleParts(self.vehicle)
end

function M:onClickEvacuate()
    self.owner:evacuateVehicle(self.vehicle)
end

function M:onClickMap()
    local owner, vehicle = self.owner, self.vehicle
    self:close()
    owner:showVehicleOnMap(vehicle)
end

function M:onClickEnter()
    local owner, vehicle = self.owner, self.vehicle
    self:close()
    owner:enterVehicle(vehicle)
end

function M:onClickSell()
    self.owner:sellVehicle(self.vehicle)
end

function M:onClickSetup()
    ADS_VehicleSetupDialog.open(self.vehicle)
end

-- The editor is a screen of its own, not a window over the menu.
function M:onClickPoints()
    local vehicle = self.vehicle
    returnToWorld(self)
    ADS_PointEditor.open(vehicle)
end

function M:onClickExclusion()
    self.owner:changeVehicleExclusion(self.vehicle)
end
