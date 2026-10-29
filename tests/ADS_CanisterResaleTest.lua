-- Real canister/pallet valuation, dealer catalog, registration and authoritative sale.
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
    accessHandler={canPlayerAccess=function(_,object) return object.access~=false end},connectionsToPlayer={}}
g_server = {}
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
dofile("scripts/core/ADS_PartsShop.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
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
    assert(row.icon==row.object:getImageFilename(),"catalog uses the new store image")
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
print("ADS_CanisterResaleTest: PASS")
