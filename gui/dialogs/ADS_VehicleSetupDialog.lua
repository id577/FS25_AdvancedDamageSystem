-- ==========================================================
--                    VEHICLE SETUP DIALOG
-- ==========================================================
-- The admin's window for the per-model construction values of ADS_VehicleSetup.
-- The dashboard tab previews all three draft styles and the same year field as General.
-- Tabs on the left (inventory navigation style), the fields of the tab on the
-- right: the value to choose, the default (catalog, game data or estimate)
-- and where the shown value comes from. Edits are a draft for the whole
-- model; Apply sends changes since opening, "Defaults" clears the original
-- overrides and Back discards the draft. A value set
-- back to its default is no player value. Components can only be removed.
-- Unit preferences affect choice labels. Drafts and exports use metric values.
-- Wide numeric ranges scale around the current value, starting at one step from zero.
-- Exports contain the applied model values from the active profile.
-- The first opening on this profile explains that this is a one-time
-- correction, not a game mechanic (HUD.VEHICLE_SETUP_WARNING_SEEN).
-- The Fluids tab keeps the model's default and explicit drain choices distinct.
-- On models without a declared voltage, preview the selected battery size's
-- voltage until the player sets an independent value.
ADS_VehicleSetupDialog = ADS_VehicleSetupDialog or {}
local M = ADS_VehicleSetupDialog
local dialogMt = Class(M, MessageDialog)
local modDirectory = g_currentModDirectory

local ICON_DIRECTORY = "images/icons/workshop/"
local TAB_ICON_DIRECTORY = ICON_DIRECTORY .. "summary/"
local TAB_ICONS = {
    dashboard = ICON_DIRECTORY .. "workshop_performance_max_speed.dds",
    general = TAB_ICON_DIRECTORY .. "workshop_vehicle_reliability.dds",
    seeding = TAB_ICON_DIRECTORY .. "workshop_components.dds",
    tillage = TAB_ICON_DIRECTORY .. "workshop_components.dds",
    engine = TAB_ICON_DIRECTORY .. "workshop_performance_engine_power.dds",
    transmission = TAB_ICON_DIRECTORY .. "workshop_performance_transmission.dds",
    hydraulics = TAB_ICON_DIRECTORY .. "workshop_performance_hydraulics.dds",
    electrical = TAB_ICON_DIRECTORY .. "workshop_performance_battery_capacity.dds",
    pneumatics = TAB_ICON_DIRECTORY .. "airCompressor.dds",
    fluids = TAB_ICON_DIRECTORY .. "workshop_work_replace_fluid.dds",
    harvest = TAB_ICON_DIRECTORY .. "workshop_performance_harvest.dds"
}
local TAB_COLOR = {0.8513, 0.8513, 0.8513, 1}
local TAB_ACTIVE_COLOR = {0.02, 0.02, 0.02, 1}
-- Rows and section headings that fit the list without scrolling.
local VISIBLE_ROWS = 12
local MAX_TABS = 9
-- White undo arrow (128 px, DXT5), tinted red by its profile.
local RESET_ICON = ICON_DIRECTORY .. "vehicle_setup_undo.dds"

-- Ladder of numeric choices for wide ranges: about -75 %..+290 % of the
-- default in 5 % steps, rounded to the field's step.
local FULL_LIST_MAX = 121
local LADDER_FACTOR, LADDER_STEPS = 1.05, 28

-- Badge colors follow ADS_Utils.VALUE_BADGE_COLORS (deep fill, white label).
-- Factual sources have no badge, only a grey label.
local SOURCE_KINDS = {
    player = {textKey = "ads_vs_source_player", color = {0.26, 0.12, 0.02, 1}},
    catalog = {textKey = "ads_vs_source_catalog"},
    xml = {textKey = "ads_vs_source_xml"},
    game = {textKey = "ads_vs_source_game"},
    estimate = {textKey = "ads_vs_source_estimate"},
    default = {textKey = "ads_vs_source_default"},
    constraint = {textKey = "ads_vs_source_constraint", color = {0.24, 0.05, 0.04, 1}},
    pending = {textKey = "ads_vs_source_pending", color = {0.24, 0.18, 0.03, 1}}
}

