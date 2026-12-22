-- Daily running gear. Native SpeedRotatingParts spins the shafts. These
-- client-only linkages follow the final wheel poses, including MP interpolation.
-- Chassis meshes use local +Z along each link, with the origin at its fixed end.
ADS_DailyChassis = ADS_DailyChassis or {}
local M = ADS_DailyChassis
local SPEC = "spec_" .. g_currentModName .. ".adsDailyChassis"
local AXLE_Y = 0.43315

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Wheels, specializations)
end

function M.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", M)
    SpecializationUtil.registerEventListener(vehicleType, "onPostUpdate", M)
end

-- Cache the rest attachment in the moving part's space before wheel travel.
-- The original up vector keeps near-vertical shocks from flipping at full travel.
local function addLink(links, root, name, target, x, y, z)
    local node = getChild(root, name)
    local px, py, pz = getTranslation(node)
    local ux, uy, uz = localDirectionToLocal(node, root, 0, 1, 0)
    local tx, ty, tz = localToLocal(root, target, x, y, z)
    links[#links + 1] = {
        node = node, target = target, x = px, y = py, z = pz,
        ux = ux, uy = uy, uz = uz, tx = tx, ty = ty, tz = tz,
        length = math.sqrt((x-px)^2 + (y-py)^2 + (z-pz)^2)
    }
end

local function updateLinks(links, root)
    for i = 1, #links do
        local link = links[i]
        local x, y, z = localToLocal(link.target, root, link.tx, link.ty, link.tz)
        x, y, z = x - link.x, y - link.y, z - link.z
        local length = math.sqrt(x*x + y*y + z*z)
        setDirection(link.node, x/length, y/length, z/length, link.ux, link.uy, link.uz)
        setScale(link.node, 1, 1, length / link.length)
    end
end

local function makeSide(vehicle, spec, suffix, sign)
    local root = spec.root
    local side = {
        front = I3DUtil.indexToObject(vehicle.components, "wheelF" .. suffix .. "Repr", vehicle.i3dMappings),
        rear = I3DUtil.indexToObject(vehicle.components, "wheelR" .. suffix, vehicle.i3dMappings),
        knuckle = getChild(root, "knuckle" .. suffix),
        frontLeaf = getChild(root, "leafFront" .. suffix),
        backLeaf = getChild(root, "leafBack" .. suffix),
        links = {}
    }
    side.x = getTranslation(side.knuckle)
    -- Order matters. The lower wishbone carries the lower damper eye.
    addLink(side.links, root, "lower" .. suffix, side.knuckle, sign * 0.686, 0.3665, 0)
    addLink(side.links, root, "upper" .. suffix, side.knuckle, sign * 0.680, 0.5265, 0)
    addLink(side.links, root, "drive" .. suffix, side.knuckle, sign * 0.748, AXLE_Y, 0)
    addLink(side.links, root, "tie" .. suffix, side.knuckle, sign * 0.660, 0.478, 0.110)
    addLink(side.links, root, "shock" .. suffix, getChild(root, "lower" .. suffix), sign * 0.49, 0.406, -0.15)
    addLink(spec.links, root, "rearShock" .. suffix, spec.axle, sign * 0.294, 0.389, -3.892)
    addLink(spec.links, root, "drop" .. suffix, spec.axle, sign * 0.545, 0.417, -4.11)
    return side
end

function M:onLoad()
    if not self.isClient or ADS_Utils.isHeadlessServer() then return end
    local spec = self[SPEC]
    spec.root = I3DUtil.indexToObject(self.components, "chassisMotion", self.i3dMappings)
    spec.axle = getChild(spec.root, "liveAxle")
    spec.links = {}
    spec.left = makeSide(self, spec, "L", 1)
    spec.right = makeSide(self, spec, "R", -1)
    addLink(spec.links, spec.root, "aftProp", spec.axle, 0, AXLE_Y, -3.463)
end

local function updateFront(side, root)
    local _, y = getTranslation(side.front)
    local _, steer = getRotation(side.front)
    if side.y == y and side.steer == steer then return end
    side.y, side.steer = y, steer
    setTranslation(side.knuckle, side.x, y, 0)
    setRotation(side.knuckle, 0, steer, 0)
    updateLinks(side.links, root)
end

local function updateLeaves(side, spec, offset, roll)
    -- The split is hidden under the U-bolts. Both halves follow the saddle
    -- while the spring eyes remain at the height of the frame hangers.
    local x, y, z = localToLocal(spec.axle, spec.root, offset, 0.55 - AXLE_Y, 0)
    local angle = math.atan2(y - 0.55, 0.676)
    setTranslation(side.frontLeaf, x, y, z)
    setTranslation(side.backLeaf, x, y, z)
    setRotation(side.frontLeaf, angle, 0, roll)
    setRotation(side.backLeaf, -angle, 0, roll)
end

-- Wheel travel is visual and frame-interpolated. Only recompute changed
-- linkages on nearby clients. No independent suspension state is replicated.
function M:onPostUpdate()
    local spec = self[SPEC]
    if spec.root == nil or self.currentUpdateDistance > 80 then return end
    updateFront(spec.left, spec.root)
    updateFront(spec.right, spec.root)
    -- Rear travel is on the drive nodes, not the steering representatives.
    local _, left = getTranslation(spec.left.rear)
    local _, right = getTranslation(spec.right.rear)
    if left == spec.lastLeft and right == spec.lastRight then return end
    spec.lastLeft, spec.lastRight = left, right
    local roll = math.atan2(left - right, 1.713)
    setTranslation(spec.axle, 0, AXLE_Y + (left + right) * 0.5, -3.78)
    setRotation(spec.axle, 0, 0, roll)
    updateLeaves(spec.left, spec, 0.482, roll)
    updateLeaves(spec.right, spec, -0.482, roll)
    updateLinks(spec.links, spec.root)
end
