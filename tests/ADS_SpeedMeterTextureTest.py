"""Verify the decoded masks for the tachometer, gauge arcs and light strip."""

from io import BytesIO
from pathlib import Path
from struct import pack_into, unpack_from

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
# GIANTS reads channel metadata from the reserved DDS header words.
ui = ROOT / "images/textures/ui"
for path in ui.glob("*.dds"):
    with path.open("rb") as stream:
        header = stream.read(148)
    if header[84:88] == b"DX10" and unpack_from("<I", header, 128)[0] in (98, 99):
        assert header[32:36] == bytes.fromhex("d9e88a28") and header[40] in (8, 12), path.name

# Every speedometer has one row. A missing sign or clipped range letter can
# make forward and reverse labels identical even when the digits still work.
with Image.open(ROOT / "images/textures/ui/gearLabels.dds") as atlas:
    assert atlas.size == (1024, 512)
    gear_alpha = np.asarray(atlas.getchannel("A"))
for row in range(12):
    top = 7 + row * 42
    masks = set()
    for column, char in enumerate("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-+./"):
        x = 24 + column * 25
        mask = gear_alpha[top:top+36, x-11:x+11]
        assert mask.max() > 200, (row, char)
        assert gear_alpha[top:top+36, x-12].max() < 80, (row, char)
        assert gear_alpha[top:top+36, x+11].max() < 80, (row, char)
        if char in "0123456789RNDHLMI-":
            masks.add((mask > 128).tobytes())
    assert len(masks) == len("0123456789RNDHLMI-"), row

# A row of lit dots must retain separate peaks in the compressed font.
# The E has an unbroken vertical stem and an unbroken top row in both grids.
with Image.open(ROOT / "images/textures/ui/matrixReadings.dds") as atlas:
    assert atlas.size == (256, 256)
    alpha = np.asarray(atlas.getchannel("A"))
