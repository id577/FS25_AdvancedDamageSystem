-- ==========================================================
--                  PUMP TROLLEY BATTERIES
-- ==========================================================
-- The optional FD-200 and OD-65 packs live in their existing vehicle
-- specializations. Each pump limits its own transfer and debits accepted
-- litres. The cord owns elapsed game time and the generator fuel boundary.
-- Only the server stores physical Ah. Clients receive the usable percentage,
-- charger lamp and restart lock independently of drum or handle updates.
-- A removed kit stays in the same vehicle's save fields, inert on the
-- server until reinstalled. Only the installed pack has a dirty flag.

ADS_PumpBattery = ADS_PumpBattery or {}
local M = ADS_PumpBattery
local DISPENSER = "spec_" .. g_currentModName .. ".adsOilDispenser"
local DRAIN_CART = "spec_" .. g_currentModName .. ".adsOilDrainCart"

local CHARGE_EPSILON = 0.00001

local function trolleySpec(vehicle)
    return vehicle and (vehicle[DRAIN_CART] or vehicle[DISPENSER])
end

function M.getSpec(vehicle)
    local spec = trolleySpec(vehicle)
    if spec and spec.chargeAh ~= nil then return spec end
end

local function config(vehicle)
    local electrical = ADS_Config.ELECTRICAL
    return vehicle[DRAIN_CART] and electrical.DRAIN_CART_BATTERY or electrical.DISPENSER_BATTERY
end

local function batteryWindow(cfg)
    local reserve = cfg.CAPACITY_AH * cfg.RESERVE_SOC
    return reserve, cfg.CAPACITY_AH - reserve
end

function M.limitVolume(spec, cfg, liters, ahPerLiter, pendingSupply)
    local reserve = batteryWindow(cfg)
    -- FD-200 computes volume every frame. Settle the cord early only if
    -- this draw could trip the cutoff. OD-65 already settled its timed step.
    if pendingSupply and spec.chargeAh - liters * ahPerLiter <= reserve + CHARGE_EPSILON then
        ADS_MainsCord.flushCharge(pendingSupply, ADS_RoomProbe and ADS_RoomProbe.gameTimeMs())
    end
    return math.min(liters, math.max(0, spec.chargeAh - reserve) / ahPerLiter), ahPerLiter
end

function M.debit(vehicle, liters, ahPerLiter)
    if ahPerLiter == nil or liters <= 0 then return false end
    local spec = M.getSpec(vehicle)
    M.setChargeAh(vehicle, spec.chargeAh - liters * ahPerLiter)
    return spec.restartBlocked
end

-- ----------------------------------------------------------
--                   INDICATORS AND CHARGER
-- ----------------------------------------------------------

function M.refreshPanel(vehicle)
    local spec = M.getSpec(vehicle)
    if spec == nil then return end
    local panel = spec.batteryPanel
    if panel == nil then return end
    local setShown = ADS_OilBarrels.setDisplayNode
    local required = ADS_MainsCord.isPowerRequired()
    local percent = required and spec.chargePercent or 100
    local cfg = config(vehicle)
    local lit = required and spec.restartBlocked and 1 or percent <= cfg.LOW_PERCENT and 2 or percent <= cfg.MEDIUM_PERCENT and 3 or 4
    for i = 1, 4 do setShown(panel, panel[i], i <= lit) end
    setShown(panel, panel.charging, required and spec.charging)
    setShown(panel, panel.full, percent == 100)
end

-- Only the server keeps exact Ah. A restart can become available without
-- changing the displayed percent, so include the lock in dirty comparisons.
local function updateBatteryState(vehicle, percent, charging, blocked)
    local spec = M.getSpec(vehicle)
    if spec.chargePercent == percent and spec.charging == charging and spec.restartBlocked == blocked then return end
    spec.chargePercent, spec.charging, spec.restartBlocked = percent, charging, blocked
    spec.batteryText = nil
    if vehicle.isServer then vehicle:raiseDirtyFlags(spec.batteryFlag) end
    M.refreshPanel(vehicle)
