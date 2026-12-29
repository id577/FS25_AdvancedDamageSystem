"""Verify the decoded masks for the tachometer, gauge arcs and light strip."""

from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
# A lit arc fades only at its own separators, including the eight-row loader panel.
for texture, width, layouts in (("dashboardGlow", 512, range(1, 8)), ("loaderDashboardGlow", 128, (8,))):
    with Image.open(ROOT / f"images/textures/ui/{texture}.dds") as atlas:
        assert atlas.size == (width, 512)
        alpha = np.asarray(atlas)[:, :, 3]
    y = (np.arange(512) + 0.5) * 232 / 512 - 6
    for index, rows in enumerate(layouts):
        strip = alpha[:, index * 72:(index + 1) * 72]
        pitch = 220 / rows
        edge = np.abs(y - np.rint(y / pitch) * pitch)
        inside = (y > 0) & (y < 220) & (edge > 10)
        col = np.rint((188 - np.sqrt(180.25**2 - (110 - y)**2)) * 256 / 188 - 0.5).astype(int)
        assert strip[inside, col[inside]].min() > 235
        assert strip[edge < 0.5].max() < 10
        assert strip[:, [0, -1]].max() < 10

with Image.open(ROOT / "images/textures/ui/loaderSectorPanel.dds") as atlas:
    # The five pressure ranges share a circular rim. The last tile contains
    # only the movable red index, centred on the needle pivot.
    assert atlas.size == (1024, 512)
    panel = np.asarray(atlas)
    yy, xx = np.ogrid[:192, :192]
    radius = np.hypot(xx - 95.5, yy - 95.5)
    for tile in range(5):
        x, y = 416 + tile % 3 * 200, 8 + tile // 3 * 200
        mask = panel[y:y+192, x:x+192, 3]
        assert mask[radius < 92].min() > 240 and mask[radius > 97].max() < 10
    mark = panel[208:400, 816:1008]
    assert mark[20, 96, 0] > 220 and mark[20, 96, 1] < 100 and mark[20, 96, 3] > 240
    assert mark[36:, :, 3].max() < 10

with Image.open(ROOT / "images/textures/ui/loaderLampPanel.dds") as atlas:
    # Sample both sides of the 85% and 95% marks on the 210-degree pump dial.
    assert atlas.size == (1024, 512)
    panel = np.asarray(atlas)
    # The 1980-84 plate has short vertical ribs above and below the tachometer.
    for y in (14, 218):
        row = round(y * 512 / 232 - 0.5)
        for x in (99, 104.2, 109.4):
            col = 384 + round(x * 384 / 188 - 0.5)
            rib = panel[row-4:row+5, col-5:col+6, 0].mean(axis=0)
            assert rib.max() - rib.min() > 30
    face = panel[8:264, 768:1024]
    for ratio, colour in ((0.03, (142, 181, 9)), (0.84, (142, 181, 9)),
                          (0.86, (234, 159, 36)), (0.94, (234, 159, 36)), (0.96, (221, 65, 46))):
        angle = np.radians(210 * (ratio - 0.5))
        x = round(127.5 + 111.4 * np.sin(angle))
        y = round(127.5 - 111.4 * np.cos(angle))
        assert np.allclose(face[y, x, :3], colour, atol=10) and face[y, x, 3] > 240

with Image.open(ROOT / "images/textures/ui/loaderBarsPanel.dds") as atlas:
    # Five recessed windows and the pump's amber segments share one atlas.
    assert atlas.size == (512, 512)
    panel = np.asarray(atlas)
    for row, cx in enumerate((57, 39.5, 36, 46, 71)):
        x = round(cx * 320 / 188 - 0.5)
        y = round((37 + row * 44) * 512 / 232 - 0.5)
        well = panel[y-7:y+7, x-30:x+30]
        assert well[:, :, 3].min() > 240 and well[:, :, 0].mean() < 12
    for lit in range(11):
        lights = panel[lit * 20 + 5, 389:446:6]
        assert np.array_equal(lights[:, 0] > 220, np.arange(10) < lit)
        stripe = panel[lit * 20 + 17, [435, 440, 444], :3]
        assert np.allclose(stripe, [(117, 142, 76), (255, 180, 59), (217, 83, 64)], atol=16)

with Image.open(ROOT / "images/textures/ui/loaderLcdPanel.dds") as atlas:
    # Each recessed LCD has a raised lip above it. Day and backlit pressure
    # strips in adjacent columns must light the same cells at every step.
    assert atlas.size == (1024, 512)
    panel = np.asarray(atlas)
    for mid in (88, 44, 0, -44, -88):
        x = round((188 - np.sqrt(152**2 - (mid - 7)**2)) * 320 / 188 - 0.5)
        y = round((116 - mid + 9) * 512 / 232 - 0.5)
        assert panel[y-10:y+10, x-32:x+32, 0].mean() < 25
        assert panel[y-26:y-14, x-32:x+32, 0].mean(axis=1).max() > 65
    cells = np.rint(17.25 + 10.4 * np.arange(10)).astype(int)
    for lit in range(11):
        for column in (768, 896):
            strip = panel[lit*34:(lit+1)*34, column:column+128]
            assert np.array_equal(strip[15, cells, 0] < 60, np.arange(10) < lit)
            assert (strip[14, 8, 0] > 220) == (column == 896)
            assert np.allclose(strip[25, [95, 103, 112], :3], [(123, 132, 87), (181, 118, 23), (172, 53, 33)], atol=20)

