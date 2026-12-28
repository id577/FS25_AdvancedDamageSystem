-- Real canister/pallet valuation, dealer catalog, registration and authoritative sale.
dofile("scripts/ADS_Units.lua")
g_currentModName, g_currentModDirectory = "ADS_TEST", "/mod/"
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
MathUtil = {round = function(v) return math.floor(v + 0.5) end,
    vector2Length = function(x,z) return math.sqrt(x*x+z*z) end,
    vector3Length = function(x,y,z) return math.sqrt(x*x+y*y+z*z) end}
AdvancedDamageSystem = {WORKSHOP = {DEALER = "dealer"}, PART_TYPES = {},
    sanitizeNumber = function(v, fallback, minimum) return math.max(tonumber(v) or fallback, minimum) end}
VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 2}
FillType = {UNKNOWN = 0}
StoreItemUtil = {}
function getWorldTranslation(node) return node.x,node.y,node.z end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
local prices = {motorOil = {LIZARD = 4.5, ORIGINAL = 7.5, PREMIUM = 10.5},
    transmissionHydraulicOil = {LIZARD = 5, ORIGINAL = 8.5, PREMIUM = 12},
    coolant = {LIZARD = 3.9, ORIGINAL = 6.5, PREMIUM = 9}}
ADS_Maintenance = {getFluidPricePerLiter = function(key,quality) return prices[key][quality] end}
local names,indices = {},{}
for _, prefix in ipairs({"ADS_MOTOR_OIL", "ADS_UTTO_OIL", "ADS_COOLANT"}) do
    for _, quality in ipairs({"LIZARD","ORIGINAL","PREMIUM"}) do
        names[#names+1]=prefix.."_"..quality; indices[names[#names]]=#names
    end
end
indices.ADS_USED_OIL,indices.ADS_USED_COOLANT=10,11
g_fillTypeManager = {getFillTypeNameByIndex = function(_,index) return names[index] end,
    getFillTypeIndexByName = function(_,name) return indices[name] end}
g_i18n = {hasText = function() return false end,getText = function(_,key) return key end,
    formatMoney = function(_,value) return tostring(value) end}
g_storeManager = {getItemByXMLFilename = function(_,filename) return {xmlFilename = filename} end}
local payment = 0
ADS_Workshop = {getSiteType = function() return "dealer" end,isSiteAccessibleToFarm = function() return true end,
    isVehicleInSellingPoint = function() return false end,
    changeFarmBalance = function(_,value) payment=payment+value; return true end}
local playerPosition = {x=51,y=0,z=0}
g_localPlayer = {farmId=1,getPosition=function() return playerPosition.x,0,0 end,getIsInVehicle=function() return false end}
g_currentMission = {placeableSystem={placeables={{spec_workshop={sellingPoint={sellTriggerNode={x=0,y=0,z=0}}}}}},
    accessHandler={canPlayerAccess=function(_,object) return object.access~=false end},connectionsToPlayer={},showBlinkingWarning=function() end}
g_server = {}
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
dofile("scripts/core/ADS_PartsShop.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/core/ADS_Inventory.lua")
local C,P,S,O,F=ADS_Canisters,ADS_ConsumablePack,ADS_PartsShop,ADS_OilBarrels,ADS_UsedFluids
local PACK,MATERIAL="spec_ADS_TEST.adsConsumablePack","spec_ADS_TEST.adsServiceMaterial"
local nextId=0
local function object(item,size,quality)
    nextId=nextId+1
    return {uniqueId=tostring(nextId),customEnvironment="ADS_TEST",isServer=true,propertyState=VehiclePropertyState.OWNED,
        configFileName="/mod/objects/canister/items/"..item..(size==30 and "30" or "")..".xml",
        configurations={fillUnit=quality},rootNode={x=50,y=0,z=0},[MATERIAL]={remainingCost=0,isNewMaterial=false},
        getOwnerFarmId=function(self) return self.farmId or 1 end,
        getName=function() return item..size end,getImageFilename=function() return item..size..".dds" end,
        delete=function(self) self.isDeleted=true; ADS_ServiceMaterial.onDelete(self) end}
end
local function canister(item,prefix,size,quality,ratio)
    local v=object(item,size,quality)
    local name=prefix.."_"..C.QUALITY_BY_FILL_UNIT_CONFIG[quality]
    v.liters=size*(ratio or 1)
    v.getFillUnitFillType=function() return indices[name] end
    v.getFillUnitFillLevel=function(self) return self.liters end
    v.getFillUnitCapacity=function() return size end
    return v
end
local function pallet(item,size,quality,count)
    local v=object(item,size,quality)
    v[PACK]={looseItemFilename=v.configFileName,litersPerItem=size,isPallet=true,remainingCount=count,
        grades={{slots={}}},state={}}
    v.configFileName="/mod/objects/canister/pallets/"..item..size..".xml"
    return v
end
for _, fluid in ipairs({{"motorOil","ADS_MOTOR_OIL"},{"uttoOil","ADS_UTTO_OIL"},{"coolant","ADS_COOLANT"}}) do
    for _, size in ipairs({10,30}) do
        for quality=1,3 do
            local single=canister(fluid[1],fluid[2],size,quality)
            local full=S.getResaleInfo(single)
            local unit=C.getShopPrice({xmlFilename=single.configFileName},single.configurations)
            assert(full.value==S.getResidualValue(unit,1,1),"full canister uses its exact retail price")
            assert(ADS_ServiceMaterial.getSellPrice(single,function() return -1 end)==full.value,"native sale agrees with the dealer quote")
            for _, fraction in ipairs({0,.25,.5,.75,1}) do
                single.liters=size*fraction
                assert(S.getResaleInfo(single).value==S.getResidualValue(unit*fraction,1,1),"fluid is valued linearly by remaining litres")
            end
            local cargo=pallet(fluid[1],size,quality,3)
            assert(S.getResaleInfo(cargo).value==S.getResidualValue(unit,1,3),"pallet counts only its remaining canisters")
            assert(P.getSellPrice(cargo,function() error("shared resale must be used") end)==S.getResaleInfo(cargo).value)
            cargo[PACK].remainingCount=1
            assert(S.getResaleInfo(cargo).value==full.value,"last canister has the same price on and off the carrier")
            cargo[PACK].extractionPending=true
            assert(S.getResaleInfo(cargo)==nil,"in-flight extraction is not sellable")
            cargo[PACK].extractionPending=false; cargo[PACK].remainingCount=0
            assert(S.getResaleInfo(cargo)==nil,"empty pallets retain their disposal action")
            local client=canister(fluid[1],fluid[2],size,quality)
            client.isServer=false
            ADS_ServiceMaterial.onLoadFinished(client)
            assert(O.pallets[client],"clients register loose canisters for the dealer catalog")
            ADS_ServiceMaterial.onDelete(client)
            assert(O.pallets[client]==nil,"canister deletion clears the catalog registry")
        end
    end
end
local loose=canister("motorOil","ADS_MOTOR_OIL",30,2,.5)
local cargo=pallet("coolant",30,2,2)
O.pallets={[loose]=true,[cargo]=true}
local dialog
ADS_DisposalDialog={show=function(data) dialog=data end}
F.showActionDialog(loose)
assert(dialog and #dialog.items==2,"calling the dealer lists both loose canisters and their pallets")
for _, row in ipairs(dialog.items) do
    local fluid=row.object==loose and "motorOil" or "coolant"
    assert(row.icon=="/mod/images/icons/service/consumables/"..fluid..".dds","catalog shows the inventory icon of the fluid")
    assert(row.name:find("ads_ws_quality_original",1,true),"catalog names the fluid quality")
    assert(row.detail~="","catalog shows the actual litres being sold")
end
-- Legacy 10 l vehicle names already include quality, both loose and on pallets.
local previousRegistry,previousText=O.pallets,g_i18n.getText
local premium=canister("motorOil","ADS_MOTOR_OIL",10,3)
local premiumPallet=pallet("motorOil",10,3,6)
premium.getName=function() return "Motor Oil Canister (Premium)" end
premiumPallet.getName=premium.getName
g_i18n.getText=function(self,key)
    return key=="ads_ws_quality_premium" and "Premium" or previousText(self,key)
end
O.pallets={[premium]=true,[premiumPallet]=true}
F.showActionDialog(premium)
assert(#dialog.items==2)
for _,row in ipairs(dialog.items) do
    assert(row.name==(row.object==premium and "Motor Oil Canister (Premium)" or "Motor Oil Canister (Premium) x6"),
        "catalog must not append a second localized quality to a configured canister name")
end
O.pallets,g_i18n.getText=previousRegistry,previousText
-- Native diesel has no quality tier. Its row is built even when opening
-- the catalog from a neighbouring oil canister, including after a refresh.
do
    local diesel=object("FC",20)
    diesel.configFileName="/mod/objects/dieselCan20/dieselCan20.xml"
    names[12],indices.DIESEL,FillType.DIESEL="DIESEL",12,12
    diesel.getFillUnitFirstSupportedFillType=function() return FillType.DIESEL end
    diesel.getFillUnitFillType=function(self) return self.liters>0 and FillType.DIESEL or FillType.UNKNOWN end
    diesel.getFillUnitFillLevel=function(self) return self.liters end
    diesel.getFillUnitCapacity=function() return 20 end
    local getItem=g_storeManager.getItemByXMLFilename
    function g_storeManager:getItemByXMLFilename(filename)
        if filename==diesel.configFileName then return {xmlFilename=filename,price=60} end
        return getItem(self,filename)
    end
    O.pallets={[diesel]=true,[loose]=true}
    for _,liters in ipairs({20,0}) do
        diesel.liters=liters
        for _,anchor in ipairs({diesel,loose}) do
            dialog=nil
            F.showActionDialog(anchor)
            assert(dialog and dialog.anchor==anchor)
            for _,rows in ipairs({dialog.items,dialog.getItems()}) do
                assert(#rows==2)
                local can,oil=rows[1],rows[2]
                if can.object~=diesel then can,oil=oil,can end
                assert(can.object==diesel and can.name=="FC20" and can.detail==liters..".0 / 20.0 ads_ws_liters_unit")
                assert(oil.object==loose and oil.name:find("ads_ws_quality_original",1,true))
            end
        end
    end
    O.pallets,g_storeManager.getItemByXMLFilename=previousRegistry,getItem
end
local quote=F.getPickupQuote(loose,{loose,cargo})
loose.liters=15.0833334
local precise=F.getPickupQuote(loose,{loose,cargo})
loose.liters=15.083333015441894 -- the same fill level serialized as float32
assert(F.getQuoteSignature(F.getPickupQuote(loose,{loose,cargo}))==F.getQuoteSignature(precise),
    "server and client agree at a floating-point money rounding boundary")
loose.liters=15
local signature=F.getQuoteSignature(quote)
loose.liters=14.99
assert(not F.pickupServer(loose,nil,signature,{loose,cargo}),"even a small volume change invalidates a confirmed quote")
loose.liters=15
cargo[PACK].remainingCount=1
assert(not F.pickupServer(loose,nil,signature,{loose,cargo}),"removing a pallet canister invalidates the quote")
cargo[PACK].remainingCount=2
loose.farmId=2
assert(not F.pickupServer(loose,nil,signature,{loose,cargo}),"another farm cannot sell the canister")
loose.farmId=1
assert(F.pickupServer(loose,nil,signature,{loose,cargo}),"confirmed canister collection settles")
assert(payment==quote.total and loose.isDeleted and cargo.isDeleted,"one payment removes exactly the selected goods")
assert(not F.pickupServer(loose,nil,signature,{loose,cargo}),"a duplicate sale cannot pay twice")
local preview=canister("motorOil","ADS_MOTOR_OIL",30,2)
preview.propertyState=VehiclePropertyState.SHOP_CONFIG
ADS_ServiceMaterial.onLoadFinished(preview)
assert(not O.pallets[preview] and S.getResaleInfo(preview)==nil,"shop previews cannot be sold")
-- Tri-wall parts pallet: canisters stored inside are parked, yet the pallet sale
-- values them like loose ones (real valuation), so the pallet, which goes only
-- with everything inside, can be sold. A canister in a player's hands stays
-- unsellable. A stored item without a known price is listed at 0 instead of
-- silently blocking the sale.
do
    local parked, slots = {}, {}
    local isParked = C.isParked
    C.isParked = function(vehicle) return parked[vehicle] == true end
    local triwall = object("triWallPallet", 0, 1)
    triwall.configFileName = "/mod/objects/triWallPallet/triWallPallet.xml"
    triwall.getSellPrice = function() return 100 end
    ADS_TriWallPallet = {isPallet = function(vehicle) return vehicle == triwall end}
    ADS_VehicleToolBox = {
        getSlots = function(vehicle) if vehicle == triwall then return slots, 24 end return {}, 0 end,
        getUsedCount = function(vehicle)
            local used = 0
            if vehicle == triwall then for _, item in pairs(slots) do if not item.isDeleted then used = used + 1 end end end
            return used, 24
        end,
        getStoredContainer = function(item) for _, stored in pairs(slots) do if stored == item then return triwall end end end,
        removeStoredItemServer = function(item)
            for slot, stored in pairs(slots) do if stored == item then slots[slot] = nil end end
            return true
        end,
    }
    local stored = canister("motorOil", "ADS_MOTOR_OIL", 30, 2, .5)
    parked[stored], slots[3] = true, stored
    assert(S.getResaleInfo(stored) == nil, "a parked canister has no resale value of its own")
    local value = S.getResaleInfo(stored, true)
    assert(value ~= nil and value.value == S.getResidualValue(C.getShopPrice({xmlFilename = stored.configFileName},
        stored.configurations) * .5, 1, 1), "a stored canister is valued by its remaining litres")
    local held = canister("motorOil", "ADS_MOTOR_OIL", 30, 2)
    parked[held] = true
    O.pallets = {[held] = true}
    local contents = F.getPickupQuote(triwall)
    assert(contents ~= nil and contents.triWall == triwall, "the pallet is offered with its canister")
    assert(#contents.parts == 1 and contents.parts[1] == stored, "the stored canister is in the quote, the held one is not")
    F.showActionDialog(triwall)
    assert(dialog.selectAll and #dialog.items == 2, "the pallet and its canister start in the cart")
    local selection = {}
    for _, row in ipairs(dialog.items) do selection[#selection + 1] = row.object end
    local selected = F.getPickupQuote(triwall, selection)
    assert(selected ~= nil and selected.triWall == triwall, "selecting every row sells the pallet with its canister")
    -- A stored canister without a known price goes along at 0.
    local unpriced = canister("motorOil", "ADS_MOTOR_OIL", 10, 1)
    parked[unpriced], slots[14] = true, unpriced
    local oilPrices = prices.motorOil
    prices.motorOil = {ORIGINAL = oilPrices.ORIGINAL, PREMIUM = oilPrices.PREMIUM}
    assert(S.getResaleInfo(unpriced, true) == nil, "no price is known for this canister")
    local withUnpriced = F.getPickupQuote(triwall)
    assert(#withUnpriced.parts == 2 and withUnpriced.triWall == triwall, "an unpriced item does not block the pallet")
    F.showActionDialog(triwall)
    assert(#dialog.items == 3, "the unpriced item is listed")
    selection = {}
    for _, row in ipairs(dialog.items) do
        selection[#selection + 1] = row.object
        if row.object == unpriced then assert(row.price == "0" and row.icon == ADS_Inventory.getItemIcon(unpriced), "listed at 0") end
    end
    local paid = payment
    local final = F.getPickupQuote(triwall, selection)
    assert(final ~= nil and final.total == withUnpriced.total, "the unpriced item adds nothing")
    assert(F.pickupServer(triwall, nil, F.getQuoteSignature(final), selection), "the pallet sale settles")
    assert(payment - paid == final.total, "one payment for the pallet and its contents")
    assert(stored.isDeleted and unpriced.isDeleted and triwall.isDeleted and not held.isDeleted,
        "the pallet and everything inside are sold, the held canister is not")
    prices.motorOil = oilPrices
    -- Another farm's canister inside keeps the pallet, but its own parts still sell.
    triwall = object("triWallPallet", 0, 1)
    triwall.getSellPrice = function() return 100 end
    local own, foreign = canister("coolant", "ADS_COOLANT", 10, 2), canister("coolant", "ADS_COOLANT", 10, 2)
    foreign.farmId = 2
    parked[own], parked[foreign] = true, true
    slots = {[1] = own, [2] = foreign}
    local partial = F.getPickupQuote(triwall)
    assert(partial ~= nil and partial.triWall == nil and #partial.parts == 1 and partial.parts[1] == own,
        "a foreign part keeps the pallet out of the sale instead of blocking it")
    C.isParked, ADS_TriWallPallet, ADS_VehicleToolBox, O.pallets = isParked, nil, nil, {}
end
-- A canister with waste is emptied at the waste rate and stays with the player.
do
    local can = canister("motorOil", "ADS_MOTOR_OIL", 30, 2, .5)
    ToolType = {UNDEFINED = 0}
    names[10], names[11] = "ADS_USED_OIL", "ADS_USED_COOLANT"
    can.startFillTypeIndex = indices.ADS_MOTOR_OIL_ORIGINAL
    can.getFillUnitFillType = function(self) return self.liters > 0 and indices.ADS_USED_COOLANT or FillType.UNKNOWN end
    can.getFillUnitFirstSupportedFillType = function() return indices.ADS_MOTOR_OIL_ORIGINAL end
    can.getFillUnits = function() return {{}} end
    can.addFillUnitFillLevel = function(self, _, _, delta)
        self.liters = self.liters + delta
        return delta
    end
    O.pallets = {[can] = true}
    assert(C.isWasteCanister(can) and not F.isPart(can) and F.getPartAction(can) == nil)
    local oldParked = C.isParked
    C.isParked = function(item) return item == can end
    assert(ADS_Inventory.getSellQuote(can) == nil and not ADS_Inventory.canSell(can, 1),
        "a stored waste canister cannot be handed over separately from its pallet")
    C.isParked = oldParked
    assert(ADS_Inventory.canSell(can, 1), "the canister can be handed over after unpacking")
    local action = F.getPalletAction(can)
    assert(action ~= nil)
    local isDelivery = action == F.ACTION_DELIVER
    local quote = (isDelivery and F.getDeliveryQuote or F.getPickupQuote)(can)
    assert(#quote.parts == 0 and #quote.pallets == 1 and quote.lines[1].drums[1].stream == "coolant"
        and quote.lines[1].drums[1].liters == 15 and quote.total ~= 0)
    F.showActionDialog(can)
    assert(#dialog.items == 1 and dialog.items[1].kind == "fluids")
    local paid = payment
    assert((isDelivery and F.deliverServer or F.pickupServer)(can, nil, F.getQuoteSignature(quote), {can}))
    assert(payment - paid == quote.total and can.liters == 0 and not can.isDeleted)
    assert(F.isPart(can), "the emptied canister is an ordinary one again")
    O.pallets = {}
end
-- Inventory uses the actual server slot, including pre-existing cargo that
-- could not be packed through the current interactive size limits.
do
    dofile("scripts/items/ADS_TriWallPallet.lua")
    dofile("scripts/items/ADS_FieldServiceSkid.lua")
    dofile("scripts/items/ADS_VehicleToolBox.lua")
    local I, B = ADS_Inventory, ADS_VehicleToolBox
    ADS_CanisterEvent = {broadcastParkState = function() end}
    C.applyParkLocal = function() end -- no engine physics or rendering here
    local triwall = object("triWallPallet", 0, 1)
    triwall.configFileName = "/mod/objects/triWallPallet/triWallPallet.xml"
    triwall["spec_ADS_TEST.adsTriWallPallet"] = {sides = {{}, {}}}
    local tractor = object("tractor", 0, 1)
    tractor.spec_AdvancedDamageSystem, tractor.spec_motorized = {}, {}
    tractor.getIsADSExcluded = function(self) return self.excluded == true end
    local skid = object("fieldServiceSkid", 0, 1)
    skid["spec_ADS_TEST.adsFieldServiceSkid"] = {}
    local can = canister("motorOil", "ADS_MOTOR_OIL", 30, 2, .5)
    can.getSellPrice = function(self) return ADS_ServiceMaterial.getSellPrice(self, function() return -1 end) end
    local paid = 0
    g_currentMission.addMoney = function(_, amount) paid = paid + amount end
    local function confirm(offer)
        return I.sellItemServer(can, 1, nil, true, offer and offer.signature, g_localPlayer)
    end
    local function expectOffer(previous)
        local sold, offer = confirm(previous)
        assert(not sold and offer and offer.payout == 45 and paid == 0 and not can.isDeleted)
        assert(previous == nil or offer.signature ~= previous.signature)
        return offer
    end
    local function blocked(offer)
        assert(not I.canSell(can, 1, g_localPlayer) and I.getSellQuote(can, g_localPlayer) == nil)
        local sold, revised = confirm(offer)
        assert(not sold and not revised and paid == 0 and not can.isDeleted)
    end
    local ground = expectOffer()
    assert(C.parkStoredServer(can))
    blocked(ground) -- parked without a known container
    assert(C.clearStoredServer(can))
    assert(B.storeItemServer(triwall, 3, can))
    local onPallet = expectOffer(ground)
    g_currentMission.vehicleSystem = {vehicles = {can}}
    local locate, lookups = B.getStoredContainer, 0
    B.getStoredContainer = function(item)
        lookups = lookups + 1
        return locate(item)
    end
    local row = I.collectItems(1, g_localPlayer).consumables[1]
    B.getStoredContainer = locate
    assert(lookups == 1, "resolve the container once per inventory row")
    assert(row.canSell and row.sellPrice == 45 and row.location == I.LOCATION.PARTS_PALLET)
    assert(F.getPickupQuote(triwall, {can}).total == onPallet.payout)
    local getSlots = B.getSlots
    B.getSlots = function() return {}, 24 end
    blocked(onPallet) -- stale reverse link without a matching slot
    B.getSlots = getSlots
    triwall.farmId = 2
    blocked(onPallet)
    triwall.farmId, triwall.access = 1, false
    blocked(onPallet)
    assert(not I.collectItems(1, g_localPlayer).consumables[1].canSell)
    triwall.access = true
    assert(B.removeStoredItemServer(can, false, {0, 0, 0, 0}))
    expectOffer(onPallet)
    assert(B.getItemKind(can, skid) == B.KIND.CANISTER and B.storeItemServer(skid, 3, can))
    local inLocker = expectOffer(onPallet)
    assert(B.removeStoredItemServer(can, true))
    assert(B.storeItemServer(tractor, 3, can))
    local inBox = expectOffer(inLocker)
    tractor.excluded = true
    blocked(inBox)
    tractor.excluded = false
    tractor.markedForDeletion = true
    blocked(inBox)
    tractor.markedForDeletion = false
    assert(B.removeStoredItemServer(can, true) and B.storeItemServer(tractor, 1, can))
    local moved = expectOffer(inBox)
    local remove = B.removeStoredItemServer
    B.removeStoredItemServer = function() return false end
    assert(not confirm(moved) and paid == 0 and not can.isDeleted and B.getSlotItem(tractor, 1) == can)
    B.removeStoredItemServer = remove
    assert(confirm(moved) and paid == 45 and can.isDeleted and not C.isParked(can))
    assert(not B.isSlotOccupied(tractor, 1) and not confirm(moved) and paid == 45)

    can = canister("motorOil", "ADS_MOTOR_OIL", 10, 2, .5)
    local loosePrice = I.getSellQuote(can).payout
    assert(B.getItemKind(can, triwall) == B.KIND.CANISTER and B.storeItemServer(triwall, 2, can))
    local _, offer = confirm()
    assert(offer.payout == loosePrice and loosePrice > 0)
    can.getFillUnitFirstSupportedFillType = function() return indices.ADS_MOTOR_OIL_ORIGINAL end
    local fresh = can.getFillUnitFillType
    can.getFillUnitFillType = function() return indices.ADS_USED_OIL end
    paid = 0
    assert(C.isWasteCanister(can))
    blocked(offer)
    can.getFillUnitFillType = fresh
    assert(confirm(offer) and paid == loosePrice and can.isDeleted and not B.isSlotOccupied(triwall, 2))
end
print("ADS_CanisterResaleTest: PASS")
