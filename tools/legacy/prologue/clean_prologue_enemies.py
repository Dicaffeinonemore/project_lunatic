"""Remove static enemy-like figures from prologue scenes 02-08 (and clean 01 grass smudge)."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
LAYERS = ROOT / "output/prologue-maps-v3-forest-layers"
ELEMENTS = json.loads((LAYERS / "element-layout.json").read_text(encoding="utf8"))


def mask_from_element(sid, lid, pad=5):
    s = next(x for x in ELEMENTS["scenes"] if x["id"] == sid)
    l = next(x for x in s["layers"] if x["id"] == lid)
    x, y = l["offset"]
    with Image.open(LAYERS / l["file"]) as elem:
        a = elem.convert("RGBA").getchannel("A").point(lambda v: 255 if v > 15 else 0)
    if pad > 0:
        a = a.filter(ImageFilter.MaxFilter(pad * 2 + 1))
    return x, y, np.array(a) > 0


def feather_paste(dst_arr, patch_arr, mask_bool, x0, y0, feather=2):
    m_img = Image.fromarray((mask_bool.astype("uint8") * 255))
    if feather > 0:
        m_img = m_img.filter(ImageFilter.GaussianBlur(feather))
    alpha = (np.array(m_img).astype("f") / 255.0)[..., None]
    h, w = patch_arr.shape[:2]
    region = dst_arr[y0:y0 + h, x0:x0 + w].astype("f")
    dst_arr[y0:y0 + h, x0:x0 + w] = np.clip(region * (1.0 - alpha) + patch_arr.astype("f") * alpha, 0, 255).astype("uint8")


def gif_split_patch(gif_path, box, f_left, f_right, split_x_rel):
    x0, y0, x1, y1 = box
    with Image.open(gif_path) as gif:
        gif.seek(f_left)
        im_l = np.array(gif.convert("RGB"))[y0:y1, x0:x1]
        gif.seek(f_right)
        im_r = np.array(gif.convert("RGB"))[y0:y1, x0:x1]
    w = x1 - x0
    xs = np.arange(w)[None, :, None]
    alpha = np.clip((xs - (split_x_rel - 4)) / 8.0, 0.0, 1.0)
    return np.clip(im_l * (1.0 - alpha) + im_r * alpha, 0, 255).astype("uint8")


def gif_temporal_min(gif_path, box, step=3):
    x0, y0, x1, y1 = box
    stack = []
    with Image.open(gif_path) as gif:
        for fi in range(0, gif.n_frames, step):
            gif.seek(fi)
            stack.append(np.array(gif.convert("RGB"))[y0:y1, x0:x1])
    stack = np.stack(stack, axis=0)
    lum = stack.mean(axis=3)
    best = np.argmin(lum, axis=0)
    yy, xx = np.indices(best.shape)
    return stack[best, yy, xx]


def save_rgba_from_rgb(orig_path, rgb_arr):
    with Image.open(orig_path) as orig:
        rgba = orig.convert("RGBA")
        arr = np.array(rgba)
    arr[:, :, :3] = rgb_arr
    Image.fromarray(arr).save(orig_path)


def patch_gif_frames(gif_path, patches):
    """Apply [(x0, y0, patch_rgb, mask_bool, feather)] to every frame of a GIF, keeping palette."""
    with Image.open(gif_path) as gif:
        n_frames = gif.n_frames
        duration = gif.info.get("duration", 50)
        loop = gif.info.get("loop", 0)
        # Precompute alpha masks
        pre = []
        for x0, y0, patch_rgb, mask_bool, feather in patches:
            m_img = Image.fromarray((mask_bool.astype("uint8") * 255))
            if feather > 0:
                m_img = m_img.filter(ImageFilter.GaussianBlur(feather))
            alpha = (np.array(m_img).astype("f") / 255.0)[..., None]
            pre.append((x0, y0, patch_rgb.astype("f"), alpha, patch_rgb.shape[0], patch_rgb.shape[1]))

        rgb_frames = []
        for fi in range(n_frames):
            gif.seek(fi)
            arr = np.array(gif.convert("RGB"))
            for x0, y0, p_f, alpha, h, w in pre:
                reg = arr[y0:y0 + h, x0:x0 + w].astype("f")
                arr[y0:y0 + h, x0:x0 + w] = np.clip(reg * (1.0 - alpha) + p_f * alpha, 0, 255).astype("uint8")
            rgb_frames.append(Image.fromarray(arr))

    # Build shared 255-color lookup table (255 reserved for transparency delta optimization)
    first = rgb_frames[0]
    w, h = first.size
    sample = Image.new("RGB", (w, h + 120))
    sample.paste(first)
    for i in range(8):
        sx = (i * 251) % max(1, w - 240)
        sy = (i * 89) % max(1, h - 120)
        sample.paste(first.crop((sx, sy, sx + 240, sy + 120)), (i * 240, h))
    palette_im = sample.quantize(colors=255, method=Image.Quantize.MEDIANCUT)
    pal = palette_im.getpalette()[:765]
    colors = np.asarray(pal).reshape(-1, 3).astype("f")
    table = np.empty(64**3, dtype="uint8")
    for left in range(0, len(table), 4096):
        idx = np.arange(left, left + 4096)
        pts = np.stack([idx >> 12, (idx >> 6) & 63, idx & 63], axis=1).astype("f") * 4 + 1.5
        dist = sum((pts[:, c, None] - colors[:, c])**2 for c in range(3))
        table[left:left + 4096] = dist.argmin(axis=1)

    encoded = []
    for fr in rgb_frames:
        r, g, b = np.asarray(fr).astype(np.uint32).transpose(2, 0, 1) >> 2
        q = Image.fromarray(table[(r << 12) + (g << 6) + b])
        q.putpalette(pal + [0, 0, 0])
        encoded.append(q)

    encoded[0].save(
        gif_path,
        save_all=True,
        append_images=encoded[1:],
        duration=duration,
        loop=loop,
        disposal=1,
        transparency=255,
        optimize=True,
    )


def clean_01():
    p = LAYERS / "01-blood-moon-approach/background.png"
    with Image.open(p) as im:
        arr = np.array(im.convert("RGB"))
    m = np.zeros((26, 66), dtype=bool)
    m[2:22, 4:60] = True
    feather_paste(arr, arr[418:444, 1718:1784].copy(), m, 1792, 418, feather=3)
    save_rgba_from_rgb(p, arr)
    print("Cleaned 01-blood-moon-approach/background.png grass smudge")


def clean_02():
    p = LAYERS / "02-burning-village-gate/background.png"
    with Image.open(p) as im:
        arr = np.array(im.convert("RGB"))
    donor = np.concatenate([arr[436:568, 22:72], arr[436:568, 164:200]], axis=1)
    ex, ey, em = mask_from_element("02-burning-village-gate", "axe-bandit", pad=5)
    full_m = np.zeros(arr.shape[:2], dtype=bool)
    full_m[ey:ey + em.shape[0], ex:ex + em.shape[1]] = em
    full_m[552:564, 80:160] = True
    feather_paste(arr, donor, full_m[436:568, 76:162], 76, 436, feather=2)
    save_rgba_from_rgb(p, arr)
    print("Cleaned 02-burning-village-gate/background.png")


def clean_03_to_07():
    # 03-ash-choked-lane
    sid = "03-ash-choked-lane"
    gif = LAYERS / sid / "animation" / f"{sid}.gif"
    anim_bg = LAYERS / sid / "animation/background.png"
    orig_bg = LAYERS / sid / "background.png"
    with Image.open(anim_bg) as im:
        b3a = np.array(im.convert("RGB"))
    p_wolf = gif_split_patch(gif, (966, 322, 1106, 458), 34, 70, split_x_rel=45)
    p_wolf[40:124, 120:136] = p_wolf[40:124, 95:111]
    mw = np.zeros((136, 140), dtype=bool); mw[4:132, 4:136] = True
    p_sw = gif_split_patch(gif, (1586, 332, 1710, 452), 14, 0, split_x_rel=62)
    ms = np.zeros((120, 124), dtype=bool); ms[4:114, 4:120] = True

    feather_paste(b3a, p_wolf, mw, 966, 322, feather=2)
    feather_paste(b3a, p_sw, ms, 1586, 332, feather=2)
    save_rgba_from_rgb(anim_bg, b3a)
    with Image.open(orig_bg) as im:
        b3o = np.array(im.convert("RGB"))
    feather_paste(b3o, p_wolf, mw, 966, 322 + 56, feather=2)
    feather_paste(b3o, p_sw, ms, 1586, 332 + 56, feather=2)
    save_rgba_from_rgb(orig_bg, b3o)
    patch_gif_frames(gif, [(966, 322, p_wolf, mw, 2), (1586, 332, p_sw, ms, 2)])
    print(f"Cleaned {sid} (orig, anim, gif)")

    # 04-panicked-market
    sid = "04-panicked-market"
    gif = LAYERS / sid / "animation" / f"{sid}.gif"
    anim_bg = LAYERS / sid / "animation/background.png"
    orig_bg = LAYERS / sid / "background.png"
    with Image.open(anim_bg) as im:
        b4a = np.array(im.convert("RGB"))
    p4 = gif_temporal_min(gif, (320, 294, 444, 412), step=3)
    src_col = p4[10:109, 104:120].copy()
    for cx in range(6, 118, 16):
        w_seg = min(16, 118 - cx)
        seg = src_col[:, :w_seg] if (cx // 16) % 2 == 0 else src_col[:, ::-1][:, :w_seg]
        p4[10:109, cx:cx + w_seg] = seg
    m4 = np.zeros((118, 124), dtype=bool); m4[6:109, 6:118] = True
    feather_paste(b4a, p4, m4, 320, 294, feather=2)
    save_rgba_from_rgb(anim_bg, b4a)
    with Image.open(orig_bg) as im:
        b4o = np.array(im.convert("RGB"))
    feather_paste(b4o, p4, m4, 320, 294 + 56, feather=2)
    save_rgba_from_rgb(orig_bg, b4o)
    patch_gif_frames(gif, [(320, 294, p4, m4, 2)])
    print(f"Cleaned {sid} (orig, anim, gif)")

    # 05-butchers-corner
    sid = "05-butchers-corner"
    gif = LAYERS / sid / "animation" / f"{sid}.gif"
    anim_bg = LAYERS / sid / "animation/background.png"
    orig_bg = LAYERS / sid / "background.png"
    with Image.open(anim_bg) as im:
        b5a = np.array(im.convert("RGB"))
    p5_axe = gif_split_patch(gif, (420, 340, 536, 466), 64, 48, split_x_rel=58)
    m5a = np.zeros((126, 116), dtype=bool); m5a[4:122, 4:112] = True
    p5_br = gif_split_patch(gif, (1280, 338, 1398, 466), 92, 22, split_x_rel=58)
    m5b = np.zeros((128, 118), dtype=bool); m5b[4:124, 4:114] = True
    p5_hd = gif_split_patch(gif, (1772, 382, 1918, 466), 2, 70, split_x_rel=72)
    m5h = np.zeros((84, 146), dtype=bool); m5h[4:80, 4:142] = True
    feather_paste(b5a, p5_axe, m5a, 420, 340, feather=2)
    feather_paste(b5a, p5_br, m5b, 1280, 338, feather=2)
    feather_paste(b5a, p5_hd, m5h, 1772, 382, feather=2)
    save_rgba_from_rgb(anim_bg, b5a)
    with Image.open(orig_bg) as im:
        b5o = np.array(im.convert("RGB"))
    feather_paste(b5o, p5_axe, m5a, 420, 340 + 56, feather=2)
    feather_paste(b5o, p5_br, m5b, 1280, 338 + 56, feather=2)
    feather_paste(b5o, p5_hd, m5h, 1772, 382 + 56, feather=2)
    save_rgba_from_rgb(orig_bg, b5o)
    patch_gif_frames(gif, [(420, 340, p5_axe, m5a, 2), (1280, 338, p5_br, m5b, 2), (1772, 382, p5_hd, m5h, 2)])
    print(f"Cleaned {sid} (orig, anim, gif)")

    # 06-burning-town-square
    sid = "06-burning-town-square"
    gif = LAYERS / sid / "animation" / f"{sid}.gif"
    anim_bg = LAYERS / sid / "animation/background.png"
    orig_bg = LAYERS / sid / "background.png"
    with Image.open(anim_bg) as im:
        b6a = np.array(im.convert("RGB"))
    patch6 = np.zeros((140, 130, 3), dtype="uint8")
    patch6[0:80, 0:25] = b6a[224:304, 1726:1751]
    patch6[80:124, 0:25] = b6a[238:282, 1726:1751]
    s_a = b6a[302:442, 1858:1913]
    s_b = np.vstack([b6a[244:304, 1766:1816], b6a[352:432, 1862:1912]])
    patch6[:, 25:75] = s_b
    patch6[:, 75:130] = s_a
    xs6 = np.arange(10)[None, :, None] / 10.0
    patch6[:, 70:80] = np.clip(s_b[:, 40:50] * (1 - xs6) + s_a[:, 0:10] * xs6, 0, 255).astype("uint8")
    # Dark inner shadow strip on pillar's right edge (cols 25..31)
    for dx in range(6):
        k = 0.45 + 0.55 * (dx / 6.0)
        patch6[:124, 25 + dx] = np.clip(patch6[:124, 25 + dx].astype("f") * k, 0, 255).astype("uint8")
    # Clean cobbles from x=1890..1924 (34px, no fencepost)
    patch6[124:140, 0:25] = b6a[428:444, 1726:1751]
    cob_clean = b6a[428:444, 1890:1925] # 35px
    patch6[124:140, 25:60] = cob_clean
    patch6[124:140, 60:95] = cob_clean[:, ::-1]
    patch6[124:140, 95:130] = cob_clean
    m6 = np.zeros((140, 130), dtype=bool)
    m6[4:137, 10:124] = True
    m6[:42, :24] = False
    feather_paste(b6a, patch6, m6, 1726, 304, feather=3)
    save_rgba_from_rgb(anim_bg, b6a)
    with Image.open(orig_bg) as im:
        b6o = np.array(im.convert("RGB"))
    feather_paste(b6o, patch6, m6, 1726, 304 + 56, feather=3)
    save_rgba_from_rgb(orig_bg, b6o)
    patch_gif_frames(gif, [(1726, 304, patch6, m6, 3)])
    print(f"Cleaned {sid} (orig, anim, gif)")

    # 07-burning-bell-tower
    sid = "07-burning-bell-tower"
    gif = LAYERS / sid / "animation" / f"{sid}.gif"
    anim_bg = LAYERS / sid / "animation/background.png"
    orig_bg = LAYERS / sid / "background.png"
    with Image.open(anim_bg) as im:
        b7a = np.array(im.convert("RGB"))
    p7 = gif_split_patch(gif, (518, 324, 738, 444), 18, 90, split_x_rel=105)
    m7 = np.zeros((120, 220), dtype=bool); m7[4:116, 4:216] = True
    feather_paste(b7a, p7, m7, 518, 324, feather=2)
    save_rgba_from_rgb(anim_bg, b7a)
    with Image.open(orig_bg) as im:
        b7o = np.array(im.convert("RGB"))
    # Match slight mean luminance offset between anim and orig around (518, 429)
    ring_anim = b7a[324:329, 518:738].mean()
    ring_orig = b7o[429:434, 518:738].mean()
    p7_orig = np.clip(p7.astype("f") * (ring_orig / max(1.0, ring_anim)), 0, 255).astype("uint8")
    feather_paste(b7o, p7_orig, m7, 518, 324 + 105, feather=2)
    save_rgba_from_rgb(orig_bg, b7o)
    patch_gif_frames(gif, [(518, 324, p7, m7, 2)])
    print(f"Cleaned {sid} (orig, anim, gif)")


def clean_08():
    p = LAYERS / "08-riverside-escape/background.png"
    with Image.open(p) as im:
        arr = np.array(im.convert("RGB"))
    patch8 = arr[476:546, 444:548].copy() # (70, 104, 3)
    top_streams = arr[424:478, 444:548]
    sp_r = arr[522:546, 548:600] # 52px clean splash/dirt
    bot_splash = np.concatenate([sp_r[:, ::-1], sp_r], axis=1) # (24, 104, 3)
    patch8[0:54, :] = top_streams
    alpha_v = np.linspace(0, 1, 8)[:, None, None]
    patch8[46:54, :] = np.clip(top_streams[46:54] * (1 - alpha_v) + bot_splash[0:8] * alpha_v, 0, 255).astype("uint8")
    patch8[54:70, :] = bot_splash[8:24]
    m8 = np.zeros((70, 104), dtype=bool)
    m8[6:67, 4:100] = True
    m8[0:24, 94:104] = False # keep waterwheel outer spoke on far top-right
    feather_paste(arr, patch8, m8, 444, 476, feather=2)
    save_rgba_from_rgb(p, arr)
    print("Cleaned 08-riverside-escape/background.png")


if __name__ == "__main__":
    clean_01()
    clean_02()
    clean_03_to_07()
    clean_08()
