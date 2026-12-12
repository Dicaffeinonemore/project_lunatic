"""Render the seven-second GIF and H.264 loop for prologue scene 01."""

import json
import shutil
import subprocess
import tempfile
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from prologue_dirt_detail import enhance_dirt_floor
from moon_field_grain import render_stalks
from animate_riverside_escape import effects


ROOT = Path(__file__).resolve().parents[1]
LAYERS = ROOT / "output/prologue-maps-v3-forest-layers"
SCENE_ID = "01-blood-moon-approach"
FRAME_COUNT = 175
FRAME_MS = 40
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


# Seed heads in the clearing, from the wall to the rear edge of the fence.
# Center x/y, spread, stalk length, plant count, reflected light.
REEDS = [
    (1107,491,56,29,23,.78), (1230,482,77,23,38,.76),
    (1340,481,64,26,32,.73), (1450,482,68,25,29,.77),
    (1560,483,74,23,36,.76), (1692,483,69,24,28,.68),
    (1787,479,48,24,22,.78), (1103,513,42,45,18,.96),
    (1145,503,41,48,12,1.10), (1204,523,48,48,17,.94),
    (1265,515,44,51,14,.89), (1314,519,39,48,14,1.06),
    (1378,508,42,40,14,.90), (1444,503,39,47,15,.97),
    (1495,519,47,53,18,1.08), (1558,512,51,48,20,.99),
    (1615,505,43,40,16,.86), (1676,496,38,31,13,.77),
    (1750,494,48,34,16,.83),
]


def clearing(src, scene, fixed):
    h,w = src.shape[:2]
    top,bottom = 459,547
    safe = meadow_mask(scene,(w,h),fixed)[top:bottom] > 0
    safe[:,:1040] = False
    safe[:,1815:] = False
    return render_stalks(src,safe,FRAME_COUNT,top,REEDS,depth_range=49,
                         straw=(255,173,76),leaves=(178,108,31),wind_strength=1.24)


# Luminous openings between branches and along the burning roofs.
# Roots are anchored at the existing painted flames, never at tree silhouettes.
BLAZES = [
    (376,273,20,38), (400,313,14,32), (498,267,19,30), (580,322,17,38),
    (652,299,18,34), (690,359,13,33), (864,354,16,40), (932,367,17,40),
    (973,318,31,52), (1004,306,24,44), (1144,288,18,36),
    (1179,172,19,43), (1212,147,27,56), (1295,125,25,45),
    (1320,197,15,39), (1351,210,30,49), (1385,222,26,53),
    (1411,251,19,43), (1478,186,17,33), (1569,328,15,41),
    (1027,419,12,26), (1285,394,17,30), (1310,381,26,58),
    (1332,365,27,52), (1357,360,18,41), (1706,309,14,37),
    (1752,269,24,45), (1788,250,22,46), (1811,248,18,38),
    (1902,293,20,50), (1923,313,23,57), (1942,334,19,48),
]


