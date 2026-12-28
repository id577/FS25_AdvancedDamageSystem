-- Dedicated first-run setup is offered to one authenticated connection.
-- The server owns the original settings and eligible vehicles. Only the
-- dialog choices cross back, never tutorial preferences or a fleet list.
ADS_InitialSetupEvent = ADS_InitialSetupEvent or {}
local M = ADS_InitialSetupEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_InitialSetupEvent")

local OFFER, REVOKE, CONFIRM = 1, 2, 3

function M.emptyNew()
    return Event.new(eventMt)
end

local function newEvent(action, id, values)
    local event = M.emptyNew()
    event.action, event.id, event.values = action, id, values
    return event
end

function M:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.action, 2)
    streamWriteInt32(streamId, self.id)
    if self.action == OFFER then
        streamWriteBool(streamId, self.values.offerManualStart)
        streamWriteFloat32(streamId, self.values.systemStressGlobalMultiplier)
    elseif self.action == CONFIRM then
        -- The smallest selectable wear rate is 0.005. Fixed point also
        -- preserves the exact 0.1 stress preset across float32 boundaries.
        local values = self.values
        streamWriteInt32(streamId, values.vehicleLifespan)
        streamWriteInt32(streamId, math.floor(values.consumablesWearMultiplier * 1000 + 0.5))
        streamWriteInt32(streamId, values.systemStressGlobalMultiplier ~= nil
            and math.floor(values.systemStressGlobalMultiplier * 1000 + 0.5) or 0)
        streamWriteBool(streamId, values.disableAutostart == true)
    end
end

function M:readStream(streamId, connection)
    self.action = streamReadUIntN(streamId, 2)
    self.id = streamReadInt32(streamId)
    if self.action == OFFER then
        self.values = {offerManualStart = streamReadBool(streamId)}
        self.values.systemStressGlobalMultiplier = streamReadFloat32(streamId)
    elseif self.action == CONFIRM then
        local values = {}
        values.vehicleLifespan = streamReadInt32(streamId)
        values.consumablesWearMultiplier = streamReadInt32(streamId) / 1000
        local stress = streamReadInt32(streamId)
        if stress ~= 0 then values.systemStressGlobalMultiplier = stress / 1000 end
        values.disableAutostart = streamReadBool(streamId)
        self.values = values
    end
    self:run(connection)
end

-- ==========================================================
--                      SERVER AUTHORIZATION
-- ==========================================================

local function isAdmin(connection)
    local user = ADS_Utils.getConnectionUser(connection)
    return user ~= nil and user:getIsMasterUser(), user
end

local function offer(setup, connection)
    setup.owner = connection
    setup.id = (setup.id or 0) + 1
    setup.initial = {
        vehicleLifespan = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN,
        consumablesWearMultiplier = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER,
        systemStressGlobalMultiplier = ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER,
        offerManualStart = ADS_UsedVehicles.canOfferManualStart()
    }
    connection:sendEvent(newEvent(OFFER, setup.id, setup.initial))
end

-- Authentication can happen long after the client joined. Remember the
-- login order even if two users become admins between successive checks.
function M:onMasterUserAdded(user)
    local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
    if setup == nil or setup.clients == nil or user == nil then return end
    for _, entry in ipairs(setup.clients) do
        if ADS_Utils.getConnectionUser(entry.connection) == user then
            setup.order = setup.order + 1
            entry.order = setup.order
            setup.elapsed = ADS_Config.WELCOME.ADMIN_CHECK_INTERVAL
            return
        end
    end
end

function M.onClientReady(connection)
    local setup = g_currentMission.adsInitialSetup
    if setup == nil or not setup.dedicated or connection == nil then return end
    if setup.clients == nil then
        setup.clients, setup.order = {}, 0
        if MessageType ~= nil and MessageType.MASTERUSER_ADDED ~= nil and g_messageCenter ~= nil then
            g_messageCenter:subscribe(MessageType.MASTERUSER_ADDED, M.onMasterUserAdded, M)
            M.subscribed = true
        end
    end
    for _, entry in ipairs(setup.clients) do
        if entry.connection == connection then return end
    end
    local entry = {connection = connection}
    table.insert(setup.clients, entry)
    if isAdmin(connection) then
        setup.order = setup.order + 1
        entry.order = setup.order
    end
    setup.elapsed = ADS_Config.WELCOME.ADMIN_CHECK_INTERVAL
end

function M.detach()
    if M.subscribed and g_messageCenter ~= nil then
        g_messageCenter:unsubscribe(MessageType.MASTERUSER_ADDED, M)
    end
    M.subscribed = nil
end

function M.updateServer(setup, dt)
    if setup.clients == nil then return end
    local interval = ADS_Config.WELCOME.ADMIN_CHECK_INTERVAL
    setup.elapsed = setup.elapsed + dt
    if setup.elapsed < interval then return end
    setup.elapsed = setup.elapsed % interval

    -- Also covers an already-authorized join and builds without a login
    -- notification. No client input or polling traffic is needed.
    local candidate
    local i = 1
    while i <= #setup.clients do
        local entry = setup.clients[i]
        local authorized, user = isAdmin(entry.connection)
        if not authorized then
            if setup.owner == entry.connection then
                if user ~= nil then setup.owner:sendEvent(newEvent(REVOKE, setup.id)) end
                setup.owner, setup.initial = nil, nil
            end
            entry.order = nil
        else
            if entry.order == nil then
                setup.order = setup.order + 1
                entry.order = setup.order
            end
            if candidate == nil or entry.order < candidate.order then candidate = entry end
        end
        if user == nil then table.remove(setup.clients, i) else i = i + 1 end
    end
    if setup.owner == nil and candidate ~= nil then offer(setup, candidate.connection) end
end

-- ==========================================================
--                     DIALOG AND CONFIRMATION
-- ==========================================================

function M.confirm(offerData, selection)
    if g_currentMission.adsWelcomeOffer ~= offerData or selection == nil or g_client == nil then return end
    g_currentMission.adsWelcomeOffer = nil
    -- An untouched custom multiplier need not match a named preset.
    if selection.systemStressGlobalMultiplier == offerData.systemStressGlobalMultiplier then
        selection.systemStressGlobalMultiplier = nil
    end
    g_client:getServerConnection():sendEvent(newEvent(CONFIRM, offerData.id, selection))
end

function M:run(connection)
    local mission = g_currentMission
    if mission == nil or connection == nil then return end
    if connection:getIsServer() then
        if mission:getIsServer() or ADS_Utils.isHeadlessServer() then return end
        if self.action == OFFER then
            self.values.id = self.id
            mission.adsWelcomeOffer = self.values
        elseif self.action == REVOKE and mission.adsWelcomeOffer ~= nil and mission.adsWelcomeOffer.id == self.id then
            mission.adsWelcomeOffer = nil
            local dialog = ADS_WelcomeDialog ~= nil and rawget(ADS_WelcomeDialog, "INSTANCE") or nil
            if dialog ~= nil and dialog.isOpen and dialog.adminOfferId == self.id then dialog:close() end
        end
        return
    end
    local setup = mission.adsInitialSetup
    if self.action ~= CONFIRM or not mission:getIsServer() or setup == nil or not setup.dedicated
            or setup.owner ~= connection or setup.id ~= self.id or not isAdmin(connection) then return end
    ADS_UsedVehicles.finishInitialSetup(setup, self.values, setup.initial)
    if mission.adsInitialSetup == nil then
        M.detach()
    else
        -- A malformed submission must not consume or lock the setup.
        setup.owner, setup.initial = nil, nil
    end
end