-- Sources that read the machine itself (game XML, store data, construction).
local GAME_SOURCES = {
    store = true, construction = true, outputJoint = true, noImplementJoint = true, noOutputJoints = true,
    noMovingTools = true, notMotorized = true, blowOffValveSample = true, noCombustionEngine = true,
    electric = true, forkliftMast = true, vehicleType = true, typeAndCategory = true, outsideScope = true,
    typeAndConstruction = true, game = true
}

local UNIT_KEYS = {["l/min"] = "ads_vs_unit_lpm", bar = "ads_vs_unit_bar", rpm = "ads_vs_unit_rpm",
    kg = "ads_vs_unit_kg", l = "ads_vs_unit_l"}
local DRAIN_NAMES = {
    motorOil = "ads_ws_consumable_motor_oil",
    coolant = "ads_ws_consumable_coolant",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    hydraulicOil = "ads_ws_consumable_hydraulic_oil",
    gearOil = "ads_ws_consumable_gear_oil"
}
local SOURCE_TEXT_COLOR = {0.40, 0.40, 0.40, 1}
local SOURCE_BADGE_TEXT_COLOR = {1, 1, 1, 1}
local FIELD_NAME_COLOR = {0.8513, 0.8513, 0.8513, 1}
local FIELD_NAME_DISABLED_COLOR = {0.42, 0.42, 0.42, 1}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function getText(key, fallback)
    if g_i18n ~= nil and g_i18n:hasText(key) then return g_i18n:getText(key) end
    return fallback or key
end

local function getSourceKind(source)
    source = tostring(source or "default")
    if source == ADS_VehicleProfile.PLAYER_SOURCE then return "player" end
    local prefix = source:match("^([^:]+):") or source
    if prefix == "catalog" then return "catalog" end
    if prefix == "constraint" or prefix == "disabled" then return "constraint" end
    if prefix == "xml" or prefix == "declared" or source == "xmlOrConstruction" or source == "xmlOrModel" then
        return "xml"
    end
    if GAME_SOURCES[prefix] then return "game" end
    if source == "default" then return "default" end
    return "estimate"
end

-- The vehicle hub names, formats and marks the same values.
M.TAB_ICONS = TAB_ICONS
M.getSourceKind = getSourceKind

local function sameValue(field, a, b)
    if a == nil or b == nil then return a == b end
    if field.kind == "number" and type(a) == "number" and type(b) == "number" then
        return math.abs(a - b) < (field.step or 1) * 0.5
    end
    return a == b
end

local function roundToStep(value, step)
    return math.floor(value / step + 0.5) * step
end

local function formatNumber(field, value)
    local step = field.step or 1
    local decimals = step < 0.1 and 2 or (step < 1 and 1 or 0)
    local unit = field.unit
    if unit ~= nil and unit ~= "rpm" and not ADS_Units.isMetric() then
        -- Adjacent choices must remain distinct after converting to gallons.
        if unit == "l/min" or unit == "l" then decimals = math.max(decimals, 1) end
        return ADS_Units.format(value, unit, getText(UNIT_KEYS[unit], unit), decimals)
    end
    local text = string.format("%." .. decimals .. "f", value)
    if unit ~= nil then text = text .. " " .. getText(UNIT_KEYS[unit], unit) end
    return text
end

-- Share of the machine's current mass, with its load.
local function formatMassShare(value, vehicle)
    local text = string.format("%.0f %%", value * 100)
    local mass = vehicle ~= nil and vehicle.getTotalMass ~= nil and tonumber(vehicle:getTotalMass(true)) or 0
    if mass <= 0 then return text end
    local kilograms = roundToStep(value * mass * 1000, 10)
    local unit = getText(UNIT_KEYS.kg, "kg")
    local massText = ADS_Units.isMetric() and string.format("%.0f %s", kilograms, unit)
        or ADS_Units.format(kilograms, "kg", unit, 0)
    return text .. " (" .. massText .. ")"
