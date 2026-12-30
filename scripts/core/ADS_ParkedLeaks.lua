-- ==========================================================
--                       PARKED LEAKS
-- ==========================================================
-- Active external failures can seep while a machine stands with its engine
-- off. The server uses the game clock, debits the affected fluid and adds it
-- to the stain on the ground. Parking time, pending drops and the residual
-- oil from pressure-fed parts live with the vehicle. Only fluid levels and
-- the resulting stains need to be sent to clients. Header gearboxes and
-- self-contained hydraulic branches debit their own reservoirs.

ADS_ParkedLeaks = ADS_ParkedLeaks or {}
local M = ADS_ParkedLeaks
local SAVE_NODE = ".parkedLeaks"

local function getConfig()
    return ADS_Config.SERVICE_POINTS.PARKED_LEAKS
end

local function getSpec(vehicle)
    if vehicle == nil then
        return nil, false
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.spec_AdvancedDamageSystem, false
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return vehicle.spec_AdvancedDamageSystemImplement, true
    end
    return nil, false
end

local function isPressurizedByEngine(vehicle, spec, isImplement)
    if not isImplement then
        return vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()
    end
    local root
    if ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
        root = ADS_Headers.getCombine(vehicle)
    else
        root = (spec.hitchContext ~= nil and spec.hitchContext.rootVehicle)
            or (vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle())
    end
    return root ~= nil and root ~= vehicle
        and root.getIsMotorStarted ~= nil and root:getIsMotorStarted()
end

local function getPlacement(vehicle, definition, fluid, isImplement)
    local offset = (fluid == "gearOil" and definition.componentId == "mowerDrive"
            and ADS_ServicePoints.getDrainOutletOffset ~= nil and ADS_ServicePoints.getDrainOutletOffset(vehicle, fluid))
        or (definition.point ~= nil and ADS_ServicePoints.getPointOffset ~= nil
            and ADS_ServicePoints.getPointOffset(vehicle, definition.point))
        or (definition.componentId ~= nil and ADS_ServicePoints.getFindingOffset ~= nil
            and ADS_ServicePoints.getFindingOffset(vehicle, definition.componentId))
        or (not isImplement and ADS_ServicePoints.getDrainOutletOffset ~= nil
            and ADS_ServicePoints.getDrainOutletOffset(vehicle, fluid))
    local x, y, z
    if offset then x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, offset) end
    if x == nil then
        x, y, z = getWorldTranslation(vehicle.rootNode)
        y = y + getConfig().FALLBACK_HEIGHT_METERS
    end
    local stainX, floorY, stainZ, nx, ny, nz, object = ADS_FieldDrain.getStainPlacement(x, y, z)
    if stainX == nil then return nil end
    return {x = stainX, y = floorY, z = stainZ, nx = nx, ny = ny, nz = nz, object = object}
end

local function updateLeak(vehicle, leak, definition, progress, hours, config, isImplement)
    leak.parkedHours = leak.parkedHours + hours
    local fluid = definition.fluid or (not isImplement and ADS_Consumables.getHydraulicOilKey(vehicle)) or "hydraulicOil"
    local hasOwnSupply = not isImplement or fluid == "gearOil"
        or ADS_Consumables.headerUsesOwnHydraulicCircuit ~= nil
            and ADS_Consumables.headerUsesOwnHydraulicCircuit(vehicle, definition.componentId)
    local residual
    if not hasOwnSupply or not isImplement then residual = definition.residualLiters end
    local available, capacity, level
    if hasOwnSupply then
        local _
        _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, fluid)
        available = capacity * level
        if residual ~= nil then
            available = math.min(available, residual - leak.releasedLiters)
        end
    else
        available = math.max((residual or 0) - leak.releasedLiters, 0)
    end
    if available <= 0 then
        leak.pendingLiters = 0
        return
    end

    local severity = (progress - definition.startProgress) / (1 - definition.startProgress)
    local rate = definition.minRate + (definition.maxRate - definition.minRate) * severity
    leak.pendingLiters = math.min(available, leak.pendingLiters + hours * rate * math.max(config.RATE_MULTIPLIER, 0))
    if leak.parkedHours < config.DELAY_MINUTES / 60 or leak.pendingLiters <= 0
        or leak.pendingLiters < math.min(config.MIN_GROWTH_LITERS, available) then return end

    local placement = leak.placement or getPlacement(vehicle, definition, fluid, isImplement)
    if placement == nil then return end
    leak.placement = placement
    if leak.pendingLiters < ADS_Config.SERVICE_POINTS.FIELD_DRAIN.PUDDLE_MIN_LITERS
        and ADS_Puddles.findServerStain(fluid, placement.x, placement.y, placement.z) == nil then return end

    -- Passive loss leaves the fluid's quality, service history and manual
    -- drain state alone. A capped source retains its used volume if towed.
    local liters = leak.pendingLiters
    if not hasOwnSupply then
        ADS_Puddles.addLeakServer(fluid, placement, liters)
        leak.pendingLiters = 0
        leak.releasedLiters = leak.releasedLiters + liters
    elseif ADS_Consumables.setFluidLevel(vehicle, fluid, math.max(level - liters / capacity, 0)) then
        ADS_Puddles.addLeakServer(fluid, placement, liters)
        leak.pendingLiters = 0
        if residual ~= nil then leak.releasedLiters = leak.releasedLiters + liters end
        if isImplement then ADS_Consumables.markImplementDirty(vehicle) end
    end
