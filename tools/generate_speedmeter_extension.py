"""Generates the transparent speedometer extension textures for ADS_Hud.

The texture holds two white alpha masks side by side, both covering the same
area left of the vanilla speedometer gauge centre (in vanilla HUD pixels):
    x in [-OUTER_RADIUS, 0], y in [-HALF_HEIGHT, HALF_HEIGHT]
  left half  (u 0.0..0.5): panel extension = circle concentric with the gauge
                           clipped to the panel height, corners rounded,
                           faded out over the vanilla gauge disc
  right half (u 0.5..1.0): thin arc concentric with the green gauge ring,
                           fading out before it reaches the flat panel edge
Colours are applied at runtime; the segmented arc also has a neutral bevel
that retains its tint when a warning lights up. Keep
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

dashboardDepth.dds is a translucent material pass over the same panel, with
a grey bevel ending in a contact shadow along the left side of the dial.
The existing mapping extends to DEPTH_RIGHT, but the right side stays fully
transparent. It is rendered after the vanilla background, before the scale; it must not be
included in the configurable background opacity passes.

dashboardSeparator.dds holds a lit separator edge with a soft dark shadow.
Its right end fades out before the dial gradient, using one quad per rule.

dashboardStatusFill.dds and dashboardStatusBorder.dds hold the translucent
backplate and separate contour of the horizontal warning panel. Its icon
and English label are drawn separately, with the contour drawn last.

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
DEPTH_RIGHT = 128.0    # SPEEDMETER_EXTENSION.depthRight
DIAL_LIGHT_OUTER = 122.0  # DASHBOARD_ARC.separatorInnerRadius; rules stop outside this fade

REGION_W, REGION_H = 256, 512
SUPERSAMPLE = 4


def smoothstep(edge0, edge1, v):
    t = np.clip((v - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def coverage(fn, width=REGION_W, right=0.0):
    w, h, s = width, REGION_H, SUPERSAMPLE
    xs = (np.arange(w * s) + 0.5) / (w * s) * (OUTER_RADIUS + right) - OUTER_RADIUS
    ys = HALF_HEIGHT - (np.arange(h * s) + 0.5) / (h * s) * 2 * HALF_HEIGHT
    x, y = np.meshgrid(xs, ys)
    mask = fn(x, y).astype(np.float32)
    return mask.reshape((h, s, w, s) + mask.shape[2:]).mean(axis=(1, 3))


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


def segment_light(x, y):
    """Rounded cross-section and bevelled ends, lit from the upper left."""
    r = np.hypot(x, y)
    across = (r - SEGMENT_INNER) / (SEGMENT_OUTER - SEGMENT_INNER)
    # A bright outer lip and a darker inner face give even grey, unlit
    # segments thickness. Avoid white-only edges which lose warning colours.
    face = 0.70 + 0.14 * np.clip(y / HALF_HEIGHT, -1.0, 1.0)
    light = face + 0.27 * np.exp(-((across - 0.80) / 0.18) ** 2)
    light -= 0.40 * np.exp(-((across - 0.05) / 0.17) ** 2)
    for bottom, top in segment_spans():
        on_segment = (y >= bottom) & (y <= top)
        light += on_segment * (0.20 * np.exp(-((top - y) / 0.7) ** 2)
                               - 0.24 * np.exp(-((y - bottom) / 0.8) ** 2))
    return np.clip(light, 0.12, 1.0)


def depth(x, y):
    """Premultiplied RGBA: directional light and shadow, never a solid fill."""
    r = np.hypot(x, y)
    face_mask = panel(x, y) * (x < 0)
    # Fade the face into the flat edges, leaving the original panel outline.
    face_mask *= smoothstep(0.0, 5.0, HALF_HEIGHT - np.abs(y))
    rgba = np.zeros(x.shape + (4,), dtype=np.float32)

    def layer(gray, alpha):
        alpha = np.clip(alpha, 0.0, 1.0)
        rgba[..., :3] *= (1.0 - alpha[..., None])
        rgba[..., :3] += gray * alpha[..., None]
        rgba[..., 3] = alpha + rgba[..., 3] * (1.0 - alpha)

    upper_light = np.clip(0.62 + 0.30 * y / HALF_HEIGHT - 0.16 * x / OUTER_RADIUS, 0, 1)
    # The grey bevel rises softly from the panel, then breaks into a dark
    # contact shadow on the dial side. Both remain confined to the left.
    left_arc = smoothstep(0.0, 0.30, -x / np.maximum(r, 1.0))
    dial_mask = left_arc * smoothstep(0.0, 7.0, HALF_HEIGHT - np.abs(y))
    # Increase continuously across the whole bevel instead of leaving a
    # nearly uniform grey stripe between two short fades.
    dial_light = (1.0 - smoothstep(115.4, DIAL_LIGHT_OUTER, r)) * dial_mask
    dial_light *= smoothstep(114.7, 115.4, r)
    # A shallow bevel on the outside of the transparent crescent.
    edge = CORNER_RADIUS - distance_to_core(x, y)
    layer(0.65, 0.14 * np.exp(-((edge - 1.5) / 1.3) ** 2) * upper_light * face_mask)
    layer(0.0, 0.10 * np.exp(-((edge - 4.0) / 2.0) ** 2) * face_mask)

    layer(0.72, 0.08 * dial_light * upper_light)
    contact_shadow = np.exp(-((r - 113.8) / 2.0) ** 2) * dial_mask
    contact_shadow *= 1.0 - smoothstep(115.1, 115.6, r)
    layer(0.0, 0.34 * contact_shadow)
    return rgba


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
    save_rgba(rgba, root, name)


def save_rgba(rgba, root, name):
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


def separator():
    """Premultiplied inset edge and shadow, fading out at both ends.

    Vertical extent is +2 to -4 HUD px (DASHBOARD_ARC.separatorHeight/Below).
    Horizontal stretching gives a smooth fade over the first and last quarters.
    """
    w, h, s = 128, 32, SUPERSAMPLE
    u = (np.arange(w * s) + 0.5) / (w * s)
    y = 2.0 - (np.arange(h * s) + 0.5) / (h * s) * 6.0
    u, y = np.meshgrid(u, y)
    fade = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.75, 1.0, u))
    rgba = np.zeros(u.shape + (4,), dtype=np.float32)
    for gray, alpha in (
        (0.0, 0.40 * np.exp(-((y + 1.3) / 1.05) ** 2)),
        (0.0, 0.50 * np.exp(-(y / 0.35) ** 2)),
        (1.0, 0.20 * np.exp(-((y - 0.5) / 0.30) ** 2)),
    ):
        alpha = alpha * fade
        rgba[..., :3] *= 1.0 - alpha[..., None]
        rgba[..., :3] += gray * alpha[..., None]
        rgba[..., 3] = alpha + rgba[..., 3] * (1.0 - alpha)
    return rgba.reshape(h, s, w, s, 4).mean(axis=(1, 3))


def save_material(material, root, name):
    material[..., :3] = np.divide(material[..., :3], material[..., 3, None],
                                 out=np.zeros_like(material[..., :3]), where=material[..., 3, None] > 0)
    save_rgba(np.clip(material * 255 + 0.5, 0, 255).astype(np.uint8), root, name)


def status_panel(glow=False, contour=False):
    """Transparent dark rounded panel with a thin neutral border."""
    w, h, s = 256, 128, SUPERSAMPLE
    span_x, span_y = (152.0, 64.0) if glow else (128.0, 40.0)
    x = (np.arange(w * s) + 0.5) / (w * s) * span_x - span_x * 0.5
    y = (np.arange(h * s) + 0.5) / (h * s) * span_y - span_y * 0.5
    x, y = np.meshgrid(x, y)
    qx, qy = np.abs(x) - 53.0, np.abs(y) - 9.0
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - 10.0
    fill = 0.22 * (1.0 - smoothstep(-0.3, 0.3, d))
    # Keep a complete, antialiased contour visible even at subpixel HUD
    # positions and with the inactive grey tint, including the lower edge.
    border = 0.50 * (1.0 - smoothstep(0.55, 1.15, np.abs(d + 1.2)))
    rgba = np.zeros(x.shape + (4,), dtype=np.float32)
    if glow:
        alpha = np.exp(-((d + 1.2) / 2.0) ** 2)
        rgba[..., :3] = alpha[..., None]
        rgba[..., 3] = alpha
        return rgba.reshape(h, s, w, s, 4).mean(axis=(1, 3))
    if contour:
        rgba[..., :3] = 0.72 * border[..., None]
        rgba[..., 3] = border
    else:
        rgba[..., 3] = fill
    return rgba.reshape(h, s, w, s, 4).mean(axis=(1, 3))


def write(root, name, line_mask, lighting=None):
    alpha = np.concatenate([coverage(panel), coverage(line_mask)], axis=1)
    rgba = np.zeros((REGION_H, REGION_W * 2, 4), dtype=np.uint8)
    rgba[..., :3] = 255
    if lighting is not None:
        # Filter premultiplied light to avoid dark anti-alias fringes.
        shaded = coverage(lambda x, y: line_mask(x, y) * lighting(x, y))
        line_alpha = alpha[:, REGION_W:]
        brightness = np.divide(shaded, line_alpha, out=np.ones_like(shaded), where=line_alpha > 0)
        rgba[:, REGION_W:, :3] = np.clip(brightness[..., None] * 255 + 0.5, 0, 255).astype(np.uint8)
    rgba[..., 3] = np.clip(alpha * 255 + 0.5, 0, 255).astype(np.uint8)
    save_rgba(rgba, root, name)


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    write(root, "speedMeterExtension.dds", line)
    write(root, "speedMeterExtensionSegmented.dds", segmented_line, segment_light)
    save(coverage(glow), root, "dashboardGlow.dds")
    save(halo(), root, "dashboardHalo.dds")
    material = coverage(depth, width=512, right=DEPTH_RIGHT)
    save_material(material, root, "dashboardDepth.dds")
    save_material(separator(), root, "dashboardSeparator.dds")
    save_material(status_panel(), root, "dashboardStatusFill.dds")
    save_material(status_panel(contour=True), root, "dashboardStatusBorder.dds")
    save_material(status_panel(glow=True), root, "dashboardStatusGlow.dds")


if __name__ == "__main__":
    main()
