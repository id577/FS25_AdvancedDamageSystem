ADS_DebugDialog = ADS_DebugDialog or {}
ADS_DebugDialog.INSTANCE = nil

local ADS_DebugDialog_mt = Class(ADS_DebugDialog, MessageDialog)
local modDirectory = g_currentModDirectory

local PAGE_GROUPS = {"state", "components", "consumables", "temperature", "electrical"}
local PAGE_IDS = {state = "statePage", components = "componentsPage", consumables = "consumablesPage", temperature = "temperaturePage", electrical = "electricalPage"}

local function text(key, fallback)
    if g_i18n ~= nil and g_i18n:hasText(key) then return g_i18n:getText(key) end
    return fallback or key
end

local function vehicleName(vehicle)
    if vehicle == nil then return text("ads_debug_no_vehicle", "No ADS vehicle selected") end
    if vehicle.getFullName ~= nil then return vehicle:getFullName() end
    if vehicle.getName ~= nil then return vehicle:getName() end
    return "ADS vehicle"
end

function ADS_DebugDialog.register()
    local dialog = ADS_DebugDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_DebugDialog.xml", "ADS_DebugDialog", dialog)
    ADS_DebugDialog.INSTANCE = dialog
end

function ADS_DebugDialog.new(target, customMt)
    local self = MessageDialog.new(target, customMt or ADS_DebugDialog_mt)
    self.vehicle = nil
    self.activeGroup = "state"
    self.rows = {}
    self.pendingValues = {}
    return self
end

function ADS_DebugDialog.show(vehicle)
    if ADS_DebugDialog.INSTANCE == nil then ADS_DebugDialog.register() end
    local dialog = ADS_DebugDialog.INSTANCE
    if ADS_Config == nil or ADS_Config.DEBUG ~= true then
        return nil
    end
    dialog.vehicle = vehicle
    dialog.activeGroup = "state"
    dialog:updateContent()
    g_gui:showDialog("ADS_DebugDialog")
end

function ADS_DebugDialog:onOpen()
    ADS_DebugDialog:superClass().onOpen(self)
    self:setActiveGroup(self.activeGroup)
end

function ADS_DebugDialog:onClose()
    self.vehicle = nil
    self.rows = {}
    self.pendingValues = {}
    ADS_DebugDialog:superClass().onClose(self)
end

function ADS_DebugDialog:onClickBack()
    self:close()
end

function ADS_DebugDialog:setActiveGroup(group)
    if PAGE_IDS[group] == nil then return end
    self.activeGroup = group
    for _, id in pairs(PAGE_IDS) do
        if self[id] ~= nil then self[id]:setVisible(id == PAGE_IDS[group]) end
    end
    for _, nav in ipairs({"state", "components", "consumables", "temperature", "electrical"}) do
        local marker = self[nav .. "NavSelection"]
        if marker ~= nil then marker:setVisible(nav == group) end
    end
end

function ADS_DebugDialog:onClickNavigation(button)
    self:setActiveGroup(button ~= nil and button.name or "state")
end

local function makeSteps(field)
    local step = tonumber(field.step) or 0.05
    local values, labels = {}, {}
    local value = tonumber(field.min) or 0
    local max = tonumber(field.max) or 1
    while value <= max + 0.0001 do
        table.insert(values, value)
        table.insert(labels, string.format("%.0f%%", value * 100))
        value = value + step
    end
    return values, labels
end

function ADS_DebugDialog:clearRows()
    for _, row in ipairs(self.rows) do
        if row.element ~= nil and row.element.delete ~= nil then
            row.element:delete()
        elseif row.parent ~= nil and row.parent.removeElement ~= nil then
            row.parent:removeElement(row.element)
        end
    end
    self.rows = {}
end

function ADS_DebugDialog:applyAllPending()
    if self.vehicle == nil then return end
    for fieldId, value in pairs(self.pendingValues) do
        ADS_DebugTools.requestSet(self.vehicle, fieldId, value)
    end
    self.pendingValues = {}
end

local function getColumn(page, index)
    if page == nil then return nil end
    return page:getDescendantByName("column" .. tostring(index)) or page
end

function ADS_DebugDialog:addFieldRow(parent, field)
    local template
    if field.type == "boolean" then
        template = self.boolPrefab
    elseif field.group == "consumables" then
        template = self.consumableValuePrefab
    else
        template = self.valuePrefab
    end
    if template == nil then return end
    local row = template:clone(parent)
    row.id = nil
    row:setVisible(true)
    local title = row:getDescendantByName("debugTitle")
    local option = row:getDescendantByName("debugOption")
    local input = row:getDescendantByName("debugInput")
    local apply = row:getDescendantByName("debugApply")
    if title ~= nil then
        local titleText = text(field.name, field.name)
        if field.suffix ~= nil then titleText = string.format("%s: %s", titleText, text(field.suffix, field.suffix)) end
        title:setText(titleText)
    end
    if option == nil then return end
    option.target = self
    option.adsDebugFieldId = field.id
    if field.type == "boolean" then
        option.useYesNoTexts = true
        option:setState(ADS_DebugTools.getValue(self.vehicle, field.id) and BinaryOptionElement.STATE_RIGHT or BinaryOptionElement.STATE_LEFT)
    else
        local values, labels = makeSteps(field)
        option.adsDebugValues = values
        option:setTexts(labels)
        local current = tonumber(ADS_DebugTools.getValue(self.vehicle, field.id)) or values[1] or 0
        local nearest, distance = 1, math.huge
        for i, value in ipairs(values) do
            if math.abs(value - current) < distance then nearest, distance = i, math.abs(value - current) end
        end
        option:setState(nearest)
        if input ~= nil then
            input.adsDebugFieldId = field.id
            input.target = self
            input:setText(string.format("%.2f", current))
        end
    end
    if apply ~= nil then
        apply.adsDebugFieldId = field.id
        apply.target = self
    end
    row:onGuiSetupFinished()
    table.insert(self.rows, {parent = parent, element = row, field = field, option = option, apply = apply})
