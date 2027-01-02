-- The Daily and removable WB-600 share their on-foot controls and request event.
-- The shared HUD draws compact station markers and lays out their captions.
-- Shutters yield to exclusive wheels. Nearby trucks are refreshed on the HUD
-- discovery interval while aiming, reach and occlusion stay live.
-- Moving controls show native animation progress without taking focus. A blocked
-- close highlights the visible tray, hook or equipment return point that clears it.
-- A visible grip approached from the wrong side shows only a locator dot.
-- Each vehicle owns its points and interlocks. Native AnimatedVehicle handles
-- interpolation and positional sounds, including when the truck is parked.
-- WB-600 design9 defaults to the installed crane. Without it, both control slots remain reserved.
-- The cargo tray and winch require their shutter or crane to be deployed.
-- Cargo joints act on the Daily chassis or WB-600 body and follow the sliding tray.
-- The optional WB-600 roof rack adds fixed-deck belts to its native belt set.
-- The Daily restores the tray at its saved pose while native belts reload.
-- The Daily's rear LED arrays share tail and brake inputs. Clients use
-- the native light mask for stop contrast and for blinkers on late join.
-- The WB-600 tool shutter and drawer share one reversible animation.
-- Its bay lights follow the fully open shutters under the work light group.
-- Its number plate lamps receive a local dirt mask once the shared lights load.
-- The detachable body uses native Attachable supports and a shared workshop
-- area. The service crane is credited only at full deployment while parked.
-- Daily design9 selects a light crane with a front crossbeam, no crane,
-- or a reinforced crane with both crossbeams. The server checks foot reach.
-- The rear shutter stays open while a tethered gun from its fluid bay is out.
-- Behind ShutterWeld both locker banks share two display shelves. The client
-- packs visual copies by footprint when the toolbox snapshot changes.
-- Real items and their original slot numbers stay with ADS_VehicleToolBox.
-- Native Wipers drives the blades. The client clears rain from the swept
-- glass in travel order without changing replicated Washable state.
-- The Daily carries its outlet inside the electrical bay. The WB-600 has
-- an exterior outlet with the same replicated lead.
-- The shop and Vehicle Years share the Daily's ADS catalog year. The shop
-- groups paint selectors with the front guard and livery they customize.
-- Every pickup with an RMCBed or AR frame mount also lists the ADS service
-- body in its native shop combinations. Without one the body is not for sale.
ADS_DailyShutters = ADS_DailyShutters or {}
local M = ADS_DailyShutters
local MOD, DIR = g_currentModName, g_currentModDirectory
local SPEC = "spec_" .. MOD .. ".adsDailyShutters"
local NAMES = {"ShutterAir", "ShutterCharge", "ShutterTools", "ShutterWeld", "ShutterFluids"}
local TOOLS_BAY, CARGO_POINT = 3, 6
local SHELF_BAY = 4
local CARGO_ANIMATION = "dailyCargoSlide"
local CARGO_SAVE_TIME = "#" .. CARGO_ANIMATION .. "Time"
-- Pickup mods share these removable-bed couplings. They are not base-game
-- types. The service body has one input joint for each.
local BED_JOINTS = {RMCBed = true, ArFrameP = true, Normal = true,
    Picape01SemLuz_CabSimples_VincoMods = true}
local BED_TYPE = MOD .. ".adsSuperDutyWorkshop"
local BED_XML = DIR .. "objects/superDutyWorkshop/superDutyWorkshop.xml"
local BED_SUPPORTS = "workshopLandingLegs"
local TOOL_SHUTTER, CRANE, DRAWER_BAY, WINCH = 2, 4, 7, 8
-- Keep the cargo shutter and tray at the Daily's indices and the entire
-- layout within the existing three-bit on-foot request. Prerequisites
-- precede their dependents so a saved pose can be restored in one pass.
local BED_POINTS = {
    {name = "workshopAirShutter", side = 1, light = "skidBayLightAir"},
    {name = "workshopToolShutter", side = 1, light = "skidBayLightTools"},
    {name = "workshopCargoShutter", side = -1, light = "skidBayLightCargo"},
    {name = "workshopCrane", side = 0, open = "ads_skid_crane_deploy", close = "ads_skid_crane_fold"},
    {name = "workshopFluidShutter", side = 0, light = "skidBayLightRear"},
    {name = "workshopCargoTray", side = -1, requires = TOOLS_BAY, stow = "ads_daily_cargo_stow_first"},
    false, -- Keep the retired drawer control's slot in both streams.
    {name = "workshopCraneWinch", side = 0, requires = CRANE, stow = "ads_sd_hook_raise_first",
        open = "ads_sd_hook_lower", close = "ads_sd_hook_raise"}
}
local REACH = 2.2
local TRUCK_RANGE_SQUARED = 72
local TRUCK_SCAN_RANGE_SQUARED = 100
local trucks, visible = {}, {}
local nearby, nearbyPlayer, nextNearby = {}
local nearbyX, nearbyY, nearbyZ
local carriers = {} -- store XML paths of vehicles with a BED_JOINTS mount
local focus, focusedAt, glyph, guide

-- The workshop owns one reversible, replicated timeline. Each jack has
-- two sliding stages and two telescoping rods. Both ends of the transverse
-- beam use the same local +X axis, mirrored by the right mounting node.
local SUPPORT_CORNERS = {"FL", "FR", "RL", "RR"}
local SUPPORT_TIME = 1 / 3
local FOOT_OFFSET, MAX_STROKE = 0.2675, 0.345

local function getDailySupports(vehicle, heavy)
    local spec = vehicle[SPEC]
    if spec.supports ~= nil then return spec.supports end
    local supports = {reach = heavy and 0.96 or 0.79}
    for i = 1, heavy and 4 or 2 do
        local name = "dailySupport" .. SUPPORT_CORNERS[i]
        local function node(key)
            return I3DUtil.indexToObject(vehicle.components, name .. key, vehicle.i3dMappings)
        end
        local leg = {slide = node(""), jack = node("Jack"), piston = node("Piston"), foot = node("Foot")}
        if not leg.slide or not leg.jack or not leg.piston or not leg.foot
            or leg.slide == 0 or leg.jack == 0 or leg.piston == 0 or leg.foot == 0 then return nil end
        leg.home = getTranslation(leg.slide)
        leg.sign = leg.home > 0 and 1 or -1
        leg.carrier = getParent(leg.slide)
        supports[i] = leg
    end
    spec.supports = supports
    return supports
end

-- Probe at full lateral reach, independently of the current visual pose.
-- Include built floors and bridges. A vehicle or loose pallet is not ground.
local function measureFeet(supports)
    local mask = CollisionFlag.TERRAIN + CollisionFlag.TERRAIN_DELTA + CollisionFlag.STATIC_OBJECT
    local valid = true
    for _, leg in ipairs(supports) do
        local x, y, z = localToWorld(leg.carrier, leg.home + leg.sign * supports.reach, 0, 0)
        local dx, dy, dz = localDirectionToWorld(leg.carrier, 0, -1, 0)
        local hit, hx, hy, hz = RaycastUtil.raycastClosest(x, y, z, dx, dy, dz, FOOT_OFFSET + MAX_STROKE, mask)
        local stroke = MAX_STROKE
        if hit and hit ~= 0 then
            stroke = (hx - x) * dx + (hy - y) * dy + (hz - z) * dz - FOOT_OFFSET
        else
            valid = false
        end
        if stroke < 0 or stroke > MAX_STROKE then valid = false end
        leg.stroke = math.max(0, math.min(MAX_STROKE, stroke))
    end
    return valid
end

function M:adsCanSetDailySupports(heavy)
    local supports = getDailySupports(self, heavy)
    return supports ~= nil and measureFeet(supports)
end

local CRANE_POSE_NODES = {
    turntable = "craneTurntable",
    boom = "craneBoom",
    extension = "craneExtension",
    hook = "craneHook",
    line = "craneLine",
    stowedLine = "craneStowedLine",
    cableStart = "craneCableStart",
    cableExit = "craneCableExit",
    feedLine = "craneFeedLine",
    innerLine = "craneInnerLine",
    feedGuide = "craneFeedGuide",
    dropPoint = "craneDropPoint",
    limitLine = "craneLimitLine",
    ram = "craneRam",
    ramRod = "craneRamRod",
    ramTarget = "craneRamTarget"
}

