"""Render the 16-frame environment loop for prologue scene 01."""

import json
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


ROOT = Path(__file__).resolve().parents[1]
LAYERS = ROOT / "output/prologue-maps-v3-forest-layers"
SCENE_ID = "01-blood-moon-approach"
FRAME_COUNT = 16
FRAME_MS = 125
OUTPUT = LAYERS / SCENE_ID / "animation"

FIXED_ELEMENTS = {
    "path-fence", "verge-stones", "foreground-oak", "foreground-conifer", "right-oak",
    "burned-oaks", "inner-conifers", "overhead-foliage", "mushrooms", "discarded-cart-wheel",
    "barrel-and-sack", "village-wall",
}

# Follow the back edge of the fence and its posts in original image coordinates.
FENCE_TOP = [
    (0, 454), (190, 455), (395, 459), (470, 466), (604, 490), (800, 510),
    (941, 535), (1050, 543), (1120, 548), (1245, 533), (1420, 542),
    (1540, 533), (1680, 516), (1730, 508), (1920, 512), (2065, 510), (2171, 510),
]
# The broad plant masks also contain bark and stones where the roots meet the soil.
ROOT_GUARDS = [
    [(0, 398), (111, 391), (170, 403), (230, 420), (290, 448), (340, 479), (300, 512), (0, 499)],
    [(671, 425), (723, 403), (790, 410), (828, 435), (877, 458), (888, 491), (820, 515), (670, 503)],
    [(2014, 430), (2080, 408), (2171, 382), (2171, 510), (2019, 510), (2008, 467)],
]
MEADOW = [
    (890, 525), (961, 504), (1041, 488), (1150, 473), (1266, 465), (1460, 466),
    (1600, 474), (1740, 471), (1905, 466), (2050, 452), (2135, 449), (2148, 473),
    (2042, 498), (1883, 515), (1760, 523), (1590, 534), (1460, 547), (1221, 541),
    (1110, 546), (1005, 537), (950, 538),
]


def read_mask(scene, ids, size):
    mask = np.zeros(size[::-1], dtype=np.uint8)
    for layer in scene["layers"]:
        if layer["id"] not in ids:
            continue
        x, y = layer["offset"]
        with Image.open(LAYERS / layer["file"]) as source:
            alpha = np.asarray(source.getchannel("A"))
        region = mask[y:y + alpha.shape[0], x:x + alpha.shape[1]]
        np.maximum(region, alpha, out=region)
    return mask


def fixed_scenery(scene, size):
    width, height = size
    labels = Image.fromarray(read_mask(scene, FIXED_ELEMENTS, size))
    draw = ImageDraw.Draw(labels)
    draw.polygon([*FENCE_TOP, (width, height), (0, height)], fill=255)
    for boundary in ROOT_GUARDS:
        draw.polygon(boundary, fill=255)
    return labels.filter(ImageFilter.MaxFilter(15))


def meadow_mask(scene, size, fixed):
    field = Image.new("L", size)
    ImageDraw.Draw(field).polygon(MEADOW, fill=255)
    grass = read_mask(scene, {"clearing-grasses"}, size)
    return np.minimum(grass, np.minimum(np.asarray(field), 255 - np.asarray(fixed)))


class Surface:
    """Deform the painted texture within its existing silhouette."""

    def __init__(self, mask, width, height, feather):
        self.mask = mask
        self.y, self.x = np.nonzero(mask)
        self.width = width
        self.height = height
        softened = Image.fromarray(mask).filter(ImageFilter.GaussianBlur(feather))
        self.edge = np.asarray(softened)[self.y, self.x, None].astype(np.float32) / 255

    def paint(self, frame, source, dx, dy, light):
        x, y = self.x, self.y
        sx = np.clip(np.rint(x - dx).astype(np.int32), 0, self.width - 1)
        sy = np.clip(np.rint(y - dy).astype(np.int32), 0, self.height - 1)
        inside = self.mask[sy, sx] != 0
        sx, sy = np.where(inside, sx, x), np.where(inside, sy, y)
        original = source[y, x, :3].astype(np.float32)
        warped = source[sy, sx, :3] * light[:, None]
        frame[y, x, :3] = np.clip(np.rint(original + self.edge * (warped - original)), 0, 255)


def paint_grass(frame, source, surface, angle):
    x, y = surface.x, surface.y
    strength = np.clip((y - 440) / 148, 0.2, 1)
    gust = sin_field(angle, x, y, 0.010, 0.045)
    ripple = sin_field(2 * angle, x, y, 0.023, -0.079)
    surface.paint(
        frame, source, strength * (12 * gust + 3 * ripple),
        strength * (3 * gust - ripple), 1 + strength * (0.08 * gust + 0.035 * ripple),
    )