end

local function resetParking(state, x, y, z, now)
    state.x, state.y, state.z, state.lastHours = x, y, z, now
    for _, leak in pairs(state.sources) do
        leak.parkedHours, leak.pendingLiters, leak.placement = 0, 0, nil
    end
end

function M.updateServer(vehicle)
    local spec, isImplement = getSpec(vehicle)
    if spec == nil or not vehicle.isServer or vehicle.rootNode == nil or vehicle.rootNode == 0 then return end
    if isImplement and ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil
        and not ADS_ImplementState.isSupportedImplement(vehicle) then
        spec.parkedLeaks = nil
        return
    end
    -- Most of the fleet has no faults: skip it before the sale lookup.
    local failures = ADS_VehiclePerformance.getActiveBreakdowns(vehicle)
    if next(failures) == nil
        or isPressurizedByEngine(vehicle, spec, isImplement)
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)) then
        spec.parkedLeaks = nil
        return
    end

    local state = spec.parkedLeaks
    local config = getConfig()
    local now = ADS_Workshop.getAbsoluteHours()
    local moving = vehicle.getLastSpeed ~= nil and math.abs(vehicle:getLastSpeed()) > ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD
    if moving or (vehicle.isUnderService ~= nil and vehicle:isUnderService()) then
        if state ~= nil and state.x ~= nil then resetParking(state) end
        return
    end

    local x, y, z = getWorldTranslation(vehicle.rootNode)
    if state == nil then
        state = {x = x, y = y, z = z, sources = {}}
    elseif state.x == nil or (x - state.x) ^ 2 + (y - state.y) ^ 2 + (z - state.z) ^ 2 > config.MAX_MOVEMENT_METERS ^ 2 then
        resetParking(state, x, y, z, now)
    end
    local hours = math.max(now - (state.lastHours or now), 0)
    state.lastHours = now

    for _, definition in ipairs(config.SOURCES) do
        local failure = failures[definition.failure]
        local progress = failure ~= nil and (tonumber(failure.breakdownProgress) or 0) or -1
        local leak = state.sources[definition.failure]
        local hasReservoir = failure == nil or definition.fluid ~= "gearOil"
            or ADS_Consumables.isConsumableApplicable(vehicle, "gearOil")
        if not hasReservoir or progress < definition.startProgress then
            state.sources[definition.failure] = nil
        elseif leak == nil then
            -- A new fault starts at discovery, including when added to an already parked machine.
            state.sources[definition.failure] = {parkedHours = 0, pendingLiters = 0, releasedLiters = 0}
        elseif hours > 0 then
            updateLeak(vehicle, leak, definition, math.min(progress, 1), hours, config, isImplement)
        end
    end
    spec.parkedLeaks = next(state.sources) ~= nil and state or nil
end

-- ----------------------------------------------------------
--                          SAVEGAME
-- ----------------------------------------------------------

function M.registerSavegameSchema(schema, baseKey)
    local key = baseKey .. SAVE_NODE
    schema:register(XMLValueType.VECTOR_3, key .. "#position", "Position where the vehicle started parking")
    schema:register(XMLValueType.STRING, key .. ".leak(?)#failure", "External leak failure ID")
    schema:register(XMLValueType.FLOAT, key .. ".leak(?)#parkedHours", "Game hours parked with this failure", 0)
    schema:register(XMLValueType.FLOAT, key .. ".leak(?)#pendingLiters", "Leak volume waiting to reach the ground", 0)
    schema:register(XMLValueType.FLOAT, key .. ".leak(?)#releasedLiters", "Residual oil lost since last pressurization", 0)
end

function M.saveState(vehicle, xmlFile, baseKey)
    local spec = getSpec(vehicle)
    local state = spec ~= nil and spec.parkedLeaks or nil
    if state == nil then return end
    local key = baseKey .. SAVE_NODE
    if state.x ~= nil then xmlFile:setValue(key .. "#position", state.x, state.y, state.z) end
    local index = 0
    for _, definition in ipairs(getConfig().SOURCES) do
        local leak = state.sources[definition.failure]
        if leak ~= nil then
            local path = string.format("%s.leak(%d)", key, index)
            xmlFile:setValue(path .. "#failure", definition.failure)
            xmlFile:setValue(path .. "#parkedHours", leak.parkedHours)
            xmlFile:setValue(path .. "#pendingLiters", leak.pendingLiters)
            xmlFile:setValue(path .. "#releasedLiters", leak.releasedLiters)
            index = index + 1
        end
    end
end

function M.loadState(vehicle, xmlFile, baseKey)
    local spec = getSpec(vehicle)
    if spec == nil then return end
    local key = baseKey .. SAVE_NODE
    local x, y, z = xmlFile:getValue(key .. "#position")
    local sources = {}
    for index = 0, #getConfig().SOURCES - 1 do
        local path = string.format("%s.leak(%d)", key, index)
        local failure = xmlFile:getValue(path .. "#failure")
        if failure == nil then break end
        sources[failure] = {
            parkedHours = math.max(xmlFile:getValue(path .. "#parkedHours", 0), 0),
            pendingLiters = math.max(xmlFile:getValue(path .. "#pendingLiters", 0), 0),
            releasedLiters = math.max(xmlFile:getValue(path .. "#releasedLiters", 0), 0)
        }
    end
    if next(sources) ~= nil then
        spec.parkedLeaks = {x = x, y = y, z = z, sources = sources}
    end
end