local function loadCranePose(vehicle, heavy)
    local pose = {supports = getDailySupports(vehicle, heavy)}
    if pose.supports == nil then return nil end
    if heavy then
        pose.sleeve = I3DUtil.indexToObject(vehicle.components, "craneHeavySleeve", vehicle.i3dMappings)
    end
    for property, mapping in pairs(CRANE_POSE_NODES) do
        local node = I3DUtil.indexToObject(vehicle.components, mapping, vehicle.i3dMappings)
        if node == nil or node == 0 then return nil end
        pose[property] = node
    end
    pose.hookX, pose.hookY, pose.hookZ = getTranslation(pose.hook)
    pose.extensionX, pose.extensionY, pose.extensionZ = getTranslation(pose.extension)
    pose.feedX, pose.feedY, pose.feedZ = getTranslation(pose.feedLine)
    pose.ramY, pose.ramZ = select(2, getTranslation(pose.ram))
    pose.ramBasePitch = math.atan2(0.06337, 0.71444)
    pose.ramBaseLength = math.sqrt(0.06337 ^ 2 + 0.71444 ^ 2)
    return pose
end

local function cranePhase(progress, start, finish)
    local phase = math.max(0, math.min(1, (progress - start) / (finish - start)))
    return phase * phase * (3 - 2 * phase)
end

local function setCraneProgress(pose, progress)
    if pose == nil then return end
    -- Slide out before lowering, then lift the boom. A reversal follows
    -- exactly the same path back. Late joiners can start at any fraction.
    local supports = pose.supports
    local phase = math.min(progress / SUPPORT_TIME, 1)
    if phase ~= pose.supportPhase or progress == 1 then
        local reach = supports.reach * cranePhase(phase, 0, 0.55) * 0.5
        local down = cranePhase(phase, 0.55, 1)
        if down > 0 and (not pose.measured or progress == 1) then
            measureFeet(supports)
            pose.measured = true
        elseif down == 0 then
            pose.measured = false
        end
        for _, leg in ipairs(supports) do
            local stroke = down * (leg.stroke or 0)
            setTranslation(leg.slide, leg.home + leg.sign * reach, 0, 0)
            setTranslation(leg.jack, reach, 0, 0)
            setTranslation(leg.piston, 0, -stroke * 0.5, 0)
            setTranslation(leg.foot, 0, -stroke, 0)
        end
        pose.supportPhase = phase
    end
    progress = math.max(0, (progress - SUPPORT_TIME) / (1 - SUPPORT_TIME))
    if pose.progress == progress then return end
    pose.progress = progress
    local stowed = progress <= 0
    if pose.stowed ~= stowed then
        setVisibility(pose.stowedLine, stowed)
        setVisibility(pose.line, not stowed)
        setVisibility(pose.innerLine, not stowed)
        pose.stowed = stowed
    end

    -- Pull the hook clear of its parking bar before slewing. Move the sliding
    -- section after the boom starts swinging out, then let the wire down.
    local lift = cranePhase(progress, 0, 0.27)
    local slew = cranePhase(progress, 0.24, 0.70)
    local telescope = (pose.sleeve and 1.33 or 0.88) * cranePhase(progress, 0.47, 0.85)
    local payout = (pose.sleeve and 2.06 or 1.95) * cranePhase(progress, 0.73, 1)
    local pitch = math.rad(18 * lift - 4.5 * cranePhase(progress, 0.56, 0.88))
    setRotation(pose.turntable, 0, math.rad(-76 * slew), 0)
    setRotation(pose.boom, pitch, 0, 0)
    setTranslation(pose.extension, pose.extensionX, pose.extensionY, pose.extensionZ - telescope)
    if pose.sleeve then setTranslation(pose.sleeve, 0, 0, -telescope * 0.48) end
    setScale(pose.limitLine, 1, 1, 1 + telescope / 1.693)

    if stowed then
        setTranslation(pose.feedLine, pose.feedX, pose.feedY, pose.feedZ)
        setRotation(pose.feedLine, 0, 0, 0)
        setScale(pose.feedLine, 1, 1, 1)
        setRotation(pose.ram, 0, 0, 0)
        setScale(pose.ramRod, 1, 1, 1)
        setRotation(pose.hook, 0, 0, 0)
        setTranslation(pose.hook, pose.hookX, pose.hookY, pose.hookZ)
        return
    end

    -- Route the payout line through the original guides as the boom pivots.
    -- The short lead moves between the winch and the first guide. Beyond that
    -- guide the wire follows the boom and the sliding section to the sheave.
    local gx, gy, gz = localToLocal(pose.feedGuide, pose.turntable, 0, 0, 0)
    local _, ly, lz = localToLocal(pose.feedGuide, pose.cableStart, 0, 0, 0)
    setRotation(pose.innerLine, math.atan2(-lz, -ly), 0, 0)
    setScale(pose.innerLine, 1, math.sqrt(ly * ly + lz * lz), 1)
    local _, fy, fz = localToLocal(pose.cableExit, pose.turntable, 0, 0, 0)
    fy, fz = fy - gy, fz - gz
    setTranslation(pose.feedLine, gx, gy, gz)
    setRotation(pose.feedLine, math.atan2(fy, -fz) - math.atan2(-0.0006, 2.5494), 0, 0)
    setScale(pose.feedLine, 1, 1, math.sqrt(fy * fy + fz * fz) / 2.54940007)

    local _, ry, rz = localToLocal(pose.ramTarget, pose.turntable, 0, 0, 0)
    ry, rz = ry - pose.ramY, rz - pose.ramZ
    setRotation(pose.ram, math.atan2(ry, -rz) - pose.ramBasePitch, 0, 0)
    local stroke = math.sqrt(ry * ry + rz * rz) - pose.ramBaseLength
    setScale(pose.ramRod, 1, 1, 1 + stroke / 0.191155)

    local x, y, z = localToLocal(pose.dropPoint, pose.turntable, 0, 0, 0)
    local weight = cranePhase(progress, 0.11, 0.44)
    local ux, uy, uz = worldDirectionToLocal(pose.turntable, 0, 1, 0)
    ux, uy, uz = ux * weight, 1 + (uy - 1) * weight, uz * weight
    local upLength = math.sqrt(ux * ux + uy * uy + uz * uz)
    ux, uy, uz = ux / upLength, uy / upLength, uz / upLength
    -- Project the turntable's forward direction onto the wire's upright plane
    -- so the hook swivels with the boom while hanging vertically on slopes.
    local dx, dy, dz = -ux * uz, -uy * uz, 1 - uz * uz
    setDirection(pose.hook, dx, dy, dz, ux, uy, uz)
    setDirection(pose.line, dx, dy, dz, ux, uy, uz)
    local drop = 0.1576 + payout
    local stowOffset = -0.0015 * (1 - lift)
    setTranslation(pose.hook, x - ux * drop, y - uy * drop, z - uz * drop + stowOffset)
    setTranslation(pose.line, x + ux * 0.015, y + uy * 0.015, z + uz * 0.015)
    setScale(pose.line, 1, drop + 0.015, 1)
end

-- On the Daily the ADS station owns the nine tools, both locker banks,
-- service fluids, workshop state and multiplayer requests. Only animation
-- and presentation of this particular vehicle belong to the truck.
function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "adsGetIsDailyServiceBayOpen", M.adsGetIsDailyServiceBayOpen)
    if vehicleType.name == BED_TYPE then
        SpecializationUtil.registerFunction(vehicleType, "adsGetIsServiceCraneReady", M.adsGetIsServiceCraneReady)
        return
    end
    SpecializationUtil.registerFunction(vehicleType, "adsUpdateDailyShelves", M.adsUpdateDailyShelves)
    SpecializationUtil.registerFunction(vehicleType, "adsApplyDailyServiceCraneProgress", M.adsApplyDailyServiceCraneProgress)
    SpecializationUtil.registerFunction(vehicleType, "adsCanSetDailySupports", M.adsCanSetDailySupports)
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsPlayerInTensionBeltsRange", M.getIsPlayerInTensionBeltsRange)
    if vehicleType.name == BED_TYPE then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "isAttachAllowed", M.checkBedClearance)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "isDetachAllowed", M.checkBedClearance)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "setTensionBeltsActive", M.setBedTensionBeltsActive)
    end
    if vehicleType.name == BED_TYPE or vehicleType.name == MOD .. ".adsDailyService" then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "lockTensionBeltObject", M.lockCargoBeltObject)
    end
end