end

function M.setChargeAh(vehicle, chargeAh, savedBlock)
    local spec = M.getSpec(vehicle)
    if not vehicle.isServer or spec == nil then return end
    local cfg = config(vehicle)
    local reserve, usable = batteryWindow(cfg)
    -- Absorb float32 save rounding at both stops. A corrupt NaN must never
    -- bypass the cutoff or enter the electricity ledger.
    if chargeAh ~= chargeAh or chargeAh < reserve + CHARGE_EPSILON then chargeAh = reserve end
    if chargeAh > cfg.CAPACITY_AH - CHARGE_EPSILON then chargeAh = cfg.CAPACITY_AH end
    if spec.hasChargeSupply and spec.chargeAh == cfg.CAPACITY_AH and chargeAh < spec.chargeAh then
        -- Preserve the previous full-charge cutoff before reopening demand.
        ADS_MainsCord.closeDispenserCharge(vehicle)
    end
    spec.chargeAh = chargeAh
    local available = chargeAh - reserve
    local blocked = savedBlock
    if blocked == nil then blocked = spec.restartBlocked end
    blocked = available <= 0 or (blocked == true and available + CHARGE_EPSILON < usable * cfg.RESTART_PERCENT / 100)
    local fraction = available * 100 / usable
    -- Hysteresis is presentation only. Unplugging shows the real remaining
    -- charge immediately. Charging, billing and pump control always use Ah.
    local powered = spec.hasChargeSupply == true
    local full = chargeAh == cfg.CAPACITY_AH
        or (powered and spec.chargePercent == 100 and fraction >= cfg.FULL_RELEASE_PERCENT)
    local percent = full and 100 or math.min(99, blocked and math.floor(fraction + 0.00001)
        or math.max(1, math.ceil(fraction - 0.00001)))
    updateBatteryState(vehicle, percent, powered and not full, blocked)
end

function M.setChargeSupply(vehicle, powered)
    local spec = M.getSpec(vehicle)
    spec.hasChargeSupply = powered
    M.setChargeAh(vehicle, spec.chargeAh)
end

function M.showInfo(vehicle, box)
    local spec = M.getSpec(vehicle)
    if spec == nil or not spec.presentation or not ADS_MainsCord.isPowerRequired() then return end
    if spec.batteryText == nil then
        local key
        if spec.restartBlocked then
            key = spec.charging and "ads_fdBattery_wait" or "ads_fdBattery_low"
        elseif spec.charging then
            key = "ads_fdBattery_charging"
        end
        spec.batteryText = key and string.format(g_i18n:getText(key), spec.chargePercent) or (spec.chargePercent .. "%")
    end
    box:addLine(g_i18n:getText("ads_fdBattery_label"), spec.batteryText)
end

local function chargerInput(cfg)
    local _, usable = batteryWindow(cfg)
    return usable / cfg.CHARGE_HOURS,
        cfg.VOLTAGE_V / (1000 * cfg.CHARGE_EFFICIENCY)
end

function M.getMainsLoadKW(vehicle, hours, previous, chargeSince, fullAtMs)
    local cfg = config(vehicle)
    local remaining = cfg.CAPACITY_AH - M.getSpec(vehicle).chargeAh
    local current, kwPerAmp = chargerInput(cfg)
    return ADS_MainsCord.getBatteryLoadKW(remaining > 0 and current or 0, kwPerAmp, current,
        remaining, hours, previous, chargeSince, fullAtMs)
end

--- The cord supplies only the powered fraction of a mission-time interval.
function M.rechargeServer(vehicle, hours, startMs, endMs)
    local spec = M.getSpec(vehicle)
    if not vehicle.isServer or not ADS_MainsCord.isPowerRequired() or hours <= 0
        or spec == nil then return end
    local cfg = config(vehicle)
    if spec.chargeAh >= cfg.CAPACITY_AH then return end
    local current, kwPerAmp = chargerInput(cfg)
    local before = spec.chargeAh
    M.setChargeAh(vehicle, before + current * hours)
    local accepted = spec.chargeAh - before
    if startMs and endMs then endMs = math.min(endMs, startMs + accepted / current * 3600000) end
    if ADS_Electricity then ADS_Electricity.addEnergy(vehicle, accepted * kwPerAmp, startMs, endMs) end
    if spec.chargeAh >= cfg.CAPACITY_AH then return endMs end
