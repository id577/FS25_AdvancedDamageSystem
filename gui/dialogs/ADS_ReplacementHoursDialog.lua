ADS_ReplacementHoursDialog = {}
ADS_ReplacementHoursDialog.INSTANCE = nil

local ADS_ReplacementHoursDialog_mt = Class(ADS_ReplacementHoursDialog, MessageDialog)
local modDirectory = g_currentModDirectory

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

-- Same header icon as the service interval menu: this dialog edits the same
-- kind of counter, only for one consumable.
local HEADER_ICON = "images/icons/workshop/workshop_service_interval.dds"
local CONSUMABLE_ICON_DIRECTORY = "images/icons/service/"
local CONSUMABLE_ICONS = {
    motorOil = "consumables/motorOil.dds",
    transmissionHydraulicOil = "consumables/transmissionHydraulicOil.dds",
    hydraulicOil = "consumables/hydraulicOil.dds",
    gearOil = "consumables/gearOil.dds",
    coolant = "consumables/coolant.dds",
    airFilter = "consumables/airFilter.dds",
    fuelFilter = "consumables/fuelFilter.dds",
    oilFilter = "consumables/oilFilter.dds",
    transmissionHydraulicOilFilter = "consumables/transmissionHydraulicOilFilter.dds",
    hydraulicOilFilter = "consumables/hydraulicOilFilter.dds",
    battery = "consumables/battery.dds"
}

local OPERATION_SET_REPLACEMENT_HOURS = "setReplacementHours"

-- The switcher lists the replacement reading on a tenth-hour grid. A very long
-- operating history would make that list unusable, so the grid falls back to a
-- coarser step once it would pass this many entries.
local VALUE_STEP = 0.1
local VALUE_TENTHS = 10
local STEP_FALLBACKS = {0.2, 0.5, 1.0, 2.0, 5.0, 10.0}
local MAX_OPTIONS = 10000

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getVehicleName(vehicle)
    if vehicle ~= nil then
        if vehicle.getFullName ~= nil then
            return vehicle:getFullName()
        elseif vehicle.getName ~= nil then
            return vehicle:getName()
        end
    end
    return "-"
end

local function formatHours(value)
    return string.format("%.1f %s", tonumber(value) or 0, g_i18n:getText("ads_ws_hours_unit"))
end

-- Both the switcher values and the readouts work on tenths of an hour, so a
-- generated entry lands on the canonical decimal double.
local function snapToTenths(value)
    return math.floor(value * VALUE_TENTHS + 0.5) / VALUE_TENTHS
end

local function getValueStep(currentHours)
    local step = VALUE_STEP
    for _, fallback in ipairs(STEP_FALLBACKS) do
        if currentHours / step + 1 <= MAX_OPTIONS then
            break
        end
        step = fallback
    end
    return step
end

--- Selectable readings, from the first operating hour up to the reading the
--- vehicle has reached. The recorded replacement keeps its exact value, so
--- opening the dialog never silently moves a record that sits between two
--- grid points.
local function buildHourValues(currentHours, recordedHours)
    local values = {}
    local step = getValueStep(currentHours)
    local count = math.floor(currentHours / step + 0.5)

    for index = 0, count do
        table.insert(values, snapToTenths(index * step))
    end
    if values[#values] ~= currentHours then
        table.insert(values, currentHours)
    end

    if recordedHours ~= nil and recordedHours >= 0 and recordedHours <= currentHours then
        local nearestIndex = nil
        local nearestDistance = math.huge
        for index, value in ipairs(values) do
            local distance = math.abs(value - recordedHours)
            if distance < nearestDistance then
                nearestIndex = index
                nearestDistance = distance
            end
        end

        if nearestDistance < step * 0.5 then
            values[nearestIndex] = recordedHours
        else
            table.insert(values, recordedHours)
            table.sort(values)
        end
    end

    return values
end

local function getValueIndex(values, target)
    local nearestIndex = 1
    local nearestDistance = math.huge
    for index, value in ipairs(values) do
        local distance = math.abs(value - target)
        if distance < nearestDistance then
            nearestIndex = index
            nearestDistance = distance
        end
    end
    return nearestIndex
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function ADS_ReplacementHoursDialog.register()
    local dialog = ADS_ReplacementHoursDialog.new()
    g_gui:loadGui(
        modDirectory .. "gui/dialogs/ADS_ReplacementHoursDialog.xml",
        "ADS_ReplacementHoursDialog",
        dialog
    )
    if dialog.headerIcon ~= nil then
        dialog.headerIcon:setImageFilename(modDirectory .. HEADER_ICON)
    end
    -- rawset/rawget: the class inherits from MessageDialog, so a plain
    -- lookup of an unset INSTANCE falls through to the base class and returns
    -- a game dialog instead of ours.
    rawset(ADS_ReplacementHoursDialog, "INSTANCE", dialog)
end

local function getInstance()
    return rawget(ADS_ReplacementHoursDialog, "INSTANCE")
end

function ADS_ReplacementHoursDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_ReplacementHoursDialog_mt)
    dialog.vehicle = nil
    dialog.consumableKey = nil
    dialog.consumableTitle = nil
    dialog.currentHours = 0
    dialog.recordedHours = nil
    dialog.selectedHours = 0
    dialog.hourValues = {}
    return dialog
