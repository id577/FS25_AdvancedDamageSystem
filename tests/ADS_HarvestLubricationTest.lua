-- Separate harvest points use the native work cycle, calendar and grease mixtures.
math.clamp = function(x, lo, hi) return math.max(lo, math.min(hi, x)) end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, lo, hi)
        return math.clamp(tonumber(value) or fallback or 0, lo or -math.huge, hi or math.huge)
    end,
    getVehicleCapability = function(v, key) return v.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] end,
    getIsElectricVehicle = function() return false end
}
WeatherType = {SUN = 1, RAIN = 2, SNOW = 3}
ADS_Main = {currentWeather = WeatherType.SUN}
ADS_VehicleProfile = {getCatalogValue = function(v, key) return v.catalog[key] end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
local C = ADS_Consumables
local D, P, U = unpack(C.HARVEST_LUBRICATION_KEYS)
local function near(a, b)
    assert(math.abs(a - b) < 0.000001, tostring(a) .. " expected " .. tostring(b))
end

local function machine(id, outlet, direct, catalog)
    local spec = {adsVehicleCapabilities = {}, harvestState = {}, adsDirtyFlag_consumables = 2}
    local v = {spec_AdvancedDamageSystem = spec, spec_combine = {fillUnitIndex = 3},
        catalog = catalog or {}, isServer = true, started = true, flags = 0, speed = 0}
    function v:getIsMotorStarted() return self.started end
    function v:getLastSpeed() return self.speed end
    function v:getCombineLoadPercentage() return spec.harvestState.cropLoad end
    function v:raiseDirtyFlags(flag) assert(flag == 2); self.flags = self.flags + 1 end
    function v:getAnimationTime() return self.animation end
    function v:getFillUnitFillLevelPercentage(i) assert(i == 3); return self.fill end
    C.initializeState(v)
    assert(spec.consumables[D] == nil)
    spec.adsVehicleCapabilities.workUnitLubricationEnabled = true
    if id then
        spec.adsVehicleCapabilities.harvestProfile = {id = id, unloading = outlet,
            hasHarvestDrive = true, isDirectDischarge = direct, tipperAnimations = {tip = true}}
    end
    C.finalizeLoadedState(v)
    function v:run(hours, options)
        C.updateWorkUnitLubrication(self, hours / ADS_Config.getConsumablesWearIntervalHours(), options)
    end
    function v:harvest()
        self.speed = 8
        local state = spec.harvestState
        state.isDriveActive, state.isProcessing, state.cropLoad = true, true, 0.8
    end
    return v, spec.consumables, spec.harvestState
end

local ordinary, old = machine()
assert(old[D] == nil and C.isConsumableApplicable(ordinary, "workUnitLubrication"))
local unknown, limited = machine("generic", "none")
assert(limited[D] and not limited[P] and not limited[U])
local _, excluded = machine("grain", "auger", false, {["components.threshingSeparationUnit"] = false})
assert(excluded[D] and not excluded[P] and excluded[U])
local v, c, state = machine("grain", "auger")
assert(not C.isConsumableApplicable(v, "workUnitLubrication"))
assert(c[D].tier == "PREMIUM" and c[P].tier == "PREMIUM" and c[U].tier == "LIZARD")
near(C.getLubricationPointGrams(v, D) + C.getLubricationPointGrams(v, P) + C.getLubricationPointGrams(v, U), 180)
v:run(1)
near(c[D].level, 1)
v:harvest()
v:run(2.7)
near(c[D].level, 0.5)
near(c[P].level, 0.5)
near(c[U].level, 1)
state.isDriveActive, state.isProcessing, state.isUnloading = false, false, true
v.speed = 0
v:run(1.6)
near(c[U].level, 0.5)
near(c[D].level, 0.5)
near(c.workUnitLubrication.level, 1)
state.isUnloading = false
v.spec_pipe = {animation = {name = "pipe"}}
v.animation = 0.75
v:run(0.01)
near(c[U].level, 0.5)
v.animation = 0.25
v:run(0.001)
v:run(1)
near(c[U].level, 0.4995)

local function remaining(id, outlet, direct, wetness, weather, working)
    local harvester, points, activity = machine(id, outlet, direct)
    harvester:harvest()
    activity.isProcessing, activity.groundWetness = working, wetness
    harvester:run(1, {weather = weather})
    return points[D].level, points[P].level, points[U] and points[U].level
end
local dryDrive, dryRotor = remaining("grain", "auger", false, 0, WeatherType.SUN, true)
local wetDrive, wetRotor = remaining("grain", "auger", false, 1, WeatherType.RAIN, true)
near(wetDrive, dryDrive)
assert(wetRotor < dryRotor)
local _, running, blower = remaining("forage", "blower", true, 0, WeatherType.SUN, false)
assert(running < 1 and blower < 1)
local _, dryRoots, hopper = remaining("rootCrop", "conveyor", false, 0, WeatherType.SUN, true)
local _, rainRoots, direct = remaining("rootCrop", "conveyor", true, 1, WeatherType.RAIN, true)
local _, rainOnly = remaining("rootCrop", "conveyor", true, 0, WeatherType.RAIN, true)
assert(rainRoots < dryRoots and direct < 1 and hopper == 1)
near(rainOnly, rainRoots)
local fr, fp = machine("forage", "blower", true)
do
    local function checkIcon(subject, key, name)
        local path = C.getHarvestLubricationIcon(subject, key)
        assert(path == "consumables/" .. name .. "Lubrication.dds", tostring(path))
        local file = assert(io.open("images/icons/service/" .. path, "rb"))
        assert(file:read(4) == "DDS ", path)
        file:close()
    end
    checkIcon(v, D, "harvestDrive")
    checkIcon(v, P, "harvestProcessing")
    checkIcon(v, U, "harvestUnloading")
    checkIcon(fr, P, "forageChoppingUnit")
    checkIcon(fr, U, "forageDischargeUnit")
    local roots = machine("rootCrop", "conveyor")
    checkIcon(roots, P, "rootCropCleaningUnit")
    checkIcon(roots, U, "unloadingConveyor")
    local vegetables = machine("vegetable", "tipper")
    checkIcon(vegetables, P, "vegetableHarvestingUnit")
    checkIcon(vegetables, U, "hopperUnloadingMechanism")
    local picker = machine("cotton", "module")
    checkIcon(picker, P, "cottonPickingUnit")
    checkIcon(picker, U, "cottonModuleHandlingUnit")
    checkIcon(machine("sugarcane", "conveyor"), P, "sugarcaneChoppingUnit")
    checkIcon(machine("vine", "tipper"), P, "vineShakingUnit")
    checkIcon(machine("rice", "auger"), P, "harvestProcessing")
end
assert(C.getLubricationPointsName({U}, fr) == "forageDischargeUnit")
assert(C.getHarvestLubricationIcon(unknown, U) == nil)
fr.spec_pipe = {nodes = {{curRotation = {0, 0, 0}}, {curRotation = {0, 0, 0}}, {curRotation = {0, 0, 0}}}}
fr:run(0.01)
fr.spec_pipe.nodes[2].curRotation[1] = math.rad(35)
fr.spec_pipe.nodes[3].curRotation[2] = math.pi
fr:run(0.01)
fr:run(1)
near(fp[U].level, 1 - 0.0004 * 35 / 180)
local exposed, ep = machine("vegetable", "conveyor", false)
exposed:run(1, {weather = WeatherType.RAIN})
near(ep[D].level, 1)
assert(ep[P].level < 1 and ep[U].level < 1)
local tip, tp = machine("vine", "tipper")
tip.animation, tip.fill = 0.25, 1
tip:run(0.01)
near(tp[U].level, 1)
tip.animation = 0.75
tip:run(0.01)
tip:run(1)
near(tp[U].level, 1 - 0.0085 * 0.5)
tip.animation = 0.25
tip:run(0.1)
near(tp[U].level, 1 - 0.011 * 0.5)
local cotton, cp, cs = machine("cotton", "module")
cotton:harvest()
cs.isModuleFormingActive, cs.isUnloadingActive, cs.isCompacting = true, true, true
cotton:run(1)
near(cp[U].level, 1 - 0.5 / 3.8 * (1 / 0.9))
local parked, pp = machine("rice", "none")
parked.started = false
parked:run(1, {inactive = true, parkedMonths = 1})
assert(pp[D].level < 1 and pp[P].level < 1 and not pp[U])

-- Pre-split save, second save and reload, zero values and a non-default blend.
local xml = {values = {["ads.consumables.workUnitLubrication#level"] = 0}}
function xml:getValue(k, d) if self.values[k] ~= nil then return self.values[k] end return d end
function xml:setValue(k, val) self.values[k] = val end
function xml:hasProperty(k) return self.values[k] ~= nil end
C.loadState(v, xml, "ads")
C.finalizeLoadedState(v)
near(c.workUnitLubrication.level, 0)
near(c[D].level, 1)
near(c[U].level, 1)
assert(c[D].tier == "PREMIUM" and c[U].tier == "LIZARD")
c[D].level, c[P].level, c[U].level = 0.602, 0, 0.35
c[D].greaseShares.PREMIUM, c[D].greaseShares.ORIGINAL = 0.7, 0.3
c[D].lastReplacementOperatingHours = 17.25
C.saveState(v, xml, "ads")
local server, sv = machine("grain", "auger")
C.loadState(server, xml, "ads")
C.finalizeLoadedState(server)
local function verify(points)
    near(points[D].level, 0.602)
    near(points[P].level, 0)
    near(points[U].level, 0.35)
    near(points[D].greaseShares.ORIGINAL, 0.3)
    near(points[D].greaseShares.PREMIUM, 0.7)
    near(points[D].lastReplacementOperatingHours, 17.25)
end
verify(sv)
-- Check symmetric field types and presence tags across consecutive machines.
local stream = {pos = 0}
for _, kind in ipairs({"Bool", "UInt8", "Float32"}) do
    _G["streamWrite" .. kind] = function(s, n)
        assert(n ~= nil)
        s[#s + 1] = {kind, n}
        return n
    end
    _G["streamRead" .. kind] = function(s)
        s.pos = s.pos + 1
        assert(s[s.pos][1] == kind)
        return s[s.pos][2]
    end
end
bitAND = function(mask, flag) return mask == flag and mask or 0 end
local client, cl = machine("grain", "auger")
client.isServer = false
C.writeStream(server, stream)
C.writeStream(unknown, stream)
C.writeStream(ordinary, stream)
C.readStream(client, stream)
verify(cl)
C.readStream(client, stream)
assert(cl[D] and not cl[P] and not cl[U])
C.readStream(client, stream)
assert(not cl[D] and not cl[P] and not cl[U])
assert(stream.pos == #stream)
C.initializeSyncState(server)
local before = server.flags
for i = 1, 100 do C.markDirty(server) end
sv[D].level = 0.601
assert(not C.markDirty(server) and server.flags == before)
sv[D].level = 0.596
assert(C.markDirty(server) and server.flags == before + 1)
sv[D].level = 0.501
assert(C.markDirty(server))
sv[D].level = 0.499
assert(C.markDirty(server))
assert(not C.markDirty(server))
C.writeUpdateStream(server, stream, 2)
C.readUpdateStream(client, stream)
near(cl[D].level, 0.499)
near(cl[D].greaseShares.ORIGINAL, 0.3)
assert(stream.pos == #stream)

-- A live model edit changes the optional stream tail. Keep the empty
-- processor and its history, including when a client joins after the edit.
sv[P].lastReplacementOperatingHours = 12.5
server.catalog["components.harvestDrive"] = false
server.catalog["components.unloadingAuger"] = false
assert(C.reconcileHarvestLubrication(server) and C.markDirty(server))
assert(not C.reconcileHarvestLubrication(server) and not C.markDirty(server))
C.writeUpdateStream(server, stream, 2)
C.readUpdateStream(client, stream)
assert(not cl[D] and not cl[U] and cl[P].level == 0)
server.catalog = {}
-- During a profile/state mismatch, other installed mechanisms still run.
server:harvest()
sv[P].level = 0.5
server:run(0.27)
near(sv[P].level, 0.45)
assert(not sv[D] and not sv[U])
assert(C.reconcileHarvestLubrication(server) and C.markDirty(server))
C.writeUpdateStream(server, stream, 2)
C.readUpdateStream(client, stream)
local joined, initial = machine("grain", "auger")
joined.isServer = false
C.writeStream(server, stream)
C.readStream(joined, stream)
for _, points in ipairs({sv, cl, initial}) do
    assert(points[D].level == 1 and points[D].greaseShares.PREMIUM == 1)
    assert(points[U].level == 1 and points[U].greaseShares.LIZARD == 1)
    near(points[P].level, 0.45)
    near(points[P].lastReplacementOperatingHours, 12.5)
end
assert(stream.pos == #stream)

assert(C.lubricatePoint(server, "workUnitLubrication", "ORIGINAL"))
for _, key in ipairs(C.HARVEST_LUBRICATION_KEYS) do
    near(sv[key].level, 1)
    assert(sv[key].tier == "ORIGINAL")
end

-- A pickup's native cutter load stays constant on both windrows. Only
-- confirmed input litres should distinguish the two grease budgets.
dofile("scripts/core/ADS_Headers.lua")
ADS_VehiclePerformance = {resolveEffect = function() end}
ADS_ImplementState = {isTractorFrontLoader = function() return false end}
g_currentMission = {time = 0}
local H = ADS_Headers
local function pickupRun(rate, step, unloading, pause, kind)
    local host, points, harvest = machine("forage", "blower", true)
    host:harvest()
    harvest.cropLoad, harvest.isUnloading = 0.85, unloading
    host.spec_AdvancedDamageSystem.dynamicMotorLoad = 1
    host.getFillUnitFillLevelPercentage = function() error("tank balance is not crop input") end
    local params = {combineVehicle = host}
    local data = {implementCapabilities = {header = {kind = kind or "pickup", hasChains = true, gearOilLiters = 3}},
        operatingState = {isMoving = true, headerDriveActive = true}, adsDirtyFlag_consumables = 1}
    local head = {spec_cutter = {workAreaParameters = params}, isServer = true,
        spec_AdvancedDamageSystemImplement = data, getAttacherVehicle = function() return host end,
        getCutterLoad = function() return 0.85 end, raiseDirtyFlags = function() end}
    host.spec_combine.attachedCutters, host.spec_combine.numAttachedCutters = {[head] = true}, 1
    C.initializeImplementState(head)
    C.initializeImplementSyncState(head)
    local function collect(_, area, dt)
        if area == 0 then return 0, 0 end
        params.lastLiters = params.lastLiters + area * dt / 1000
        return 1, 1
    end
    local function tick(lps, dt, sameTick)
        if not sameTick then
            g_currentMission.time = g_currentMission.time + dt
            params.lastLiters = 0
        end
        local before = params.lastLiters
        local a, b = H.processArea(head, collect, lps, dt)
        near(a, lps > 0 and 1 or 0)
        near(b, a)
        near(params.lastLiters, before + lps * dt / 1000)
    end
    for i = 1, 8000 / step do tick(rate, step) end
    if pause then tick(0, pause) end
    data.operatingState.headerHarvestLoad = data.headerLastHarvestLoad or 0
    local load = H.getPickupGreaseLoad(head)
    host:run(0.5)
    C.updateImplementLubricationPoints(head, 1800000, {})
    C.updateHeaderFluids(head, 1800000, {})
    local supplies = data.consumables
    return {load = load, drive = points[D].level, processor = points[P].level, blower = points[U].level,
        bearing = supplies.implementBearingLubrication.level, chain = supplies.implementChainLubrication.level,
        oil = supplies.gearOil.quality, data = data, head = head, tick = tick}
end
local light, heavy = pickupRun(45, 16, true), pickupRun(135, 16, true)
near(light.load, 0.25)
near(heavy.load, 0.75)
near(heavy.data.headerLastHarvestLoad, 0.85)
near(light.oil, heavy.oil)
local coarse, empty = pickupRun(135, 250, false), pickupRun(0, 50, true)
local gap = pickupRun(135, 50, true, ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS + 1)
near(gap.load, 0)
assert(empty.data.headerLastHarvestTime == nil)
for _, point in ipairs({"drive", "processor", "blower", "bearing", "chain"}) do
    assert(heavy[point] < light[point] and light[point] < empty[point], point)
    near(heavy[point], coarse[point])
    near(gap[point], empty[point])
end
near(pickupRun(360, 100, true).load, 1)
local normal = pickupRun(45, 50, false, nil, "auger")
assert(normal.load == nil and normal.data.headerPickupFlow == nil)
near(normal.processor, pickupRun(135, 50, false, nil, "auger").processor)
gap.tick(45, 50)
empty.tick(45, 50)
near(gap.data.headerPickupFlow, empty.data.headerPickupFlow)
local before = empty.data.headerPickupFlow
empty.head.isServer = false
empty.tick(135, 50)
near(empty.data.headerPickupFlow, before)

-- One native tick may contain several areas. Count the positive difference
-- once per area and decay the previous flow only once for the whole tick.
local split = pickupRun(90, 50, true)
split.tick(30, 50)
split.tick(60, 50, true)
near(H.getPickupGreaseLoad(split.head), 0.5)
split.tick(0, 100)
local tail = H.getPickupGreaseLoad(split.head)
assert(tail > 0 and tail < 0.5)
split.data.headerLastHarvestTime = nil
near(H.getPickupGreaseLoad(split.head), 0)
split.tick(45, 50)
near(split.data.headerPickupFlow, before)
local function areaOnly(head)
    head.spec_cutter.workAreaParameters.lastArea = 5
    return 5, 5
end
H.processArea(split.head, areaOnly, {}, 50)
assert(H.getPickupGreaseLoad(split.head) == nil, "area-only pickup retains native load")
