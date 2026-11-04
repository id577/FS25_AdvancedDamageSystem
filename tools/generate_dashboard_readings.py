"""Add hydraulic instrument icons and progress rings to ads_dashboardHud.dds.

Usage: python tools/generate_dashboard_readings.py
Dependencies: python -m pip install Pillow ispc_texcomp

The existing atlas is BC7 with mipmaps. Only compressed blocks in the reserved
bottom-right region are replaced; all other atlas blocks and the DDS header
are preserved. Coordinates match ADS_Hud.DASHBOARD_RING and the atlas XML.
"""
from pathlib import Path
import math
import struct

from PIL import Image, ImageDraw
import ispc_texcomp

ROOT = Path(__file__).resolve().parents[1]
ATLAS = ROOT / "images/icons/hud/ads_dashboardHud.dds"
SCALE = 4
RING_X, RING_Y, TILE, COLUMNS, STEPS = 576, 896, 32, 14, 48
RING_WIDTH = 4  # stroke in tile pixels, drawn inward from the 28 px outer circle


def icon(kind):
    image = Image.new("RGBA", (72 * SCALE, 72 * SCALE))
    draw = ImageDraw.Draw(image)

    def line(points, width=4):
        points = [(round(x * SCALE), round(y * SCALE)) for x, y in points]
        draw.line(points, fill="white", width=round(width * SCALE), joint="curve")
        radius = width * SCALE / 2
        for x, y in (points[0], points[-1]):
            draw.ellipse((x-radius, y-radius, x+radius, y+radius), fill="white")

    def ellipse(box, width=4, fill=None):
        draw.ellipse(tuple(round(v * SCALE) for v in box), outline="white",
                     width=width * SCALE, fill=fill)

    if kind == "temperature":
        # Oil drop plus a thermometer: distinct from coolant's water waves.
        line([(36, 5), (14, 34), (10, 44), (12, 54), (18, 63),
              (28, 67), (44, 67), (54, 63), (60, 54), (62, 44),
              (58, 34), (36, 5)])
        line([(32, 47), (32, 27), (34, 24), (38, 24), (40, 27), (40, 47)], 3)
        ellipse((28, 43, 44, 59), 3)
        line([(36, 33), (36, 51)], 3)
        line([(44, 32), (48, 32)], 2)
        line([(44, 39), (48, 39)], 2)
    elif kind == "flow":
        # Three parallel fluid-flow arrows, readable at HUD icon size.
        for start, end, y in ((9, 53, 17), (17, 64, 36), (9, 53, 55)):
            line([(start, y), (end, y)])
            line([(end-10, y-8), (end, y), (end-10, y+8)])
    else:
        # Manometer, including tick marks and a needle.
        ellipse((7, 7, 65, 65))
        for angle in (-135, -90, -45, 0, 45, 90, 135):
            a = math.radians(angle)
            line([(36+22*math.sin(a), 36-22*math.cos(a)),
                  (36+25*math.sin(a), 36-25*math.cos(a))], 3)
        line([(36, 36), (49, 23)], 4)
        ellipse((32, 32, 40, 40), 1, "white")
    return image.resize((72, 72), Image.Resampling.LANCZOS)


def ring(frame):
    image = Image.new("RGBA", (TILE * SCALE, TILE * SCALE))
    draw = ImageDraw.Draw(image)
    box = tuple(v * SCALE for v in (2, 2, 30, 30))
    if frame == 0:
        draw.ellipse(box, outline="white", width=RING_WIDTH * SCALE)
    else:
        draw.arc(box, -90, -90 + 360 * frame / STEPS, fill="white", width=RING_WIDTH * SCALE)
    return image.resize((TILE, TILE), Image.Resampling.LANCZOS)


def main():
    data = bytearray(ATLAS.read_bytes())
    assert data[84:88] == b"DX10" and struct.unpack_from("<I", data, 128)[0] == 98, "Expected BC7 atlas"
    image = Image.open(ATLAS).convert("RGBA")
    assert image.size == (1024, 1024)
    # The reserved region contains no original atlas slices.
    image.paste((255, 255, 255, 0), (320, 896, 1024, 1024))
    for x, kind in ((320, "temperature"), (400, "flow"), (480, "pressure")):
        image.paste(icon(kind), (x, 896))
    for frame in range(STEPS + 1):
        image.paste(ring(frame), (RING_X + frame % COLUMNS * TILE,
                                  RING_Y + frame // COLUMNS * TILE))

    settings = ispc_texcomp.BC7EncSettings.from_profile("alpha_slow")
    levels = struct.unpack_from("<I", data, 28)[0]
    offset = 148
    for level in range(levels):
        size = max(4, 1024 >> level)
        mip = image.resize((size, size), Image.Resampling.LANCZOS)
        surface = ispc_texcomp.RGBASurface(mip.tobytes(), size, size)
        compressed = ispc_texcomp.compress_blocks_bc7(surface, settings)
        blocks = size // 4
        # Include the Lanczos footprint when updating the lower mip levels.
        left = max(0, (320 >> level) - (3 if level else 0)) // 4
        top = max(0, (896 >> level) - (3 if level else 0)) // 4
        for row in range(top, blocks):
            begin, end = (row * blocks + left) * 16, (row + 1) * blocks * 16
            data[offset+begin:offset+end] = compressed[begin:end]
        offset += blocks * blocks * 16
    assert offset == len(data)
    ATLAS.write_bytes(data)
    print("Updated hydraulic icons and 49 ring frames; retained BC7 format and mipmaps")


if __name__ == "__main__":
    main()