end

local HUD_FIELD_LABELS = {
    dashboard = "ads_hudDashboard",
    speedMeter = "ads_hudSpeedMeter_label",
    lightSymbols = "ads_hudShowLightSymbols_label"
}

local function formatValue(field, value, vehicle)
    if value == nil then return "-" end
    if HUD_FIELD_LABELS[field.path] then
        local key, suffix = ADS_Config.getHudStyleLabel(field.path, value)
        return getText(key) .. suffix
    end
    if field.isMassShare and type(value) == "number" then return formatMassShare(value, vehicle) end
    if field.drainKey ~= nil then
        if value == "default" then return getText("ads_vs_drain_default") end
        return getText(value == true and "ads_vs_drain_hose" or "ads_vs_drain_plug")
    end
    if field.kind == "boolean" then
        return getText(value == true and "ads_vs_value_true" or "ads_vs_value_false")
    elseif field.kind == "number" and type(value) == "number" then
        return formatNumber(field, value)
    end
    return getText("ads_vs_value_" .. tostring(value), tostring(value))
end

M.formatValue = formatValue

function M.getFieldLabel(field, vehicle)
    if HUD_FIELD_LABELS[field.path] then return getText(HUD_FIELD_LABELS[field.path]) end
    local key = field.labelKey
        or (field.componentId ~= nil and field.name or "ads_vs_field_" .. field.path:gsub("%.", "_"))
    if field.drainKey ~= nil then
        key = ADS_Consumables.getConsumableNameKey(vehicle, field.drainKey, DRAIN_NAMES[field.drainKey])
    end
    return getText(key, field.path)
end

local function sortedUnique(field, values)
    table.sort(values)
    local result = {}
    for _, value in ipairs(values) do
        if #result == 0 or not sameValue(field, result[#result], value) then result[#result + 1] = value end
    end
    return result
end

