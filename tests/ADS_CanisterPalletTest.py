"""Verify the actual shop-to-pallet-to-loose-canister asset/configuration chain."""
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
registered = [e.get('xmlFilename') for e in ET.parse(ROOT/'modDesc.xml').findall('storeItems/storeItem')]
for item, fill_type in [('motorOil','ADS_MOTOR_OIL'), ('uttoOil','ADS_UTTO_OIL'), ('hydraulicOil','ADS_HYDRAULIC_OIL'), ('gearOil','ADS_GEAR_OIL'), ('coolant','ADS_COOLANT')]:
    for liters, max_count in [(10,8), (30,4)]:
        suffix = '30' if liters == 30 else ''
        buy_path = f'objects/canister/multipurchase/buy_{item}{suffix}.xml'
        loose_path = f'objects/canister/items/{item}{suffix}.xml'
        pallet_path = f'objects/canister/pallets/{item}{liters}.xml'
        for path in [buy_path, loose_path, pallet_path]:
            assert registered.count(path) == 1, path
        buy, loose, pallet = [ET.parse(ROOT/path).getroot() for path in [buy_path,loose_path,pallet_path]]
        assert buy.get('type') == 'adsGreasePurchase'
        assert buy.findtext('storeData/showInStore') == 'true'
        assert loose.findtext('storeData/showInStore') == pallet.findtext('storeData/showInStore') == 'false'
        assert len(buy.findall('multipleItemPurchase/itemPositions/itemPosition')) == 1, 'one loose item or one carrier per purchase'
        assert len(buy.findall('adsGreasePurchase')) == 1, 'a single authoritative amount selector'
        selected = [e.get('filename') for e in buy.findall('adsGreasePurchase/item')]
        amounts = [e.get('name') for e in buy.findall('multipleItemPurchaseAmountConfigurations/multipleItemPurchaseAmountConfiguration')]
        assert amounts == [str(i) for i in range(1,max_count+1)]
        assert selected == [loose_path] + [pallet_path]*(max_count-1), 'amount one is loose; 2+ use the matching size pallet'
        assert pallet.get('type') == 'adsConsumablePack'
        pack = pallet.find('adsConsumablePack')
        assert pack.get('looseItemFilename') == loose_path
        assert pack.get('litersPerItem') == str(liters)
        assert pallet.findtext('base/supportsPickUp') == 'true', 'native carrying is allowed within the shared mass limit'
        assert [e.get('name') for e in pallet.findall('multipleItemPurchaseAmountConfigurations/multipleItemPurchaseAmountConfiguration')] == amounts
        assert len(pack.findall('grade/slot')) == max_count
        assert not pallet.findall('fillUnit/fillUnitConfigurations/fillUnitConfiguration/fillUnits/fillUnit'), 'a carrier has no usable bulk fluid'
        for document in [buy, loose, pallet]:
            qualities = document.findall('fillUnit/fillUnitConfigurations/fillUnitConfiguration')
            assert [e.get('name') for e in qualities] == ['$l10n_ads_ws_quality_'+tier for tier in ['lizard','original','premium']]
            assert qualities[1].get('isDefault') == 'true'
        for tier, config in zip(['LIZARD','ORIGINAL','PREMIUM'], loose.findall('fillUnit/fillUnitConfigurations/fillUnitConfiguration')):
            unit = config.find('fillUnits/fillUnit')
            assert unit.get('synchronizeFullFillLevel') == 'true', 'dealer prices use the same full native fill value on server and client'
            assert unit.get('capacity') == unit.get('startFillLevel') == str(liters)
            assert unit.get('startFillType') == unit.get('fillTypes') == fill_type+'_'+tier
        model = ET.parse(ROOT/pallet.findtext('base/filename'))
        actor = model.find('Scene/Shape')
        assert actor is not None, 'TensionBelts.objectOverlapCallback rejects a TransformGroup component before reading cargo meshes'
        assert actor.get('dynamic') == 'true' and actor.get('compound') == 'true'
        assert actor.get('shapeId') == '1', 'the pallet deck is the physical component, matching working parts pallets'
        assert int(actor.get('collisionFilterGroup', '255'), 0) & (1 << 16), 'PlayerTargeter filters the component actor, not just its child colliders'
        assert int(actor.get('collisionFilterMask', '255'), 0) & (1 << 16), 'the component retains normal vehicle collisions'
        slots = actor.findall('TransformGroup[@name="stacks"]/TransformGroup')
        assert len(slots) == max_count
        for slot in slots:
            assert slot[0].tag == 'ReferenceNode'
            assert slot[1].get('compoundChild') == 'true'
            assert not any(e.get('dynamic') == 'true' for e in slot.iter()), 'fixed cargo has no independent bodies'
        if liters == 10:
            loose_model = ET.parse(ROOT/loose.findtext('base/filename'))
            refs = {e.get('fileId'):e.get('filename') for e in model.findall('Files/File')}
            visuals = {refs[slot[0].get('referenceId')] for slot in slots}
            assert len(visuals) == 1
            cargo = ET.parse((ROOT/pallet.findtext('base/filename')).parent/visuals.pop())
            single = loose_model.find('Scene/Shape')[1]
            assert single[1].get('name') == 'canisterBeltHull', 'the belt contour must remain outside the LOD switch'
            for visual in (single, cargo.find('Scene/TransformGroup')[0]):
                assert visual[0].get('name') == 'labels', 'quality selection must survive distance changes'
                lod = visual.find('TransformGroup[@lodDistance]')
                distances = [float(d) for d in lod.get('lodDistance').split()]
                assert distances[0] == 0 and distances == sorted(set(distances))
                assert len(lod) == len(distances) == len({mesh.get('shapeId') for mesh in lod}) >= 2
                assert len({mesh.get('materialIds') for mesh in lod}) == 1, 'fluid and cap must keep their colors'
        else:
            loose_model = ET.parse(ROOT/loose.findtext('base/filename'))
            belt = loose_model.find('Scene/Shape/ReferenceNode[@name="canisterBeltHull"]')
            assert belt is not None, 'loose canister uses a dedicated belt contour reference'
            refs = {e.get('fileId'):e.get('filename') for e in loose_model.findall('Files/File')}
            assert refs[belt.get('referenceId')] == 'canister30BeltHull.i3d'
            assert any(e.get('filename') == '../canister30BeltHull.i3d' for e in model.findall('Files/File')), 'pallet uses the same simplified contour'

print('ADS_CanisterPalletTest: PASS (ten shop entries, all amounts/qualities, fixed cargo and full extracted volumes)')
