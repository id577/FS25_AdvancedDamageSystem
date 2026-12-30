-- Red Diesel rekeys the engine consumer but leaves its tank and usage intact.
local function near(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.000001,
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback
        return math.clamp(value, minimum or -math.huge, maximum or math.huge)
    end,
    getIsElectricVehicle = function() return false end
}
Motorized = {DAMAGED_USAGE_INCREASE = 0.5}
ToolType = {UNDEFINED = 1}
MoneyType = {PURCHASE_FUEL = 1}
FillType = {DIESEL = 1, DEF = 2, METHANE = 3, ELECTRICCHARGE = 4}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_Thermal.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")

local Stats, State, Performance = {}, ADS_VehicleState, ADS_VehiclePerformance
g_farmManager = {
    updateFarmStats = function(_, farmId, key, delta)
        assert(farmId == 1)
        Stats[key] = (Stats[key] or 0) + delta
    end
}
g_currentMission = {
    missionInfo = {fuelUsage = 1, helperBuyFuel = false},
    economyManager = {
        getCostPerLiter = function(_, fillType)
            assert(fillType == FillType.RED_DIESEL or fillType == FillType.DIESEL)
            return fillType == FillType.DIESEL and 2 or 1
        end
    },
    addMoney = function(_, amount, farmId, moneyType)
        assert(farmId == 1 and moneyType == MoneyType.PURCHASE_FUEL)
        Stats.money = (Stats.money or 0) + amount
    end
}

local function vehicle(fuelName)
    local fuel = {fillType = FillType[fuelName], fillUnitIndex = 2, usage = 36 / 3600000,
        permanentConsumption = true, fillLevelToChange = 0}
    local def = {fillType = FillType.DEF, fillUnitIndex = 1, permanentConsumption = true, usage = 0}
    local subject = {
        isServer = true, level = 50,
        spec_motorized = {
            motor = {lastMotorRpm = 2000, minRpm = 800, maxRpm = 2000},
            smoothedLoadPercentage = 1,
            consumers = {def, fuel},
            consumersByFillTypeName = {[fuelName] = fuel, DEF = def},
            consumersByFillType = {[fuel.fillType] = fuel, [FillType.DEF] = def}
        },
        spec_AdvancedDamageSystem = {
            updateVehicleStateTimerOne = 0, updateVehicleStateTimerTwo = 0, updateVehicleStateTimerThree = 0,
            dynamicMotorLoad = 1
        },
        getIsADSExcluded = function() return false end,
        getIsMotorStarted = function() return true end,
        isUnderRoof = function() return false end,
        getOwnerFarmId = function() return 1 end,
        getVehicleDamage = function() return 0 end,
        getIsAIActive = function(self) return self.helper == true end,
        getConsumerFillUnitIndex = function(self, fillType)
            local consumer = self.spec_motorized.consumersByFillType[fillType]
            return consumer and consumer.fillUnitIndex
        end,
        getFillUnitFillLevel = function(self, index) assert(index == 2) return self.level end,
        getFillUnitCapacity = function(_, index) assert(index == 2) return 100 end,
        getFillUnitLastValidFillType = function(_, index) assert(index == 2) return fuel.fillType end,
        addFillUnitFillLevel = function(self, farmId, index, delta, fillType)
            assert(farmId == 1 and index == 2 and fillType == fuel.fillType)
            self.level = self.level + delta
        end
    }
    return subject, fuel
end

local function snapshot(subject)
    local spec = subject.spec_AdvancedDamageSystem
    spec.updateVehicleStateTimerThree = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_THREE
    State.updateVehicleStateSnapshot(subject, 0)
    return spec.fuelState
end

local function updateConsumers(subject, native)
    Performance.updateConsumersOverwrite(subject, native or function() error("ADS fuel effect should handle consumption") end,
        1000, 0)
end

local white = vehicle("DIESEL")
near(State.getFuelLevelRatio(white), 0.5, "standard diesel works without the other mod registered")