-- Native belt locking receives the joint actor but not the selected belt.
-- Per-belt visual links identify the fixed rack, whose joint frame stays on
-- the WB-600 body while the tray is moving.
function M:setBedTensionBeltsActive(superFunc, isActive, beltId, ...)
    local belt = beltId ~= nil and self.spec_tensionBelts.sortedBelts[beltId] or nil
    if beltId ~= nil and belt == nil then return end
    if not self.isServer or not isActive or belt == nil or belt.linkNode == nil then
        return superFunc(self, isActive, beltId, ...)
    end
    local spec = self[SPEC]
    spec.mountingRoofCargo = true
    superFunc(self, isActive, beltId, ...)
    spec.mountingRoofCargo = nil
end

-- Belted boxes still collide with the tray. Both the contact and the joint
-- must react against the same dynamic body, including on a detached WB-600.
-- FS25 creates the joint frame on that body and refreshes it when the
-- link node moves. Parent just the frame to the tray, preserving its pose.
function M:lockCargoBeltObject(superFunc, objectId, joints, isDynamic, jointNode, object)
    if not self.isServer or not isDynamic or joints[objectId] ~= nil or self[SPEC].mountingRoofCargo then
        return superFunc(self, objectId, joints, isDynamic, jointNode, object)
    end
    superFunc(self, objectId, joints, isDynamic, jointNode, object)
    local frame = joints[objectId] and joints[objectId].jointTransform
    local tray = self.spec_tensionBelts.linkNode
    if frame == nil or getParent(frame) ~= jointNode or tray == jointNode then return end
    local x, y, z = localToLocal(frame, tray, 0, 0, 0)
    local rx, ry, rz = localRotationToLocal(frame, tray, 0, 0, 0)
    link(tray, frame)
    setTranslation(frame, x, y, z)
    setRotation(frame, rx, ry, rz)
end

local function isBayOpen(truck, bay)
    local points = truck[SPEC].points
    local point = points and points[bay]
    if not point or not point.open then return false end
    return truck:getAnimationTime(point.name) >= 0.999
end

function M:adsGetIsDailyServiceBayOpen(index)
    -- The SU-400 storage marker belongs to the extended drawer, not its
    -- shutter. Withdrawing the drawer immediately revokes locker access.
    if index == DRAWER_BAY and self[SPEC].isBed then
        return isBayOpen(self, TOOL_SHUTTER)
            and not self:getIsAnimationPlaying(self[SPEC].points[TOOL_SHUTTER].name)
    end
    return NAMES[index] ~= nil and isBayOpen(self, index)
end

function M:adsApplyDailyServiceCraneProgress(progress, heavy)
    local spec = self[SPEC]
    if spec.crane == nil then spec.crane = loadCranePose(self, heavy) end
    setCraneProgress(spec.crane, progress)
end

function M:adsGetIsServiceCraneReady()
    return not self[SPEC].autoFold and isBayOpen(self, CRANE) and math.abs(self:getLastSpeed(true)) <= 0.5
        and not self:getIsAnimationPlaying(BED_SUPPORTS)
end

local function isOut(p)
    local truck = p.truck
    return p.open or truck:getIsAnimationPlaying(p.name) or truck:getAnimationTime(p.name) > 0
end

function M:checkBedClearance(superFunc, ...)
    local allowed, reason, show = superFunc(self, ...)
    if not allowed then return allowed, reason, show end
    local points = self[SPEC].points
    if points ~= nil and (isOut(points[CARGO_POINT]) or isOut(points[TOOL_SHUTTER]) or (points[CRANE] and isOut(points[CRANE]))) then
        return false, g_i18n:getText(points[CRANE] and "ads_sd_stow" or "ads_sd_stow_no_crane"), true
    end
    return allowed, reason, show
end

local function isPointReady(point)
    local truck, prerequisite = point.truck, point.requires
    if point.resumeOnLoad then return false end
    if point.layout and (truck[SPEC].autoFold or truck:getIsAnimationPlaying(BED_SUPPORTS)) then return false end
    if prerequisite and (not isBayOpen(truck, prerequisite.index)
        or truck:getIsAnimationPlaying(prerequisite.name)) then return false end
    if truck:getIsAnimationPlaying(point.name) then return false, true end
    return true
end

-- Native belt selection uses distance alone, so it would offer a ratchet
-- through the closed shutter. Let the game handle selection once accessible.
function M:getIsPlayerInTensionBeltsRange(superFunc)
    local spec = self[SPEC]
    local points = spec.points
    if points ~= nil and points[TOOLS_BAY].open and isPointReady(points[CARGO_POINT]) then
        return superFunc(self)
    end
    if spec.roofBelts == nil then return false, nil end

    -- Check only the accessible rack belts using the native distance and
    -- permission checks. Leave the full belt set available to the vehicle.
    local belts = self.spec_tensionBelts
    local allBelts = belts.singleBelts
    belts.singleBelts = spec.roofBelts
    local inRange, belt = superFunc(self)
    belts.singleBelts = allBelts
    return inRange, belt
end

local function getBlockTextKey(point)
    if not point.open or point.index == CARGO_POINT then return nil end
    local truck = point.truck
    if point.dependent and isOut(point.dependent) then
        return point.dependent.stow, point.dependent
    end
    local canClose = truck.adsCanCloseDailyServiceBay or (point.layout and ADS_FieldServiceSkid and ADS_FieldServiceSkid.canCloseServiceBay)
    if canClose ~= nil then
        local allowed, target = canClose(truck, point.index)
        if not allowed then return "ads_daily_shutter_busy", target end
    end
end


function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(AnimatedVehicle, specializations)
end

-- Only the two retired test packages used these exact store paths. Redirect
-- the in-memory save record before FS resolves the store item. The original
-- ID, lease, configurations and ADS history then follow the native loader.
local LEGACY = {
    ["$moddir$FS25_IVECO_Daily_4x4/daily.xml"] = "FS25_IVECO_Daily_4x4",
    ["$moddir$FS25_ADSDailyTest/daily.xml"] = "FS25_ADSDailyTest"
}
local DAILY_XML = "objects/ivecoDaily/daily.xml"
local DAILY_PATH = string.lower(DIR .. DAILY_XML)

-- A shop skin can wrap the title or rename the layout. Only move siblings in
-- the same layout, never detach a color button from its own row.
local function findPaintRows(element, option, paint)
    if type(element.sourceText) == "string" then
        local title = utf8ToUpper(element.sourceText)
        if title == option or title == paint then return title end
    end
    if not element.elements then return end
    local optionIndex, paintIndex
    for i, child in ipairs(element.elements) do
        local match, first, second = findPaintRows(child, option, paint)
        if first then return match, first, second end
        if match == option then optionIndex = i end
        if match == paint then paintIndex = i end
    end
    if optionIndex and paintIndex then
        if element.invalidateLayout then return element, optionIndex, paintIndex end
    elseif optionIndex then
        return option
    elseif paintIndex then
        return paint
    end
end

-- Keep native configuration indices and callbacks intact so hidden paint rows
-- retain their selection when the matching equipment or livery is reselected.
local function groupPaint(root, optionKey, paintKey, visible)
    local option, paint = g_i18n:getText(optionKey), g_i18n:getText(paintKey)
    if not option or not paint then return end
    local layout, index, paintIndex = findPaintRows(root, utf8ToUpper(option), utf8ToUpper(paint))
    if not index or not paintIndex then return end
    local row = layout.elements[paintIndex]
    local moved = paintIndex ~= index + 1
    if moved then
        table.remove(layout.elements, paintIndex)
        if paintIndex < index then index = index - 1 end
        table.insert(layout.elements, index + 1, row)
    end
    local changed = visible ~= nil and row.visible ~= visible
    if changed then row:setVisible(visible) end
    if moved or changed then layout:invalidateLayout() end
end

function M.orderGuardPaint(screen, storeItem)
    if ADS_Utils.isHeadlessServer() then return end
    if type(storeItem) ~= "table" or not storeItem.xmlFilename then storeItem = screen.storeItem end
    if not storeItem or string.lower(storeItem.xmlFilename or "") ~= DAILY_PATH then return end
    local layout = screen.configurationLayout or screen.configurationsLayout or screen
    groupPaint(layout, "ads_daily_guard", "ads_daily_guard_paint")
    local preview = screen.previewVehicles and screen.previewVehicles[1]
    -- Even the clean body uses this paint on the tray, shelves and fitted accessories.
    groupPaint(layout, "ads_daily_livery", "ads_daily_stripe_paint", true)
    local crane = (screen.configurations and screen.configurations.design9)
        or (preview and preview.configurations and preview.configurations.design9)
    groupPaint(layout, "ads_daily_crane", "ads_daily_crane_paint", crane ~= 2)