for top, cell_w, cell_h, width, height, pitch_x, pitch_y in (
    (0, 8, 8, 3, 5, 1, 1), (16, 8, 12, 5, 9, 2, 2), (40, 8, 12, 3, 9, 1, 2),
    (64, 16, 16, 9, 13, 2, 2), (112, 8, 16, 5, 13, 1, 2),
    (144, 16, 22, 14, 20, 3, 3), (212, 11, 22, 9, 20, 2, 3),
):
    columns = 256 // cell_w
    digits = set()
    for cell in range(43):
        x = 1 + cell_w * (cell % columns)
        y = top + 1 + cell_h * (cell // columns)
        mask = alpha[y:y+height, x:x+width]
        assert mask.shape == (height, width) and mask.max() > 220
        if cell < 10:
            digits.add((mask > 180).tobytes())
        if cell == 14:
            for stem, pitch in ((mask[0], pitch_x), (mask[:, 0], pitch_y)):
                assert stem[::pitch].min() > 220
                if pitch > 1:
                    assert stem[pitch-1::pitch].max() < 165
    assert len(digits) == 10, "matrix digits must remain distinct"

# LCDs leave all tinting to the HUD. The 1995 sprayer shares one nozzle
# for pressure and flow, so slot 8 is unused. Only the colour LCD has a drum.
for style, slots in (("numeric", (*range(8), 9, 10, 11)), ("amber", range(12)), ("color", range(13))):
    with Image.open(ROOT / f"images/icons/hud/{style}Symbols.dds") as atlas:
        assert atlas.size == (256, 256)
        symbols = np.asarray(atlas)
        assert symbols[:, :, :3].min() == 255
    shapes = set()
    for slot in slots:
        x, y = slot % 4 * 64, slot // 4 * 64
        mask = symbols[y:y+64, x:x+64, 3]
        assert mask.max() == 255 and not mask[[0, -1], :].any() and not mask[:, [0, -1]].any()
        shapes.add((mask > 128).tobytes())
    assert len(shapes) == len(slots)

# Matrix symbols are white masks. Runtime tint supplies the entire warning colour.
with Image.open(ROOT / "images/icons/hud/matrixSymbols.dds") as atlas:
    assert atlas.size == (256, 256)
    symbols = np.asarray(atlas)
for top, stride, span, pitch in ((0, 12, 9, 1), (12, 20, 17, 2), (52, 24, 21, 2), (100, 36, 32, 3)):
    columns = 256 // stride
    shapes = set()
    for slot in range(22):
        if slot < 19:
            x = 1 + slot % columns * stride
            y = top + slot // columns * stride + 1
        else:
            x = 1 + {12: 0, 20: 0, 24: 60, 36: 132}[stride] + (slot - 19) * stride
            y = 245 if stride == 12 else 209
        tile = symbols[y:y+span, x:x+span]
        mask = tile[:, :, 3]
        assert (mask > 220).sum() >= 20 and tile[mask > 220, :3].min() >= 250
        if pitch > 1:
            assert mask[pitch-1::pitch].max() < 180 and mask[:, pitch-1::pitch].max() < 180
        shapes.add((mask > 220).tobytes())
    assert len(shapes) == 22, "each instrument and warning must have a distinct symbol"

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

with Image.open(ROOT / "images/textures/ui/analogGauges.dds") as atlas:
    # The 1980-84 needle rotates between four faces. Leave clear pixels on
    # both sides of each UV edge so filtering cannot pick up a nearby dial.
    assert atlas.size == (1024, 512)
    dials = np.asarray(atlas)
    needle = dials[186:326, 698:838, 3]
    assert needle[70, 70] > 240 and needle[35, 70] > 240
    assert not needle[:12].any() and not needle[-12:].any()
    assert not needle[:, :12].any() and not needle[:, -12:].any()
    # Check every coloured band against the corresponding 1971 instrument.
    for u, v, original in ((528, 16, dials[:256, :256]), (816, 16, dials[:256, 256:512]),
                           (528, 304, dials[256:, :256]), (816, 304, face)):
        for ratio in np.arange(0.025, 1, 0.05):
            angle = np.radians(210 * (ratio - 0.5))
            dx, dy = np.sin(angle), -np.cos(angle)
            old = original[round(127.5 + 111.4 * dy), round(127.5 + 111.4 * dx)]
            new = dials[v + round(95.5 + 82.7 * dy), u + round(95.5 + 82.7 * dx)]
            assert np.allclose(old, new, atol=10), (u, v, ratio, old, new)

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

# Check the actual clipped area, not just the centre pixel. The fuel and DEF
# windows share UVs. Narrow early tubes, float gauges and LCDs differ in width.
for style in ("ivory", "sector", "lamps", "four", "bars", "lcd", "numeric", "amber", "color", "matrix", "framed", "modern"):
    with Image.open(ROOT / f"images/textures/ui/{style}SpeedMeter.dds") as atlas:
        alpha = np.asarray(atlas.getchannel("A"))
    width = 72 if style in ("ivory", "sector", "lamps", "four", "bars") else 32
    half = 5 if style in ("ivory", "sector") else 8
    inset = round((9 - half) * width / 18)
    for left in ((752,) if width == 72 else (752, 792)):
        # 3 HUD pixels at either end of the 130 px glass / 496 texel sprite.
        socket = alpha[531:1005, left+inset:left+width-inset]
        assert socket.min() > 240, f"{style} glass exposes a hole in the panel"

with Image.open(ROOT / "images/textures/ui/modernSpeedMeter.dds") as atlas:
    alpha = np.asarray(atlas.getchannel("A"))

# CLAAS draws the empty track underneath a tintable mask. Check each segment
# independently so a shifted atlas frame cannot light the wrong end of a bar.
with Image.open(ROOT / "images/textures/ui/claasGauges.dds") as atlas:
    segments = np.asarray(atlas.getchannel("A"))
    for frame in range(10):
        x, y = 8 + frame % 3 * 160, 136 + frame // 3 * 24
        cells = segments[y:y + 12, x:x + 144].reshape(12, 9, 16)
        lit = (cells > 127).sum(axis=(0, 2)) > 96
        assert np.array_equal(lit, np.arange(9) < (frame or 9)), ("CLAAS segments", frame)

# Case IH crops each bar to whole steps. The coloured and warning strips
# must cover the same increasing staircase as the unlit track.
with Image.open(ROOT / "images/textures/ui/caseIHGauges.dds") as atlas:
    gauges = np.asarray(atlas)
    track, normal, alert = (gauges[y:y + 24, 8:152] for y in (136, 168, 200))
    steps = track[:, :, 3] > 127
    assert np.all(np.diff(steps.reshape(24, 12, 12).sum(axis=(0, 2))) > 0)
    for strip in (normal, alert):
        assert np.array_equal(steps, strip[:, :, 3] > 127)
    assert alert[steps, :3].min() > 240
    assert normal[20, 5:108:12, 2].min() > 240 and normal[20, 113::12, 0].min() > 240

# The three Case IH overlays rotate around the lower left of each crop.
# Sample every blue step at its centre so a mirrored sweep cannot go unnoticed.
with Image.open(ROOT / "images/textures/ui/caseIHSpeedMeter.dds") as atlas:
    pixels = np.asarray(atlas)
    for x, y, count in ((22, 757, 20), (222, 757, 20), (22, 997, 10)):
        angles = np.deg2rad(2 + 4 * np.arange(count))
        cols = (x + 1.5 * 104 * np.sin(angles)).astype(int)
        rows = (y - 1.5 * 104 * np.cos(angles)).astype(int)
        cells = pixels[rows, cols]
        assert cells[:, 3].min() > 225 and cells[:, 2].min() > 215, ("Case IH sweep", x, y)

# New Holland crops the smooth gradient and the warning mask to the same
# fraction, then draws a separate white pointer at the fill edge.
with Image.open(ROOT / "images/textures/ui/newHollandGauges.dds") as atlas:
    gauges = np.asarray(atlas)
    track, normal, alert = (gauges[y:y + 16, 8:152] for y in (136, 164, 192))
    assert np.array_equal(normal[:, :, 3], alert[:, :, 3])
    assert track[8, 1:-1, 3].min() > 230 and normal[8, 3:-3, 3].min() > 230
    assert normal[3, 72, 0] > normal[12, 72, 0] and alert[8, 72, :3].min() > 240
    marker = gauges[136:160, 184:192]
    assert marker[12, 4].min() > 240 and not marker[[0, -1], :, 3].any()

# Kubota uses an orange fill with a separate white pointer and tintable warning mask.
with Image.open(ui / "kubotaGauges.dds") as atlas:
    gauges = np.asarray(atlas)
    track, normal, alert = (gauges[y:y + 16, 8:152] for y in (136, 164, 192))
    assert np.array_equal(normal[:, :, 3], alert[:, :, 3])
    assert track[8, 3:-3, 3].min() > 230 and normal[8, 3:-3, 3].min() > 230
    assert normal[8, 72, 0] > 230 and normal[8, 72, 2] < 75 and alert[8, 72, :3].min() > 240
    assert gauges[148, 188].min() > 240

# JCB crops each slanted segment on a whole 16-pixel pitch, even for warnings.
with Image.open(ui / "jcbGauges.dds") as atlas:
    gauges = np.asarray(atlas)
    track, normal, alert = (gauges[y:y + 16, 8:152] for y in (136, 164, 192))
    for strip in (track, normal, alert):
        cells = strip[:, :, 3].reshape(16, 9, 16) > 127
        assert cells[8, :, 7].all() and not cells[8, :, 15].any()
        assert (cells[2].argmax(axis=1) > cells[13].argmax(axis=1)).all()
    assert normal[8, 7::16, 0].min() > 230 and normal[8, 7::16, 2].max() < 65
    assert alert[8, 7::16, :3].min() > 230

# Deutz-Fahr uses ascending steps and identical silhouettes for the warning and live bars.
with Image.open(ui / "deutzFahrGauges.dds") as atlas:
    gauges = np.asarray(atlas)
    track, normal, alert = (gauges[y:y + 22, 8:248] for y in (136, 176, 216))
    heights = (track[:, 9::24, 3] > 127).sum(axis=0)
    assert len(heights) == 10 and (np.diff(heights) > 0).all()
    for strip in (normal, alert):
        assert np.array_equal(track[:, :, 3] > 127, strip[:, :, 3] > 127)
    assert normal[-3, 9::24, 1].min() > 190 and alert[-3, 9::24, :3].min() > 230

# Valtra crops its normal and warning strips at whole-cell boundaries.
with Image.open(ROOT / "images/textures/ui/valtraGauges.dds") as atlas:
    gauges = np.asarray(atlas)
    track, normal, alert = (gauges[y:y + 16, 8:200] for y in (136, 164, 192))
    for strip in (normal, alert):
        assert np.array_equal(track[:, :, 3], strip[:, :, 3])
        assert strip[8, 4::12, :3].min() > 230
    assert track[8, 4::12, 3].min() > 240 and track[8, 10::12, 3].max() < 15

# The Valtra sweep spans 27 + 27 + 13 white cells. Check their centres
# and intervening gaps on the compressed atlas, including both seams.
with Image.open(ROOT / "images/textures/ui/valtraSpeedMeter.dds") as atlas:
    sweep = np.asarray(atlas)
    for x, y, count in ((22, 757, 27), (222, 757, 27), (22, 997, 13)):
        angles = np.radians(np.arange(2 * count) * 1.5)
        rows = np.floor(y - 153 * np.cos(angles)).astype(int)
        cols = np.floor(x + 153 * np.sin(angles)).astype(int)
        samples = sweep[rows, cols]
        assert samples[1::2].min() > 235 and samples[::2, 3].max() < 70

# Unused LCD positions contain the same dim strokes as inactive segments.
# Keep the masks white under alpha to avoid dark speckles at antialiased edges.
for brand in ("valtra", "masseyFerguson"):
    with Image.open(ui / f"{brand}SpeedMeter.dds") as atlas:
        pixels = np.asarray(atlas)
    for digit, lit in enumerate(("abcdef", "bc", "abdeg", "abcdg", "bcfg", "acdfg",
                                 "acdefg", "abc", "abcdefg", "abcdfg", "")):
        x, y = (694 + digit % 5 * 62, 640 + digit // 5 * 88) if lit else (818, 816)
        cell = pixels[y:y + 80, x:x + 48]
        assert cell[:, :, :3].min() >= 245
        strokes = cell[[4, 22, 58, 76, 58, 22, 40], [25, 44, 42, 23, 4, 6, 24], 3]
        for segment, opacity in zip("abcdefg", strokes):
            assert (opacity > 240 if segment in lit else 18 <= opacity <= 32), (brand, digit, segment)

# The JCB badge loses only the lower right corner. The fuel column retains 18 cells.
with Image.open(ui / "jcbSpeedMeter.dds") as atlas:
    pixels = np.asarray(atlas)
    # All three sweeps reuse a 16-cell sector. The final eight cells on
    # the static dial must stay orange and red even at maximum RPM.
    angles = np.deg2rad(272.5 + 5 * np.arange(16))
    sweep = pixels[(1020 + 126.25 * np.sin(angles)).astype(int), (660 + 126.25 * np.cos(angles)).astype(int)]
    assert sweep[:, 0].min() > 230 and sweep[:, 1].min() > 160 and sweep[:, 2].max() < 65
    assert sweep[:, 3].min() > 230
    # Leading blanks for both fixed-width readouts sit beside the moving arc.
    assert not pixels[828:908, 868:918, 3].any() and not pixels[828:908, 940:1002, 3].any()
    angles = np.deg2rad(152.5 + 5 * np.arange(48))
    radius = 101 * 512 / 232
    track = pixels[(256 + radius * np.sin(angles)).astype(int), (768 + radius * np.cos(angles)).astype(int)]
    assert track[:40, 0].max() < 100 and track[40:, 0].min() > 220
    assert track[40:44, 1].min() > 100 and track[44:, 1].max() < 90
    badge = pixels[520:624, 632:736]
    assert badge[52, 52, 0] > 230 and badge[52, 52, 2] < 70
    assert badge[12, 92, 3] > 230 and badge[92, 12, 3] > 230 and badge[98, 98, 3] < 20
    fuel_cells = pixels[770:1000, 486, 3] > 127
    assert np.count_nonzero(fuel_cells[1:] & ~fuel_cells[:-1]) == 18

# The gear outline must stay closed and clear of the speed digits.
with Image.open(ui / "deutzFahrSpeedMeter.dds") as atlas:
    pixels = np.asarray(atlas)
    badge = pixels[520:624, 632:736]
    assert badge[10:-10, 7, 1].min() > 175 and badge[10:-10, -8, 1].min() > 175
    assert badge[12:-12, 14:-14, 1].max() < 90
    fuel_cells = pixels[770:1000, 486, 3] > 127
    assert np.count_nonzero(fuel_cells[1:] & ~fuel_cells[:-1]) == 18

# Read the seven segment centres after BC7 compression. The leading blank
# retains a faint eight, and every live digit must keep the same footprint.
with Image.open(ui / "kubotaSpeedMeter.dds") as atlas:
    pixels = np.asarray(atlas)
    segments = ((2, -35), (21, -18), (19, 18), (-2, 35), (-21, 18), (-19, -18), (0, 0))
    for i, pattern in enumerate(("abcdef", "bc", "abdeg", "abcdg", "bcfg", "acdfg",
                                 "acdefg", "abc", "abcdefg", "abcdfg", "")):
        x, y = 680 + i % 5 * 73, 680 + i // 5 * 88
        for letter, (dx, dy) in zip("abcdefg", segments):
            sample = pixels[y + dy, x + dx]
            assert sample[1] < 80 and (sample[3] > 230 if letter in pattern else 15 < sample[3] < 50), (i, letter)
    badge = pixels[520:624, 632:736]
    assert badge[12:-12, 7, 0].min() > 200 and badge[12:-12, -8, 0].min() > 200
    assert badge[12:-12, 14:-14, 0].max() < 115
    fuel_cells = pixels[770:1000, 486, 3] > 127
    assert np.count_nonzero(fuel_cells[1:] & ~fuel_cells[:-1]) == 18

# The MF gear badge must remain closed across both axes. The LCD glyphs
# below it must not cut into the blue background or its lower border.
with Image.open(ROOT / "images/textures/ui/masseyFergusonSpeedMeter.dds") as atlas:
    badge = np.asarray(atlas, dtype=np.int16)[520:624, 632:736]
    for strip in (badge[6:-6, 24:-24], badge[24:-24, 6:-6]):
        assert strip[:, :, 3].min() > 235
        assert (strip[:, :, 2] - strip[:, :, 0]).min() > 35

# Compare each detachable panel separately so an opaque corner cannot hide
# behind the neighbouring panel. Allow resampling and BC7 edge rounding.
for brand in ("johnDeere", "fendt", "claas", "caseIH", "newHolland", "masseyFerguson", "valtra", "deutzFahr", "kubota", "jcb"):
    with (ui / f"{brand}Dashboard.dds").open("rb") as stream:
        header = stream.read(148)
    assert header[84:88] == b"DX10" and unpack_from("<I", header, 128)[0] == 98, brand
    assert unpack_from("<I", header, 28)[0] >= 5, brand
    for original, src_box, variant, dest_box in (
        ("lightExtension", (0, 8, 136, 324), "Dashboard", (8, 480, 208, 944)),
        ("speedMeterExtensionSegmented", (0, 0, 256, 512), "Dashboard", (8, 8, 384, 472)),
        ("modernSpeedMeter", (0, 0, 504, 512), "SpeedMeter", (0, 0, 504, 512)),
        ("modernSpeedMeter", (548, 512, 556, 1024), "SpeedMeter", (548, 512, 556, 1024)),
        ("modernSpeedMeter", (560, 512, 612, 1024), "SpeedMeter", (560, 512, 612, 1024)),
    ):
        with Image.open(ROOT / f"images/textures/ui/{brand}{variant}.dds") as atlas:
            panel = atlas.getchannel("A").crop(dest_box)
        with Image.open(ROOT / f"images/textures/ui/{original}.dds") as atlas:
            template = atlas.getchannel("A").crop(src_box).resize(panel.size)
        mismatch = (np.asarray(panel) > 127) != (np.asarray(template) > 127)
        assert mismatch.sum(axis=1).max() <= 3, (brand, original, src_box, "changed branded HUD silhouette")

    # The branded face, stretched strip and cap must meet at full opacity.
    # Inspect the actual stored BC7 mip levels, since downsampling the decoded
    # base image would skip any colour and alpha changes from mip compression.
    brand_dds = (ROOT / f"images/textures/ui/{brand}SpeedMeter.dds").read_bytes()
    brand_header = bytearray(brand_dds[:148])
    assert brand_header[84:88] == b"DX10" and unpack_from("<I", brand_header, 128)[0] == 98
    brand_mip_count = unpack_from("<I", brand_header, 28)[0]
    assert brand_mip_count >= 5
    pack_into("<I", brand_header, 28, 1)
    offset = len(brand_header)
    for level in range(brand_mip_count):
        step = 1 << level
        size = 1024 // step
        byte_count = max(1, size // 4) ** 2 * 16
        pack_into("<III", brand_header, 12, size, size, byte_count)
        with Image.open(BytesIO(bytes(brand_header) + brand_dds[offset:offset + byte_count])) as mip:
            pixels = np.asarray(mip)
        offset += byte_count

        join_samples = []
        for x, y in ((504, 0), (548, 512), (556, 512), (560, 512)):
            # UV endpoints lie between texel centres at most levels. Exclude the
            # top and bottom curves from the comparison across the vertical joins.
            texel_x = x / step - 0.5
            left = int(texel_x)
            weight = texel_x - left
            rows = pixels[(y + 16) // step:(y + 496) // step]
            sample = rows[:, left] * (1 - weight) + rows[:, left + 1] * weight
            assert sample[:, 3].min() >= 245, (brand, level, x, "transparent branded panel join")
            join_samples.append(sample[:, :3])
        assert np.ptp(join_samples, axis=0).max() <= 5, (brand, level, "branded panel join colour")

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

# The shared background shows through the rounded status outline.
border = alpha[944:992, 264:448]
fill = alpha[640:688, 832:1016]
corners = alpha[704:752, 832:1016]
assert border[0, 0] < 8 and border[0, 92] > 240 and border[23, 92] == 0
assert fill[0, 0] < 8 and fill[23, 92] > 240
assert np.max(np.abs(fill.astype(int) + corners - 254)) < 10

# The warning light and its halo share a single neutral mask in each cluster.
for name, height, x, segments in (("matrixCluster", 184, 45, 4), ("digitalCluster", 216, 39, 1)):
    with Image.open(ROOT / f"images/textures/ui/{name}.dds") as atlas:
        lamp = np.asarray(atlas)[112:112+height, 392:488]
    bright = lamp[:, x, 3] > 240
    assert np.count_nonzero(bright[1:] & ~bright[:-1]) == segments
    assert lamp[bright, x, :3].min() > 245
    assert 10 < lamp[48, x+18, 3] < 160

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
    ("square", 120, ((4, 1), (132, 1), (260, 2), (388, 1))),
    ("arrow", 120, ((4, 1), (132, 1), (260, 2), (388, 1))),
):
    with Image.open(ROOT / f"images/textures/ui/{style}Lights.dds") as atlas:
        lights = np.asarray(atlas)
    for row, channel in lenses:
        for left in (224, 368):
            mask = lights[row:row + height, left:left + 120, 3]
            # Match the backing cutout in newVintageLights at three texels per HUD pixel.
            half = {"ivory": 8, "sector": 9, "square": 10, "arrow": 10}[style] * 3
            assert mask[60-half:60+half, 60-half:60+half].min() > 240
            assert not mask[[0, -1], :].any() and not mask[:, [0, -1]].any()
        # The 1971-84 lenses carry pale symbols at the centre. Sample the glass above them.
        sample_y = row + (36 if style in ("square", "arrow") else 60)
        assert int(lights[sample_y, 428, channel]) > int(lights[sample_y, 284, channel]) + 80

# The 1985–94 switches carry their own light bars. The active colour and
# transparent margins must survive BC7 compression in each pair of sprites.
with Image.open(ROOT / "images/textures/ui/rockerLights.dds") as atlas:
    assert atlas.size == (1024, 512)
    lights = np.asarray(atlas)
for x, y, count in ((520, 8, 2), (728, 8, 3), (520, 128, 4)):
    for i in range(count):
        cx = x + 54 + 84 * i
        assert lights[y + 22:y + 86, cx - 32:cx + 32, 3].min() > 240
# The first LCD has one continuous amber rim for each of the five layouts.
for x, y, w, h in ((520, 248, 192, 108), (728, 248, 276, 108), (8, 368, 270, 81),
                   (520, 368, 189, 132), (724, 368, 189, 132)):
    window = lights[y:y+h, x:x+w]
    assert window[10:-10, 10:-10, 3].min() > 240
    assert (window[:13, 16:-16, 0].max(axis=0) > 140).all()
for slot, channel in enumerate((1, 1, 2, 1, 1, 0, 1)):
    row = 8 + slot * 72
    for left in (316, 416):
        mask = lights[row:row + 64, left:left + 88, 3]
        assert mask[8:56, 12:76].min() > 240
        assert not mask[[0, -1], :].any() and not mask[:, [0, -1]].any()
    assert lights[row + 48, 360, :3].max() < 60
    active = lights[row + 48, 460, :3]
    assert active.argmax() == channel and active[channel] > 200

# The 1995–2010 windows light the pictogram itself. Work lights are amber
# on the inverse LCD, green on the other two panels.
with Image.open(ROOT / "images/textures/ui/displayLights.dds") as atlas:
    lights = np.asarray(atlas)
assert lights.shape[:2] == (1024, 1024)
for x, y, w, h in ((8, 520, 192, 108), (212, 520, 276, 108), (500, 520, 360, 108),
                   (8, 640, 252, 176), (272, 640, 252, 176)):
    window = lights[y:y+h, x:x+w]
    assert window[13:-13, 13:-13, 3].min() > 240
    assert (window[10:13, 16:-16, 0].max(axis=0) > 140).all()
# Amber separators sit between symbols, including the centred pair on the five-lamp strip.
for x, y, count in ((540, 640, 2), (744, 640, 3), (8, 832, 4), (384, 832, 5), (656, 832, 6)):
    pitch = 84 if count <= 4 else 76
    for row, columns in enumerate((count,) if count <= 4 else (3, count - 3)):
        cy = y + 12 + pitch // 2 + row * pitch
        start = x + 12 + (pitch // 2 if row and columns == 2 else 0)
        for col in range(1, columns):
            cx = start + pitch * col
            assert lights[cy, cx-2:cx+1, 0].max() > 115
            assert lights[cy, cx-pitch//2, 0] < 60
# The colour LCD keeps its oil symbol in every layout.
for x, y, w, h in ((544, 756, 172, 68), (728, 756, 224, 68), (8, 364, 189, 132), (212, 364, 189, 132)):
    window = lights[y:y+h, x:x+w]
    assert window[10:-10, 10:-10, 3].min() > 240
    assert (window[:8, 12:-12, 2].max(axis=0) > 85).all()
for column, work in enumerate((1, 0, 1)):
    for slot, channel in enumerate((1, 1, 2, work, work, 0, 1)):
        row = 8 + slot * 72
        x = 472 + column * 184
        for left in (x, x + 92):
            mask = lights[row:row + 64, left:left + 88, 3]
            assert mask[8:56, 12:76].min() > 240
            assert not mask[[0, -1], :].any() and not mask[:, [0, -1]].any()
        assert lights[row + 14:row + 50, x + 24:x + 64, :3].max() < 110
        peak = lights[row + 14:row + 50, x + 116:x + 156, :3].max(axis=(0, 1))
        assert peak.argmax() == channel and peak[channel] > 200
