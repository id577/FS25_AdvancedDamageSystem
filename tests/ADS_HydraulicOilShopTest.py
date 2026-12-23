"""Hydraulic oil (HVLP 46) shop wiring against the real assets: fill types, every
fluid list that must accept the drums, drum label/paint nodes that
ADS_OilBarrels.setLabels selects by name, hand proxy mappings used by
ADS_Canisters.FLUIDS, store registration and the texts in all languages.
Pure Python: python tests/ADS_HydraulicOilShopTest.py"""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
TIERS = ('LIZARD', 'ORIGINAL', 'PREMIUM')
HVLP = ['ADS_HYDRAULIC_OIL_' + tier for tier in TIERS]


def parse(path):
    return ET.parse(ROOT / path).getroot()


# Fill types: three tiers, separate from the UTTO ones.
fill_types = {e.get('name'): e for e in parse('objects/canister/ads_fillTypes.xml').findall('fillTypes/fillType')}
for name in HVLP:
    assert name in fill_types, name
    assert fill_types[name].get('isPalletType') == 'true', name
prices = [float(fill_types[name].find('economy').get('pricePerLiter')) for name in HVLP]
assert prices == sorted(prices) and len(set(prices)) == 3, 'tier prices rise Lizard < Original < Premium'

# Every drum carrier accepts HVLP: an empty pallet takes any drum back from the trolley.
carriers = ['objects/oilDispenser/oilDispenser.xml', 'objects/drumTrolley/drumTrolley.xml'] + [
    f'objects/oilBarrel/{prefix}{fluid}{suffix}.xml'
    for fluid in ('motorOil', 'uttoOil', 'hydraulicOil', 'coolant')
    for prefix, suffix in (('buy_', ''), ('', ''), ('', 'Small'))]
for path in carriers:
    units = parse(path).findall('.//fillUnits/fillUnit')
    assert units, path
    for unit in units:
        types = unit.get('fillTypes').split()
        assert all(name in types for name in HVLP), path
for suffix in ('', 'Small'):
    pallet = parse(f'objects/oilBarrel/hydraulicOil{suffix}.xml')
    configs = pallet.findall('.//fillUnitConfigurations/fillUnitConfiguration')
    starts = [{u.get('startFillType') for u in c.findall('fillUnits/fillUnit')} for c in configs]
    assert starts == [{name} for name in HVLP], f'hydraulicOil{suffix}: one start fill type per quality'
    places = len(pallet.findall('adsBarrelPallet/barrel'))
    assert all(len(c.findall('fillUnits/fillUnit')) == places for c in configs), f'hydraulicOil{suffix}: one fill unit per drum'

# Drum nodes: setLabels shows "..._label_<key>" and "..._drum_<fluid>" for the key
# built from LABEL_PREFIXES, so the names must follow that rule exactly.
dispenser = (ROOT / 'scripts/items/ADS_OilDispenser.lua').read_text(encoding='utf-8')
assert '{ prefix = "ADS_HYDRAULIC_OIL_", key = "hydraulic_oil_" }' in dispenser
for path, drum_prefix in (('objects/oilBarrel/oilBarrelDrum.i3d', 'barrel_drum_'),
                          ('objects/oilDispenser/oilDispenserDrum.i3d', 'tr_drum_')):
    i3d = parse(path)
    files = {f.get('fileId'): f.get('filename') for f in i3d.findall('Files/File')}
    materials = {m.get('materialId'): m for m in i3d.findall('Materials/Material')}
    shapes = {s.get('name'): s for s in i3d.iter('Shape')}
    node_ids = [e.get('nodeId') for e in i3d.iter() if e.get('nodeId') is not None]
    assert len(node_ids) == len(set(node_ids)), path + ': unique node ids'
    assert len(materials) == len(i3d.findall('Materials/Material')), path + ': unique material ids'
    assert shapes[drum_prefix + 'hydraulic_oil'].get('visibility') == 'false', path
    for tier in TIERS:
        label = shapes['barrel_label_hydraulic_oil_' + tier.lower()]
        assert label.get('visibility') == 'false', path
        texture = materials[label.get('materialIds')].find('Texture')
        filename = files[texture.get('fileId')]
        assert filename.endswith(f'label_barrel_hydraulic_oil_{tier.lower()}.dds'), (path, filename)
        assert (ROOT / path).parent.joinpath(filename).resolve().is_file(), filename

# Hand proxies: ADS_Canisters.FLUIDS names i3dMapping ids of the hand tool XMLs.
canisters = (ROOT / 'scripts/items/ADS_Canisters.lua').read_text(encoding='utf-8')
for tier in TIERS:
    entry = re.search(r'ADS_HYDRAULIC_OIL_%s = \{ consumableKey = "hydraulicOil", tier = "%s", '
                      r'bodyNode = "bodyHydraulic", labelNode = "labelHydraulic%s" \}' % (tier, tier, tier.title()),
                      canisters)
    assert entry, tier