end

-- Vehicle Years skips both lookup and decade registration for an already
-- populated spec. Keep its optional pack in sync without extending vehicle.xsd.
function M.registerStoreYear()
    local item = g_storeManager:getItemByXMLFilename(DIR .. DAILY_XML)
    if item == nil then return end
    if item.specs == nil then StoreItemUtil.loadSpecsFromXML(item) end
    if item.specs == nil then return end
    local entry = ADS_VehicleCatalog.vehicles[MOD .. ":" .. DAILY_XML]
    local year = entry and entry.features.year
    if year == nil then return end
    item.specs.year = year

    local pack = "VY_PACK_" .. tostring(math.floor(year / 10) * 10) .. "S"
    local items = g_storeManager:getPackItems(pack)
    if items == nil then return end
    for _, filename in ipairs(items) do
        if filename == item.xmlFilename then return end
    end
    g_storeManager:addPackItem(pack, item.xmlFilename)
end

local function addBodyCombination(pickup, body)
    local combinations = pickup.specs.combinations or {}
    for _, combination in ipairs(combinations) do
        if combination.xmlFilename ~= nil then
            local item = g_storeManager:getItemByXMLFilename(combination.customXMLFilename)
                or g_storeManager:getItemByXMLFilename(combination.xmlFilename)
            if item == body then return end
        end
    end
    table.insert(combinations, {xmlFilename = body.xmlFilename, customXMLFilename = body.xmlFilename})
    pickup.specs.combinations = combinations
end

-- Mission startup runs after all store items are registered. Load each
-- pickup's native specs first so its stock beds and other entries stay listed.
function M.registerBodyCombinations()
    local body = g_storeManager:getItemByXMLFilename(BED_XML)
    if body == nil or not body.showInStore then return end

    for filename in pairs(carriers) do
        local pickup = g_storeManager:getItemByXMLFilename(filename)
        if pickup ~= nil then
            if pickup.specs == nil then StoreItemUtil.loadSpecsFromXML(pickup) end
            if pickup.specs ~= nil then addBodyCombination(pickup, body) end
        end
    end
end

local function redirectDaily(_, xml, key)
    local legacyMod = LEGACY[xml:getValue(key .. "#filename")]
    if legacyMod == nil or (g_modIsLoaded ~= nil and g_modIsLoaded[legacyMod]) then return end
    if g_storeManager:getItemByXMLFilename(DIR .. DAILY_XML) == nil then return end
    xml:setValue(key .. "#filename", "$moddir$" .. MOD .. "/" .. DAILY_XML)
    xml:setValue(key .. "#modName", MOD)
end

-- The store has already opened and validated each item's XML at this call.
-- Reading the joints here avoids parsing every vehicle a second time.
-- Utils.prependedFunction drops return values, and the store adds up the
-- returned memory figures, so this hook must pass them through.
local function findCarrier(xmlFile, superFunc, ...)
    local function hasMount(key)
        for _, joint in xmlFile:iterator(key .. ".attacherJoint") do
            if BED_JOINTS[xmlFile:getString(joint .. "#jointType") or ""] then return true end
        end
        return false
    end

    local key = "vehicle.attacherJoints"
    local found = hasMount(key)
    if not found then
        for _, config in xmlFile:iterator(key .. ".attacherJointConfigurations.attacherJointConfiguration") do
            if hasMount(config) then
                found = true
                break
            end
        end
    end
    if found then carriers[xmlFile.filename] = true end
    return superFunc(xmlFile, ...)
end

-- Mods load in name order. Queue the body last so every possible pickup is
-- known before its shop visibility and search entry are decided.
local function queueBedLast(store, superFunc, ...)
    local items = store.modStoreItems
    for i, item in ipairs(items) do
        if Utils.getFilename(item.xmlFilename, item.baseDir) == BED_XML then
            table.insert(items, table.remove(items, i))
            break
        end
    end
    return superFunc(store, ...)
end

-- Keep the item addressable for savegames when no matching pickup is
-- loaded, but do not offer a new body without a chassis to carry it.
local function setBedAvailability(store, superFunc, item, ...)
    if item.xmlFilename == BED_XML and next(carriers) == nil then
        item.showInStore = false
    end
    return superFunc(store, item, ...)
end

if StoreManager ~= nil and StoreManager.addItem ~= nil then
    StoreItemUtil.getVRamUsageFromXML = Utils.overwrittenFunction(StoreItemUtil.getVRamUsageFromXML, findCarrier)
    StoreManager.loadMapData = Utils.overwrittenFunction(StoreManager.loadMapData, queueBedLast)
    StoreManager.addItem = Utils.overwrittenFunction(StoreManager.addItem, setBedAvailability)
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)." .. MOD .. ".adsDailyShutters"
    for _, point in ipairs(BED_POINTS) do
        if point then
            Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#" .. point.name, "Service body control", false)
        end
    end
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING, key .. "#vehicleUniqueId", "Vehicle using the heater lead")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#" .. CARGO_ANIMATION, "Cargo tray extended", false)
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT, key .. CARGO_SAVE_TIME, "Cargo tray animation time")
    for _, name in ipairs(NAMES) do
        Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#" .. name, "Shutter open", false)
        if not (g_modIsLoaded and g_modIsLoaded.FS25_IVECO_Daily_4x4) then
            Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL,
                "vehicles.vehicle(?).FS25_IVECO_Daily_4x4.dailyShutters#" .. name, "Legacy shutter open", false)
        end
    end
    VehicleSystem.loadVehicleFromXML = Utils.prependedFunction(VehicleSystem.loadVehicleFromXML, redirectDaily)
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onRegistered", "onDelete", "saveToXMLFile",
        "onUpdateTick", "onLeaveVehicle", "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
    if vehicleType.name == BED_TYPE then
        SpecializationUtil.registerEventListener(vehicleType, "onFinishAnimation", M)
    elseif vehicleType.name == MOD .. ".adsDailyService" then
        SpecializationUtil.registerEventListener(vehicleType, "onLightsTypesMaskChanged", M)
    end
end

function M:onLoad()
    local spec = self[SPEC]
    spec.flag = self:getNextDirtyFlag()
    spec.points = {}
    spec.isBed = self.typeName == BED_TYPE
    local outlet = spec.isBed and "workshopPowerOutlet" or "dailyPowerOutlet"
    local anchor = I3DUtil.indexToObject(self.components, outlet, self.i3dMappings)
    if anchor ~= nil and anchor ~= 0 then ADS_PowerOutlet.mountOnDaily(self, anchor, DIR, spec.isBed) end
    if spec.isBed then
        local belts = self.spec_tensionBelts
        if belts ~= nil and belts.sortedBelts ~= nil then
            for _, belt in ipairs(belts.sortedBelts) do
                if belt.linkNode ~= nil then
                    spec.roofBelts = spec.roofBelts or {}
                    spec.roofBelts[belt] = belt
                end
            end
        end
        local bayLights = self.isClient and not ADS_Utils.isHeadlessServer() and {} or nil
        spec.bayLights = bayLights
        local hasCrane = self.configurations == nil or self.configurations.design9 ~= 2
        for i, definition in ipairs(BED_POINTS) do
            if definition and (hasCrane or (i ~= CRANE and i ~= WINCH)) then
                local node = I3DUtil.indexToObject(self.components, definition.name .. "Point", self.i3dMappings)
                local p = {node = node, name = definition.name, truck = self, index = i, open = false,
                    layout = definition, stow = definition.stow}
                if bayLights ~= nil and definition.light ~= nil then
                    local light = I3DUtil.indexToObject(self.components, definition.light, self.i3dMappings)
                    if light ~= nil and light ~= 0 then
                        p.lightNode, p.lightVisible = light, false
                        bayLights[p.name] = p
                    end
                end
                if definition.requires then
                    p.requires = spec.points[definition.requires]
                    p.requires.dependent = p
                end
                spec.points[i] = p
            else
                spec.points[i] = false
            end
        end
        return
    end
    for i, name in ipairs(NAMES) do
        local node = I3DUtil.indexToObject(self.components, name .. "Point", self.i3dMappings)
        spec.points[i] = {node=node, name=name, truck=self, index=i, open=false}
    end
    local cargoHandle = I3DUtil.indexToObject(self.components, "dailyCargoHandle", self.i3dMappings)
    spec.points[CARGO_POINT] = {node=cargoHandle, name=CARGO_ANIMATION, truck=self, index=CARGO_POINT, open=false,
        requires=spec.points[TOOLS_BAY], stow="ads_daily_cargo_stow_first"}
    spec.points[TOOLS_BAY].dependent = spec.points[CARGO_POINT]