with Image.open(ROOT / "images/textures/ui/loaderNumericPanel.dds") as atlas:
    # Six separate recesses follow the same arc as the five-window passive LCD.
    assert atlas.size == (512, 512)
    panel = np.asarray(atlas)[:, :320]
    for row in range(6):
        mid = 6 + (row + 0.5) * 220 / 6
        x = round((188 - np.sqrt(152**2 - (116 - mid)**2)) * 320 / 188)
        y = round(mid * 512 / 232)
        profile = panel[:, x-14:x+14, 0].mean(axis=1)
        assert profile[y-39:y-32].max() > 50 and profile[y-33:y-27].min() < 5
        assert profile[y+27:y+35].max() > 50 and profile[y-14:y+14].mean() < 25

with Image.open(ROOT / "images/textures/ui/loaderInversePanel.dds") as atlas:
    # Each amber window has warm smoked glass and a raised lip above and
    # below it. A common colour LCD lens has only a separator between rows.
    assert atlas.size == (512, 512)
    panel = np.asarray(atlas)[:, :320]
    for row in range(6):
        mid = 6 + (row + 0.5) * 220 / 6
        x = round((188 - np.sqrt(152**2 - (116 - mid)**2)) * 320 / 188)
        y = round(mid * 512 / 232)
        glass = panel[y-4:y+4, x-10:x+11]
        assert glass[:, :, 3].min() > 240 and glass[:, :, 0].mean() > glass[:, :, 2].mean()
        for lip in (y - 36, y + 36):
            assert panel[lip-5:lip+6, x-10:x+11, 0].mean(axis=1).max() > 45

with Image.open(ROOT / "images/textures/ui/loaderColorPanel.dds") as atlas:
    # The seven-row display has shorter strips, each in its own dark recess.
    assert atlas.size == (512, 512)
    panel = np.asarray(atlas)[:, :320]
    for row in range(7):
        mid = 110 - (row + 0.5) * 220 / 7
        x = round((188 - np.sqrt(152**2 - (mid - 9)**2)) * 320 / 188 - 0.5)
        y = round((116 - mid + 9) * 512 / 232 - 0.5)
        profile = panel[:, x-27:x+27, 0].mean(axis=1)
        assert profile[y-5:y+6].max() < 8 and profile[y+8:y+13].max() > 35
        assert panel[y-5:y+6, x-27:x+27, 3].min() > 240

with Image.open(ROOT / "images/textures/ui/vintageGauges.dds") as atlas:
    # Celsius and Fahrenheit share a 104-degree sweep and a red mark at 100 C.
    for top in (512, 768):
        face = np.asarray(atlas)[top:top + 256, 768:1024]
        for temperature in (80, 100, 110, 120):
            angle = np.radians(104 * ((temperature - 20) / 100 - 0.5))
            x = round(128 + 104 * np.sin(angle))
            y = round(142 - 104 * np.cos(angle))
            red, green, blue, alpha = face[y, x]
            assert alpha > 220 and red > 170
            assert (green < 125) == (temperature >= 100)

with Image.open(ROOT / "images/textures/ui/registerBezels.dds") as atlas:
    bezels = np.asarray(atlas)

