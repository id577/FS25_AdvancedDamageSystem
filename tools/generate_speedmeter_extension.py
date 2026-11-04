"""Generates images/textures/ui/speedMeterExtension.dds for ADS_Hud.

The texture holds two white alpha masks side by side, both covering the same
area left of the vanilla speedometer gauge centre (in vanilla HUD pixels):
    x in [-OUTER_RADIUS, 0], y in [-HALF_HEIGHT, HALF_HEIGHT]
  left half  (u 0.0..0.5): panel extension = circle concentric with the gauge
                           clipped to the panel height, corners rounded,
                           faded out over the vanilla gauge disc
  right half (u 0.5..1.0): thin arc concentric with the green gauge ring,
                           fading out before it reaches the flat panel edge
Colours are applied at runtime, so only the geometry lives here. Keep
OUTER_RADIUS and HALF_HEIGHT in sync with ADS_Hud.SPEEDMETER_EXTENSION.

A second file, speedMeterExtensionSegmented.dds, holds the same panel with
the arc as segments SEGMENT_SCALE times thicker (same inner edge, growing
outward), one segment per dashboard cell, split by gaps at the heights of
the band separators (ADS_Hud.DASHBOARD_ARC: verticalInset and the number of
cells). The outer segments end at the outer separators without a fade.

dashboardGlow.dds (256x512, same area) is the glow a lit segment casts into
its cell: strongest on the segment, fading inward over GLOW_REACH and
tapering towards the segment ends. ADS_Hud crops it per cell like the
segments. dashboardHalo.dds is a soft round halo for the cell icons. ADS_Hud
chooses between the two with SPEEDMETER_EXTENSION.segmentedLine.

Usage: python generate_speedmeter_extension.py <mod root>
"""
import sys
import os
import numpy as np
from PIL import Image

HALF_HEIGHT = 116.0     # vanilla panel half height
RING_RADIUS = 100.0     # vanilla green gauge ring (measured in game)
OUTER_RADIUS = 188.0    # extension edge, concentric with the ring
CORNER_RADIUS = 22.0    # rounding where the arc turns into the flat panel edge
LINE_RADIUS = 179.0     # grey arc, concentric with the ring
LINE_WIDTH = 1.3
LINE_FADE = (8.0, 16.0) # arc fades out between these distances to the flat edge
# The vanilla texture is a dark disc (to ~110) on top of the lighter panel
# fill; on the left that fill is clipped to a circle of ~117 (measured in
# game). The extension starts exactly where that fill ends, so the two fills
# meet without a gap or a darker double layer.
HOLE_INNER = 115.2
HOLE_OUTER = 117.4
FILL_ALPHA = 0.58      # panelColor alpha in ADS_Hud.SPEEDMETER_EXTENSION
# Separator grid of ADS_Hud.DASHBOARD_ARC: rules at
# (HALF_HEIGHT - VERTICAL_INSET) - i * 2 * (HALF_HEIGHT - VERTICAL_INSET) / BANDS
VERTICAL_INSET = 6.0
BANDS = 7
# Gaps in the segmented arc, from a separator's y up to the segment above it
# and down to the segment below. The 1 px rule is drawn upward from its y,
# so the upper gap is larger to look as open as the lower one.
GAP_ABOVE = 4.0
GAP_BELOW = 2.5
SEGMENT_SCALE = 3.0    # segment thickness relative to LINE_WIDTH
SEGMENT_INNER = LINE_RADIUS - LINE_WIDTH * 0.5
SEGMENT_OUTER = SEGMENT_INNER + LINE_WIDTH * SEGMENT_SCALE
GLOW_REACH = 16.0      # inward glow length from the segment's inner edge
GLOW_OUTER = 3.0       # short glow outside the segment's outer edge
GLOW_END_FADE = (-1.5, 6.0)  # taper around each segment end (inside > 0)
HALO_SIZE = 64

REGION_W, REGION_H = 256, 512
SUPERSAMPLE = 4