end

-- ==========================================================
--                   RIGHT LOCKER SHELVES
-- ==========================================================

-- Anchors sit at the front left of the usable deck. X goes into the rack,
-- Z along its width. Leave clearance for the back rails and shutter.
local SHELF_WIDTH, SHELF_DEPTH, SHELF_GAP = 2.0, 0.57, 0.018
local LOWER, UPPER = 1, 2
local SHELF_HEIGHT = {0.635, 0.315}

-- Metres at native scale, measured after yaw. Pivot is the distance from
-- the front edge to the root. Both canister labels face the open shutter.
local SHELF_POSES = {
    canister =          {width=0.333, depth=0.168, pivot=0.084, centre=-0.006, yaw=math.pi, lower=true},
    canister30 =        {width=0.426, depth=0.344, pivot=0.172, lower=true},
    drumPumpItem =      {width=1.178, depth=0.518, pivot=0.259, lower=true},
    impactWrenchItem =  {width=0.241, depth=0.073, pivot=0.036},
    ratchetItem =       {width=0.262, depth=0.043, pivot=0.021, yaw=math.pi * 0.5},
    filterPliersItem =  {width=0.164, depth=0.292, pivot=0.151},
    batteryTesterItem = {width=0.251, depth=0.239, pivot=0.183, centre=0.032},
    jumperCablesItem =  {width=0.271, depth=0.416, pivot=0.208, centre=0.015},
    airGunItem =        {width=0.314, depth=0.289, pivot=0.155, centre=0.016},
    greaseGunItem =     {width=0.262, depth=0.449, pivot=0.238, centre=-0.012, yaw=math.pi * 0.5},
    greaseCartridge =   {width=0.238, depth=0.057, pivot=0.028, yaw=math.pi * 0.5},
    engineOilFilter =   {width=0.135, depth=0.135, pivot=0.067, lift=0.010},
    fuelFilter =        {width=0.135, depth=0.135, pivot=0.067, lift=0.010},
    hydraulicOilFilter ={width=0.135, depth=0.135, pivot=0.067, lift=0.010}
}

local function getShelfPose(item)
    local name = getName(item.rootNode)
    local pose = SHELF_POSES[name]
    if pose then return pose end

    -- Loose batteries, air filters and parts boxes have size grades.
    -- Turn the wide face of a parts box outwards, including the 80 cm box.
    local size = item.size
    if not size or not size.width or not size.length or not size.height then return nil end
    local depth, width, yaw = size.width, size.length, 0
    if name == "sparePartsBox" or depth > SHELF_DEPTH then
        depth, width, yaw = width, depth, -math.pi * 0.5
    end
    if depth <= 0 or width <= 0 or depth > SHELF_DEPTH or size.height > SHELF_HEIGHT[LOWER] then return nil end
    return {width=width, depth=depth, pivot=depth * 0.5, yaw=yaw, lower=size.height > SHELF_HEIGHT[UPPER]}
end

-- Try the front edge first. A back row can run behind several shallower
-- objects, skipping only the sections occupied by deep tools or boxes.
local function fitShelf(placed, pose)
    for row = 1, 2 do
        local x = row == 1 and 0 or SHELF_DEPTH - pose.depth
        local z = 0
        for _, other in ipairs(placed) do
            if x < other.back + SHELF_GAP and x + pose.depth + SHELF_GAP > other.x then
                if z + pose.width + SHELF_GAP <= other.z then break end
                z = math.max(z, other.right + SHELF_GAP)
            end
        end
        if z + pose.width <= SHELF_WIDTH then
            local index = #placed + 1
            while index > 1 and placed[index - 1].z > z do index = index - 1 end
            table.insert(placed, index, {x=x, z=z, back=x+pose.depth, right=z+pose.width})
            return x, z
        end
    end
end

local function stripShelfPhysics(node)
    -- Cloned canisters can carry their own fill and mount triggers.
    for i = getNumOfChildren(node) - 1, 0, -1 do
        local child = getChildAt(node, i)
        if getHasClassId(child, ClassIds.SHAPE) and getRigidBodyType(child) ~= RigidBodyType.NONE then
            setRigidBodyType(child, RigidBodyType.NONE)
        end
        stripShelfPhysics(child)
    end
end

local function makeShelfCopy(item)
    local source = item.rootNode
    if source == nil or source == 0 or not entityExists(source) then return nil end
    local node = clone(source, false, false, false)
    if node == nil or node == 0 then return nil end
    ADS_Utils.removeClonedAudio(node)
    setRigidBodyType(node, RigidBodyType.NONE)
    stripShelfPhysics(node)
    setVisibility(node, true)
    return {node=node, item=item}
end

local function clearShelves(spec)
    if spec.shelfCopies == nil then return end
    for _, copy in pairs(spec.shelfCopies) do
        if entityExists(copy.node) then delete(copy.node) end
    end
    spec.shelfCopies, spec.shelfItems = nil, nil
end

local function arrangeShelves(spec)
    local items, copies = spec.shelfItems, spec.shelfCopies
    local decks, poses = {{}, {}}, {}
    for i = 1, spec.shelfCount do
        if items[i] then poses[i] = getShelfPose(items[i]) end
    end
    -- Reserve the bottom for tall items before allowing overflow from
    -- the top. Slot order breaks ties identically for hosts and clients.
    for tier = LOWER, UPPER do
        for i = 1, spec.shelfCount do
            local pose = poses[i]
            if pose and (pose.lower and LOWER or UPPER) == tier then
                local target = tier
                local x, z = fitShelf(decks[target], pose)
                if not x and tier == UPPER then
                    target = LOWER
                    x, z = fitShelf(decks[target], pose)
                end
                if x then
                    local copy = copies[i] or makeShelfCopy(items[i])
                    if copy then
                        copies[i] = copy
                        if copy.tier ~= target then
                            link(getChildAt(spec.shelves, target - 1), copy.node)
                            copy.tier = target
                        end
                        setRotation(copy.node, 0, pose.yaw or 0, 0)
                        setTranslation(copy.node, x + pose.pivot, pose.lift or 0,
                            z + pose.width * 0.5 + (pose.centre or 0))
                    else
                        items[i] = nil -- retry when the source becomes available
                    end
                elseif copies[i] then
                    delete(copies[i].node)
                    copies[i] = nil
                end
            end
        end
    end
end

-- Called by the toolbox's storage display refresh. Only the local client
-- needs copies, and only while looking at a nearby open compartment.
function M:adsUpdateDailyShelves(slots, ids)
    local spec = self[SPEC]
    if spec.shelves == nil then return end
    local door = spec.points[SHELF_BAY]
    if not door.open and (spec.shelfCopies == nil or self:getAnimationTime(door.name) == 0) then
        clearShelves(spec)
        return
    end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return end
    local x, y, z = worldToLocal(spec.shelves, getWorldTranslation(camera))
    if (x + 0.95)^2 + (y - 1.77)^2 + (z + 3.55)^2 > 25^2 then
        clearShelves(spec)
        return
    end
    if not spec.shelfItems then spec.shelfItems, spec.shelfCopies = {}, {} end
    local items, copies = spec.shelfItems, spec.shelfCopies
    local changed = false
    for i = 1, spec.shelfCount do
        local item = slots and slots[i]
        if ids and ids[i] and ids[i] ~= 0 then item = NetworkUtil.getObject(ids[i]) end
        if item and (item.isDeleted or item.isDeleting or not item.rootNode or item.rootNode == 0) then item = nil end
        if items[i] ~= item then
            if copies[i] and entityExists(copies[i].node) then delete(copies[i].node) end
            copies[i], items[i] = nil, item
            changed = true
        end
    end
    if changed then arrangeShelves(spec) end
end

-- ==========================================================
--                     CAB PRESENTATION
-- ==========================================================

local GLASS_PARAM = "scratches_dirt_snow_wetness"
local SECTORS = 6

-- FS25 merges tail and brake on this mesh and normally doubles its output
-- with both inputs. Keep the daytime stop intensity at night, with the
-- tail alone at a tenth of that level. Lights already handles off and day.
function M:onLightsTypesMaskChanged(mask)
    if not self.isClient or ADS_Utils.isHeadlessServer() then return end
    local lights = self.spec_lights
    if lights.turnLightState ~= Lights.TURNLIGHT_OFF then
        -- A graphics profile change reapplies the mask without toggling the
        -- turn switch. Keep the native blink curve on the visible sources.
        lights.activeTurnLightSetup = self:getUseHighProfile() and lights.realLights.high or lights.realLights.low
    end
    if bit32.band(mask, lights.maxLightStateMask) == 0 then return end

    local rear = lights.staticLights.brakeLights[1]
    if rear ~= nil and self:getIsLightActive(rear) then
        local braking = bit32.band(mask, 2 ^ lights.additionalLightTypes.brakeLight) ~= 0
        rear:setState(true, braking and 1 or 0.1)
    end