end

-- ----------------------------------------------------------
--                  VEHICLE LIFECYCLE AND SYNC
-- ----------------------------------------------------------

function M.registerSavegame(key)
    local schema = Vehicle.xmlSchemaSavegame
    schema:register(XMLValueType.FLOAT, key .. "#chargeAh", "Pump battery including reserve (Ah)")
    schema:register(XMLValueType.BOOL, key .. "#restartBlocked", "Waiting for minimum charge after depletion")
end

function M.load(vehicle, spec, prefix)
    spec.batteryFlag = vehicle:getNextDirtyFlag()
    spec.chargeAh, spec.chargePercent, spec.charging, spec.restartBlocked = config(vehicle).CAPACITY_AH, 100, false, false
    if not spec.presentation then return end
    local findChild = ADS_OilBarrels.findChild
    local root = findChild(vehicle.rootNode, prefix)
    local panel = {shown = {}, charging = findChild(root, prefix .. "Charging"), full = findChild(root, prefix .. "Full")}
    for i = 1, 4 do panel[i] = findChild(root, prefix .. "Segment" .. i) end
    spec.batteryPanel = panel
    M.refreshPanel(vehicle)
end

function M.restore(vehicle, xmlFile, key)
    if not vehicle.isServer then return end
    local charge = xmlFile:getValue(key .. "#chargeAh")
    if charge == nil then return end
    local blocked = xmlFile:getValue(key .. "#restartBlocked", false)
    local spec = trolleySpec(vehicle)
    if spec.batteryFlag then
        M.setChargeAh(vehicle, charge, blocked)
    else
        -- Do not populate chargeAh on STANDARD. That field identifies a
        -- live DC supply to the pump, charger and electricity ledger.
        spec.storedBattery = {chargeAh = charge == charge and charge or 0, restartBlocked = blocked}
    end
end

function M.save(vehicle, xmlFile, key)
    local spec = trolleySpec(vehicle)
    local battery = spec.batteryFlag and spec or spec.storedBattery
    if not battery then return end
    if battery.hasChargeSupply then ADS_MainsCord.flushCharge(vehicle) end
    xmlFile:setValue(key .. "#chargeAh", battery.chargeAh)
    xmlFile:setValue(key .. "#restartBlocked", battery.restartBlocked)
end

-- The native design has already increased defaultMass. Vehicle:updateMass
-- skips deltas <= 20 kg. Commit its computed value once, including any
-- restored fluid, without adding the kit again or changing wheel balance.
function M.applyMass(vehicle)
    if not vehicle.isServer or vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG then return end
    local component = vehicle.components[1]
    if component.isDynamic and component.defaultMass ~= component.lastMass then
        vehicle:updateMass()
        if component.mass ~= component.lastMass then
            setMass(component.node, component.mass)
            component.lastMass = component.mass
        end
    end
end

function M.writeStream(stream, spec, dirtyMask)
    if dirtyMask ~= nil and not streamWriteBool(stream, bit32.btest(dirtyMask, spec.batteryFlag)) then return end
    streamWriteUIntN(stream, spec.chargePercent, 7)
    streamWriteBool(stream, spec.charging)
    streamWriteBool(stream, spec.restartBlocked)
end

function M.readStream(stream, vehicle, update)
    if update and not streamReadBool(stream) then return end
    local percent = streamReadUIntN(stream, 7)
    local charging = streamReadBool(stream)
    local blocked = streamReadBool(stream)
    local reserve, usable = batteryWindow(config(vehicle))
    M.getSpec(vehicle).chargeAh = reserve + usable * percent / 100
    updateBatteryState(vehicle, percent, charging, blocked)
end