end

function ADS_ReplacementHoursDialog.show(vehicle, consumableKey, consumableTitle)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(vehicle) then return end
    if vehicle == nil or consumableKey == nil or ADS_Consumables == nil then
        return
    end
    if ADS_Consumables.getConsumableState(vehicle, consumableKey) == nil then
        return
    end

    if getInstance() == nil then
        ADS_ReplacementHoursDialog.register()
    end

    local dialog = getInstance()
    dialog.vehicle = vehicle
    dialog.consumableKey = consumableKey
    dialog.consumableTitle = consumableTitle
    dialog:updateContent()
    g_gui:showDialog("ADS_ReplacementHoursDialog")
end

-- ==========================================================
--                          CONTENT
-- ==========================================================

function ADS_ReplacementHoursDialog:updateContent()
    local state = ADS_Consumables.getConsumableState(self.vehicle, self.consumableKey) or {}
    self.currentHours = ADS_Utils.getOperatingHours(self.vehicle)
    self.recordedHours = tonumber(state.lastReplacementOperatingHours)
    -- Without a record the replacement counts as done now, which is what a
    -- player correcting the counter of a fresh consumable expects.
    self.selectedHours = self.recordedHours or self.currentHours

    self.vehicleNameText:setText(getVehicleName(self.vehicle))
    self.consumableTitleText:setText(self.consumableTitle or "-")

    if self.consumableIcon ~= nil then
        local iconPath = CONSUMABLE_ICONS[self.consumableKey]
        self.consumableIcon:setVisible(iconPath ~= nil)
        if iconPath ~= nil then
            self.consumableIcon:setImageFilename(
                modDirectory .. CONSUMABLE_ICON_DIRECTORY .. iconPath
            )
        end
    end

    self.recordedValueText:setText(self.recordedHours ~= nil
        and formatHours(self.recordedHours)
        or g_i18n:getText("ads_replacement_hours_no_record"))

    self.hourValues = buildHourValues(self.currentHours, self.recordedHours)
    local texts = {}
    for index, value in ipairs(self.hourValues) do
        texts[index] = formatHours(value)
    end
    self.hourOption:setTexts(texts)

    -- A record outside the reachable range (a stale savegame) opens on the
    -- closest reading the switcher offers, so the shown and applied values
    -- never disagree.
    local index = getValueIndex(self.hourValues, self.selectedHours)
    self.hourOption:setState(index)
    self.selectedHours = self.hourValues[index]
    self:updateElapsedText()
end

function ADS_ReplacementHoursDialog:updateElapsedText()
    self.elapsedText:setText(string.format(
        g_i18n:getText("ads_replacement_hours_elapsed"),
        formatHours(math.max(self.currentHours - self.selectedHours, 0))
    ))
end

function ADS_ReplacementHoursDialog:setSelectedHours(hours)
    if hours == nil then
        return
    end

    self.selectedHours = hours
    self:updateElapsedText()
end

-- ==========================================================
--                         CALLBACKS
-- ==========================================================

function ADS_ReplacementHoursDialog:onClickHoursOption(state)
    self:setSelectedHours(self.hourValues[state])
end

--- Records the replacement as done right now: the reading the vehicle reached.
function ADS_ReplacementHoursDialog:onClickNow()
    self.hourOption:setState(getValueIndex(self.hourValues, self.currentHours))
    self:setSelectedHours(self.currentHours)
end

function ADS_ReplacementHoursDialog:onClickApply()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if self.vehicle ~= nil and self.consumableKey ~= nil then
        ADS_ConsumableActionRequestEvent.send(
            self.vehicle,
            self.consumableKey,
            OPERATION_SET_REPLACEMENT_HOURS,
            self.selectedHours
        )
    end
    self:close()
end

function ADS_ReplacementHoursDialog:onClickBack()
    self:close()
end

function ADS_ReplacementHoursDialog:onClose()
    self.vehicle = nil
    self.consumableKey = nil
    self.consumableTitle = nil
    self.hourValues = {}
    ADS_ReplacementHoursDialog:superClass().onClose(self)
end
