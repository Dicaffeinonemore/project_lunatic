"""Perspective-aware sharpening and hand-painted gravel/pebble detail pass for prologue dirt floors."""
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def byte(a):
    return np.clip(a, 0, 255).astype("uint8")


def _draw_pebble_cluster(rgb_arr, alpha_arr, cx, cy, scale, rng, base_rgb, light_rgb, shadow_rgb, ink_rgb):
    """Stamp a crisp pixel-art faceted rock/pebble cluster with dark ink outline and lit top facet."""
    h, w = rgb_arr.shape[:2]
    count = rng.choices([1, 2, 3], weights=[48, 36, 16])[0]
    for k in range(count):
        ox = cx + (0 if k == 0 else rng.randint(-round(6 * scale), round(6 * scale)))
        oy = cy + (0 if k == 0 else rng.randint(-round(2.5 * scale), round(2.5 * scale)))
        rx = max(1.8, rng.uniform(2.5, 5.8) * scale * (1.0 if k == 0 else 0.62))
        ry = max(1.1, rx * rng.uniform(0.38, 0.56))
        x0, x1 = max(0, int(ox - rx - 3)), min(w, int(ox + rx + 4))
        y0, y1 = max(0, int(oy - ry - 3)), min(h, int(oy + ry + 4))
        if x1 <= x0 or y1 <= y0:
            continue
        if (alpha_arr[y0:y1, x0:x1] < 250).any():
            continue
        yy, xx = np.mgrid[y0:y1, x0:x1]
        dx = (xx - ox) / rx
        dy = (yy - oy) / ry
        # Irregular angular rock silhouette (2-lobe + 3-lobe facet warp)
        ang = np.arctan2(dy, dx)
        p1, p2 = rng.uniform(0, 6.28), rng.uniform(0, 6.28)
        warp = 1.0 + 0.14 * np.cos(2 * ang + p1) + 0.10 * np.cos(3 * ang + p2)
        d2 = (dx * dx + dy * dy) / (warp * warp)

        # Ground contact shadow slightly below the rock
        s_dx = (xx - (ox + 0.4 * scale)) / (rx * 1.22)
        s_dy = (yy - (oy + 0.75 * scale)) / (ry * 1.05)
        s_mask = (s_dx * s_dx + s_dy * s_dy <= 1.0) & (d2 > 0.95)
        if s_mask.any():
            rgb_arr[y0:y1, x0:x1][s_mask] = byte(rgb_arr[y0:y1, x0:x1][s_mask].astype("f") * 0.56)

        # Crisp pixel-art dark ink outline ring
        outline = (d2 <= 1.52) & (d2 > 0.88)
        if outline.any():
            reg = rgb_arr[y0:y1, x0:x1][outline].astype("f")
            rgb_arr[y0:y1, x0:x1][outline] = byte(reg * 0.18 + ink_rgb * 0.82)

        # Inner stone body with cool-gray/warm-earth mix + crisp top highlight ridge
        body = d2 <= 0.88
        if body.any():
            lit = np.clip(0.50 - 0.62 * dy[body] - 0.16 * dx[body], 0.0, 1.0)[:, None]
            var = rng.uniform(0.88, 1.12)
            # Blend slight cool-stone tint on ~40% of rocks to match original foreground stones
            cool = rng.uniform(0.0, 0.35)
            stone_base = base_rgb * (1.0 - cool) + np.array([108.0, 96.0, 92.0]) * cool
            stone_light = light_rgb * (1.0 - cool) + np.array([164.0, 146.0, 134.0]) * cool
            col = np.where(
                lit > 0.62,
                stone_base * (1.0 - (lit - 0.62) / 0.38) + stone_light * ((lit - 0.62) / 0.38),
                shadow_rgb * (1.0 - lit / 0.62) + stone_base * (lit / 0.62),
            ) * var
            rgb_arr[y0:y1, x0:x1][body] = byte(col)


