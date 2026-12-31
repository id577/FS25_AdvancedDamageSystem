-- ==========================================================
--                 SIMULTANEOUS FARM GENERATION
-- ==========================================================
-- Server only. Consumers finish their intervals in arbitrary order.
-- Sum their piecewise linear power before dispatching the running units.
-- A generator switch, refill or transfer always settles the old roster first.
-- No stored energy, no export, no fuel charge based on a display sample.

ADS_FarmGeneration = ADS_FarmGeneration or {}
local M = ADS_FarmGeneration
local farms = {}
local HOUR_MS = 3600000
local cfg = ADS_Config.WASTE_OIL_GENERATOR

function M.reset()
    farms = {}
end

function M.active(id)
    return farms[id] ~= nil
end

function M.hasRunning()
    return next(farms) ~= nil
end

function M.removeFarm(id)
    local farm = farms[id]
    if not farm then return end
    for _, unit in ipairs(farm.units) do
        unit.running, unit.outputKW = false, 0
    end
    farms[id] = nil
end

function M.setRunning(id, unit, running, now)
    local farm = farms[id]
    unit.running, unit.outputKW = false, 0
    if farm then
        for i, existing in ipairs(farm.units) do
            if unit == existing then table.remove(farm.units, i) break end
        end
    end
    if running and id and now and unit.liters > 0 then
        if not farm then
            farm = {units = {}, since = now, times = {}, edges = {}}
            farms[id] = farm
        end
        local index = #farm.units + 1
        while index > 1 and farm.units[index - 1].order > unit.order do index = index - 1 end
        table.insert(farm.units, index, unit)
        unit.running = true
    elseif farm and #farm.units == 0 then
        farms[id] = nil
    end
end

function M.rate(kw)
    if kw <= cfg.KNEE_KW then
        return cfg.IDLE_LPH + (cfg.KNEE_LPH - cfg.IDLE_LPH) * kw / cfg.KNEE_KW
    end
    return cfg.KNEE_LPH + (cfg.FULL_LPH - cfg.KNEE_LPH) * (kw - cfg.KNEE_KW) / (cfg.MAX_KW - cfg.KNEE_KW)
end

-- Merge coincident edges. A thousand consumers on the same interval
-- need only two timestamps and one dispatch.
local function edge(farm, at, kw, slope)
    local delta = farm.edges[at]
    if not delta then
        farm.times[#farm.times + 1] = at
        farm.edges[at] = {kw = kw, slope = slope}
    else
        delta.kw, delta.slope = delta.kw + kw, delta.slope + slope
    end
end

function M.record(id, first, last, startKW, endKW)
    local farm = farms[id]
    if not farm or not first or not last or last <= first or first < farm.since then return false end
    local slope = (endKW - startKW) / (last - first)
    edge(farm, first, startKW, slope)
    edge(farm, last, -endKW, -slope)
    return true
end

local function output(kw, index)
    return math.min(cfg.MAX_KW, math.max(0, kw - (index - 1) * cfg.MAX_KW))
end

function M.sample(id, demand)
    local farm = farms[id]
    if not farm then return 0 end
    for i, unit in ipairs(farm.units) do unit.outputKW = output(demand, i) end
    return math.min(demand, #farm.units * cfg.MAX_KW)
end

local function crossing(first, last, threshold, slope, kw)
    local dt = (threshold - kw) / slope
    if dt > 0 and first + dt > first then return math.min(last, first + dt) end
    return last
end

-- Between two kinks in the fuel curve, each motor's rate varies linearly.
-- Solve the integrated rate for the first empty tank, then redistribute.
local function dispatch(id, units, first, last, kw, slope, book)
    while first < last do
        local finish = last
        if slope ~= 0 then
            for i = 1, #units do
                finish = crossing(first, finish, (i - 1) * cfg.MAX_KW + cfg.KNEE_KW, slope, kw)
                finish = crossing(first, finish, i * cfg.MAX_KW, slope, kw)
            end
        end
        local empty
        for i, unit in ipairs(units) do
            local a = M.rate(output(kw, i))
            local b = M.rate(output(kw + (finish - first) * slope, i))
            local hours = (finish - first) / HOUR_MS
            if (a + b) * 0.5 * hours >= unit.liters then
                local root = math.sqrt(math.max(0, a*a + 2 * (b-a) * unit.liters / hours))
                finish = math.min(finish, first + HOUR_MS * 2 * unit.liters / (a + root))
                empty = unit
                if finish == first then break end
            end
        end
        local hours = (finish - first) / HOUR_MS
        local tail = math.max(0, kw + slope * (finish - first))
        local mean = 0.5 * (kw + tail)
        local produced = math.min(mean, #units * cfg.MAX_KW)
        if hours > 0 and mean > 0 then
            book(id, math.max(0, mean - produced) * hours, produced * hours, first, finish)
        end
        for i = #units, 1, -1 do
            local unit = units[i]
            local used = 0.5 * (M.rate(output(kw, i)) + M.rate(output(tail, i))) * hours
            unit.liters = math.max(0, unit.liters - used)
            if unit == empty or unit.liters <= 0 then
                unit.liters, unit.outputKW, unit.running = 0, 0, false
                table.remove(units, i)
            end
        end
        first, kw = finish, tail
    end
end

function M.settle(now, book, boundary, onlyFarm, waiting)
    if not now then return end
    for id, farm in pairs(farms) do
        if (not onlyFarm or id == onlyFarm) and not (waiting and waiting[id]) and now > farm.since then
            local times = farm.times
            table.sort(times)
            local first, kw, slope = farm.since, 0, 0
            for i = 1, #times + 1 do
                local last = times[i] or now
                while first < last do
                    local finish = math.min(last, boundary(first))
                    dispatch(id, farm.units, first, finish, math.max(0, kw), slope, book)
                    kw, first = kw + slope * (finish - first), finish
                end
                local delta = farm.edges[last]
                if delta then
                    kw, slope = kw + delta.kw, slope + delta.slope
                    farm.edges[last], times[i] = nil, nil
                end
            end
            farm.since = now
            if #farm.units == 0 then farms[id] = nil end
        end
    end
end
