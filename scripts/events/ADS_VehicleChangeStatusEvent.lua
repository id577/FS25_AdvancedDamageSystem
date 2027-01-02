-- ADS_VehicleChangeStatusEvent
-- Announces ADS state transitions and refreshes client presentation state.

ADS_VehicleChangeStatusEvent = {}
local ADS_VehicleChangeStatusEvent_mt = Class(ADS_VehicleChangeStatusEvent, Event)
MessageType.ADS_VEHICLE_CHANGE_STATUS = nextMessageTypeId()

local LOCALIZED_NOTIFICATION_PREFIX = "ADS_L10N_V1:"

InitEventClass(ADS_VehicleChangeStatusEvent, "ADS_VehicleChangeStatusEvent")


local function isValidVehicle(vehicle)
    return vehicle ~= nil
        and vehicle:getIsSynchronized()
        and (vehicle.spec_AdvancedDamageSystem ~= nil
            or (ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(vehicle) ~= nil))
end


local function canRelay(connection, vehicle)
    if connection == nil or connection:getIsServer() or not isValidVehicle(vehicle) then
        return false
    end

    return ADS_Utils.connectionOwnsVehicle(connection, vehicle)
end


local function broadcastStatus(event, excludedConnection)
    if g_server ~= nil then
        g_server:broadcastEvent(event, nil, excludedConnection, event.vehicle)
    end
end


local function encodeSegment(value)
    value = tostring(value or "")
    return tostring(string.len(value)) .. ":" .. value
end


local function encodeLocalizedNotification(textKey, arguments)
    local payload = LOCALIZED_NOTIFICATION_PREFIX .. encodeSegment(textKey)
    for _, argument in ipairs(arguments or {}) do
        payload = payload .. encodeSegment(argument)
    end
    return payload
end


local function isLocalizedNotification(payload)
    return type(payload) == "string"
        and string.sub(payload, 1, string.len(LOCALIZED_NOTIFICATION_PREFIX))
            == LOCALIZED_NOTIFICATION_PREFIX
end