end

-- Lights streams the mask but sends the turn switch only on changes.
-- Restore it locally so a joining client pulses the spill and any trailer.
local function restoreTurnLights(vehicle)
    local lights = vehicle.spec_lights
    local mask, types = lights.lightsTypesMask, lights.additionalLightTypes
    local state = Lights.TURNLIGHT_OFF
    if bit32.band(mask, 2 ^ types.turnLightAny) ~= 0 then
        state = Lights.TURNLIGHT_HAZARD
    elseif bit32.band(mask, 2 ^ types.turnLightLeft) ~= 0 then
        state = Lights.TURNLIGHT_LEFT
    elseif bit32.band(mask, 2 ^ types.turnLightRight) ~= 0 then
        state = Lights.TURNLIGHT_RIGHT
    end
    if state ~= lights.turnLightState then vehicle:setTurnLightState(state, true, true) end
end

-- The stock plate lamp has no dirt in its gloss map and no material slots
-- for SharedLight's XML overrides. Keep the native light shader and signals.
local function applyPlateLampMask(node, filename)
    if getHasClassId(node, ClassIds.SHAPE) and getHasShaderParameter(node, GLASS_PARAM) then
        for index = 0, getNumOfMaterials(node) - 1 do
            local material = getMaterial(node, index)
            local masked = setMaterialGlossMapFromFile(material, filename, false, false, false)
            if masked ~= nil and masked ~= 0 and masked ~= material then
                setMaterial(node, masked, index)
            end
        end
    end
    for index = 0, getNumOfChildren(node) - 1 do
        applyPlateLampMask(getChildAt(node, index), filename)
    end
end

local function preparePlateLamps(vehicle)
    local lights = vehicle.spec_lights and vehicle.spec_lights.sharedLights
    if lights == nil then return end
    local left = I3DUtil.indexToObject(vehicle.components, "licensePlateLampLeft", vehicle.i3dMappings)
    local right = I3DUtil.indexToObject(vehicle.components, "licensePlateLampRight", vehicle.i3dMappings)
    for _, light in ipairs(lights) do
        if light.node and light.node ~= 0 and light.linkNode and (light.linkNode == left or light.linkNode == right) then
            applyPlateLampMask(light.node, DIR .. "objects/superDutyWorkshop/textures/plateLamp_vmask.dds")
        end
    end
end

function M:onRegistered()
    if self.adsPowerOutlet ~= nil and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
        ADS_PowerOutlet.onFinalizePlacement(self)
    end
    if self[SPEC].points[CARGO_POINT].resumeOnLoad then self:raiseActive() end
    if not self.isClient or ADS_Utils.isHeadlessServer() then return end
    trucks[self] = true
    nextNearby = nil
    if self[SPEC].isBed then
        preparePlateLamps(self)
        return
    end
    local shelves = I3DUtil.indexToObject(self.components, "dailyShelving", self.i3dMappings)
    if shelves ~= nil and shelves ~= 0 then
        self[SPEC].shelves = shelves
        self[SPEC].shelfCount = ADS_FieldServiceSkid.getStorageSlotCount(self)
    end
    if self.spec_wipers == nil or not self.spec_wipers.hasWipers then return end
    local glass = {reference = I3DUtil.indexToObject(self.components, "CabExterior_glass", self.i3dMappings),
        cleared = {}, previous = 0}
    for i = 1, SECTORS do
        glass[i] = I3DUtil.indexToObject(self.components, "wipeGlass" .. i, self.i3dMappings)
    end
    self[SPEC].glass = glass
end

local function restoreGlass(glass)
    local _, _, _, wet = getShaderParameter(glass.reference, GLASS_PARAM, 0)
    for i = 1, SECTORS do
        if glass.cleared[i] then
            setShaderParameter(glass[i], GLASS_PARAM, nil, nil, nil, wet, false)
            glass.cleared[i] = nil
        end
    end
    glass.previous, glass.active = 0, false
end

function M:onLeaveVehicle()
    local glass = self[SPEC].glass
    if glass and glass.active then restoreGlass(glass) end
end

local function updateBayLight(p)
    if p.lightNode == nil then return end
    local visible = p.open and not p.truck:getIsAnimationPlaying(p.name) and p.truck:getAnimationTime(p.name) >= 1
    if visible ~= p.lightVisible then
        p.lightVisible = visible
        setVisibility(p.lightNode, visible)
    end
end

function M:onFinishAnimation(name)
    local lights = self[SPEC].bayLights
    local p = lights and lights[name]
    if p ~= nil then updateBayLight(p) end
end

local function move(p, open, start)
    p.open = open
    p.truck:playAnimation(p.name, open and 1 or -1, start, true)
    updateBayLight(p)
end

function M:onUpdateTick(dt)
    local spec = self[SPEC]
    if spec.isBed then
        -- Reel in before folding. A short drive still completes the sequence
        -- if the driver stops while the hook is coming back up.
        if self.isServer and spec.points[CRANE] and spec.points[CRANE].open then
            if spec.autoFold or math.abs(self:getLastSpeed(true)) > 0.5 then
                local winch = spec.points[WINCH]
                spec.autoFold = true
                if winch.open then
                    move(winch, false, self:getAnimationTime(winch.name))
                    self:raiseDirtyFlags(spec.flag)
                elseif not self:getIsAnimationPlaying(winch.name) then
                    local crane = spec.points[CRANE]
                    move(crane, false, self:getAnimationTime(crane.name))
                    spec.autoFold = nil
                    self:raiseDirtyFlags(spec.flag)
                end
            end
        end
        return
    end
    local cargo = spec.points[CARGO_POINT]
    if cargo.resumeOnLoad then
        -- Native TensionBelts restores one belt per update using the tray's
        -- world-space nodes. Keep the saved pose until those joints exist.
        local belts = self.spec_tensionBelts
        if belts ~= nil and belts.beltsToLoad ~= nil then
            self:raiseActive()
        else
            cargo.resumeOnLoad = nil
            move(cargo, cargo.open, self:getAnimationTime(cargo.name))
        end
    end
    local glass = spec.glass
    if glass == nil then return end
    if not self:getIsControlled() then
        if glass.active then restoreGlass(glass) end
        return
    end
    local moving = self:getIsAnimationPlaying("wipers")
    if not moving and not glass.active then return end

    -- Both blades share normalized travel. Include sectors crossed between
    -- ticks and let droplets build back up during intermittent pauses.
    local position = moving and self:getAnimationTime("wipers") or 0
    local first = math.min(glass.previous, position) * SECTORS
    local last = math.max(glass.previous, position) * SECTORS
    local _, _, _, wet = getShaderParameter(glass.reference, GLASS_PARAM, 0)
    local rate = ADS_Config.FIELD_SERVICE_SKID.DAILY_GLASS_RECOVERY
    local recovery = dt * (rate.BASE + rate.RAIN * self.spec_wipers.lastRainScale) / 1000
    glass.active = moving
    for i = 1, SECTORS do
        local amount = glass.cleared[i]
        if first < last and first < i and last > i - 1 then
            amount = 1
        elseif amount then
            amount = math.max(0, amount - recovery)
        end
        if amount then
            setShaderParameter(glass[i], GLASS_PARAM, nil, nil, nil, wet * (1 - amount), false)
            glass.cleared[i] = amount > 0 and amount or nil
            if amount > 0 then glass.active = true end
        end
    end
    glass.previous = position
end

function M:onDelete()
    clearShelves(self[SPEC])
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onDelete(self) end
    trucks[self], nearby[self] = nil, nil
    if focus ~= nil and focus.truck == self then focus, focusedAt, guide = nil, nil, nil end
    for i = #visible, 1, -1 do
        if visible[i].truck == self then table.remove(visible, i) end
    end
end

