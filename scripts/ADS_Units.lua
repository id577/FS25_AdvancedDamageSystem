-- ==========================================================
--                  LOCAL DISPLAY UNITS
-- ==========================================================
-- Only convert quantities at the UI boundary. Values, slider steps, prices
-- and network payloads always use the original simulation units.
ADS_Units = ADS_Units or {}
local M = ADS_Units
local KM_PER_MILE = 1.609344

function M.getSystem()
    local hud = ADS_Config and ADS_Config.HUD
    return hud and hud.UNIT_SYSTEM or 1
end

function M.isMetric()
    return M.getSystem() == 1
end

-- Only mechanical drums need partial turns. Digital displays and replication
-- still advance at complete tenths in each player's chosen units.
function M.getDistanceTenths(meters, metric, continuous)
    local tenths = meters / (metric and 100 or 100 * KM_PER_MILE)
    return continuous and tenths or math.floor(tenths)
end

local function gallonFactors(liters, ounces)
    return {
        l = 1 / liters, ["l/h"] = 1 / liters, ["l/min"] = 1 / liters,
        ["l/s"] = 1 / liters, ["ha/h"] = 1 / 0.40468564224,
        ["price/l"] = liters, ml = ounces / (1000 * liters),
        ["kg/ha"] = 0.40468564224 / 0.45359237, ["km/kg"] = 0.45359237 / KM_PER_MILE,
        ["l/ha"] = 0.40468564224 / liters, ["km/l"] = liters / KM_PER_MILE, km = 1 / KM_PER_MILE,
        bar = 100000 * 0.0254 ^ 2 / (0.45359237 * 9.80665),
        kg = 1 / 0.45359237, ["kg/h"] = 1 / 0.45359237,
        g = 16 / 453.59237, m = 1 / 0.3048, cm = 1 / 2.54
    }
end

-- The two gallons also contain different numbers of fluid ounces.
local factors = {
    [1] = {["km/l"] = 100, ["km/kg"] = 100},
    [2] = gallonFactors(3.785411784, 128),
    [3] = gallonFactors(4.54609, 160)
}

function M.convert(value, kind)
    return value * (factors[M.getSystem()][kind] or 1)
end

local metricKeys = {
    km = "ads_unit_km",
    ["kg/ha"] = "ads_unit_kg_ha", ["km/kg"] = "ads_unit_km_100kg",
    l = "ads_vs_unit_l", ["l/h"] = "ads_hud_fuel_unit_hour", ["l/min"] = "ads_vs_unit_lpm",
    ["l/ha"] = "ads_hud_fuel_unit_hectare", ["km/l"] = "ads_hud_fuel_unit_km_per_100l",
    bar = "ads_vs_unit_bar", kg = "ads_vs_unit_kg", ["kg/h"] = "ads_unit_kg_hour",
    g = "ads_unit_gram_short", ml = "ads_unit_ml_short", m = "ads_unit_m", cm = "ads_unit_cm"
}
local imperialKeys = {
    km = "ads_unit_mi",
    ["kg/ha"] = "ads_unit_lb_ac", ["km/kg"] = "ads_unit_mi_lb",
    l = "ads_unit_gal", ["l/h"] = "ads_unit_gal_hour", ["l/min"] = "ads_unit_gpm",
    ["l/ha"] = "ads_unit_gal_acre", ["km/l"] = "ads_hud_fuel_unit_mpg",
    bar = "ads_unit_psi", kg = "ads_unit_lb", ["kg/h"] = "ads_unit_lb_hour",
    g = "ads_unit_oz", ml = "ads_unit_fl_oz", m = "ads_unit_ft", cm = "ads_unit_in"
}

function M.label(kind, metricLabel)
    if M.isMetric() then return metricLabel or g_i18n:getText(metricKeys[kind]) end
    return g_i18n:getText(imperialKeys[kind])
end

-- Keep small top-ups and individual grease strokes distinguishable.
function M.number(value, kind, decimals, trimDecimals)
    local n = M.convert(value, kind)
    decimals = decimals or 0
    if not M.isMetric() then
        if kind == "l" or kind == "l/h" or kind == "ml" or kind == "g" then
            decimals = math.max(decimals, math.abs(n) < 10 and 2 or 1)
        elseif kind == "cm" or kind == "l/min" then
            decimals = math.max(decimals, 1)
        end
    end
    local text = string.format("%." .. decimals .. "f", n)
    if decimals == 0 then return text end
    if trimDecimals then text = text:gsub("0+$", ""):gsub("%.$", "") end
    return (text:gsub("%.", g_i18n.decimalSeparator or "."))
end

function M.format(value, kind, metricLabel, decimals, trimDecimals)
    return M.number(value, kind, decimals, trimDecimals) .. " " .. M.label(kind, metricLabel)
end

-- Preserve the native metric rounding and grouping in fields that used I18N:formatVolume.
function M.volume(liters, decimals)
    if M.isMetric() then return g_i18n:formatVolume(liters, decimals) end
    return M.format(liters, "l", nil, decimals)
end