# The drum and LCD faces must show through every period surround.
for row in range(7):
    top = 16 + 128 * row
    for left, width in ((0, 256 if row < 5 else 216), (288, 120)):
        mask = bezels[top:top + 96, left:left + width, 3]
        # The mechanical hours suffix is painted on a solid 10 px extension.
        aperture_end = width - 24 - (40 if width == 256 else 0)
        assert not mask[24:72, 24:aperture_end].any()
        assert mask[48, :20].max() > 220 and mask[48, -20:].max() > 220
        assert mask[:20, width // 2].max() > 220 and mask[-20:, width // 2].max() > 220

# The 24 px amber cruise window needs a visible stroke on both sides
# even after four texture pixels are averaged into one HUD pixel.
glass = bezels[928:972, 288:384]
for edge in (glass[:, :4], glass[:, -4:]):
    assert edge[:, :, 3].min() > 210 and edge[:, :, 0].mean(axis=1).min() > 90

with Image.open(ROOT / "images/textures/ui/framedRpmArc.dds") as atlas:
    assert atlas.size == (512, 512)
    sectors = np.asarray(atlas)

# The first two sweeps share the green tile. The last turns red at 40°.
for left in (0, 256):
    tile = sectors[:, left:left + 256]
    row, col = np.nonzero(tile[:, :, 3])
    radius = np.hypot(col + 0.5 - 32, 400 - row - 0.5) / 2
    assert radius.min() >= 90 and radius.max() <= 107
    for angle in range(81):
        x = int(32 + 198 * np.sin(np.radians(angle)))
        y = int(400 - 198 * np.cos(np.radians(angle)))
        red, green, _, alpha = tile[y, x]
        if angle % 40 == 0:
            assert alpha < 20
        else:
            assert alpha > 220 and (red > green) == (left == 256 and angle > 40)

with Image.open(ROOT / "images/textures/ui/modernSpeedMeter.dds") as atlas:
    alpha = np.asarray(atlas.getchannel("A"))

# The tip and both directions of the trail rotate about the same dial centre.
# Even alpha 1 in an otherwise empty block can reveal a moving rectangle.
for name, x, y, width in (("tip", 256, 800, 64), ("rising", 8, 832, 224), ("falling", 248, 640, 224)):
    mask = alpha[y:y + 96, x:x + width]
    assert mask.max() > 128, f"Missing {name} light"
    assert not mask[[0, -1], :].any() and not mask[:, [0, -1]].any(), f"Visible {name} edge"
    row, col = np.nonzero(mask)
    # Two texels per HUD pixel, with the top edge 120 px above the pivot.
    radius = np.hypot((col + 0.5 - width / 2) / 2, 120 - (row + 0.5) / 2)
    assert radius.min() >= 82 and radius.max() <= 115, f"{name} leaks outside the RPM ring"

# Different slider settings must not leave a square behind the curved outline.
border = alpha[944:992, 264:448]
fill = alpha[640:688, 832:1016]
corners = alpha[704:752, 832:1016]
assert border[0, 0] < 8 and border[0, 92] > 240 and border[23, 92] == 0
assert fill[0, 0] < 8 and fill[23, 92] > 240
assert np.max(np.abs(fill.astype(int) + corners - 254)) < 10

# The 2016–20 TFT frame follows the rounded socket instead of cutting
# diagonally across its corners. Allow small BC7 errors at the AA edge.
with Image.open(ROOT / "images/textures/ui/digitalCluster.dds") as atlas:
    frame = np.asarray(atlas.getchannel("A"))[56:96, 384:512]
for corner in (frame, frame[::-1], frame[:, ::-1], frame[::-1, ::-1]):
    assert corner[0, 0] < 16 and corner[1, 2] > 170
    assert corner[0, 64] > 235 and corner[20, 0] > 235
assert frame[8:-8, 8:-8].max() < 8

# The early glass stays visible when unlit. Neither state should reveal
# the rectangular edge of a lens sprite over the adjustable backing.
for style, height, lenses in (
    ("ivory", 156, ((16, 0), (208, 2))),
    ("sector", 156, ((8, 0), (176, 1), (344, 2))),
    ("arrow", 120, ((4, 1), (132, 1), (260, 2), (388, 1))),
):
    with Image.open(ROOT / f"images/textures/ui/{style}Lights.dds") as atlas:
        lights = np.asarray(atlas)
    for row, channel in lenses:
        for left in (224, 368):
            mask = lights[row:row + height, left:left + 120, 3]
            assert mask[60, 60] > 240
            assert not mask[[0, -1], :].any() and not mask[:, [0, -1]].any()
        assert int(lights[row + 60, 428, channel]) > int(lights[row + 60, 284, channel]) + 80

# The 1985–94 switches carry their own light bars. The active colour and
# transparent margins must survive BC7 compression in each pair of sprites.
with Image.open(ROOT / "images/textures/ui/rockerLights.dds") as atlas:
    lights = np.asarray(atlas)
for slot, channel in enumerate((1, 1, 2, 1, 1, 0, 1)):
    row = 8 + slot * 72
    for left in (316, 416):
        mask = lights[row:row + 64, left:left + 88, 3]
        assert mask[32, 44] > 240
        assert not mask[[0, -1], :].any() and not mask[:, [0, -1]].any()
    assert lights[row + 48, 360, :3].max() < 60
    active = lights[row + 48, 460, :3]
    assert active.argmax() == channel and active[channel] > 200

# The 1995–2010 windows light the pictogram itself. Work lights are amber
# on the inverse LCD, green on the other two panels.
with Image.open(ROOT / "images/textures/ui/displayLights.dds") as atlas:
    lights = np.asarray(atlas)
for column, work in enumerate((1, 0, 1)):
    for slot, channel in enumerate((1, 1, 2, work, work, 0, 1)):
        row = 8 + slot * 72
        x = 472 + column * 184
        for left in (x, x + 92):
            mask = lights[row:row + 64, left:left + 88, 3]
            assert mask[32, 44] > 240
            assert not mask[[0, -1], :].any() and not mask[:, [0, -1]].any()
        assert lights[row + 14:row + 50, x + 24:x + 64, :3].max() < 110
        peak = lights[row + 14:row + 50, x + 116:x + 156, :3].max(axis=(0, 1))
        assert peak.argmax() == channel and peak[channel] > 200