def burning_village(src, scene, locked):
    h,w = src.shape[:2]
    fire = read_mask(scene,{"forest-flames","roof-and-window-flames"},(w,h))
    red,green,blue = src.transpose(2,0,1).astype("f")
    y,x = np.indices((h,w))
    # The original flame matte includes a few red leaves in the canopy.
    openings = (x>327) & (x<2010) & ((x>916) | (y>224))
    hot = (fire>0) & (red>126) & (green>1.35*blue) & openings & ~locked
    windows = (y>386) & (x>925) & ~((x<1045) | ((x>1258)&(x<1305)))
    sy,sx = np.nonzero(hot)
    v,u = sy.astype("f"),sx.astype("f")
    scale = np.where(windows[sy,sx],.14,1)
    heat = Image.fromarray(hot.astype("uint8")*255).filter(ImageFilter.GaussianBlur(8))
    heat = np.asarray(heat)
    gy,gx = np.nonzero((heat>17)&(red>82)&~locked)
    energy = heat[gy,gx].astype("f")/255
    rng = Random(614)
    tongues,sparks = [],[]
    for cx,cy,span,height in BLAZES:
        for _ in range(2+span//5):
            tongues.append((cx+rng.uniform(-.5,.5)*span,cy+rng.uniform(-4,3),
                            rng.uniform(.55,1.15)*height,rng.uniform(2,5),
                            rng.random(),rng.randrange(8,15)))
        for _ in range(10+span//3):
            sparks.append((cx+rng.uniform(-span,span),cy,rng.random(),rng.randrange(3,9),
                           rng.uniform(35,137),rng.uniform(12,79),rng.uniform(.54,1.82)))
    def paint(buf,t):
        a = t*tau
        pulse = np.sin(.027*gx-.041*gy+4*a)+.57*np.cos(.066*gx+7*a)
        buf[gy,gx] = byte(src[gy,gx]+(pulse*energy)[:,None]*[18,7,2])
        rise = np.sin(.134*v+.034*u+9*a+np.sin(.081*u+3*a))
        curl = np.cos(.23*v-.19*u+14*a+.82*rise)
        flare = np.sin(.057*u-.027*v+5*a)
        # Advect the hot paint upward in overlapping cycles, sampling only
        # flame pixels. Occluded pixels can never transport branches or beams.
        tx = u+scale*(2.6*rise+1.1*curl+1.4*flare)
        ty = v+scale*(4.2*rise+3*curl+4.5*flare)
        ix,iy = tx.astype(int),ty.astype(int)
        fx,fy = tx-ix,ty-iy
        base = buf[sy,sx].astype("f")
        molten = base.copy()
        for dx,dy,weight in [(0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),
                             (0,1,(1-fx)*fy),(1,1,fx*fy)]:
            mix = .80*weight*hot[iy+dy,ix+dx]
            molten += mix[:,None]*(src[iy+dy,ix+dx]-base)
        buf[sy,sx] = byte(molten*(1+.16*rise+.07*curl+.12*flare)[:,None]
                          + np.maximum(0,rise+flare)[:,None]*[4,15,2])
        result = Image.fromarray(buf)
        effects(result,(tongues,sparks,[]),t)
        return result
    return paint


# A plume rises fast at its base, expands, then drifts with the wind.
PLUMES = [
    (381,271,65,113,.65), (643,301,89,136,.54),
    (969,318,146,185,.96), (1196,164,143,215,1.20),
    (1295,124,98,179,1.05), (1350,218,134,227,1.32),
    (1318,372,134,192,1.04), (1785,264,151,178,1.07),
    (1916,291,117,178,1.08),
]


def smoke_layers(src,scene,locked):
    h,w = src.shape[:2]
    bank = read_mask(scene,{"smoke-clouds"},(w,h))
    valid = (bank>0)&~locked
    y,x = np.nonzero(valid)
    soft = Image.fromarray(valid.astype("uint8")*255).filter(ImageFilter.GaussianBlur(8))
    opacity = np.asarray(soft)[y,x,None].astype("f")/255
    puffs = [vapor_sprite(130+i*13,97+i*11,531+93*i,False) for i in range(5)]
    # Feather the smoke against branches, so coarse layer outlines do not
    # produce sharp cutoffs when a cloud passes behind them.
    occlusion = Image.fromarray(locked.astype("uint8")*255)
    occlusion = np.asarray(occlusion.filter(ImageFilter.GaussianBlur(9)))
    occlusion = byte(occlusion.astype("f")*1.85)
    def drift(buf,t):
        # Crossfade two samples so smoke crosses the sky without reversing.
        shift = np.zeros((len(x),3),dtype="f")
        for phase in (0,.5):
            age = (2*t+phase)%1
            dx = (age-.5)*73 + 6*np.sin(.055*y-3*tau*t)
            dy = (age-.5)*35 + 5*np.cos(.032*x-2*tau*t)
            xx = np.rint(x-dx).astype(int)
            yy = np.rint(y+dy).astype(int).clip(0,h-1)
            mix = valid[yy,xx,None]*sin(pi*age)**2
            shift += mix*(src[yy,xx].astype("f")-src[y,x])
        buf[y,x] = byte(src[y,x]+shift*opacity+.5)
    def draw(frame,t):
        for i,(x,y,wind,height,scale) in enumerate(PLUMES):
            for j,sprite in enumerate(puffs):
                age = (2*t+.37*i+j/5)%1
                size = scale*(.28+1.13*age)
                puff = sprite.resize((round(sprite.width*size),round(sprite.height*size)),
                                     Image.Resampling.BILINEAR)
                px = x + wind*age**1.6 + 14*sin(8*age+i) + 6*cos(13*age+j)
                py = y - height*age**.88 + 4*sin(11*age+j)
                alpha = .79*fade_lifetime(age,.25)
                blend_sprite(frame,puff,px,py,alpha,occlusion)
    return drift,draw


def byte(a):
    return np.clip(a, 0, 255).astype("uint8")


def extend_road_01(floor, lift=144):
    """Extend the dirt approach upward while preserving the rear verge and front red puddles."""
    src = np.array(floor.convert("RGB"))
    w = floor.width
    h = floor.height
    soil = src[:24].copy()
    target_h = h + lift
    # Sample only clean dirt (x=0..820) mirrored smoothly so red puddles aren't duplicated.
    xs = np.arange(w)
    strips = [
        (14, 54, 180, False),
        (14, 54, 520, True),
        (16, 56, 340, False),
        (14, 54, 60, True),
        (15, 55, 430, False),
        (14, 54, 260, True),
        (16, None, 0, False),
    ]
    for y0, y1, off, flip in strips:
        if off:
            donor_x = np.abs(((xs + off) % 1600) - 800)
            strip = src[y0:y1, donor_x]
            if flip:
                strip = strip[::-1]
        else:
            strip = src[y0:]
        overlap = 14 if off else len(soil) + len(strip) - target_h
        overlap = max(8, min(overlap, len(soil), len(strip)))
        diff = soil[-overlap:].astype(float) - strip[:overlap]
        cost = np.sum(diff ** 2, axis=2)
        back = np.zeros_like(cost, dtype=int)
        for x in range(1, w):
            prev = np.pad(cost[:, x - 1], 1, constant_values=np.inf)
            steps = np.stack((prev[:-2], prev[1:-1] - 80, prev[2:]))
            cost[:, x] += steps.min(0)
            back[:, x] = steps.argmin(0) - 1
        cut = [cost[:, -1].argmin()]
        for x in range(w - 1, 0, -1):
            cut.append(cut[-1] + back[cut[-1], x])
        k = np.clip(0.5 + 0.37 * (np.arange(overlap)[:, None] - cut[::-1]), 0, 1)
        soil[-overlap:] = byte(soil[-overlap:] - diff * k[..., None])
        soil = np.concatenate([soil, strip[overlap:]])
    assert len(soil) == target_h, f"Expected {target_h}, got {len(soil)}"
    y, x = np.indices(soil.shape[:2])
    shade = np.clip((y - 22) / 180, 0, 1)
    soil = byte(soil * (1 + shade * (0.035 * np.cos(0.011 * x + 0.03 * y) - 0.12))[..., None])
    result = Image.fromarray(soil).convert("RGBA")
    result.paste(floor.crop((0, 0, w, 16)))
    return enhance_dirt_floor(result, seed=101, protect_red_puddles=True, bottom_keep=26, top_keep=16)


def framing_01(art, seam_y=641, lift=144):
    w, src_h = art.size
    floor_y = seam_y - lift
    h = src_h - lift
    y, x = np.indices((h, w))
    sy = np.interp(y, [0, 148, 280, 418, floor_y, h - 1], [0, 195, 370, 560, seam_y, src_h - 1])
    disk = np.clip((118 - np.hypot(x - 1698, y - 78)) / 42, 0, 1)
    sy += disk * (y + 20 - sy)
    sy = np.clip(sy, 0, src_h - 1.001)
    row = sy.astype(int)
    gain = (sy - row).astype("f")[..., None]
    alpha = art.getchannel("A").crop((0, lift, w, src_h))

    def project(frame):
        src = np.asarray(frame.convert("RGB"))
        out = Image.fromarray(byte(src[row, x] * (1 - gain) + src[(row + 1).clip(max=src_h - 1), x] * gain + 0.5))
        out.putalpha(alpha)
        return out

    return project, floor_y


def gif_encoder(first):
    w, h = first.size
    sample = Image.new("RGB", (w, h + 120))
    sample.paste(first)
    for j, (sx, sy) in enumerate([(1550, 10), (1100, 260), (450, 140), (1400, 320), (800, 200), (1700, 220)]):
        sample.paste(first.crop((sx, sy, sx + 362, sy + 120)), (j * 362, h))
    palette = sample.quantize(colors=255, method=Image.Quantize.MEDIANCUT).getpalette()[:765]
    colors = np.asarray(palette).reshape(-1, 3).astype("f")
    table = np.empty(64 ** 3, dtype="uint8")
    for left in range(0, len(table), 4096):
        n = np.arange(left, left + 4096)
        pts = np.stack([n >> 12, (n >> 6) & 63, n & 63], axis=1).astype("f") * 4 + 1.5
        dist = sum((pts[:, c, None] - colors[:, c]) ** 2 for c in range(3))
        table[left:left + 4096] = dist.argmin(axis=1)

    def encode(frame):
        r, g, b = np.asarray(frame).astype(np.uint32).transpose(2, 0, 1) >> 2
        res = Image.fromarray(table[(r << 12) + (g << 6) + b])
        res.putpalette(palette + [0, 0, 0])
        return res

    return encode


def build():
    data = json.loads((LAYERS/"element-layout.json").read_text(encoding="utf8"))
    scene = next(item for item in data["scenes"] if item["id"]==SCENE_ID)
    background = Image.open(LAYERS/SCENE_ID/"background.png").convert("RGBA")
    src = np.array(background.convert("RGB"))
    fixed = fixed_scenery(scene,background.size)
    protected = read_mask(scene,{"blood-moon","far-forest","low-shrubs-and-ferns",
                                "near-homes","distant-homes","chapel"},background.size)
    # framing_01 interpolates adjacent source rows. Lock both contributors
    # at every silhouette boundary, including the distant, one-pixel twigs.
    locked = (np.asarray(fixed)>0)|(protected>0)
    locked[1:] |= protected[:-1]>0
    locked[:-1] |= protected[1:]>0
    y,x = np.indices(src.shape[:2])
    # Keep the upper left oak and the returning branches of the fir rigid,
    # including the leaf highlights that belong to the fire extraction.
    locked |= (x<323) | ((x<891)&(y<219)) | (x>2013)
    locked |= (x<922)&(y>380)
    locked |= (y>190)&(y<460)&(src[:,:,0]<53)
    fixed = Image.fromarray(locked.astype("uint8")*255)
    reeds = clearing(src,scene,fixed)
    flames = burning_village(src,scene,locked)
    drift,puffs = smoke_layers(src,scene,locked)
    floor = extend_road_01(Image.open(LAYERS/SCENE_ID/"floor.png").convert("RGBA"))
    project,floor_y = framing_01(background)
    def render(i):
        i %= FRAME_COUNT
        phase = i/FRAME_COUNT
        buf = src.copy()
        reeds(buf,i)
        drift(buf,phase)
        frame = flames(buf,phase).convert("RGBA")
        puffs(frame,phase)
        frame.paste(background,(0,0),fixed)
        bg = project(frame)
        canvas = Image.new("RGBA",tuple(scene["canvas"]))
        canvas.alpha_composite(bg)
        canvas.alpha_composite(floor,(0,floor_y))
        return canvas.convert("RGB"),bg
    return render,floor


def find_encoder():
    binary = shutil.which("ffmpeg")
    if binary:
        return binary
    local = ROOT/".venv-streamlit-test/Lib/site-packages/imageio_ffmpeg/binaries"
    binary = next(local.glob("ffmpeg-*.exe"),None)
    if binary:
        return str(binary)
    import imageio_ffmpeg
    return imageio_ffmpeg.get_ffmpeg_exe()


def export(render,folder):
    first,bg = render(0)
    bg.save(folder/"background.png")
    encode = gif_encoder(first)
    frames = []
    width,height = first.size
    command = [find_encoder(),"-hide_banner","-loglevel","error","-y",
               "-f","rawvideo","-pix_fmt","rgb24","-s",f"{width}x{height}",
               "-framerate",str(1000//FRAME_MS),"-i","pipe:0","-an",
               "-vf","scale=out_color_matrix=bt709:flags=accurate_rnd+full_chroma_int",
               "-c:v","libx264","-preset","medium","-crf","11","-pix_fmt","yuv420p",
               "-colorspace","bt709","-color_primaries","bt709","-color_trc","bt709",
               "-movflags","+faststart",str(folder/f"{SCENE_ID}.mp4")]
    with subprocess.Popen(command,stdin=subprocess.PIPE) as video:
        with video.stdin as stream:
            for i in range(FRAME_COUNT):
                rgb = first if i==0 else render(i)[0]
                stream.write(rgb.tobytes())
                frames.append(encode(rgb))
                if i%25==0:
                    print("Frame",i,flush=True)
        if video.wait():
            raise subprocess.CalledProcessError(video.returncode,command)
    frames[0].save(folder/f"{SCENE_ID}.gif",save_all=True,append_images=frames[1:],
                   duration=FRAME_MS,loop=0,disposal=1,transparency=255,optimize=True)


def main():
    render,floor = build()
    OUTPUT.mkdir(exist_ok=True)
    metadata_path = OUTPUT/"layout.json"
    if metadata_path.exists():
        metadata = json.loads(metadata_path.read_text(encoding="utf8"))
    else:
        layouts = json.loads((LAYERS/"layout.json").read_text(encoding="utf8"))
        src = next(item for item in layouts["scenes"] if item["id"]==SCENE_ID)
        scale = round(540/src["canvas"][1],6)
        walk = [src["walkYSource"][0]-144,src["walkYSource"][1]]
        metadata = dict(id=SCENE_ID,canvas=src["canvas"],worldOrigin=[0,0],
                        worldPixelsPerSourcePixel=scale,walkYSource=walk,
                        walkYWorld=[round(y*scale,2) for y in walk],
                        background=dict(file="background.png",offset=[0,0]),
                        floor=dict(file="floor.png",offset=[0,497]),
                        seam=[[x,y-144] for x,y in src["seam"]])
    metadata["preview"] = dict(file=f"{SCENE_ID}.gif",frames=FRAME_COUNT,frameMs=FRAME_MS,loop=True)
    metadata["video"] = dict(file=f"{SCENE_ID}.mp4",frames=FRAME_COUNT,fps=1000//FRAME_MS)
    with tempfile.TemporaryDirectory(dir=OUTPUT) as temp:
        stage = Path(temp)
        export(render,stage)
        floor.save(stage/"floor.png")
        (stage/"layout.json").write_text(json.dumps(metadata,indent=2)+"\n",encoding="utf8")
        for path in stage.iterdir():
            path.replace(OUTPUT/path.name)


if __name__=="__main__":
    main()
