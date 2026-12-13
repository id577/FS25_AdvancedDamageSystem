ADS_Tyres = ADS_Tyres or {}

local M = ADS_Tyres

-- Resolve fitted tractor tyres once after Wheels:onLoad. A physical wheel can
-- carry multiple tyres. Its XML mount identifies the position, the resolved
-- tyre file identifies the specification. Neither wheel weights nor the shop
-- configuration index identify rubber. ADS_Components owns the actual state.

-- ==========================================================
--                       WHEEL IDENTITY
-- ==========================================================

-- Wheel:finalize discards wheel.xmlObject. The original XML index survives
-- even when inactive wheels have been omitted from the runtime array.
function M.getMount(vehicle, wheel)
    local spec = vehicle.spec_wheels
    local index = spec.wheelConfigurationId
    local slot = wheel.wheelIndex
    local xml = vehicle.xmlFile
    if xml == nil or xml.getString == nil or slot == nil then return nil end
    local visited = {}
    while index ~= nil and not visited[index] do
        visited[index] = true
        local key = string.format("vehicle.wheels.wheelConfigurations.wheelConfiguration(%d).wheels.wheel(%d)",
            index - 1, slot - 1)
        local mount = xml:getString(key .. ".physics#repr")
        if mount ~= nil then
            if mount == "" or mount == "-" then return nil end
            return mount
        end
        index = (spec.configurationIndexToParentConfigIndex or {})[index]
    end
    return nil
end

function M.isTyrePart(part)
    return part.name == "tire" or (WheelVisualPartTire ~= nil and part.isa ~= nil
        and part:isa(WheelVisualPartTire))
end

local function getSpecification(vehicle, visual)
    local filename = visual.externalXMLFilename
    if filename == nil or filename == "" then return nil end
    for _, part in ipairs(visual.visualParts or {}) do
        if M.isTyrePart(part) then
            -- Reuse ADS path handling so no local installation path enters a save.
            local isData = filename:match("^%$?data/") ~= nil
            return ADS_VehicleProfile.getCatalogKey({
                configFileName = filename,
                customEnvironment = not isData and vehicle.customEnvironment or nil,
                baseDirectory = vehicle.baseDirectory
            })
        end
    end
    return nil
end

-- ==========================================================
--                      FITTED COMPONENTS
-- ==========================================================

function M.discover(vehicle)
    local wheels = vehicle.spec_wheels
    local family = ADS_VehicleProfile.getFluidCapacityFamily(vehicle)
    if (family ~= "tractor" and family ~= "heavyTractor")
        or AdvancedDamageSystem.getVehicleCapability(vehicle, "hasCrawlerTracks")
        or wheels == nil or wheels.wheels == nil
        or (VehiclePropertyState ~= nil and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG)
        or vehicle.propertyState == "SHOP_CONFIG" then
        return nil
    end

    local mounts = {}
    for _, wheel in ipairs(wheels.wheels) do
        local mount = M.getMount(vehicle, wheel)
        if mount ~= nil then
            -- Reject both candidates for a duplicate mount, regardless of iteration order.
            if mounts[mount] == nil then mounts[mount] = wheel else mounts[mount] = false end
        end
    end

    local fitted = {byId = {}, byRecord = {}, byVisual = {}}
    for mount, wheel in pairs(mounts) do
        if wheel then
            local visuals = wheel.visualWheels or {}
            for i, visual in ipairs(visuals) do
                -- A missing main visual must not turn a connected twin into an inner tyre.
                local connected = visual.connectedVisualWheel
                local valid = (i == 1 and connected == nil)
                    or (i == 2 and connected == visuals[1] and fitted.byVisual[connected] ~= nil)
                local key = valid and getSpecification(vehicle, visual) or nil
                if key ~= nil then
                    local role = i == 1 and "inner" or "outer"
                    local id = "tyre_" .. ADS_Utils.encodeDelimitedString(mount) .. "_" .. role
                    local definition = {
                        id = id, systemId = "tyres", mount = mount, role = role, specification = key
                    }
                    fitted.byId[id] = definition
                    fitted.byRecord[id .. ":" .. key] = definition
                    fitted.byVisual[visual] = definition
                end
            end
        end
    end
    if next(fitted.byId) == nil then return nil end
    return fitted
end
