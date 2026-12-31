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
description_keys = {key}
assert ET.parse(ROOT/'translations/l10n_ru.xml').find(f'texts/text[@name="{key}"]').get('text')=='Обслуживание техники'
def check_shop_image(filename):
    if not filename or filename.startswith('$'):
        return
    path = ROOT / filename
    assert path.is_file(), filename
    if path.suffix.lower() == '.dds':
        with path.open('rb') as stream:
            header = stream.read(148)
        assert header[:4] == b'DDS ', filename
        if header[84:88] == b'DX10' and int.from_bytes(header[128:132], 'little') in (98, 99):
            # GIANTS needs channel metadata for BC7 shop overlays.
            assert header[32:36] == bytes.fromhex('d9e88a28') and header[40] in (8, 12), filename

for brand in desc.findall('brands/brand'):
    check_shop_image(brand.get('image'))

visible=0
for entry in desc.findall('storeItems/storeItem'):
    path=ROOT/entry.get('xmlFilename')
    xml=ET.parse(path)
    check_shop_image(xml.findtext("storeData/image"))
    if xml.findtext("storeData/showInStore", "true") == "true":
        descriptions = xml.findall("storeData/functions/function")
        assert descriptions, path
        for line in descriptions:
            assert line.text and line.text.startswith("$l10n_ads_"), path
            description_keys.add(line.text.removeprefix("$l10n_"))
    if xml.getroot().get('type')=='adsDailyService':
        assert path==ROOT/'objects/ivecoDaily/daily.xml'
        assert xml.findtext('storeData/category')=='cars'
    elif xml.getroot().tag=='placeable':
        if path == ROOT / 'objects/wo8/wo8.xml':
            assert xml.findtext('storeData/category') == 'generators'
            assert xml.findtext('storeData/brush/category') == 'production'
            assert xml.findtext('storeData/brush/tab') == 'generators'
        else:
            assert xml.findtext('storeData/category')=='placeableMisc'
            assert xml.findtext('storeData/brush/category')=='buildings'
    else:
        assert xml.findtext('storeData/category')==name,path
        if xml.findtext('storeData/showInStore','true')=='true': visible+=1
assert visible>10,'both consumables and hand tools belong to the new category'

for path in (ROOT / "translations").glob("l10n_*.xml"):
    seen = set()
    for entry in ET.parse(path).iter("text"):
        name_key = entry.get("name")
        if name_key in description_keys:
            assert name_key not in seen and entry.get("text", "").strip(), (path, name_key)
            seen.add(name_key)
    assert seen == description_keys, (path, description_keys - seen)

# Wall deliveries use a separate transport body but display the same product
# as construction. Mobile heaters spawn the same vehicle from either menu.
for model in ('m03', 'm15', 'm60', 'w03', 'w15', 'w60'):
    wall = model.startswith('w')
    filename = f'objects/roomHeaters/{model}{"_delivery" if wall else ""}.xml'
    vehicle = ET.parse(ROOT / filename)
    wrapper = ET.parse(ROOT / f'objects/roomHeaters/{model}{"" if wall else "_placeable"}.xml')
    if wall:
        assert vehicle.getroot().get('type') == 'adsWallHeaterDelivery'
        assert vehicle.find('heaterDelivery').get('model') == model
        assert vehicle.find('roomHeater') is None and wrapper.find('wallMount') is not None
        assert vehicle.findtext('base/supportsPickUp') == ('true' if model in ('w03', 'w15') else 'false')
        mounted = ET.parse(ROOT / wrapper.findtext('base/filename'))
        ghost = ET.parse(ROOT / f'objects/roomHeaters/{model}_ghost.i3d')
        assert ghost.find('Shapes').get('externalShapesFile') == mounted.find('Shapes').get('externalShapesFile')
        assert [node.get('name') for node in ghost.find('Scene')] == ['free', 'blocked']
        visible = [s.get('shapeId') for s in mounted.iter('Shape') if s.get('nonRenderable') != 'true']
        for variant in ghost.find('Scene'):
            assert [s.get('shapeId') for s in variant.iter('Shape')] == visible
            assert not any(s.get('static') or s.get('dynamic') for s in variant.iter('Shape'))
    else:
        assert wrapper.find('placeableVehicle/vehicle').get('xmlFilename') == filename
    for field in ('price', 'image', 'name', 'functions/function'):
        assert vehicle.findtext('storeData/' + field) == wrapper.findtext('storeData/' + field), (model, field)
    scene = ET.parse(ROOT / vehicle.findtext('base/filename')).find('Scene')
    mappings = {m.get('id'): m.get('node') for m in vehicle.findall('i3dMappings/i3dMapping')}
    if wall:
        mount = vehicle.find('heaterDelivery').get('mountPoint')
        component, child = mappings[mount].split('>')
        point = scene[int(component)][int(child)]
        assert point.tag == 'TransformGroup' and point.get('name') == 'mountPoint', model
        x, y, z = map(float, point.get('translation').split())
        assert x == z == 0 and abs(y - float(vehicle.find('base/size').get('height'))) < 0.02, model
    if wall and model != 'w03':
        trigger = vehicle.find('dynamicMount').get('triggerNode')
        assert scene[0][int(mappings[trigger].split('>')[1])].get('trigger') == 'true'
        assert scene[0].get('compound') == 'true' and scene[0].get('dynamic') == 'true'
        assert len(scene[0].findall("Shape[@compoundChild='true']")) == 12  # 3 runners, 9 blocks
    belts = [m.get('node') for m in vehicle.findall('tensionBeltObject/meshNodes/meshNode')]
    assert belts and len(belts) == len(set(belts)), model
    for belt in belts:
        component, children = mappings[belt].split('>')
        node = scene[int(component)]
        for index in children.split('|'):
            node = node[int(index)]
        assert node.tag == 'Shape' and node.get('name') == belt and node.get('nonRenderable') == 'true', (model, belt)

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
