"""Native category lifecycle, valid engine types and real item/localization wiring."""
from pathlib import Path
import xml.etree.ElementTree as ET
from lupa.lua51 import LuaRuntime

ROOT=Path(__file__).resolve().parents[1]
desc=ET.parse(ROOT/'modDesc.xml')
category=desc.find('storeCategories/storeCategory')
assert category is not None
name=category.get('name')
assert category.get('type') is None,'inherit the native PALLETS type instead of guessing its name'
assert category.get('insertAfter')=='pallets'
assert category.get('image')=='images/pictures/store/toolBox.dds'
assert (ROOT/category.get('image')).is_file()
key=category.get('title').removeprefix('$l10n_')
for path in (ROOT/'translations').glob('l10n_*.xml'):
    entries=ET.parse(path).findall(f'texts/text[@name="{key}"]')
    assert len(entries)==1 and entries[0].get('text'),path
assert ET.parse(ROOT/'translations/l10n_ru.xml').find(f'texts/text[@name="{key}"]').get('text')=='Обслуживание техники'
visible=0
for entry in desc.findall('storeItems/storeItem'):
    path=ROOT/entry.get('xmlFilename')
    xml=ET.parse(path)
    if xml.getroot().tag=='placeable':
        assert xml.findtext('storeData/category')=='placeableMisc'
        assert xml.findtext('storeData/brush/category')=='buildings'
    else:
        assert xml.findtext('storeData/category')==name,path
        if xml.findtext('storeData/showInStore','true')=='true': visible+=1
assert visible>10,'both consumables and hand tools belong to the new category'

lua=LuaRuntime(unpack_returned_tuples=True)
lua.globals().categoryValues=lua.table_from(category.attrib)
lua.execute('''
g_currentModName="ADS"; g_currentModDirectory="/mod/"
g_i18n={hasText=function() return false end,getText=function(_,key) return key end,
    convertText=function(_,key,env)
        assert(key=="$l10n_ads_shop_category_maintenance" and env=="ADS")
        return "Vehicle Maintenance"
    end}
dofile("scripts/items/ADS_Canisters.lua")
local loads=0
XMLFile={load=function(_,filename)
    assert(filename=="/mod/modDesc.xml")
    loads=loads+1
    return {getString=function(_,key)
        return categoryValues[key:match("#(.+)$")]
    end,delete=function() end}
end}
StoreManager={}
function StoreManager:getCategoryByName(name) return self.categoryByName[name:upper()] end
function StoreManager:addCategory(name,title,image,kind,baseDir,insertAfter)
    -- Native addCategory rejects undefined types: the previous test missed this.
    if not self.categoryTypesByName[kind:upper()] then return false end
    assert(not self.categoryByName[name:upper()],"duplicate category")
    local data={name=name:upper(),title=title,image=baseDir..image,type=kind:upper()}
    local index=#self.categories+1
    for i,existing in ipairs(self.categories) do
        if insertAfter and existing.name==insertAfter:upper() then index=i+1; break end
    end
    table.insert(self.categories,index,data)
    self.categoryByName[data.name]=data
    return true
end
function StoreManager:loadCategoryFromXML(xml,key,baseDir,customEnv,isMod)
    assert(not isMod,"runtime registration must not queue into an already consumed list")
    self:addCategory(xml:getString(key.."#name"),xml:getString(key.."#title"),
        xml:getString(key.."#image"),xml:getString(key.."#type"),baseDir,xml:getString(key.."#insertAfter"))
end
local function manager()
    return setmetatable({categories={},categoryByName={},categoryTypesByName={}}, {__index=StoreManager})
end
local function loadPallets(target,kind)
    target.categoryTypesByName[kind]=true
    local values={name="pallets",title="Pallets",image="pallet.dds",type=kind}
    local xml={getString=function(_,key) return values[key:match("#(.+)$")] end}
    target:loadCategoryFromXML(xml,"categories.category(0)","")
end
Utils={appendedFunction=function(base,after)
    return function(...) base(...); after(...) end
end,overwrittenFunction=function(base,wrapper)
    return function(self,...) return wrapper(self,base,...) end
end}
StoreItemUtil={}; EconomyManager={}; ShopConfigScreen={}; BuyVehicleData={}
g_storeManager=manager()
assert(not ADS_Canisters.registerStoreCategory() and loads==0,"wait for native categories")
ADS_Canisters.installShopHooks()
loadPallets(g_storeManager,"OBJECTS")
local data=g_storeManager:getCategoryByName(ADS_Canisters.STORE_CATEGORY_NAME)
assert(data and data.type=="OBJECTS" and data.title=="Vehicle Maintenance")
assert(data.image=="/mod/images/pictures/store/toolBox.dds")
assert(g_storeManager.categories[2]==data,"insert immediately after native pallets, before items load")
assert(ADS_Canisters.registerStoreCategory() and loads==1 and #g_storeManager.categories==2,"registration is idempotent")
-- Re-entering a mission creates the category on its fresh manager as well.
g_storeManager=manager()
loadPallets(g_storeManager,"NATIVE_OBJECT_GROUP")
assert(g_storeManager:getCategoryByName(data.name).type=="NATIVE_OBJECT_GROUP" and loads==2,"inherit actual engine type")
-- Loading the mod after base categories is also supported; no future queue pass is needed.
g_storeManager=manager()
g_storeManager.categoryTypesByName.OBJECTS=true
g_storeManager:addCategory("pallets","Pallets","pallet.dds","OBJECTS","")
assert(ADS_Canisters.registerStoreCategory() and loads==3)
assert(g_storeManager:getCategoryByName(data.name).type=="OBJECTS")
''')
print(f'ADS_StoreCategoryTest: PASS ({visible} visible items; native category lifecycle, translations and construction entries checked)')
