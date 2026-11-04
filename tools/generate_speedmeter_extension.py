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


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    alpha = np.concatenate([coverage(panel), coverage(line)], axis=1)
    rgba = np.zeros((REGION_H, REGION_W * 2, 4), dtype=np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = np.clip(alpha * 255 + 0.5, 0, 255).astype(np.uint8)
    out = os.path.join(root, "images", "textures", "ui", "speedMeterExtension.dds")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    Image.fromarray(rgba, "RGBA").save(out, pixel_format="DXT5")
    print("written", out)


if __name__ == "__main__":
    main()