FillType.RED_DIESEL = 42
local red, consumer = vehicle("RED_DIESEL")
do
    local subject, engine = vehicle("RED_DIESEL")
    subject.isClient = true
    State.updateFuelReadings(subject, 500)
    assert(subject.spec_AdvancedDamageSystem.fuelReadings.redDiesel)
    engine.fillType = FillType.DIESEL
    State.updateFuelReadings(subject, 500)
    assert(not subject.spec_AdvancedDamageSystem.fuelReadings.redDiesel)
end
assert(ADS_VehicleProfile.getEngineFuelType(red) == "diesel")
near(State.getFuelLevelRatio(red), 0.5, "red diesel uses the engine tank, skipping DEF")
updateConsumers(red, function(self, dt, accInput)
    assert(self == red and dt == 1000 and accInput == 0)
    self.spec_motorized.lastFuelUsage = 18
end)
near(snapshot(red).currentUsageRatio, 0.5, "native usage is normalized against the red consumer")

red.getConsumerFillUnitIndex = nil
red.spec_motorized.consumersByFillTypeName = {}
near(snapshot(red).level, 0.5, "tank resolution can fall back to the consumer list")
near(red.spec_AdvancedDamageSystem.fuelState.currentUsageRatio, 0.5, "usage supports the same consumer list fallback")
red.spec_motorized.consumersByFillTypeName.RED_DIESEL = consumer
ADS_Factors.update(red, 500)
near(ADS_Factors.get(red, "lowFuelStarvation"), 0, "half a tank does not add starvation wear")
red.level = 5
near(snapshot(red).level, 0.05, "simulation sees the actual low fuel level")
ADS_Factors.update(red, 500)
assert(ADS_Factors.get(red, "lowFuelStarvation") > 0, "real low fuel still increases wear")

for _, name in ipairs({"RED_DIESEL", "DIESEL"}) do
    local subject, fuel = vehicle(name)
    -- Supply an already resolved effect and exercise the real overwrite dispatch.
    subject.spec_AdvancedDamageSystem.resolvedEffectCache = {
        FUEL_CONSUMPTION_MODIFIER = {revision = 0, effect = {value = 0.25}}
    }
    Stats = {}
    g_currentMission.missionInfo.helperBuyFuel = false
    subject.helper = true
    fuel.fillLevelToChange = 0.999
    updateConsumers(subject)
    local batch = 0.999 + 45 / 3600
    near(subject.level, 50 - batch, "the tank supplies the helper when fuel purchase is off")
    near(Stats.fuelUsage, batch, "statistics record the total removed from the tank")
    assert(Stats.money == nil, "no charge when the helper uses the tank")
    State.updateFuelConsumption(subject)
    near(subject.spec_AdvancedDamageSystem._fuelUsageRaw, 45, "settling a tank batch does not spike the HUD reading")
    near(snapshot(subject).currentUsageRatio, 1.25, "ADS wear sees the effect-adjusted fuel demand")

    g_currentMission.missionInfo.helperBuyFuel = true
    fuel.fillLevelToChange = 0.999
    local prePurchaseLevel = subject.level
    updateConsumers(subject)
    local price = batch * (name == "DIESEL" and 2 or 1) * 1.5
    near(subject.level, prePurchaseLevel, "purchased fuel leaves the tank level unchanged")
    near(Stats.money, -price, "the helper pays once at the price of the actual fuel type")
    near(Stats.expenses, price, "purchase expense matches the farm charge")
    near(Stats.fuelUsage, 2 * batch, "supplier fuel is counted once")
    near(subject.spec_motorized.lastFuelUsage, 45, "a helper purchase retains the measured fuel demand")
end

assert(FillType.DIESEL == 1 and FillType.RED_DIESEL == 42, "ADS does not change the registered IDs")
print("ADS Red Diesel compatibility tests passed")
