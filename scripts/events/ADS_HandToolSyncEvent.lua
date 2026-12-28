ADS_HandToolSyncEvent = {}
local ADS_HandToolSyncEvent_mt = Class(ADS_HandToolSyncEvent, Event)

InitEventClass(ADS_HandToolSyncEvent, "ADS_HandToolSyncEvent")


local function getHandToolSpec(tool)
    if tool == nil then
        return nil
    end

    if g_currentModName ~= nil then
        local spec = tool["spec_" .. g_currentModName .. ".adsHandTools"]
        if spec ~= nil then
            return spec
        end
    end

    for key, value in pairs(tool) do
        if type(key) == "string"
            and string.sub(key, 1, 5) == "spec_"
            and string.sub(key, -13) == ".adsHandTools" then
            return value
        end
    end

    return nil
end


function ADS_HandToolSyncEvent.emptyNew()
    return Event.new(ADS_HandToolSyncEvent_mt)
end


function ADS_HandToolSyncEvent.new(tool, state, targetVehicle)
    local self = ADS_HandToolSyncEvent.emptyNew()
    self.tool = tool
    self.state = state or ""
    self.targetVehicle = targetVehicle
    return self
end


function ADS_HandToolSyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.tool)
    streamWriteString(streamId, self.state)
    NetworkUtil.writeNodeObject(streamId, self.targetVehicle)
end


function ADS_HandToolSyncEvent:readStream(streamId, connection)
    self.tool = NetworkUtil.readNodeObject(streamId)
    self.state = streamReadString(streamId)
    self.targetVehicle = NetworkUtil.readNodeObject(streamId)
    self:run(connection)
end


function ADS_HandToolSyncEvent:run(connection)
    local tool = self.tool
    if tool == nil or not tool:getIsSynchronized() then
        return
    end

    local spec = getHandToolSpec(tool)
    if spec == nil then
        return
    end

    if connection ~= nil and not connection:getIsServer() then
        local player = g_currentMission ~= nil and g_currentMission.connectionsToPlayer ~= nil and g_currentMission.connectionsToPlayer[connection] or nil
        if player == nil or tool.getCarryingPlayer == nil or tool:getCarryingPlayer() ~= player then
            return
        end

        if spec.toolKind == "airBlower" then
            if self.state == "start" then
                tool:setAirBlowerActiveServer(true, connection)
            elseif self.state == "stop" then
                tool:setAirBlowerActiveServer(false, connection)
            elseif self.state == "use" then
                tool:setAirBlowerTargetServer(self.targetVehicle, connection)
            elseif self.state == "airConnect" or self.state == "airDisconnect"
                or self.state == "airDisconnectStore" then
                -- Vehicle air gun: the server checks access, reach and the machine's air.
                tool:handleAirSupplyRequestServer(self.state, self.targetVehicle, connection)
            end
        elseif (spec.toolKind == "greaseGun" or spec.toolKind == "chainOilBottle") and self.state == "reload" then
            local accepted, reason = tool:reloadGreaseServer(self.targetVehicle, connection)
            -- No source reference: a successful reload can delete it.
            local result = accepted and "reloadAccepted" or "reloadRejected"
            if not accepted and reason ~= nil then result = result .. ":" .. reason end
            connection:sendEvent(ADS_HandToolSyncEvent.new(tool, result))
        elseif spec.toolKind == "greaseGun" then
            -- The server owns connection delay and dose timing; clients
            -- request only start/stop, never individual unpaced strokes.
            -- A start names one lubrication point; the server checks its reach.
            local pointKey = string.match(self.state, "^greaseStart:(%a+)$")
            if pointKey ~= nil then
                tool:setGreaseGunActiveServer(true, self.targetVehicle, pointKey, connection)
            elseif self.state == "greaseStop" then
                tool:setGreaseGunActiveServer(false, nil, nil, connection)
            end
        end

        return
    end
    if spec.toolKind == "airBlower" and (self.state == "airMotorStart" or self.state == "airMotorStop") then
        spec.airMotorRemoteActive = self.state == "airMotorStart"
        tool:raiseActive()
    elseif spec.toolKind == "airBlower" and (self.state == "airSupplyConnected"
        or self.state == "airSupplyDisconnected" or self.state == "airSupplyLost") then
        tool:applyAirSupplyState(self.state, self.targetVehicle)
    elseif spec.toolKind == "airBlower" and string.sub(self.state, 1, 17) == "airSupplyRefused:" then
        tool:showAirSupplyRefusal(string.sub(self.state, 18))
    elseif spec.toolKind == "greaseGun" and (self.state == "greaseAttach" or self.state == "greaseDetach"
        or self.state == "oilerDriveActive") then
        tool:applyGreaseUseState(self.state == "greaseAttach", self.targetVehicle)
        -- Meter activity is sampled on the server. Only the operator needs the reason.
        if self.state == "oilerDriveActive" and tool.isClient and not ADS_Utils.isHeadlessServer()
            and g_localPlayer ~= nil and tool:getCarryingPlayer() == g_localPlayer then
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_oiler_stop_drive"), 2200)
        end
    elseif spec.toolKind == "greaseGun" or spec.toolKind == "chainOilBottle" then
        local reason = string.match(self.state, "^reloadRejected:(ads_oiler_[%a_]+)$")
        if self.state == "reloadAccepted" or self.state == "reloadRejected" or reason ~= nil then
            tool:applyGreaseReloadResult(self.state == "reloadAccepted", reason)
        end
    end
end


function ADS_HandToolSyncEvent.send(tool, state, targetVehicle)
    if g_client ~= nil then
        g_client:getServerConnection():sendEvent(ADS_HandToolSyncEvent.new(tool, state, targetVehicle))
    end
end