end

function ADS_DebugDialog:updateContent()
    if self.vehicleNameText ~= nil then self.vehicleNameText:setText(vehicleName(self.vehicle)) end
    self:clearRows()
    local canUse = ADS_Config ~= nil and ADS_Config.DEBUG == true and self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem ~= nil
    if self.noVehicleText ~= nil then self.noVehicleText:setVisible(not canUse) end
    if not canUse then
        self:setActiveGroup(self.activeGroup)
        return
    end
    local fields = ADS_DebugTools.getFields(self.vehicle)
    local groupColumnIndex = {}
    for _, group in ipairs(PAGE_GROUPS) do
        local page = self[PAGE_IDS[group]]
        if page ~= nil and group ~= "temperature" and group ~= "electrical" then
            groupColumnIndex[group] = 0
            for _, field in ipairs(fields) do
                if field.group == group then
                    groupColumnIndex[group] = groupColumnIndex[group] + 1
                    local column = getColumn(page, ((groupColumnIndex[group] - 1) % 4) + 1)
                    self:addFieldRow(column, field)
                end
            end
            -- Only scrolling layouts expose invalidateLayout; page itself is a plain GuiElement.
            for columnIndex = 1, 4 do
                local column = getColumn(page, columnIndex)
                if column ~= nil and column.invalidateLayout ~= nil then
                    column:invalidateLayout()
                end
            end
        end
    end
    self:updateReadOnly()
    self:setActiveGroup(self.activeGroup)
end

function ADS_DebugDialog:updateReadOnly()
    local spec = self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then return end
    if self.engineTemperatureText ~= nil then self.engineTemperatureText:setText(string.format("%.1f C", tonumber(spec.engineTemperature) or 0)) end
    if self.transmissionTemperatureText ~= nil then self.transmissionTemperatureText:setText(string.format("%.1f C", tonumber(spec.transmissionTemperature) or 0)) end
    if self.thermostatText ~= nil then self.thermostatText:setText(string.format("%.0f%%", (tonumber(spec.thermostatPosition) or 0) * 100)) end
    if self.systemVoltageText ~= nil then self.systemVoltageText:setText(string.format("%.2f V", tonumber(spec.systemVoltageV) or 0)) end
    if self.batteryTerminalText ~= nil then self.batteryTerminalText:setText(string.format("%.2f V", tonumber(spec.batteryTerminalVoltageV) or 0)) end
end

function ADS_DebugDialog:onFieldBooleanChanged(state, option)
    if option ~= nil and option.adsDebugFieldId ~= nil then
        self.pendingValues[option.adsDebugFieldId] = state == BinaryOptionElement.STATE_RIGHT
    end
end

function ADS_DebugDialog:onFieldValueChanged(state, option)
    local value = option ~= nil and option.adsDebugValues ~= nil and option.adsDebugValues[state] or nil
    if option ~= nil and option.adsDebugFieldId ~= nil and value ~= nil then
        self.pendingValues[option.adsDebugFieldId] = value
    end
end

function ADS_DebugDialog:onClickApplyField(button)
    if button == nil or button.adsDebugFieldId == nil then return end
    local value = self.pendingValues[button.adsDebugFieldId]
    if value ~= nil then
        ADS_DebugTools.requestSet(self.vehicle, button.adsDebugFieldId, value)
        self.pendingValues[button.adsDebugFieldId] = nil
    end
end

function ADS_DebugDialog:onClickApplyAll()
    self:applyAllPending()
end

function ADS_DebugDialog:onNumberInputEntered(input)
    if input == nil or input.adsDebugFieldId == nil then return end
    local field = ADS_DebugTools.getField(input.adsDebugFieldId)
    local rawText = input.getText ~= nil and input:getText() or input.text
    local value = tonumber(rawText)
    if field == nil or value == nil then return end
    if field.min ~= nil then value = math.max(value, field.min) end
    if field.max ~= nil then value = math.min(value, field.max) end
    self.pendingValues[input.adsDebugFieldId] = value
    input:setText(string.format("%.2f", value))
end

function ADS_DebugDialog:update(dt)
    ADS_DebugDialog:superClass().update(self, dt)
    if self.isDialogOpen and self.vehicle ~= nil then
        self:updateReadOnly()
    end
end

return ADS_DebugDialog