function M:onPostLoad(savegame)
    local spec = self[SPEC]
    local belts = self.spec_tensionBelts
    if spec.isBed and belts ~= nil and belts.beltsToLoad ~= nil then
        -- Reconfiguring the body can carry over saved states from a rack
        -- that was just removed. The tray belt indices remain valid.
        local pending = belts.beltsToLoad
        for i = #pending, 1, -1 do
            if belts.sortedBelts[pending[i]] == nil then table.remove(pending, i) end
        end
    end
    if not self.isServer or savegame == nil or savegame.resetVehicles then return end
    local xml = savegame.xmlFile
    local key = savegame.key .. "." .. MOD .. ".adsDailyShutters"
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.loadFromXMLFile(self, xml, key, false) end
    local legacy = not spec.isBed and not xml:hasProperty(key)
    if legacy then
        key = savegame.key .. ".FS25_IVECO_Daily_4x4.dailyShutters"
    end
    for _, p in ipairs(spec.points) do
        if p then
            -- An old save's tool shutter now restores the whole tool bay.
            -- Ignore an extended mechanism if its prerequisite was not saved open.
            p.open = (not p.requires or p.requires.open) and xml:getValue(key .. "#" .. p.name, false)
            if p.name == CARGO_ANIMATION and p.requires.open and not legacy then
                local target = p.open and 1 or 0
                local position = math.max(0, math.min(1, xml:getValue(key .. CARGO_SAVE_TIME, target)))
                if position ~= target then p.resumeOnLoad = true end
                if position > 0 then self:setAnimationTime(p.name, position, true, false) end
            elseif p.open then
                self:setAnimationTime(p.name, 1, true, false)
                updateBayLight(p)
            end
        end
    end
end

function M:saveToXMLFile(xml, key)
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.saveToXMLFile(self, xml, key) end
    local spec = self[SPEC]
    if not spec.isBed then xml:setValue(key .. CARGO_SAVE_TIME, self:getAnimationTime(CARGO_ANIMATION)) end
    for _, p in ipairs(spec.points) do
        if p then
            local stowing = spec.autoFold and (p.index == CRANE or p.index == WINCH)
            xml:setValue(key .. "#" .. p.name, p.open and not stowing)
        end
    end
end

-- Replicate target state once per change. A joining client also gets the
-- current pose, so it can finish an in-flight movement without a new click.
local function finishMove(p, open)
    local truck, pos = p.truck, open and 1 or 0
    p.open = open
    if truck:getIsAnimationPlaying(p.name) then truck:stopAnimation(p.name, true) end
    if truck:getAnimationTime(p.name) ~= pos then truck:setAnimationTime(p.name, pos, true, false) end
    updateBayLight(p)
end

function M:onWriteStream(streamId, connection)
    for _, p in ipairs(self[SPEC].points) do
        streamWriteBool(streamId, p and p.open)
        local time = p and self:getAnimationTime(p.name) or 0
        local pos = math.floor(time * 255 + 0.5)
        -- Keep the paired tool bay in motion on a late join until its endpoint.
        if p and p.layout and p.index == TOOL_SHUTTER and time > 0 and time < 1 then
            pos = math.max(1, math.min(254, pos))
        end
        streamWriteUIntN(streamId, pos, 8)
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onWriteStream(self, streamId) end
end

function M:onReadStream(streamId, connection)
    if self.isClient and not self.isServer and not self[SPEC].isBed and self.spec_lights ~= nil then
        restoreTurnLights(self)
    end
    for _, p in ipairs(self[SPEC].points) do
        local open = streamReadBool(streamId)
        local pos = streamReadUIntN(streamId, 8) / 255
        if p then
            p.open = open
            self:setAnimationTime(p.name, pos, true, false)
            if pos ~= (open and 1 or 0) then
                move(p, open, pos)
            else
                updateBayLight(p)
            end
        end
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onReadStream(self, streamId) end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.flag)) then
        for _, p in ipairs(spec.points) do streamWriteBool(streamId, p and p.open) end
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onWriteUpdateStream(self, streamId, connection, dirtyMask) end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then return end
    if streamReadBool(streamId) then
        local points = self[SPEC].points
        for _, p in ipairs(points) do
            local open = streamReadBool(streamId)
            if p and open ~= p.open then
                -- The server only starts these moves after the other part has
                -- cleared the opening. The local animation may still be catching up.
                if not open and p.dependent then
                    finishMove(p.dependent, false)
                elseif open and p.requires then
                    finishMove(p.requires, true)
                end
                move(p, open, self:getAnimationTime(p.name))
            end
        end
    end
    if self.adsPowerOutlet ~= nil then ADS_PowerOutlet.onReadUpdateStream(self, streamId, timestamp, connection) end
end

local function freeHands(player)
    return player ~= nil and player.rootNode ~= nil and player.rootNode ~= 0 and not player:getIsInVehicle()
        and not player:getAreHandsHoldingObject() and not player:getIsHoldingHandTool()
end

local function canUse(truck, player)
    return math.abs(truck:getLastSpeed(true)) <= 0.5 and g_currentMission.accessHandler:canPlayerAccess(truck, player)
end

-- Measure reach from the player's body, not the camera. The open grip is
-- 2.36 m above ground; a sphere centred on the player's feet would lock it open.
-- In range from the other side, the HUD may show a dot for the grip.
local function getPointReach(p, px, py, pz)
    if not p or p.node == nil or p.node == 0 then return false end
    local x,y,z = worldToLocal(p.node, px, py, pz)
    if x*x + z*z > REACH*REACH or y <= -3.2 or y >= 1.6 then return false end
    local onApproachSide = true
    if p.layout then
        -- The grip travels with a rotated slat or tray. Check which side
        -- the player is on in bed axes, independent of the grip rotation.
        local lx, _, lz = worldToLocal(p.truck.rootNode, px, py, pz)
        local side = p.layout.side
        onApproachSide = side == 0 and lz < -1.05 or lx * side > 1.0
    elseif p.index == 5 then
        onApproachSide = z < 0
    elseif (p.index == 1 or p.index == TOOLS_BAY or p.index == CARGO_POINT) and x <= 0
        or (p.index == 2 or p.index == 4) and x >= 0 then
        onApproachSide = false
    end
    return onApproachSide, not onApproachSide
end

local function unobstructed(p, cx, cy, cz, x, y, z)
    local dx, dy, dz = x-cx, y-cy, z-cz
    local length = math.sqrt(dx*dx+dy*dy+dz*dz)
    if length <= 0.09 then return true end
    local mask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.TERRAIN
        + CollisionFlag.TREE + CollisionFlag.VEHICLE
    local node = RaycastUtil.raycastClosest(cx, cy, cz, dx/length, dy/length, dz/length, length-0.07, mask)
    return node == nil or node == 0 or node == p.truck.rootNode or g_currentMission:getNodeObject(node) == p.truck
end

local function requestServer(truck, player, index, open)
    local spec = truck ~= nil and truck[SPEC]
    local p = spec and spec.points and spec.points[index]
    if not p or not truck.isServer or open == p.open or not freeHands(player)
        or not canUse(truck, player) or not isPointReady(p) or getBlockTextKey(p) ~= nil then return end
    local x,y,z = getWorldTranslation(player.rootNode)
    if not getPointReach(p, x,y,z) or not unobstructed(p, x,y+1.45,z, getWorldTranslation(p.node)) then
        return
    end
    move(p, open, open and 0 or 1)
    truck:raiseDirtyFlags(spec.flag)
    truck:raiseActive()
end

ADS_DailyShutterRequestEvent = {}
local Request = ADS_DailyShutterRequestEvent
local mt = Class(Request, Event)
InitEventClass(Request, "ADS_DailyShutterRequestEvent")

function Request.emptyNew()
    return Event.new(mt)
end

function Request:writeStream(streamId)
    NetworkUtil.writeNodeObject(streamId, self.truck)
    streamWriteUIntN(streamId, self.index-1, 3)
    streamWriteBool(streamId, self.open)
end

function Request:readStream(streamId, connection)
    local truck = NetworkUtil.readNodeObject(streamId)
    local index = streamReadUIntN(streamId, 3)+1
    local open = streamReadBool(streamId)
    if not connection:getIsServer() and truck ~= nil and truck.getIsSynchronized ~= nil and truck:getIsSynchronized() then
        requestServer(truck, g_currentMission.connectionsToPlayer[connection], index, open)
    end
end

local function usableContext(player)
    local hud = ADS_ServicePointHud
    local usable = hud ~= nil and player ~= nil and player.isControlled and player.hands ~= nil
        and player.hands.spec_hands ~= nil
        and player.hands.spec_hands.pickUpActionEventId ~= nil and freeHands(player)
        and not g_gui:getIsGuiVisible() and g_inputBinding:getContextName() == PlayerInputComponent.INPUT_CONTEXT_NAME
        and g_currentMission.hud ~= nil and g_currentMission.hud.isVisible and hud.getHandsEnabled()
    if not usable then return false end
    if hud.hasExclusiveWheel ~= nil then return not hud.hasExclusiveWheel(player) end
    return hud.getOpenCase(player) == nil