local function decodeLocalizedNotification(payload)
    if not isLocalizedNotification(payload) then
        return nil
    end

    local values = {}
    local position = string.len(LOCALIZED_NOTIFICATION_PREFIX) + 1
    while position <= string.len(payload) do
        local separator = string.find(payload, ":", position, true)
        if separator == nil then
            return nil
        end
        local lengthText = string.sub(payload, position, separator - 1)
        if string.match(lengthText, "^%d+$") == nil then
            return nil
        end
        local length = tonumber(lengthText)
        if length == nil or length < 0 or length ~= math.floor(length) then
            return nil
        end
        local first = separator + 1
        local last = first + length - 1
        if last > string.len(payload) then
            return nil
        end
        values[#values + 1] = string.sub(payload, first, last)
        position = last + 1
    end
    if #values == 0 then
        return nil
    end
    return values
end


local function localizeNotification(payload)
    local values = decodeLocalizedNotification(payload)
    local isLocalizedPayload = isLocalizedNotification(payload)
    if values == nil then
        return isLocalizedPayload and "" or payload
    elseif g_i18n == nil then
        return isLocalizedPayload and "" or payload
    end

    local text = g_i18n:getText(values[1])
    local arguments = {}
    for index = 2, #values do
        arguments[#arguments + 1] = string.gsub(
            values[index],
            "%$l10n_([%w_]+)",
            function(textKey)
                return g_i18n:getText(textKey)
            end
        )
    end
    if #arguments == 0 then
        return text, values[1]
    end
    local success, formatted = pcall(string.format, text, unpack(arguments))
    local subject = success and text:match("^%%s%s*:") ~= nil and arguments[1] or nil
    return success and formatted or text, values[1], subject
end


local function showStatusNotice(vehicle, text, key, subject)
    if ADS_Hud == nil or ADS_Hud.showSideNotice == nil then
        return false
    end
    local title = subject or (vehicle.getFullName ~= nil and vehicle:getFullName() or nil)
    local body = text
    if title ~= nil and title ~= "" and text:sub(1, #title) == title then
        local remainder = text:sub(#title + 1):match("^%s*:%s*(.+)$")
        if remainder ~= nil then
            body = remainder
        end
    end
    if title == nil or title == "" then
        title = g_i18n ~= nil and g_i18n:getText("ads_ws_header_title") or nil
    end

    local kind, icon = "info", "info"
    if key == "ads_ws_notification_work_completed" then
        kind, icon = "success", "done"
    elseif key == "ads_evacuation_complete" then
        kind, icon = "success", "transport"
    elseif key == "ads_aiWorker_oil_pressure_stop_notification" then
        kind, icon = "warning", "engine"
    elseif key == "ads_aiWorker_no_money_notification" then
        kind, icon = "warning", "warning"
    elseif key ~= nil and key:match("^ads_ws_notification_inspection_critical") then
        kind, icon = "critical", "repair"
    elseif key ~= nil and key:match("^ads_ws_notification_inspection_recommended") then
        kind, icon = "warning", "repair"
    elseif key ~= nil and key:match("^ads_ws_notification_inspection_all_good") then
        kind, icon = "success", "done"
    end
    return ADS_Hud.showSideNotice(title, body, kind, icon)
end


-- The farm the work served gets the notice: the owner, or the customer of an
-- inspection of a listed UEY vehicle (stored in its work order).
local function notifyOwner(vehicle, text)
    if ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
        or (ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(vehicle) or nil)
    if text == nil or text == "" or g_currentMission == nil
        or g_currentMission:getFarmId() ~= ADS_Workshop.getServiceFarmId(
            vehicle, spec ~= nil and spec.workOrder or nil) then
        return
    end

    local localizedText, key, subject = localizeNotification(text)
    if localizedText == "" then
        return
    end
    if g_currentMission.hud ~= nil
        and not showStatusNotice(vehicle, localizedText, key, subject)
        and g_currentMission.hud.addSideNotification ~= nil then
        g_currentMission.hud:addSideNotification(
            { 1, 1, 1, 1 },
            localizedText
        )
    end
    if ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.maintenance.completed")
    end
end


function ADS_VehicleChangeStatusEvent.emptyNew()
    return Event.new(ADS_VehicleChangeStatusEvent_mt)
end


function ADS_VehicleChangeStatusEvent.new(vehicle, notificationText)
    local self = ADS_VehicleChangeStatusEvent.emptyNew()
    self.vehicle = vehicle
    self.notificationText = notificationText or ""
    return self
end


function ADS_VehicleChangeStatusEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId, self.notificationText or "")
end


function ADS_VehicleChangeStatusEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    self.notificationText = streamReadString(streamId)
    self:run(connection)
end


function ADS_VehicleChangeStatusEvent:run(connection)
    if connection == nil then
        return
    end

    if connection:getIsServer() then
        if not isValidVehicle(self.vehicle) then
            return
        end
        if self.vehicle.reconcileEffectLifecycle ~= nil then
            self.vehicle:reconcileEffectLifecycle()
        elseif ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
            ADS_VehiclePerformance.invalidateResolvedEffects(self.vehicle)
        end
        notifyOwner(self.vehicle, self.notificationText)
        g_messageCenter:publish(MessageType.ADS_VEHICLE_CHANGE_STATUS, self.vehicle)
        return
    end

    -- Structured workshop completion notifications are created by the
    -- authoritative server only. Legacy plain status messages retain their
    -- existing owner relay path.
    if not isLocalizedNotification(self.notificationText)
        and canRelay(connection, self.vehicle) then
        broadcastStatus(ADS_VehicleChangeStatusEvent.new(self.vehicle, self.notificationText), connection)
    end
end


function ADS_VehicleChangeStatusEvent.send(vehicle, notificationText)
    broadcastStatus(ADS_VehicleChangeStatusEvent.new(vehicle, notificationText))
end


function ADS_VehicleChangeStatusEvent.sendLocalized(vehicle, textKey, arguments)
    if vehicle == nil or vehicle.isServer ~= true or g_server == nil then
        return
    end

    local payload = encodeLocalizedNotification(textKey, arguments)
    broadcastStatus(ADS_VehicleChangeStatusEvent.new(vehicle, payload))
    notifyOwner(vehicle, payload)
end