-- Values the option offers; always contains the shown value and valid defaults.
local function getChoices(field, defaultValue, shownValue)
    if field.drainKey ~= nil then return {"default", false, true} end
    if field.kind == "boolean" then return {false, true} end
    if field.kind == "enum" then
        local values = {}
        for _, value in ipairs(field.values) do values[#values + 1] = value end
        return values
    end
    local step, values = field.step or 1, {}
    local count = math.floor((field.maximum - field.minimum) / step + 0.5) + 1
    -- Calendar years must remain consecutive even across wide ranges.
    if field.path == "year" or count <= FULL_LIST_MAX then
        for index = 0, count - 1 do values[#values + 1] = roundToStep(field.minimum + index * step, step) end
    else
        -- A default outside the range can occur when switching hydraulic circuits.
        local base = tonumber(shownValue)
        if base == nil or base < field.minimum or base > field.maximum then
            base = tonumber(defaultValue)
        end
        if base == nil or base < field.minimum or base > field.maximum then
            base = math.sqrt(math.max(field.minimum, step) * field.maximum)
        end
        -- Multiplying zero never advances, and scaling a positive value may
        -- never reach zero. Keep both directions available when zero is valid.
        if field.minimum == 0 then
            values[#values + 1] = 0
            base = math.max(base, step)
        end
        for index = -LADDER_STEPS, LADDER_STEPS do
            local value = roundToStep(base * LADDER_FACTOR ^ index, step)
            if value >= field.minimum and value <= field.maximum then values[#values + 1] = value end
        end
    end
    if type(defaultValue) == "number" and defaultValue >= field.minimum and defaultValue <= field.maximum then
        values[#values + 1] = defaultValue
    end
    if type(shownValue) == "number" then values[#values + 1] = shownValue end
    values = sortedUnique(field, values)
    -- Calculated later, for example in a position the implement has not been in yet.
    if defaultValue == "auto" then table.insert(values, 1, defaultValue) end
    return values
end

local function findChoice(field, choices, value)
    for index, choice in ipairs(choices) do
        if sameValue(field, choice, value) then return index end
    end
    return 1
end

local function copyTable(values)
    local result = {}
    for key, value in pairs(values or {}) do result[key] = value end
    return result
end

-- The host and single player are always the admin.
local function isLocalAdmin()
    return ADS_VehicleSetup.isLocalAdmin()
end

--- Whether the local player may open the window (the radial menu offers it only then).
M.isLocalAdmin = isLocalAdmin

-- ==========================================================
--                         LIFECYCLE
-- ==========================================================

function M.new(target, customMt)
    local self = MessageDialog.new(target, customMt or dialogMt)
    self.draft, self.states, self.tabs, self.sections = {}, {}, {}, {}
    return self
end

function M.register()
    local dialog = M.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_VehicleSetupDialog.xml", "ADS_VehicleSetupDialog", dialog)
    M.INSTANCE = dialog
end

--- Why the local player cannot open the setup of this vehicle now (a
--- ADS_VehicleSetup.RESULTS value) or nil. The server checks again on Apply.
function M.getBlockReason(vehicle)
    if not isLocalAdmin() then return ADS_VehicleSetup.RESULTS.NO_ACCESS end
    local isSupportedImpl = ADS_ImplementState ~= nil and ADS_ImplementState.isStandaloneServiceImplement ~= nil
        and ADS_ImplementState.isStandaloneServiceImplement(vehicle)
    if vehicle == nil or (vehicle.spec_AdvancedDamageSystem == nil and not isSupportedImpl) then
        return ADS_VehicleSetup.RESULTS.NO_VEHICLE
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() then
            return ADS_VehicleSetup.RESULTS.ENGINE_RUNNING
        end
    else
        local speed = vehicle.getLastSpeed ~= nil and (tonumber(vehicle:getLastSpeed()) or 0) or 0
        if math.abs(speed) >= (ADS_VehicleSetup.IMPLEMENT_MAX_SPEED_KMH or 1.0) then
            return ADS_VehicleSetup.RESULTS.MOVING
        end
    end
    if ADS_VehicleProfile.getCatalogKey(vehicle) == nil then return ADS_VehicleSetup.RESULTS.UNKNOWN_MODEL end
    return nil
end

function M.getResultText(result)
    return getText("ads_vs_result_" .. tostring(result), tostring(result))
end

local function showDialog(vehicle)
    if M.getBlockReason(vehicle) ~= nil then return false end
    if rawget(M, "INSTANCE") == nil then M.register() end
    local dialog = M.INSTANCE
    if not dialog:setVehicle(vehicle) then return false end
    g_gui:showDialog("ADS_VehicleSetupDialog")
    return true
end

--- Opens the window for a vehicle; the first time on this profile after the
--- explanation that the window is not a game mechanic.
function M.open(vehicle)
    local block = M.getBlockReason(vehicle)
    if block ~= nil then
        InfoDialog.show(M.getResultText(block))
        return false
    end
    local hud = ADS_Config.HUD
    if hud ~= nil and hud.VEHICLE_SETUP_WARNING_SEEN ~= true then
        hud.VEHICLE_SETUP_WARNING_SEEN = true
        if ADS_Config.saveHudSettings ~= nil then ADS_Config.saveHudSettings() end
        InfoDialog.show(getText("ads_vs_warning_text"), function() showDialog(vehicle) end)
        return true
    end
    return showDialog(vehicle)
end

function M:onOpen()
    M:superClass().onOpen(self)
    self.adsVsOpen = true
    if self.fieldList ~= nil then
        self.fieldList:setDataSource(self)
        self.fieldList:setDelegate(self)
    end
    self:updateTabs()
    self:reloadFields()
end

function M:onClose()
    self.adsVsOpen = false
    if self.previewHud then
        self.previewHud:deleteSetupPreview()
        self.previewHud = nil
    end
    self.vehicle, self.states, self.draft, self.sections = nil, {}, {}, {}
    M:superClass().onClose(self)
end

-- ==========================================================
--                           DATA
-- ==========================================================

-- Reads the field states of the vehicle and starts the draft from the stored values.
function M:setVehicle(vehicle)
    local states, key = ADS_VehicleSetup.getFieldStates(vehicle)
    if states == nil then return false end
    self.vehicle, self.modelKey, self.states = vehicle, key, states
    self.stored = copyTable(ADS_VehicleSetup.getOverrides(key))
    self.draft = copyTable(self.stored)
    self.tabs = {}
    local used = {}
    for _, state in ipairs(states) do used[state.tab] = true end
    for _, tab in ipairs(ADS_VehicleSetup.TABS) do
        if used[tab] and #self.tabs < MAX_TABS then self.tabs[#self.tabs + 1] = tab end
    end
    if self.activeTab == nil or not used[self.activeTab] then self.activeTab = self.tabs[1] end
    if self.titleText ~= nil then
        self.titleText:setText(getText("ads_vs_title") .. ": " .. vehicle:getFullName())
    end
    if self.modelText ~= nil then self.modelText:setText(tostring(key)) end
    return true
end

local function findState(self, path)
    for _, state in ipairs(self.states) do
        if state.path == path then return state end
    end
    return nil
end

-- Value the field would resolve to without its own player override (keeping
-- other stored overrides). Uses explicit if/else because false is a valid value.
local function getBaselineValue(self, state)
    if state.defaultSource == "estimate:batteryGrade" then
        local battery = findState(self, "consumableGrades.battery")
        if battery ~= nil then
            return ADS_Electrical.getBatteryGradeVoltage(self.draft[battery.path] or battery.defaultValue)
        end
    end
    if state.hasBaseValue == true then
        return state.baseValue
    end
    if self.stored[state.path] == nil then
        return state.value
    end
    return state.defaultValue
end

-- Value shown in the row and its source kind: the draft value where the
-- player set one (pending until applied), the resolved value otherwise.
local function getShown(self, state)
    local field = state.field
    local draftValue = self.draft[state.path]
    if draftValue ~= nil then
        if sameValue(field, draftValue, self.stored[state.path]) then
            -- Applied: the construction may still refuse it (hardware).
            local kind = getSourceKind(state.source)
            return state.value, kind == "constraint" and kind or "player"
        end
        return draftValue, "pending"
    end
    if self.stored[state.path] ~= nil or state.defaultSource == "estimate:batteryGrade" then
        local baseline = getBaselineValue(self, state)
        if self.stored[state.path] ~= nil or baseline ~= state.value then return baseline, "pending" end
    end
    return state.value, getSourceKind(state.source)
end

local HYDRAULICS_SWITCH = "capabilities.hydraulicsEnabled"
local SHARED_CIRCUIT_SWITCH = "hydraulics.sharedTransmissionCircuit"
local POWER_STEERING_SWITCH = "hydraulics.powerSteering"
local FUEL_TYPE_FIELD = "engine.fuelType"
local SEPARATE_HYDRAULIC_OIL = "fluidCapacities.hydraulicOilLiters"
local ELECTRIC_LOCKED_FIELDS = {
    ["fluidCapacities.motorOilLiters"] = true,
    ["fluidCapacities.coolantLiters"] = true
}
local POWER_STEERING_FIELDS = {
    ["hydraulics.separateSteeringPump"] = true,
    ["hydraulics.steeringFlowLpm"] = true
}

local function getShownByPath(self, path)
    local target = findState(self, path)
    if target == nil then return nil end
    return (getShown(self, target))
end

-- Preview drive edits before applying the model. Preserve any saved flow
-- while both drives are non-hydraulic so switching back restores it.
local function getFieldValue(self, state)
    if state.path ~= "hydraulics.motorFlowLpm" then return getShown(self, state) end
    local flow, source
    if findState(self, "header.hasHydraulicDrive") ~= nil then
        local drive = getShownByPath(self, "header.hasHydraulicDrive")
        flow, source = ADS_Hydraulic.getHeaderMotorFlow(self.vehicle, drive, true)
    else
        local fan = getShownByPath(self, "seeding.fanDrive")
        local meter = getShownByPath(self, "seeding.meterDrive")
        flow, source = ADS_Hydraulic.getSeederMotorFlow(self.vehicle, fan, meter, true)
    end
    if flow == nil then return 0, "constraint" end
    if self.draft[state.path] ~= nil then
        return self.draft[state.path], self.draft[state.path] == self.stored[state.path] and "player" or "pending"
    end
    if self.stored[state.path] ~= nil then
        local fallback = getBaselineValue(self, state)
        return (type(fallback) == "number" and fallback > 0) and fallback or flow, "pending"
    end
    return flow, getSourceKind(source)
end

-- Fields that do not apply under the current shown settings or machine
-- construction stay visible in grey and cannot be edited.
local function isFieldLocked(self, state)
    local path = state.path
    if path == "engine.dieselParticulateFilter" then return getShownByPath(self, FUEL_TYPE_FIELD) ~= "diesel" end
    if state.tab == "hydraulics" and path ~= HYDRAULICS_SWITCH then
        local enabled = getShownByPath(self, HYDRAULICS_SWITCH)
        if enabled ~= nil and enabled ~= true then return true end
    end
    if path == "hydraulics.strokeFlowLpm" and findState(self, "hydraulics.hasHydraulicCylinders") ~= nil then
        local hasCylinders = getShownByPath(self, "hydraulics.hasHydraulicCylinders")
        local hasLines = getShownByPath(self, "hydraulics.hasHydraulicLines")
        if hasCylinders == false and hasLines == false then return true end
        if getShownByPath(self, "header.hydraulicCylindersUseOwnCircuit") == true then return true end
    end
    if path == SEPARATE_HYDRAULIC_OIL then
        local enabled = getShownByPath(self, HYDRAULICS_SWITCH)
        if enabled ~= nil and enabled ~= true then return true end
        local shared = getShownByPath(self, SHARED_CIRCUIT_SWITCH)
        if shared ~= false then return true end
    end
    if POWER_STEERING_FIELDS[path] then
        local powerSteering = getShownByPath(self, POWER_STEERING_SWITCH)
        if powerSteering ~= nil and powerSteering ~= true then return true end
    end
    if ELECTRIC_LOCKED_FIELDS[path] and getShownByPath(self, FUEL_TYPE_FIELD) == "electric" then
        return true
    end
    local value, kind = getFieldValue(self, state)
    if kind == "constraint" then return true end
    if value == nil and self.draft[path] == nil then return true end
    return false
end

-- Resolve the same pending values as the rows, including a reset of an applied year.
function M:draw()
    M:superClass().draw(self)
    if not self.adsVsOpen or self.activeTab ~= "dashboard" or not self.vehicle then return end
    local pos, size = self.setupPanel.absPosition, self.setupPanel.absSize
    if not self.previewHud or self.previewDirty then
        local year = findState(self, "year")
        local known = self.draft.year ~= nil or year.defaultSource ~= "default"
        self.previewHud = self.previewHud or ADS_Hud.newSetupPreview()
        self.previewHud:setSetupPreview(self.vehicle, getShown(self, year), known,
            getShownByPath(self, "dashboard"), getShownByPath(self, "speedMeter"), getShownByPath(self, "lightSymbols"))
        self.previewDirty = false
    end
    -- Four 40px rows below the 36px header leave 325px for the instruments.
    self.previewHud:drawSetupPreview(pos[1] + size[1] * 0.5, pos[2] + size[2] * 162 / 521, size[2] * 292 / 521)
end

function M:reloadFields()
    self.previewDirty = true
    local params, drains, parts = {}, {}, {}
    for _, state in ipairs(self.states) do
        if state.tab == self.activeTab or self.activeTab == "dashboard" and state.path == "year" then
            if state.field.componentId ~= nil then
                parts[#parts + 1] = state
            elseif state.field.drainKey ~= nil then
                drains[#drains + 1] = state
            else
                params[#params + 1] = state
            end
        end
    end
    self.sections = {}
    if #params > 0 then self.sections[#self.sections + 1] = {title = getText("ads_vs_section_parameters"), items = params} end
    if #drains > 0 then self.sections[#self.sections + 1] = {title = getText("ads_vs_section_drain_methods"), items = drains} end
    if #parts > 0 then self.sections[#self.sections + 1] = {title = getText("ads_vs_section_components"), items = parts} end
    -- Parameters alone need no heading under the tab.
    if #self.sections == 1 and #params > 0 then self.sections[1].title = nil end
    if self.fieldList ~= nil then self.fieldList:reloadData(true) end
    if self.fieldSliderBox ~= nil then
        local headings = #self.sections > 1 and #self.sections or 0
        self.fieldSliderBox:setVisible(#params + #drains + #parts + headings > VISIBLE_ROWS)
    end
end

function M:updateTabs()
    for index = 1, MAX_TABS do
        local tab = self.tabs[index]
        local button = self["tabButton" .. index]
        if button ~= nil then
            button:setVisible(tab ~= nil)
            button.adsTab = tab
            if tab ~= nil then
                self["tabText" .. index]:setText(getText(tab == "dashboard" and "ads_hudDashboard" or "ads_vs_tab_" .. tab))
                self["tabIcon" .. index]:setImageFilename(modDirectory .. TAB_ICONS[tab])
                local isActive = tab == self.activeTab
                local color = isActive and TAB_ACTIVE_COLOR or TAB_COLOR
                self["tabSelection" .. index]:setVisible(isActive)
                self["tabText" .. index]:setTextColor(unpack(color))
                self["tabIcon" .. index]:setImageColor(nil, unpack(color))
            end
        end
    end
end

-- ==========================================================
--                          LIST
-- ==========================================================

function M:getNumberOfSections()
    return #self.sections
end

-- A section without a title gets no header row.
function M:getTitleForSectionHeader(list, section)
    local data = self.sections[section]
    return data ~= nil and data.title or nil
end

function M:getNumberOfItemsInSection(list, section)
    local data = self.sections[section]
    return data ~= nil and #data.items or 0
end

function M:populateSectionHeader(list, section, cell)
    local data = self.sections[section]
    local title = cell ~= nil and cell:getAttribute("sectionTitle") or nil
    if title ~= nil then title:setText(data ~= nil and data.title or "") end
end

function M:getCellTypeForItemInSection()
    return "fieldRowTemplate"
end

local function applySourceBadge(cell, kind)
    local badge, text = cell:getAttribute("sourceBadge"), cell:getAttribute("sourceBadgeText")
    local definition = SOURCE_KINDS[kind] or SOURCE_KINDS.default
    local color = definition.color
    if badge ~= nil and badge.setVisible ~= nil then badge:setVisible(color ~= nil) end
    if badge ~= nil and color ~= nil then
        badge.color, badge.colorDisabled, badge.colorFocused = color, color, color
        badge.colorHighlighted, badge.colorSelected, badge.colorPressed = color, color, color
    end
    if text ~= nil then
        text:setText(getText(definition.textKey))
        if text.setTextColor ~= nil then
            text:setTextColor(unpack(color ~= nil and SOURCE_BADGE_TEXT_COLOR or SOURCE_TEXT_COLOR))
        end
    end
end

function M:populateCellForItemInSection(list, section, index, cell)
    local data = self.sections[section]
    local state = data ~= nil and data.items[index] or nil
    if state == nil then return end
    local field = state.field
    local value, kind = getFieldValue(self, state)

    local locked = isFieldLocked(self, state)

    local name = cell:getAttribute("fieldName")
    if name ~= nil then
        name:setText(M.getFieldLabel(field, self.vehicle))
        if name.setTextColor ~= nil then
            local color = locked and FIELD_NAME_DISABLED_COLOR or FIELD_NAME_COLOR
            name:setTextColor(color[1], color[2], color[3], color[4])
        end
    end
    local defaultText = cell:getAttribute("fieldDefault")
    if defaultText ~= nil then defaultText:setText(formatValue(field, state.defaultValue, self.vehicle)) end

    local option = cell:getAttribute("fieldValue")
    if option ~= nil then
        local choices = locked and {} or getChoices(field, state.defaultValue, value)
        -- Components can only be removed: a present part offers yes/no, an
        -- absent default part is not offered at all (see getFieldStates).
        local texts = {}
        if locked then
            texts[1] = formatValue(field, value, self.vehicle)
        else
            for choiceIndex, choice in ipairs(choices) do texts[choiceIndex] = formatValue(field, choice, self.vehicle) end
        end
        option.adsPath, option.adsChoices = state.path, choices
        option:setTexts(texts)
        option:setState(locked and 1 or findChoice(field, choices, value))
        option:setDisabled(locked or #choices <= 1)
    end

    local reset = cell:getAttribute("fieldReset")
    if reset ~= nil then
        reset.adsPath = state.path
        reset:setVisible(self.draft[state.path] ~= nil and not locked)
        local icon = cell:getAttribute("fieldResetIcon")
        if icon ~= nil and cell.adsVsResetIcon ~= true then
            icon:setImageFilename(modDirectory .. RESET_ICON)
            cell.adsVsResetIcon = true
        end
    end
    applySourceBadge(cell, kind)
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function M:onClickValue(choiceIndex, option)
    local path = option ~= nil and option.adsPath or nil
    local state = path ~= nil and findState(self, path) or nil
    local choices = option ~= nil and option.adsChoices or nil
    if state == nil or choices == nil or choices[choiceIndex] == nil or isFieldLocked(self, state) then return end
    local value = choices[choiceIndex]
    -- The baseline needs no player value: the model keeps following its data.
    local baseline = getBaselineValue(self, state)
    if sameValue(state.field, value, baseline) then
        self.draft[path] = nil
    elseif sameValue(state.field, value, self.stored[path]) then
        -- Re-selecting a rounded option must not turn a Float32 snapshot
        -- into a new edit that overwrites another administrator's value.
        self.draft[path] = self.stored[path]
    else
        self.draft[path] = value
    end
    self:refreshRows()
end

function M:refreshRows()
    self.previewDirty = true
    self.fieldList:reloadData()
end

function M:onClickReset(button)
    local path = button ~= nil and button.adsPath or nil
    local state = path ~= nil and findState(self, path) or nil
    if state == nil or isFieldLocked(self, state) then return end
    self.draft[path] = nil
    self:refreshRows()
end

function M:onClickTab(button)
    local tab = button ~= nil and button.adsTab or nil
    if tab == nil or tab == self.activeTab then return end
    self.activeTab = tab
    self:updateTabs()
    self:reloadFields()
end

function M:onClickDefaults()
    self.draft = {}
    self:reloadFields()
end

function M:onClickApply()
    local vehicle = self.vehicle
    local block = M.getBlockReason(vehicle)
    if block ~= nil then
        InfoDialog.show(M.getResultText(block))
        return
    end
    -- The window stays open; it shows the applied values once the answer comes.
    ADS_VehicleSetup.requestModelValues(vehicle, self.draft, self.stored)
end

function M:onClickExport()
    if not isLocalAdmin() then return end
    local key = self.modelKey
    if not ADS_VehicleSetup.canExport(key) then
        InfoDialog.show(getText("ads_vs_exportEmpty"))
        return
    end
    local path = ADS_VehicleSetup.export(key)
    local message = path ~= nil and string.format(getText("ads_pointEditor_exportDone"), path)
        or getText("ads_pointEditor_exportFailed")
    InfoDialog.show(message)
end

function M:onClickClose()
    self:close()
end

-- Re-reads the machine after an applied change; tab and list position stay.
function M:refreshAfterApply()
    if self.vehicle == nil or not self:setVehicle(self.vehicle) then return end
    self:updateTabs()
    self:reloadFields()
end

--- Answer of the server (or the host) to an Apply of this player. The server
--- broadcasts the model before it answers, so the values are already here.
function M.onRequestResult(result)
    if result ~= ADS_VehicleSetup.RESULTS.OK then
        InfoDialog.show(M.getResultText(result))
        return
    end
    local dialog = rawget(M, "INSTANCE")
    if dialog ~= nil and dialog.adsVsOpen and dialog.vehicle ~= nil then dialog:refreshAfterApply() end
end