end

local function aim(p, camera, cx, cy, cz)
    local x,y,z = getWorldTranslation(p.node)
    local _,_,depth = worldToLocal(camera, x,y,z)
    if depth >= -getNearClip(camera) then return end
    local u,v,d = project(x,y,z)
    if u <= 0 or u >= 1 or v <= 0 or v >= 1 or (d and (d < 0 or d > 1)) then return end
    if not unobstructed(p, cx,cy,cz, x,y,z) then return end
    p.screenX, p.screenY = u, v
    return ((u-0.5)*g_screenAspectRatio)^2 + (v-0.5)^2
end

local function hasRecentFocus(player)
    return focus ~= nil and trucks[focus.truck] and focusedAt ~= nil and g_time >= focusedAt
        and g_time - focusedAt <= 200 and player == g_localPlayer and usableContext(player)
end

local function interact(p, player)
    if not isPointReady(p) or not canUse(p.truck, player)
        or not getPointReach(p, getWorldTranslation(player.rootNode)) then return false end
    -- Keep the projection from the HUD pass, but recheck the line of sight
    -- in case an object crossed it between drawing and the click.
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil then return false end
    local cx, cy, cz = getWorldTranslation(camera)
    if not unobstructed(p, cx, cy, cz, getWorldTranslation(p.node)) then return false end
    if getBlockTextKey(p) ~= nil then return true end
    if p.truck.isServer then
        requestServer(p.truck, player, p.index, not p.open)
    else
        local event = Request.emptyNew()
        event.truck, event.index, event.open = p.truck, p.index, not p.open
        g_client:getServerConnection():sendEvent(event)
    end
    return true
end

-- ADS_PlayerInput already owns the native empty-hands primary action.
-- Consume both edges of an interaction click even if the player turns away.
local listener = {}

function M.useFocus(player)
    if not hasRecentFocus(player) or not interact(focus, player) then return false end
    focus, focusedAt, guide = nil, nil, nil
    return true
end

function M.isReturnTarget(target)
    return guide ~= nil and guide == target and hasRecentFocus(g_localPlayer)
end

local function actionKey(p)
    if p.layout and p.layout.open then return p.open and p.layout.close or p.layout.open end
    if p.index == CARGO_POINT then return p.open and "ads_daily_cargo_retract" or "ads_daily_cargo_extend" end
    return p.open and "ads_daily_shutter_close" or "ads_daily_shutter_open"
end

function M.getFocusTitle(player)
    if not hasRecentFocus(player) or not isPointReady(focus) then return nil end
    return g_i18n:getText(getBlockTextKey(focus) or actionKey(focus))
end

local function tile(file, column, row)
    local overlay = Overlay.new(DIR .. "images/textures/ui/" .. file .. ".dds", 0,0,0,0)
    overlay:setUVs(GuiUtils.getUVs({column*256,row*256,256,256},{512,512}))
    return overlay
end

local function pointIcon(p)
    if p.layout and p.index == CRANE then return "images/icons/workshop/workshop_symbol_light_crane.dds" end
    local offset = p.index == CARGO_POINT and 2 or p.index == WINCH and 4 or 0
    -- In motion open is the destination. At rest the arrow advertises the next action.
    local reverse = p.open ~= (p.motion ~= nil)
    local index = offset + (reverse and 2 or 1)
    glyph = glyph or {}
    if not glyph[index] then
        glyph[index] = tile(offset == 0 and "dailyShutters" or "serviceBayControls", reverse and 1 or 0, offset == 4 and 1 or 0)
    end
    return glyph[index]
end

local function movingTitle(p)
    local key
    if p.index == CARGO_POINT then key = p.open and "ads_daily_cargo_extending" or "ads_daily_cargo_retracting"
    elseif p.index == WINCH then key = p.open and "ads_sd_hook_lowering" or "ads_sd_hook_raising"
    elseif p.layout and p.index == CRANE then key = p.open and "ads_sd_crane_deploying" or "ads_sd_crane_folding"
    else key = p.open and "ads_daily_shutter_opening" or "ads_daily_shutter_closing" end
    return g_i18n:getText(key)
end

local function truckDistanceSquared(truck, px, py, pz)
    local tx, ty, tz = getWorldTranslation(truck.rootNode)
    return (tx-px)^2 + (ty-py)^2 + (tz-pz)^2
end

local function refreshNearby(player, px, py, pz)
    -- The outer range gives walking players room to enter the live range
    -- between scans. A larger change in position triggers a new scan.
    if nextNearby ~= nil and g_time < nextNearby and player == nearbyPlayer
        and (px-nearbyX)^2 + (py-nearbyY)^2 + (pz-nearbyZ)^2 < 2.25 then return end
    nearbyPlayer, nearbyX, nearbyY, nearbyZ = player, px, py, pz
    nextNearby = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
    for truck in pairs(trucks) do
        nearby[truck] = truckDistanceSquared(truck, px, py, pz) < TRUCK_SCAN_RANGE_SQUARED or nil
    end
end

function M.clearHudFocus()
    focus, focusedAt, guide = nil, nil, nil
    for i = #visible, 1, -1 do visible[i] = nil end
end

-- The caller draws this frame's points before the array is reused.
function M.collectHudPoints(player)
    if next(trucks) == nil or not usableContext(player) then
        M.clearHudFocus()
        return
    end
    local px,py,pz = getWorldTranslation(player.rootNode)
    refreshNearby(player, px, py, pz)
    if next(nearby) == nil then
        M.clearHudFocus()
        return
    end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil then
        M.clearHudFocus()
        return
    end
    focus, focusedAt, guide = nil, nil, nil
    local cx,cy,cz = getWorldTranslation(camera)
    local best, count = (ADS_ServicePointHud.getStationMarkerDiameter() * 0.5)^2, 0
    local nearestMotion, motionDistance
    for truck in pairs(nearby) do
        if truckDistanceSquared(truck, px, py, pz) < TRUCK_RANGE_SQUARED and canUse(truck,player) then
            for _, p in ipairs(truck[SPEC].points) do
                local reachable, previewOnly = getPointReach(p,px,py,pz)
                if reachable or previewOnly then
                    local ready, moving = isPointReady(p)
                    local distance = (ready or moving) and aim(p,camera,cx,cy,cz)
                    if distance then
                        count = count+1
                        visible[count] = p
                        p.motion, p.blockText = nil, nil
                        p.previewOnly = previewOnly or nil
                        if moving and reachable then
                            local time = truck:getAnimationTime(p.name)
                            p.motion = math.max(0, math.min(1, p.open and time or 1 - time))
                            if not motionDistance or distance < motionDistance then
                                nearestMotion, motionDistance = p, distance
                            end
                        elseif reachable and distance <= best then best,focus = distance,p end
                    end
                end
            end
        end
    end
    local title
    if focus then
        focusedAt = g_time
        local blocked
        blocked, guide = getBlockTextKey(focus)
        title = g_i18n:getText(actionKey(focus))
        focus.blockText = blocked and g_i18n:getText(blocked) or nil
        local id = player.hands.spec_hands.pickUpActionEventId
        g_inputBinding:setActionEventActive(id, true)
        g_inputBinding:setActionEventText(id, focus.blockText or title)
    end
    for i = 1, count do
        local p = visible[i]
        p.title = p == focus and title or not focus and p == nearestMotion and movingTitle(p) or nil
        p.guided = not p.previewOnly and p == guide and p.motion == nil
        p.icon = not p.previewOnly and pointIcon(p) or nil
    end
    for i = #visible, count + 1, -1 do visible[i] = nil end
    if count > 0 then return visible, focus, nearestMotion end
end

function listener:draw()
    if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.collectsShutters then return end
    local points, selected, moving = M.collectHudPoints(g_localPlayer)
    if points ~= nil then ADS_ServicePointHud.drawStationMarkers(points, selected, moving) end
end

function listener:deleteMap()
    if glyph then
        for _, icon in pairs(glyph) do icon:delete() end
    end
    glyph, focus, focusedAt, guide = nil, nil, nil, nil
    trucks, visible, nearby = {}, {}, {}
    nearbyPlayer, nextNearby = nil, nil
end

-- Only client trucks enter the draw registry in onRegistered.
addModEventListener(listener)