def resolve(i3d_path, index_path):
    """Follows an i3dMapping "0>a|b|c" through the scene, entering references."""
    scene = parse(i3d_path).find('Scene')
    node = list(scene)[0]
    path = index_path.split('>', 1)[1]
    for step in [int(s) for s in path.split('|')] if path else []:
        children = [c for c in node if c.tag in ('Shape', 'TransformGroup', 'ReferenceNode')]
        node = children[step]
        if node.tag == 'ReferenceNode':
            files = {f.get('fileId'): f.get('filename') for f in parse(i3d_path).findall('Files/File')}
            i3d_path = str(Path(i3d_path).parent / files[node.get('referenceId')])
            node = list(parse(i3d_path).find('Scene'))[0]
    return node, i3d_path


for hand, expected in (('objects/canister/canisterHand.xml', {'bodyHydraulic': 'bodyHydraulic'}),
                       ('objects/canister/canister30HydraulicHand.xml', {'bodyHydraulic': 'canister30HydraulicBody'})):
    xml = parse(hand)
    i3d = xml.findtext('base/filename')
    mappings = {m.get('id'): m.get('node') for m in xml.findall('i3dMappings/i3dMapping')}
    for tier in TIERS:
        expected['labelHydraulic' + tier.title()] = 'labelHydraulic' + tier.title()
    for mapping_id, name in expected.items():
        node, _ = resolve(i3d, mappings[mapping_id])
        assert node.get('name') == name or (node.tag == 'TransformGroup' and name.endswith('Body')), \
            (hand, mapping_id, node.get('name'))

# Store registration and the shop price table entries.
registered = [e.get('xmlFilename') for e in parse('modDesc.xml').findall('storeItems/storeItem')]
for path in ['objects/canister/canister30HydraulicHand.xml', 'objects/oilBarrel/buy_hydraulicOil.xml',
             'objects/oilBarrel/hydraulicOilSmall.xml', 'objects/oilBarrel/hydraulicOil.xml',
             'objects/canister/items/hydraulicOil.xml', 'objects/canister/items/hydraulicOil30.xml',
             'objects/canister/multipurchase/buy_hydraulicOil.xml', 'objects/canister/multipurchase/buy_hydraulicOil30.xml',
             'objects/canister/pallets/hydraulicOil10.xml', 'objects/canister/pallets/hydraulicOil30.xml']:
    assert registered.count(path) == 1, path
    assert f'["{path}"]' in canisters or path.endswith('Hand.xml'), 'priced by ADS_Canisters: ' + path
    image = parse(path).findtext('storeData/image')
    assert (ROOT / image).is_file(), image
assert parse('objects/oilBarrel/buy_hydraulicOil.xml').findtext('storeData/showInStore', 'true') == 'true'

# Every text the new wiring uses exists once and non-empty in all 16 languages.
used = set()
for path in registered:
    if 'ydraulic' in path:
        # Engine texts (unit_literShort) are not ours to translate.
        used |= set(re.findall(r'\$l10n_(ads_\w+)', (ROOT / path).read_text(encoding='utf-8')))
for script in ('scripts/items/ADS_Canisters.lua', 'scripts/items/ADS_OilDispenser.lua', 'scripts/ADS_Tutorial.lua',
               'gui/dialogs/ADS_InspectionDialog.lua', 'gui/hud/ADS_Hud.lua'):
    text = (ROOT / script).read_text(encoding='utf-8')
    used |= {k for k in re.findall(r'"(ads_\w+)"', text) if 'hydraulic_oil' in k or 'shared_hydraulic' in k
             or 'transmission_oil' in k}
used |= {'ads_inspection_tip_hvlpOil_info', 'ads_inspection_tip_hvlpOil_tiers', 'ads_ws_tip_hvlpOil_topUp',
         'ads_ws_tip_hvlpOil_replace', 'ads_ws_tip_filter_effect_hydraulicOilFilter',
         'ads_ws_consumable_hydraulic_oil', 'ads_ws_consumable_hydraulic_filter'}
languages = sorted((ROOT / 'translations').glob('l10n_*.xml'))
assert len(languages) == 16
for path in languages:
    texts = {}
    for entry in ET.parse(path).findall('texts/text'):
        texts.setdefault(entry.get('name'), []).append(entry.get('text'))
    for key in used:
        assert len(texts.get(key, [])) == 1 and texts[key][0], (path.name, key)
    # Placeholders survive translation.
    for key in ('ads_tutorial_separate_hydraulic_oil_message', 'ads_hint_top_up_hydraulic_oil',
                'ads_hint_top_up_transmission_oil'):
        assert texts[key][0].count('%s') == 1, (path.name, key)

print('ADS_HydraulicOilShopTest: PASS (%d texts x %d languages)' % (len(used), len(languages)))
