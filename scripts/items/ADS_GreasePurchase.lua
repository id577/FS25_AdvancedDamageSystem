-- ==========================================================
--  ADS_GreasePurchase: one shop entry whose amount picks the item file.
--  Used by grease cartridges (objects/greaseCartridge/buy_greaseCartridge.xml)
--  and drum pallets (objects/oilBarrel/buy_<fluid>.xml).
--  Chain oil (objects/chainService/buy_chainOil.xml) selects a 500 ml
--  bottle or a box of 5 or 10 bottles.
--  Canisters use the same selector: one loose item, or one fixed-cargo pallet
--  whose remaining count follows the amount configuration (10 l and 30 l).
--
--  The vanilla multi-purchase item spawns its item once per amount
--  configuration id. Here every amount configuration spawns exactly one item
--  (one item position) and picks the item file instead: 1 = a loose
--  cartridge, 5 = a half box, 10 = a full box; 1-2 drums = one euro pallet,
--  3-4 drums = double pallet. The quality (fillUnit configuration) and the
--  amount configuration are handed to the spawned item by the vanilla code,
--  so all item files keep the same quality order. The shop price is set by
--  ADS_Canisters (configuration name = cartridge / drum count).
-- ==========================================================

ADS_GreasePurchase = {}

function ADS_GreasePurchase.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(MultipleItemPurchase, specializations)
end

function ADS_GreasePurchase.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_GreasePurchase")
    schema:register(XMLValueType.STRING, "vehicle.adsGreasePurchase.item(?)#filename",
        "Item spawned for the amount configuration with the same index")
    schema:setXMLSpecializationType()
end

function ADS_GreasePurchase.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_GreasePurchase)
end

--- Item file of the given amount configuration id, or nil.
function ADS_GreasePurchase.getItemFilename(xmlFile, configId)
    local filename = nil
    for index, key in xmlFile:iterator("vehicle.adsGreasePurchase.item") do
        if index == configId then
            filename = xmlFile:getValue(key .. "#filename")
            break
        end
    end
    return filename
end

-- Runs after MultipleItemPurchase:onLoad (parent specialization) and before
-- onPreLoadFinished, where the vanilla code spawns the item.
function ADS_GreasePurchase:onLoad(savegame)
    local purchase = self.spec_multipleItemPurchase
    if purchase == nil then
        return
    end
    local configId = self.configurations ~= nil and self.configurations["multipleItemPurchaseAmount"] or 1
    local filename = ADS_GreasePurchase.getItemFilename(self.xmlFile, configId)
    if filename ~= nil then
        purchase.itemFilename = Utils.getFilename(filename, self.baseDirectory)
    end
end