def smoothstep(edge0, edge1, v):
    t = np.clip((v - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def coverage(fn):
    w, h, s = REGION_W, REGION_H, SUPERSAMPLE
    xs = (np.arange(w * s) + 0.5) / (w * s) * OUTER_RADIUS - OUTER_RADIUS
    ys = HALF_HEIGHT - (np.arange(h * s) + 0.5) / (h * s) * 2 * HALF_HEIGHT
    x, y = np.meshgrid(xs, ys)
    mask = fn(x, y).astype(np.float32)
    return mask.reshape(h, s, w, s).mean(axis=(1, 3))


def outside_disc(x, y):
    # Both fills are blended over each other, so complementary linear ramps
    # would leave a lighter seam: (1 - A(1-t))(1 - At) > 1 - A. This curve
    # makes the stacked result equal the flat fill, assuming the vanilla
    # edge ramps down linearly across the same band.
    t = np.clip((np.sqrt(x * x + y * y) - HOLE_INNER) / (HOLE_OUTER - HOLE_INNER), 0.0, 1.0)
    return t / (1.0 - FILL_ALPHA + FILL_ALPHA * t)


def distance_to_core(x, y):
    """Distance to the panel shape shrunk by CORNER_RADIUS (circle в€© slab)."""
    r1 = OUTER_RADIUS - CORNER_RADIUS
    h1 = HALF_HEIGHT - CORNER_RADIUS
    w1 = np.sqrt(r1 * r1 - h1 * h1)
    r = np.sqrt(x * x + y * y)
    ay = np.abs(y)
    inside = (r <= r1) & (ay <= h1)

    d_arc = np.where((r > r1) & (ay * r1 <= h1 * np.maximum(r, 1e-6)), r - r1, np.inf)
    d_flat = np.where((ay > h1) & (np.abs(x) <= w1), ay - h1, np.inf)
    d_corner = np.sqrt((np.abs(x) - w1) ** 2 + (ay - h1) ** 2)
    d = np.minimum(np.minimum(d_arc, d_flat), d_corner)
    return np.where(inside, 0.0, d)


def panel(x, y):
    return (distance_to_core(x, y) <= CORNER_RADIUS) * outside_disc(x, y)


def line(x, y):
    r = np.sqrt(x * x + y * y)
    on_line = np.abs(r - LINE_RADIUS) <= LINE_WIDTH * 0.5
    edge_fade = smoothstep(LINE_FADE[0], LINE_FADE[1], HALF_HEIGHT - np.abs(y))
    return on_line * edge_fade * outside_disc(x, y)


def separator_ys():
    half = HALF_HEIGHT - VERTICAL_INSET
    return [half - i * 2 * half / BANDS for i in range(BANDS + 1)]


def segmented_line(x, y):
    ys = separator_ys()
    clear = (y < ys[0] - GAP_BELOW) & (y > ys[-1] + GAP_ABOVE)
    for separator_y in ys:
        offset = y - separator_y
        clear &= (offset > GAP_ABOVE) | (offset < -GAP_BELOW)
    r = np.sqrt(x * x + y * y)
    on_segment = (r >= SEGMENT_INNER) & (r <= SEGMENT_OUTER)
    return on_segment * outside_disc(x, y) * clear


def segment_spans():
    ys = separator_ys()
    return [(ys[i + 1] + GAP_ABOVE, ys[i] - GAP_BELOW) for i in range(BANDS)]


def glow(x, y):
    r = np.sqrt(x * x + y * y)
    inward = 1.0 - smoothstep(0.0, GLOW_REACH, SEGMENT_INNER - r)
    outward = 1.0 - smoothstep(0.0, GLOW_OUTER, r - SEGMENT_OUTER)
    radial = np.where(r < SEGMENT_INNER, inward, np.where(r > SEGMENT_OUTER, outward, 1.0)) ** 2
    along = np.zeros(y.shape)
    for bottom, top in segment_spans():
        inside = np.minimum(y - bottom, top - y)
        along = np.maximum(along, smoothstep(GLOW_END_FADE[0], GLOW_END_FADE[1], inside))
    return radial * along * panel(x, y)


def save(rgba_alpha, root, name):
    rgba = np.zeros(rgba_alpha.shape + (4,), dtype=np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = np.clip(rgba_alpha * 255 + 0.5, 0, 255).astype(np.uint8)
    out = os.path.join(root, "images", "textures", "ui", name)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(out, pixel_format="DXT5")
    print("written", out)


def halo():
    n = HALO_SIZE * SUPERSAMPLE
    c = (np.arange(n) + 0.5) / n * 2.0 - 1.0
    x, y = np.meshgrid(c, c)
    edge = np.exp(-4.0)
    g = (np.exp(-4.0 * (x * x + y * y)) - edge) / (1.0 - edge)
    return np.clip(g, 0.0, 1.0).reshape(HALO_SIZE, SUPERSAMPLE, HALO_SIZE, SUPERSAMPLE).mean(axis=(1, 3))


def write(root, name, line_mask):
    alpha = np.concatenate([coverage(panel), coverage(line_mask)], axis=1)
    rgba = np.zeros((REGION_H, REGION_W * 2, 4), dtype=np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = np.clip(alpha * 255 + 0.5, 0, 255).astype(np.uint8)
    out = os.path.join(root, "images", "textures", "ui", name)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(out, pixel_format="DXT5")
    print("written", out)


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    write(root, "speedMeterExtension.dds", line)
    write(root, "speedMeterExtensionSegmented.dds", segmented_line)
    save(coverage(glow), root, "dashboardGlow.dds")
    save(halo(), root, "dashboardHalo.dds")


if __name__ == "__main__":
    main()