def paint_fire(frame, source, surface, angle, roof):
    x, y = surface.x, surface.y
    scale = 0.67 if roof else 1
    rising = sin_field(2 * angle, x, y, 0.044, -0.104)
    turbulent = sin_field(3 * angle, x, y, 0.075, 0.028)
    glow = sin_field(angle, x, y, 0.016, -0.013)
    surface.paint(
        frame, source, scale * (3.8 * rising + 2.2 * turbulent),
        scale * (7 * rising + 3.5 * turbulent),
        1 + scale * (0.17 * rising + 0.13 * turbulent + 0.09 * glow),
    )


def sin_field(angle, x, y, fx, fy):
    return np.sin(angle - x * fx + y * fy)


def texture_noise(shape, rng, steps):
    h, w = shape
    noise = np.zeros(shape, dtype=np.float32)
    for cell, weight in steps:
        grid = rng.integers(0, 256, (max(2, h // cell), max(2, w // cell)), dtype=np.uint8)
        noise += weight * np.asarray(Image.fromarray(grid).resize((w, h), Image.Resampling.BICUBIC)) / 255
    return noise


def vapor_sprite(width, height, seed, cloud):
    """Build a shaded, softly broken silhouette on a coarse pixel grid."""
    w, h = width // 2, height // 2
    y, x = np.mgrid[-1:1:complex(h), -1:1:complex(w)]
    rng = np.random.default_rng(seed)
    noise = texture_noise((h, w), rng, ((14, 0.52), (6, 0.32), (2, 0.16)))
    if cloud:
        center = 0.17 * np.sin(3.5 * x + seed) + 0.10 * np.cos(9 * x)
        thickness = 0.26 + 0.12 * np.cos(5.4 * x + seed) + 0.32 * (noise - 0.45)
        body = np.clip((thickness - abs(y - center)) * 5.5, 0, 1)
        tail = np.clip((0.17 + 0.28 * (noise - 0.5) - abs(y - center - 0.32)) * 5, 0, 1)
        density = np.clip(1 - x**2, 0, 1)**0.8 * (0.83 * body + 0.35 * tail)
        tint = (55, 23, 28)
    else:
        center = -0.25 * np.sin(4 * y + seed)
        envelope = np.clip(1 - (x - center)**2 - y**2, 0, 1)
        density = np.clip(1.25 * envelope + 1.45 * noise - 1.03, 0, 1) * envelope
        tint = (57, 32, 30)
    rgba = np.empty((h, w, 4), dtype=np.uint8)
    for channel, base in enumerate(tint):
        rgba[:, :, channel] = np.clip(base + 24 * (noise - 0.4) + 7 * y, 0, 255)
    rgba[:, :, 3] = np.rint(255 * np.clip(density, 0, 1))
    return Image.fromarray(rgba).resize((width, height), Image.Resampling.NEAREST)


def blend_sprite(frame, sprite, center_x, center_y, opacity, occlusion=None):
    left = round(center_x - sprite.width / 2)
    top = round(center_y - sprite.height / 2)
    x0, y0 = max(left, 0), max(top, 0)
    x1, y1 = min(left + sprite.width, frame.width), min(top + sprite.height, frame.height)
    if x1 <= x0 or y1 <= y0 or opacity <= 0:
        return
    cropped = sprite.crop((x0 - left, y0 - top, x1 - left, y1 - top))
    alpha = np.asarray(cropped.getchannel("A"), dtype=np.float32) * opacity
    if occlusion is not None:
        alpha *= 1 - occlusion[y0:y1, x0:x1].astype(np.float32) / 255
    cropped.putalpha(Image.fromarray(np.rint(alpha).astype(np.uint8)))
    frame.alpha_composite(cropped, (x0, y0))


def fade_lifetime(age, edge):
    blend = min(age / edge, (1 - age) / edge, 1)
    return blend * blend * (3 - 2 * blend)


CLOUD_PATHS = [
    (1448, 92, 381, 0.09, 0.61, 303),
    (1528, 154, 367, 0.61, 0.54, 913),
]
SMOKE_SOURCES = [
    (365, 308, 86, 148),
    (552, 297, 117, 165),
    (923, 322, 100, 167),
    (1210, 177, 134, 148),
    (1142, 365, 121, 165),
    (1338, 355, 148, 159),
    (1827, 291, 156, 161),
    (1997, 294, 104, 160),
]


def draw_vapor(frame, phase, clouds, smoke, occlusion, smoke_occlusion):
    for (x, y, travel, shift, opacity, _), sprite in zip(CLOUD_PATHS, clouds):
        age = (phase + shift) % 1
        blend_sprite(
            frame, sprite, x + travel * age, y + 9 * sin(tau * age), opacity * fade_lifetime(age, 0.21), occlusion,
        )
    for i, (x, y, drift, rise) in enumerate(SMOKE_SOURCES):
        for j, sprite in enumerate(smoke):
            age = (phase + 0.23 * i + j / len(smoke)) % 1
            size = 0.45 + 0.61 * age
            puff = sprite.resize((round(sprite.width * size), round(sprite.height * size)), Image.Resampling.BILINEAR)
            opacity = (0.68 - 0.22 * age) * fade_lifetime(age, 0.22)
            drift_x = drift * age**1.28 + 14 * sin(tau * age + i)
            blend_sprite(frame, puff, x + drift_x, y - rise * age, opacity, smoke_occlusion)


def flame_tongue(variant):
    sprite = Image.new("RGBA", (15, 27))
    draw = ImageDraw.Draw(sprite)
    skew = variant - 1
    draw.polygon([(2, 25), (1, 20), (5, 16), (4, 12), (8, 8), (8 + skew, 2),
                  (11 + skew, 7), (10, 12), (13, 15), (12, 19), (14, 23), (11, 26)], fill=(223, 49, 8, 192))
    draw.polygon([(2, 25), (5, 21), (5, 17), (8, 15), (9 + skew, 8), (10, 14),
                  (12, 18), (10, 21), (13, 24), (10, 26)], fill=(255, 108, 16, 235))
    draw.polygon([(5, 25), (7, 21), (7, 17), (10, 14), (9, 20), (11, 24), (9, 26)], fill=(255, 186, 57, 245))
    return sprite


def fire_emitters(mask, source):
    """Pick flame roots at existing hot pixels with room between tongues."""
    red, green, blue = source[:, :, :3].transpose(2, 0, 1).astype(np.int16)
    warm = (mask > 0) & (red > 207) & (green > 86) & (green - blue > 35)
    rng = Random(5104)
    emitters = []
    for x in range(250, 2070, 37):
        choices = np.argwhere(warm[96:439, x:x + 22])
        if len(choices) < 12:
            continue
        y, dx = choices[rng.randrange(len(choices))]
        emitters.append((int(x + dx), int(96 + y), rng.random(), rng.uniform(0.60, 1.25), rng.randrange(3)))
    return emitters


def draw_tongues(frame, phase, tongues, emitters, occlusion):
    for x, y, shift, size, variant in emitters:
        age = (2 * phase + shift) % 1
        lift = (sin(pi * age) ** 0.8) * size
        sprite = tongues[variant].resize(
            (max(3, round(11 * size - 3 * age)), max(4, round(8 + 23 * lift))),
            Image.Resampling.NEAREST,
        )
        blend_sprite(
            frame, sprite, x + age * 10 * size, y - 9 * lift,
            0.72 * fade_lifetime(age, 0.26), occlusion,
        )


def leaf_sprite(palette):
    sprite = Image.new("RGBA", (17, 17))
    draw = ImageDraw.Draw(sprite)
    shape = [(8, 0), (10, 4), (13, 3), (12, 7), (16, 7), (14, 10),
             (16, 11), (11, 13), (9, 16), (8, 13), (3, 14), (4, 11),
             (0, 8), (4, 8), (3, 4), (6, 6)]
    dark, middle, bright = palette
    draw.polygon(shape, fill=dark)
    draw.polygon([(8, 2), (10, 6), (12, 5), (11, 8), (14, 8), (12, 11),
                  (8, 13), (6, 11), (3, 9), (6, 9), (5, 6), (7, 8)], fill=middle)
    draw.line([(8, 3), (8, 8), (9, 13), (9, 15)], fill=bright)
    draw.line([(7, 9), (4, 8)], fill=bright)
    draw.point([(10, 9), (12, 8), (7, 6)], fill=bright)
    return sprite


def leaf_paths():
    rng = Random(7191)
    seeds = [
        (118, 156), (194, 216), (258, 119), (319, 290), (404, 176),
        (487, 94), (540, 348), (609, 204), (678, 292), (736, 138),
        (813, 250), (898, 417), (1026, 426), (1110, 497), (1212, 454),
        (1393, 455), (1521, 302), (1765, 281), (1901, 143), (2032, 209),
    ]
    return [(x, y, rng.random(), rng.uniform(110, 245), rng.uniform(48, 114),
             rng.uniform(11, 21), rng.randrange(3)) for x, y in seeds]


def draw_leaves(frame, phase, sprites, paths):
    for i, (x, y, shift, drift, fall, size, palette) in enumerate(paths):
        age = (phase + shift) % 1
        turn = tau * (age * 2 + shift)
        spread = 0.43 + 0.57 * abs(cos(turn))
        sprite = sprites[palette].resize((round(size * spread), round(size)), Image.Resampling.NEAREST)
        sprite = sprite.rotate(32 * sin(turn) + 115 * age + i * 37, Image.Resampling.NEAREST, expand=True)
        blend_sprite(
            frame, sprite, x + drift * age + 28 * sin(tau * age), y + fall * age + 16 * sin(tau * age + i),
            0.92 * fade_lifetime(age, 0.17),
        )


def main():
    all_scenes = json.loads((LAYERS / "element-layout.json").read_text(encoding="utf-8"))
    scene = next(item for item in all_scenes["scenes"] if item["id"] == SCENE_ID)
    with Image.open(LAYERS / SCENE_ID / "background.png") as art:
        background = art.convert("RGBA")
    original = np.asarray(background)
    with Image.open(LAYERS / scene["floor"]["file"]) as art:
        floor = art.convert("RGBA")
    height, width = original.shape[:2]
    size = width, height
    mask = lambda ids: read_mask(scene, ids, size)
    fixed = fixed_scenery(scene, size)
    grass = Surface(meadow_mask(scene, size, fixed), *size, feather=3.5)
    forest = Surface(mask({"forest-flames"}), *size, feather=1.8)
    roof = Surface(mask({"roof-and-window-flames"}), *size, feather=1.4)
    foreground = mask({"foreground-oak", "foreground-conifer", "right-oak", "overhead-foliage"})
    walls = mask({"distant-homes", "near-homes", "chapel", "village-wall"})
    smoke_occlusion = np.maximum(foreground, walls)
    fire_occlusion = np.maximum(foreground, mask({"chapel"}))

    clouds = [vapor_sprite(284, 59 + i * 7, path[5], cloud=True) for i, path in enumerate(CLOUD_PATHS)]
    smoke = [vapor_sprite(132 + 18 * i, 102 + 14 * i, seed, cloud=False)
             for i, seed in enumerate([269, 897, 1353, 1624])]
    tongues = [flame_tongue(i) for i in range(3)]
    emitters = fire_emitters(np.maximum(forest.mask, roof.mask), original)
    leaves = [
        leaf_sprite(((101, 28, 18), (184, 53, 25), (224, 104, 47))),
        leaf_sprite(((67, 17, 16), (133, 31, 22), (178, 59, 29))),
        leaf_sprite(((119, 38, 16), (205, 88, 26), (225, 135, 52))),
    ]
    paths = leaf_paths()

    frame_dir = OUTPUT / "frames"
    frame_dir.mkdir(parents=True, exist_ok=True)
    previews = []
    names = []
    for i in range(FRAME_COUNT):
        phase = i / FRAME_COUNT
        angle = tau * phase
        canvas = original.copy()
        paint_grass(canvas, original, grass, angle)
        paint_fire(canvas, original, forest, angle, roof=False)
        paint_fire(canvas, original, roof, angle, roof=True)
        frame = Image.fromarray(canvas)
        draw_tongues(frame, phase, tongues, emitters, fire_occlusion)
        draw_vapor(frame, phase, clouds, smoke, foreground, smoke_occlusion)
        draw_leaves(frame, phase, leaves, paths)
        frame.paste(background, (0, 0), fixed)
        name = f"frames/{i + 1:02d}.png"
        frame.save(OUTPUT / name, compress_level=3)
        names.append(name)

        preview = Image.new("RGBA", scene["canvas"])
        preview.alpha_composite(frame)
        preview.alpha_composite(floor, tuple(scene["floor"]["offset"]))
        previews.append(preview.convert("RGB").resize((1086, 362), Image.Resampling.LANCZOS))

    previews[0].save(
        OUTPUT / "preview.webp", save_all=True, append_images=previews[1:],
        duration=FRAME_MS, loop=0, lossless=True, method=5,
    )
    manifest = {
        "scene": SCENE_ID,
        "canvas": scene["canvas"],
        "frameSize": [width, height],
        "backgroundOffset": [0, 0],
        "floor": {"file": "../floor.png", "offset": scene["floor"]["offset"]},
        "worldOrigin": scene["worldOrigin"],
        "worldPixelsPerSourcePixel": all_scenes["worldPixelsPerSourcePixel"],
        "frameDurationMs": FRAME_MS,
        "loop": True,
        "frames": names,
    }
    (OUTPUT / "animation.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"{len(names)} frames, {FRAME_MS} ms each, {width} × {height} px")


if __name__ == "__main__":
    main()