def enhance_dirt_floor(floor_rgba, seed=101, protect_red_puddles=False, bottom_keep=24, top_keep=18):
    """Sharpen mid-band dirt texture and add perspective-scaled gravel/pebble detail."""
    rgba = floor_rgba.convert("RGBA")
    arr = np.array(rgba)
    rgb = arr[:, :, :3].copy()
    alpha = arr[:, :, 3]
    h, w = rgb.shape[:2]

    # 1. Targeted multi-scale unsharp mask (micro-crispness on ruts & clods without haloing seams)
    rgb_img = Image.fromarray(rgb)
    blur_fine = np.array(rgb_img.filter(ImageFilter.GaussianBlur(1.1)), dtype="f")
    blur_med = np.array(rgb_img.filter(ImageFilter.GaussianBlur(2.6)), dtype="f")
    src_f = rgb.astype("f")
    detail_fine = src_f - blur_fine
    detail_med = src_f - blur_med

    # Fade enhancement cleanly at top alpha seam and bottom verge
    yy = np.arange(h)[:, None]
    top_fade = np.clip((yy - top_keep) / 14.0, 0.0, 1.0)
    bot_fade = np.clip((h - bottom_keep - yy) / 16.0, 0.0, 1.0)
    mask_f = (top_fade * bot_fade * (alpha == 255).astype("f"))[..., None]

    # Avoid sharpening bright red puddle reflections in 01
    if protect_red_puddles:
        r, g, b = src_f[:, :, 0], src_f[:, :, 1], src_f[:, :, 2]
        puddle = ((r - g) > 48) & (r > 110)
        puddle_soft = np.array(
            Image.fromarray((puddle.astype("uint8") * 255)).filter(ImageFilter.GaussianBlur(3)),
            dtype="f",
        ) / 255.0
        mask_f = mask_f * (1.0 - puddle_soft[..., None])

    sharpened = src_f + mask_f * (0.78 * detail_fine + 0.28 * detail_med)

    # 2. Subtle high-frequency pixel-art dirt grit + horizontal wheel-track micro-grain
    rng_np = np.random.default_rng(seed)
    grit = rng_np.normal(0.0, 1.0, (h, w)).astype("f")
    # Slight horizontal cohesion so dirt reads as compacted earth rather than TV static
    grit_h = 0.55 * grit + 0.45 * np.roll(grit, 1, axis=1)
    # Apply grit only where local variance is low (the softened extended road mid-band)
    local_energy = np.abs(detail_fine).mean(axis=2, keepdims=True)
    smooth_boost = np.clip(1.0 - local_energy / 16.0, 0.25, 1.0)
    sharpened += mask_f * smooth_boost * (grit_h[..., None] * np.array([6.2, 4.4, 3.6]))

    # Deepen very dark cracks slightly to match player sprite ink weight
    lum = sharpened.mean(axis=2, keepdims=True)
    crack_boost = np.where(lum < 48.0, 0.90, 1.0)
    rgb = byte(sharpened * (1.0 - mask_f) + (sharpened * crack_boost) * mask_f)

    # 3. Scatter perspective-scaled pixel-art gravel & pebble clusters across the walkable dirt
    rng = Random(seed + 17)
    # Derive scene-authentic earth/stone palette from the floor itself
    valid_px = rgb[(alpha == 255) & (np.arange(h)[:, None] > top_keep + 6) & (np.arange(h)[:, None] < h - bottom_keep - 6)]
    med = np.median(valid_px, axis=0)
    base_rgb = np.clip(med * np.array([1.22, 1.18, 1.15]), 45, 165)
    light_rgb = np.clip(med * np.array([1.72, 1.62, 1.48]), 80, 218)
    shadow_rgb = np.clip(med * np.array([0.58, 0.55, 0.55]), 16, 85)
    ink_rgb = np.array([20.0, 11.0, 10.0])

    # Place ~155 pebbles/clusters across the 2172px wide floor with perspective scaling
    y_min = top_keep + 10
    y_max = max(y_min + 20, h - bottom_keep - 6)
    for _ in range(165):
        cx = rng.randint(14, w - 15)
        cy = rng.randint(y_min, y_max)
        if protect_red_puddles:
            px_r, px_g, _ = rgb[cy, cx]
            if int(px_r) - int(px_g) > 42 and int(px_r) > 105:
                continue
        depth = (cy - y_min) / max(1.0, (y_max - y_min))
        scale = 0.62 + 0.62 * depth
        _draw_pebble_cluster(rgb, alpha, cx, cy, scale, rng, base_rgb, light_rgb, shadow_rgb, ink_rgb)

    # Scatter ~420 crisp 1-2px tiny gravel flecks (dark + warm lit pairs) for crisp pixel-art read
    for _ in range(420):
        cx = rng.randint(6, w - 7)
        cy = rng.randint(y_min, y_max)
        if alpha[cy, cx] < 255:
            continue
        if protect_red_puddles and int(rgb[cy, cx, 0]) - int(rgb[cy, cx, 1]) > 42:
            continue
        rgb[cy, cx] = byte(light_rgb * rng.uniform(0.85, 1.08))
        if cy + 1 < h and alpha[cy + 1, cx] == 255:
            rgb[cy + 1, cx] = byte(ink_rgb * 0.6 + shadow_rgb * 0.4)
        if cx + 1 < w and rng.random() < 0.45 and alpha[cy, cx + 1] == 255:
            rgb[cy, cx + 1] = byte(base_rgb * rng.uniform(0.85, 1.05))

    out = np.dstack([rgb, alpha])
    return Image.fromarray(out)
