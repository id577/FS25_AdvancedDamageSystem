-- Adjustable workshop costs, instant dependent upgrades and settings round trips.
local assertions = 0
local function equal(actual, expected)
    assertions = assertions + 1
    assert(actual == expected, tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
dofile("scripts/ADS_Config.lua")
local config = ADS_Config.MAINTENANCE.OWN_WORKSHOP
local record = {staff = {}, equipment = {}, plan = {}, bays = {}, nextPlanId = 1}
local actions = {}
local balance = 0
ADS_WorkshopState = {
    SCOPES = {FARM = "farm"},
    registerModule = function() end,
    registerAction = function(id, action) actions[id] = action end,
    get = function() return record end,
    update = function(_, _, mutate) mutate(record); return true end
}
local function ignore() end
ADS_Workshop = {
    TRADES = {}, EVENTS = {}, BADGE_TONES = {},
    registerModifierProvider = ignore, registerRule = ignore,
    addListener = ignore, registerProgressRule = ignore,
    registerStartDelay = ignore, registerBadge = ignore,
    registerTypeLocationCheck = ignore,
    getAbsoluteHours = function() return 100 end,
    changeFarmBalance = function(_, amount) balance = balance + amount end
}
AdvancedDamageSystem = {WORKSHOP = {OWN = "own"}}
addModEventListener = ignore
g_currentMission = {environment = {currentMonotonicDay = 4, dayTime = 4 * 3600000}}
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
local own = ADS_OwnWorkshop
config.STAFF.mechanic.SALARY[1] = 1234
config.EQUIPMENT.lift.PRICE = 12345
config.STAFF.mechanic.TRAINING_COST = {1234, 2345}
config.SALARY_MULTIPLIER = 0.1
config.EQUIPMENT_PRICE_MULTIPLIER = 0.1
equal(own.getSalary("mechanic", 1), 120)
equal(own.getTrainingCost("mechanic", 2), 120)
equal(own.getTrainingCost("mechanic", 3), 230)
equal(own.getSalary("mechanic", 0), 0)
equal(own.getEquipmentPrice("lift"), 1200)
config.SALARY_MULTIPLIER = 3
config.EQUIPMENT_PRICE_MULTIPLIER = 3
equal(own.getSalary("mechanic", 1), 3700)
equal(own.getTrainingCost("mechanic", 2), 3700)
equal(own.getTrainingCost("mechanic", 3), 7040)
equal(own.getEquipmentPrice("lift"), 37000)
config.SALARY_MULTIPLIER = 0
config.EQUIPMENT_PRICE_MULTIPLIER = 0
config.UPGRADE_TIME_MULTIPLIER = 0
equal(own.getSalary("mechanic", 1), 0)
equal(own.getTrainingCost("mechanic", 2), 0)
equal(own.getTrainingCost("mechanic", 3), 0)
equal(own.getEquipmentPrice("lift"), 0)
local start = actions[own.ACTION_START_PLAN]
local payload = {items = {
    {kind = "hire", target = "mechanic"},
    {kind = "train", target = "mechanic"},
    {kind = "train", target = "mechanic"},
    {kind = "buy", target = "lift"}
}}
equal(start.validate({farmId = 1}, payload), true)
equal(start.apply({farmId = 1}, payload), true)
equal(record.staff.mechanic, 3)
equal(record.equipment.lift, true)
equal(#record.plan, 0)
equal(balance, 0)
config.UPGRADE_TIME_MULTIPLIER = 3
equal(own.getItemHours({kind = "hire"}), config.HIRE_HOURS * 3)
equal(own.getItemHours({kind = "train"}), config.TRAINING_HOURS * 3)
equal(own.getItemHours({kind = "buy"}), config.INSTALL_HOURS * 3)
record.staff = {}
equal(start.apply({farmId = 1}, {items = {{kind = "hire", target = "mechanic"}}}), true)
equal(record.staff.mechanic, nil)
equal(record.plan[1].untilHours, 100 + config.HIRE_HOURS * 3)
g_currentMission = {getIsServer = function() return true end,
    environment = {currentYear = 1, currentPeriod = 1,
        currentMonotonicDay = 4, dayTime = 4 * 3600000},
    missionInfo = {savegameDirectory = "test-savegame"}}
g_farmManager = {getFarms = function() return {{farmId = 1}} end}
own.processServer()
equal(record.staff.mechanic, nil)
local finishHours = record.plan[1].untilHours
g_currentMission.environment.currentMonotonicDay = math.floor(finishHours / 24)
g_currentMission.environment.dayTime = (finishHours % 24) * 3600000
own.processServer()
equal(record.staff.mechanic, 1)
equal(#record.plan, 0)
config.SALARY_MULTIPLIER = 0.1
local previousBalance = balance
g_currentMission.environment.currentPeriod = 2
own.processServer()
equal(balance, previousBalance - 120)
config.SALARY_MULTIPLIER = 0

Class = function(object) return {__index = object} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = ignore
local stream, cursor = {}, 0
streamWriteBool = function(_, value) stream[#stream + 1] = {"bool", value} end
streamWriteFloat32 = function(_, value) stream[#stream + 1] = {"float", value} end
local function read(kind)
    cursor = cursor + 1
    equal(stream[cursor][1], kind)
    return stream[cursor][2]
end
streamReadBool = function() return read("bool") end
streamReadFloat32 = function() return read("float") end
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
local defaults = ADS_SettingsSyncEvent.captureDefaultConfig()
equal(defaults.fieldInspectionDuration, 1000)
equal(defaults.ownWorkshopManagement, true)
equal(defaults.ownWorkshopContractorStaff, true)
equal(defaults.ownWorkshopSalary, 1)
equal(defaults.ownWorkshopEquipmentPrice, 1)
equal(defaults.ownWorkshopUpgradeDuration, 1)
config.MANAGEMENT_ENABLED = false
config.CONTRACTOR_STAFF_ENABLED = false
equal(ADS_Config.getDefaultSettingValue("MAINTENANCE.EVACUATION.INSTANT"), false)
ADS_Config.MAINTENANCE.EVACUATION.INSTANT = true
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS = 1500
local event = ADS_SettingsSyncEvent.new()
event:writeStream(1)
local received = ADS_SettingsSyncEvent.emptyNew()
received:readStream(1, nil)
equal(cursor, #stream)
equal(received.fieldInspectionDuration, 1500)
equal(received.instantEvacuation, true)
equal(received.ownWorkshopManagement, false)
equal(received.ownWorkshopContractorStaff, false)
equal(received.ownWorkshopSalary, 0)
equal(received.ownWorkshopEquipmentPrice, 0)
equal(received.ownWorkshopUpgradeDuration, 3)
local values = ADS_SettingsSyncEvent.captureConfig()
values.ownWorkshopSalary = -10
values.ownWorkshopEquipmentPrice = 10
values.ownWorkshopUpgradeDuration = 0 / 0
ADS_SettingsSyncEvent.applyConfigValues(values)
equal(config.SALARY_MULTIPLIER, 0)
equal(config.EQUIPMENT_PRICE_MULTIPLIER, 3)
equal(config.UPGRADE_TIME_MULTIPLIER, 1)
equal(config.MANAGEMENT_ENABLED, false)

local xmlValues = {}
getUserProfileAppPath = function() return "test-profile/" end
createFolder = ignore
createXMLFile = function() return 1 end
loadXMLFile = function() return 1 end
fileExists = function() return true end
saveXMLFile = ignore
delete = ignore
setXMLFloat = function(_, key, value) xmlValues[key] = value end
setXMLBool = setXMLFloat
getXMLFloat = function(_, key) return xmlValues[key] end
getXMLBool = getXMLFloat
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
equal(ADS_Config.saveToXMLFile(), true)
equal(xmlValues["advancedDamageSystem.MANUAL_DRAIN_ENABLED"], false)
equal(xmlValues["advancedDamageSystem.INSTANT_EVACUATION"], true)
equal(xmlValues["advancedDamageSystem.PRESHIFT_INSPECTION_POINT_MS"], 1500)
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS = 1000
ADS_Config.MAINTENANCE.EVACUATION.INSTANT = false
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
config.MANAGEMENT_ENABLED = true
config.SALARY_MULTIPLIER = 1
config.CONTRACTOR_STAFF_ENABLED = true
config.EQUIPMENT_PRICE_MULTIPLIER = 1
config.UPGRADE_TIME_MULTIPLIER = 3
ADS_Config.loadFromXMLFile()
equal(ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED, false)
equal(ADS_Config.MAINTENANCE.EVACUATION.INSTANT, true)
equal(ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS, 1500)
equal(config.MANAGEMENT_ENABLED, false)
equal(config.CONTRACTOR_STAFF_ENABLED, false)
equal(config.SALARY_MULTIPLIER, 0)
equal(config.EQUIPMENT_PRICE_MULTIPLIER, 3)
equal(config.UPGRADE_TIME_MULTIPLIER, 1)
-- Older savegames omit the new fields and retain the standard defaults.
for _, key in ipairs({"MANAGEMENT_ENABLED", "CONTRACTOR_STAFF_ENABLED", "SALARY_MULTIPLIER", "EQUIPMENT_PRICE_MULTIPLIER", "UPGRADE_TIME_MULTIPLIER"}) do
    xmlValues["advancedDamageSystem.OWN_WORKSHOP_" .. key] = nil
    config[key] = ADS_Config.getDefaultSettingValue("MAINTENANCE.OWN_WORKSHOP." .. key)
end
ADS_Config._loaded = false
xmlValues["advancedDamageSystem.MANUAL_DRAIN_ENABLED"] = nil
ADS_Config.MAINTENANCE.EVACUATION.INSTANT = ADS_Config.getDefaultSettingValue("MAINTENANCE.EVACUATION.INSTANT")
xmlValues["advancedDamageSystem.INSTANT_EVACUATION"] = nil
xmlValues["advancedDamageSystem.PRESHIFT_INSPECTION_POINT_MS"] = nil
xmlValues["advancedDamageSystem.VISUAL_INSPECTION_DURATION"] = 3000
ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS =
    ADS_Config.getDefaultSettingValue("CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS")
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = ADS_Config.getDefaultSettingValue("USED_FLUIDS.MANUAL_DRAIN_ENABLED")
ADS_Config.loadFromXMLFile()
equal(ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED, true)
equal(ADS_Config.MAINTENANCE.EVACUATION.INSTANT, false)
equal(ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS, 1000)
equal(config.MANAGEMENT_ENABLED, true)
equal(config.CONTRACTOR_STAFF_ENABLED, true)
equal(config.SALARY_MULTIPLIER, 1)
equal(config.EQUIPMENT_PRICE_MULTIPLIER, 1)
equal(config.UPGRADE_TIME_MULTIPLIER, 1)

g_i18n = {
    getText = function(_, key) return key end,
    formatNumber = function(_, value, decimals) return string.format("%." .. decimals .. "f", value) end
}
dofile("gui/pages/ADS_SettingsPage.lua")
ADS_SettingsPage.steps = {}
ADS_SettingsPage:generateAllSteps()
local pointSteps = ADS_SettingsPage.steps.fieldInspectionDuration
equal(table.concat(pointSteps.values, ","), "100,500,1000,1500,2000,3000,4000,5000")
equal(pointSteps.texts[1], "ads_fieldInspectionDuration_instant")
equal(pointSteps.texts[2], "0.5 s")
equal(pointSteps.texts[4], "1.5 s")
for _, name in ipairs({"ownWorkshopSalary", "ownWorkshopEquipmentPrice", "ownWorkshopUpgradeDuration"}) do
    local steps = ADS_SettingsPage.steps[name]
    equal(#steps.values, 31)
    equal(steps.values[1], 0)
    equal(steps.values[11], 100)
    equal(steps.values[31], 300)
    equal(steps.texts[1], "ads_" .. name .. "_zero")
end
-- Farm preference and authoritative validation require a hired storekeeper.
config.MANAGEMENT_ENABLED = true
record.settings = nil
record.staff.storekeeper = nil
local setting = actions[own.ACTION_SET_SETTING]
local context = {farmId = 1}
local sell = {key = own.SETTINGS.REMOVED_PARTS, value = own.REMOVED_PARTS.SELL}
equal(own.getRemovedPartsMode(record), own.REMOVED_PARTS.KEEP)
equal(setting.permission, "farmManager")
equal(setting.validate(context, sell), false)
record.staff.storekeeper = 1
equal(setting.validate(context, sell), true)
equal(setting.apply(context, sell), true)
equal(own.getRemovedPartsMode(record), own.REMOVED_PARTS.SELL)
equal(setting.validate(context, {key = sell.key, value = "destroy"}), false)
record.staff.storekeeper = nil
equal(own.getRemovedPartsMode(record), own.REMOVED_PARTS.KEEP)
record.staff.storekeeper = 1
equal(own.getRemovedPartsMode(record), own.REMOVED_PARTS.SELL)

-- Use the actual catalog and residual curve; transient stress/charge do not
-- change the selling price, and no failed payment can consume the old part.
dofile("scripts/ADS_Utils.lua")
ADS_Components = {getConfiguredVehiclePrice = function() return 100000 end}
ADS_VehicleProfile = {getBrandReliability = function() return 1, 1 end}
ADS_Maintenance = {getPartPrice = function(_, _, tier) return tier == "premium" and 1600 or 1000 end,
    getFilterPrice = function() return 100 end}
ADS_Canisters = {getGradedPartPrice = function() return 100 end}
AdvancedDamageSystem.PART_TYPES = {OEM = "oem", USED = "used", PREMIUM = "premium", AFTERMARKET = "aftermarket"}
g_storeManager = {getItemByXMLFilename = function(_, name)
    if name == "tractor.xml" then return {xmlFilename = name} end
end}
dofile("scripts/core/ADS_PartsShop.lua")
ADS_Workshop.hasFeature = function(ctx) return ctx.type == "own" end
ADS_WorkshopState.getForContext = function() return record end
local paid, paymentAllowed = {}, true
ADS_Workshop.changeFarmBalance = function(farmId, amount)
    if not paymentAllowed then return false end
    paid[#paid + 1] = {farmId = farmId, amount = amount}
    return true
end
g_server = {}
local vehicle = {isServer = true, configFileName = "tractor.xml", getOwnerFarmId = function() return 1 end}
local ctx, procedure = {type = "own"}, {targetId = "radiator"}
local removed = {boxed = true, tier = "OEM", state = {resource = 0.5, stress = 0.9}}
for level, expected in ipairs({100, 105, 110}) do
    record.staff.storekeeper = level
    equal(own.getPartsSaleBonus(record), (level - 1) * 0.05)
    equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), true)
    equal(paid[#paid].amount, expected)
    equal(paid[#paid].farmId, 1)
end
removed.state.resource = 1
for level, expected in ipairs({800, 840, 880}) do
    record.staff.storekeeper = level
    equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), true)
    equal(paid[#paid].amount, expected)
end
removed.state.resource, removed.tier = 0.5, "PREMIUM"
equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), true)
equal(paid[#paid].amount, 176)
procedure.targetId = "battery"
removed = {state = {quality = "PREMIUM", grade = "M", health = 0.5, soc = 0}}
equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), true)
equal(paid[#paid].amount, 11)
local previous = #paid
paymentAllowed = false
equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), false)
equal(#paid, previous)
paymentAllowed = true
for _, workshopType in ipairs({"dealer", "mobile", "player"}) do
    equal(own.sellRemovedPartServer({type = workshopType}, vehicle, procedure, removed), false)
end
record.staff.storekeeper = nil
equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), false)
record.staff.storekeeper = 3
record.settings[sell.key] = own.REMOVED_PARTS.KEEP
equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), false)
record.settings[sell.key] = own.REMOVED_PARTS.SELL
vehicle.isServer = false
equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), false)
vehicle.isServer = true
removed.state.health = 0
equal(own.sellRemovedPartServer(ctx, vehicle, procedure, removed), true)
equal(#paid, previous)

-- The actual management page exposes, locks and sends the new setting.
ADS_WorkshopDialog = {helpers = {getLocalizedText = function(_, fallback) return fallback end}}
dofile("gui/dialogs/workshop/ADS_WorkshopManagePage.lua")
local page = ADS_WorkshopDialog
page.managementFarmId = 1
local function row() return page:buildSettingsSection(record).rows[2] end
local data = row()
equal(#data.settings, 4)
equal(data.settings[3].key, own.SETTINGS.USED_PARTS)
equal(data.settings[4].key, own.SETTINGS.REMOVED_PARTS)
equal(data.settings[4].state, 2)
equal(data.settings[4].disabled, false)
equal(data.settings[4].texts[2], "Sell immediately (+10%)")
local previousSignature = data.amount
record.staff.storekeeper = 2
equal(row().settings[4].texts[2], "Sell immediately (+5%)")
equal(row().amount == previousSignature, false)
record.staff.storekeeper = nil
equal(row().settings[4].disabled, true)
equal(row().settings[4].state, 1)
record.staff.storekeeper = 1
local requested
own.requestSetting = function(_, key, value, _, farmId) requested = {key, value, farmId} end
page:onClickManageSetting(1, {adsSettingKey = own.SETTINGS.REMOVED_PARTS})
equal(requested[1], own.SETTINGS.REMOVED_PARTS)
equal(requested[2], own.REMOVED_PARTS.KEEP)
equal(requested[3], 1)
config.MANAGEMENT_ENABLED = false
equal(#row().settings, 3)
equal(row().settings[3].key, own.SETTINGS.REMOVED_PARTS)
equal(row().settings[3].disabled, false)
config.MANAGEMENT_ENABLED = true

-- Storage-first parts source and used-parts installation policy.
local setSetting = actions[own.ACTION_SET_SETTING]
record.staff = {storekeeper = 1}
equal(own.getPartsSource(record, 1), own.PARTS_SOURCES.STORAGE)
equal(own.getUsedPartsMode(record, 1), own.USED_PARTS.ANY)
equal(setSetting.validate({farmId = 1}, {key = own.SETTINGS.PARTS_SOURCE, value = own.PARTS_SOURCES.STORAGE_FIRST}), true)
equal(setSetting.apply({farmId = 1}, {key = own.SETTINGS.PARTS_SOURCE, value = own.PARTS_SOURCES.STORAGE_FIRST}), true)
equal(own.getPartsSource(record, 1), own.PARTS_SOURCES.STORAGE_FIRST)
record.staff = {}
equal(own.getPartsSource(record, 1), own.PARTS_SOURCES.STORAGE)
equal(setSetting.validate({farmId = 1}, {key = own.SETTINGS.USED_PARTS, value = own.USED_PARTS.ABOVE_80}), false)
equal(row().settings[3].disabled, true)
record.staff = {storekeeper = 1}
equal(row().settings[3].disabled, false)
equal(setSetting.validate({farmId = 1}, {key = own.SETTINGS.USED_PARTS, value = own.USED_PARTS.ABOVE_80}), true)
equal(setSetting.apply({farmId = 1}, {key = own.SETTINGS.USED_PARTS, value = own.USED_PARTS.ABOVE_80}), true)
equal(own.getUsedPartsMode(record, 1), own.USED_PARTS.ABOVE_80)
record.staff = {}
equal(own.getUsedPartsMode(record, 1), own.USED_PARTS.ANY)
record.staff = {storekeeper = 1}
equal(own.getUsedPartsMode(record, 1), own.USED_PARTS.ABOVE_80)
equal(setSetting.validate({farmId = 1}, {key = own.SETTINGS.USED_PARTS, value = "invalid"}), false)
-- Tolerance >= 99% for clean parts under NONE; strict checks for >50% / >80%.
equal(own.isUsedPartAllowed(own.USED_PARTS.NONE, false, 1.0, 0, false, ""), true)
equal(own.isUsedPartAllowed(own.USED_PARTS.NONE, true, 0.992, 0, false, ""), true)
equal(own.isUsedPartAllowed(own.USED_PARTS.NONE, true, 0.995, 0, true, ""), false)
equal(own.isUsedPartAllowed(own.USED_PARTS.NONE, true, 0.95, 0, false, ""), false)
equal(own.isUsedPartAllowed(own.USED_PARTS.ABOVE_50, true, 0.49, 0, false, ""), false)
equal(own.isUsedPartAllowed(own.USED_PARTS.ABOVE_50, true, 0.55, 0, false, ""), true)
equal(own.isUsedPartAllowed(own.USED_PARTS.ABOVE_80, true, 0.79, 0, false, ""), false)
equal(own.isUsedPartAllowed(own.USED_PARTS.ABOVE_80, true, 0.85, 0, false, ""), true)
equal(own.isUsedPartAllowed(own.USED_PARTS.ANY, true, 0.10, 0.9, true, "x"), true)

-- Optional settings use the same existing codec for saving and network
-- synchronization. Older records safely default to keeping removed parts.
ADS_WorkshopState = nil
ADS_Workshop.SITE_TYPE_MODULE = "siteType"
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
local encoded = ADS_WorkshopState.serializeData(record)
local decoded = ADS_WorkshopState.deserializeData(encoded)
equal(decoded.settings[sell.key], own.REMOVED_PARTS.SELL)
equal(decoded.settings[own.SETTINGS.PARTS_SOURCE], own.PARTS_SOURCES.STORAGE_FIRST)
equal(decoded.settings[own.SETTINGS.USED_PARTS], own.USED_PARTS.ABOVE_80)
equal(ADS_WorkshopState.serializeData(decoded), encoded)
equal(own.getRemovedPartsMode(decoded), own.REMOVED_PARTS.SELL)
equal(own.getPartsSource(decoded, 1), own.PARTS_SOURCES.STORAGE_FIRST)
equal(own.getUsedPartsMode(decoded, 1), own.USED_PARTS.ABOVE_80)
decoded.settings = nil
equal(own.getRemovedPartsMode(decoded), own.REMOVED_PARTS.KEEP)

-- The real settings page conditionally creates the toggle, edits pending
-- values and enforces management dependencies and multiplayer permissions.
local settingsPage = ADS_SettingsPage
local function control(_, _, callback)
    return {callback = callback,
        setDisabled = function(self, value) self.disabled = value end,
        setIsChecked = function(self, value) self.checked = value end,
        setState = function(self, value) self.state = value end}
end
settingsPage.addBinaryOption = control
settingsPage.addMultiTextOption = control
settingsPage.addButtonOption = control
settingsPage.addSectionHeader = ignore
local function newSettingsPage()
    local result = {settingsLayout = {getDescendantById = function() end, invalidateLayout = ignore}}
    settingsPage:initializeSettingsPageControls(result)
    return result
end
g_currentMission.getIsClient = function() return true end
g_modIsLoaded = nil
local absent = newSettingsPage()
equal(absent.ads_ownWorkshopContractorStaff, nil)
g_modIsLoaded = {FS25_TheContractor = true}
local installed = newSettingsPage()
equal(installed.ads_ownWorkshopContractorStaff.callback, "onOwnWorkshopContractorStaffChanged")
config.CONTRACTOR_STAFF_ENABLED = true
settingsPage.beginSettingsSession()
settingsPage:updateADSSettings(installed)
equal(installed.ads_ownWorkshopContractorStaff.checked, true)
equal(installed.ads_ownWorkshopContractorStaff.disabled, false)
equal(installed.ads_ownWorkshopSalary.disabled, true)
equal(installed.ads_ownWorkshopEquipmentPrice.disabled, false)
equal(installed.ads_ownWorkshopUpgradeDuration.disabled, false)
BinaryOptionElement = {STATE_RIGHT = 2}
settingsPage:onOwnWorkshopContractorStaffChanged(1)
settingsPage:updateADSSettings(installed)
equal(settingsPage.pendingConfig.ownWorkshopContractorStaff, false)
equal(config.CONTRACTOR_STAFF_ENABLED, true)
equal(installed.ads_ownWorkshopSalary.disabled, false)
settingsPage:onOwnWorkshopManagementChanged(1)
settingsPage:updateADSSettings(installed)
equal(installed.ads_ownWorkshopContractorStaff.disabled, true)
equal(installed.ads_ownWorkshopEquipmentPrice.disabled, true)
settingsPage:onOwnWorkshopManagementChanged(2)
g_currentMission.missionDynamicInfo = {isMultiplayer = true}
g_currentMission.getIsServer = function() return false end
g_currentMission.isMasterUser = false
settingsPage:updateADSSettings(installed)
equal(installed.ads_ownWorkshopContractorStaff.disabled, true)
g_currentMission.isMasterUser = true
settingsPage:updateADSSettings(installed)
equal(installed.ads_ownWorkshopContractorStaff.disabled, false)
print("Own workshop settings: " .. assertions .. " assertions passed")
