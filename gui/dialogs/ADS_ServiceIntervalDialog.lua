ADS_ServiceIntervalDialog = {}
ADS_ServiceIntervalDialog.INSTANCE = nil

local ADS_ServiceIntervalDialog_mt = Class(ADS_ServiceIntervalDialog, MessageDialog)
local modDirectory = g_currentModDirectory
local iconDirectory = modDirectory .. "images/icons/workshop/"

local MIN_INTERVAL = 1
local MAX_INTERVAL = 1000
local INTERVAL_STEP = 0.5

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

function ADS_ServiceIntervalDialog.register()
    local dialog = ADS_ServiceIntervalDialog.new()
    g_gui:loadGui(
        modDirectory .. "gui/dialogs/ADS_ServiceIntervalDialog.xml",
        "ADS_ServiceIntervalDialog",
        dialog
    )
    dialog:loadIcons()
    ADS_ServiceIntervalDialog.INSTANCE = dialog
end

function ADS_ServiceIntervalDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_ServiceIntervalDialog_mt)
    dialog.vehicle = nil
    dialog.intervalValues = {}
    dialog.intervalTexts = {}
    dialog.selectedInterval = nil

    for value = MIN_INTERVAL, 100, INTERVAL_STEP do
        table.insert(dialog.intervalValues, value)
    end
    for value = 200, MAX_INTERVAL, 100 do
        table.insert(dialog.intervalValues, value)
    end

    return dialog
end

function ADS_ServiceIntervalDialog:loadIcons()
    if self.headerIcon ~= nil then
        self.headerIcon:setImageFilename(iconDirectory .. "workshop_service_interval.dds")
    end
    if self.counterIcon ~= nil then
        self.counterIcon:setImageFilename(iconDirectory .. "workshop_service_interval_monochrome.dds")
    end
end

function ADS_ServiceIntervalDialog.show(vehicle)
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(vehicle) then return end
    if ADS_ServiceIntervalDialog.INSTANCE == nil then
        ADS_ServiceIntervalDialog.register()
    end

    local dialog = ADS_ServiceIntervalDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog:updateContent()
    g_gui:showDialog("ADS_ServiceIntervalDialog")
end

function ADS_ServiceIntervalDialog:updateContent()
    self.vehicleNameText:setText(getVehicleName(self.vehicle))
    self:updateTimeScaleHint()

    local hoursSinceMaintenance = 0
    local currentInterval = ADS_Config.getConsumablesWearIntervalHours()
    if self.vehicle ~= nil then
        if self.vehicle.getServiceIntervalElapsedHours ~= nil then
            hoursSinceMaintenance = tonumber(self.vehicle:getServiceIntervalElapsedHours()) or 0
        end
        if self.vehicle.getServiceInterval ~= nil then
            currentInterval = tonumber(self.vehicle:getServiceInterval()) or currentInterval
        end
    end
    self.counterValueText:setText(formatHours(hoursSinceMaintenance))

    self.intervalTexts = {}
    local closestIndex = 1
    local closestDistance = math.huge
    for index, value in ipairs(self.intervalValues) do
        self.intervalTexts[index] = formatHours(value)
        local distance = math.abs(value - currentInterval)
        if distance < closestDistance then
            closestDistance = distance
            closestIndex = index
        end
    end

    self.selectedInterval = self.intervalValues[closestIndex]
    self.intervalOption:setTexts(self.intervalTexts)
    self.intervalOption:setState(closestIndex)
end

function ADS_ServiceIntervalDialog:updateTimeScaleHint()
    local hasIOT = g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ingameTimeOperatingHours"] == true
    self.iotHintText:setVisible(hasIOT)
    self.iotHintText:setText(string.format(
        g_i18n:getText("ads_service_interval_iot_hint"), ADS_Utils.getServiceIntervalDisplayScale()
    ))

    if self.baseLayout == nil then
        self.baseLayout = {
            height = self.dialogElement.size[2],
            hintHeight = self.hintBox.size[2],
            hintSurfaceHeight = self.hintSurface.size[2],
            iotHeight = self.iotHintText.size[2],
            hintTextY = self.hintText.position[2],
            positions = {}
        }
        for _, element in ipairs({self.headerIcon, self.titleText, self.vehicleNameText,
                self.counterSection, self.intervalSection}) do
            self.baseLayout.positions[element] = element.position[2]
        end
    end
    -- Expand the shared black block for IOT without accumulating height on refresh.
    local offset = hasIOT and self.baseLayout.iotHeight or 0
    self.hintBox:setSize(nil, self.baseLayout.hintHeight + offset)
    self.hintSurface:setSize(nil, self.baseLayout.hintSurfaceHeight + offset)
    self.hintText:setPosition(nil, self.baseLayout.hintTextY + offset)
    for element, y in pairs(self.baseLayout.positions) do
        element:setPosition(nil, y + offset)
    end
    self.dialogElement:setSize(nil, self.baseLayout.height + offset)
end

function ADS_ServiceIntervalDialog:onClickIntervalOption(state)
    if self.intervalValues[state] ~= nil then
        self.selectedInterval = self.intervalValues[state]
    end
end

function ADS_ServiceIntervalDialog:onClickReset()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if self.vehicle ~= nil then
        ADS_ServiceIntervalRequestEvent.send(
            self.vehicle,
            0,
            false,
            true
        )
    end
end

function ADS_ServiceIntervalDialog:onClickApply()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.showServiceRefusal(self.vehicle) then return end
    if self.vehicle ~= nil and self.selectedInterval ~= nil then
        ADS_ServiceIntervalRequestEvent.send(
            self.vehicle,
            self.selectedInterval,
            true,
            false
        )
    end
end

function ADS_ServiceIntervalDialog.refreshVehicle(vehicle)
    local dialog = ADS_ServiceIntervalDialog.INSTANCE
    if dialog ~= nil and dialog.vehicle == vehicle then
        dialog:updateContent()
    end

    local inspectionDialog = ADS_InspectionDialog ~= nil and ADS_InspectionDialog.INSTANCE or nil
    if inspectionDialog ~= nil and inspectionDialog.vehicle == vehicle
            and inspectionDialog.updateVehicleSummary ~= nil then
        inspectionDialog:updateVehicleSummary()
    end

    local workshopDialog = ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.INSTANCE or nil
    if workshopDialog ~= nil and workshopDialog.vehicle == vehicle
            and workshopDialog.updateScreen ~= nil then
        workshopDialog:updateScreen()
    end
end

function ADS_ServiceIntervalDialog:onOpen()
    ADS_ServiceIntervalDialog:superClass().onOpen(self)
end

function ADS_ServiceIntervalDialog:onClickBack()
    self:close()
end

function ADS_ServiceIntervalDialog:onClose()
    local vehicle = self.vehicle
    self.vehicle = nil
    ADS_ServiceIntervalDialog.refreshVehicle(vehicle)
    ADS_ServiceIntervalDialog:superClass().onClose(self)
end
