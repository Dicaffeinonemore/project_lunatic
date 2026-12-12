"""Render 09 at native resolution from element layers and the wagon parts sheet.
Requires Pillow and NumPy. Run from the repository root with Python.
"""
from math import sin, cos, pi, tau
from pathlib import Path
from random import Random
import json

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from animate_prologue_approach import vapor_sprite, blend_sprite, fade_lifetime
from animate_riverside_escape import effects, byte
from moon_field_grain import grain_renderer
from prologue_dirt_detail import enhance_dirt_floor

ROOT = Path(__file__).resolve().parents[1]
LAYERS = ROOT / "output/prologue-maps-v3-forest-layers"
NAME = "09-windswept-blood-moon-field"
SCENE = LAYERS / NAME
OUT = SCENE / "animation"
COUNT, MS = 175, 40
LIFT = 146


def lookup(file):
    data = json.loads((LAYERS / file).read_text(encoding="utf8"))
    return next(s for s in data["scenes"] if s["id"] == NAME)


layout = lookup("layout.json")
elements = lookup("element-layout.json")
W, H = layout["canvas"]
SEAM = layout["floor"]["offset"][1]
FLOOR = SEAM - LIFT


def layer(*names):
    im = Image.new("RGBA", (W, H))
    for item in elements["layers"]:
        if not names or item["id"] in names:
            im.alpha_composite(Image.open(LAYERS / item["file"]), tuple(item["offset"]))
    return im


def mask(*names):
    return layer(*names).getchannel("A")


def road():
    """Extend the center of the dirt lane, keeping the original front and rear edges."""
    original = Image.open(SCENE/"floor.png")
    src = np.array(original.convert("RGB"))
    soil = src[:32]
    for i,offset in enumerate([383,1079,196,644,1255,0]):
        if offset:
            # Sample the clear center of the path, omitting the clumps of roots.
            xs = np.arange(W) + offset
            donor = 255 + np.abs((xs % 3260)-1630)
            strip = src[13:57,donor]
            if i%2:
                strip = strip[::-1]
        else:
            strip = src[16:]
        # Find a low-contrast join through the overlapping textures.
        diff = soil[-15:].astype(float)-strip[:15]
        cost = np.sum(diff**2,2)
        back = np.zeros_like(cost,dtype=int)
        for x in range(1,W):
            prev = np.pad(cost[:,x-1],1,constant_values=np.inf)
            steps = np.stack((prev[:-2],prev[1:-1]-80,prev[2:]))
            cost[:,x] += steps.min(0)
            back[:,x] = steps.argmin(0)-1
        cut = [cost[:,-1].argmin()]
        for x in range(W-1,0,-1):
            cut.append(cut[-1]+back[cut[-1],x])
        k = np.clip(.5+.37*(np.arange(15)[:,None]-cut[::-1]),0,1)
        soil[-15:] = byte(soil[-15:]-diff*k[...,None])
        soil = np.concatenate([soil,strip[15:]])
    assert len(soil)==H-FLOOR
    y,x = np.indices(soil.shape[:2])
    shade = np.clip((y-20)/225,0,1)
    gain = 1 + shade*(.04*np.cos(.011*x+.031*y)-.16)
    result = Image.fromarray(byte(soil*gain[...,None])).convert("RGBA")
    result.paste(original.crop((0,0,W,16)))
    return enhance_dirt_floor(result, seed=909, bottom_keep=26, top_keep=18)


def framing(art):
    # Reframe the foreground without cropping the tree canopy or squashing the moon.
    h = art.height-LIFT
    y,x = np.indices((h,W))
    sy = np.interp(y,[0,148,275,443,FLOOR,h-1],[0,195,363,589,SEAM,art.height-1])
    disk = np.clip((121-np.hypot(x-1432,y-84))/42,0,1)
    sy += disk*(y+13-sy)
    row = sy.astype(int)
    gain = (sy-row).astype("f")[...,None]
    alpha = art.getchannel("A").crop((0,LIFT,W,art.height))
    def project(frame):
        src = np.asarray(frame)
        result = Image.fromarray(byte(src[row,x]*(1-gain)+src[(row+1).clip(max=art.height-1),x]*gain+.5))
        result.putalpha(alpha)
        return result
    return project


KIT = OUT/"wagon-parts.png"
GROUND = 477
# Anchor, canvas scale, facing left and phase for each original idle_right atlas.
# Tuned for 540px full-height viewport (worldPixelsPerSourcePixel = 540/724 = 0.745856)
# so captain (~101 world px) and guards (~93-97 world px) match Barel (102px) & Viesa (98px).
GUARDS = {
    "swordsman": ((1170,480), .270, True, .08),
    "archer": ((1240,469), .262, False, .39),
    "captain": ((1328,481), .252, True, .65),
    "spearman": ((2090,478), .270, True, .81),
}


def grade(image,rgb,extra=0):
    rgba = np.array(image)
    rgba[:,:,:3] = byte(rgba[:,:,:3]*np.array(rgb)+extra)
    return Image.fromarray(rgba)


def match_hero_ink_and_tone(image, rgb_tint=(1.0, 0.92, 0.84), highlight_boost=1.24, shadow_depth=0.86):
    """Align convoy outline darkness and highlight/shadow contrast with Barel & Viesa sprites."""
    rgba = np.array(image.convert("RGBA")).astype("f")
    rgb = rgba[:, :, :3] * np.array(rgb_tint)
    # Luminance-based contrast curve: deepen dark folds and lift specular highlights toward p98~185
    lum = rgb.mean(axis=2, keepdims=True) / 255.0
    gain = shadow_depth + (highlight_boost - shadow_depth) * np.clip((lum - 0.12) / 0.58, 0.0, 1.0)
    rgb = rgb * gain
    # Crisp dark-ink outline along outer sprite silhouette (matching player sprites)
    a = rgba[:, :, 3]
    alpha_img = Image.fromarray(byte(a))
    eroded = np.array(alpha_img.filter(ImageFilter.MinFilter(3))).astype("f")
    edge_band = np.clip((a - eroded) / 255.0, 0.0, 1.0)
    fringe = np.clip((215.0 - a) / 160.0, 0.0, 1.0) * (a > 24.0)
    ink_weight = np.clip(np.maximum(edge_band * 0.72, fringe * 0.92), 0.0, 0.95)[..., None]
    ink_color = np.array([15.0, 9.0, 11.0])
    rgb = rgb * (1.0 - ink_weight) + ink_color * ink_weight
    # Firm up soft anti-aliased edge alpha slightly so sprites don't look hazy
    a_sharp = np.where(a < 22, 0.0, np.clip((a - 22.0) * 1.15, 0.0, 255.0))
    out = np.dstack([byte(rgb), byte(a_sharp)])
    return Image.fromarray(out)


def reins(frame,p1,p2,slack):
    line = ImageDraw.Draw(frame)
    points = []
    for j in range(17):
        t = j/16
        points.append((round(p1[0]*(1-t)+t*p2[0]),round(p1[1]*(1-t)+t*p2[1]+slack*4*t*(1-t))))
    line.line(points,(28,11,8),3)
    line.line([(x,y-1) for x,y in points],(160,86,36),1)


def wagon():
    raw = Image.open(KIT).convert("RGBA")
    alpha = raw.getchannel("A").point(lambda a: 0 if a<28 else min(255,round(a*1.03)))
    raw.putalpha(alpha)
    sheet = match_hero_ink_and_tone(raw, (1.0, 0.92, 0.84), highlight_boost=1.20, shadow_depth=0.88)
    cart = sheet.crop((0,0,1254,600)).resize((316,152),Image.Resampling.LANCZOS)
    hoop = sheet.crop((4,798,382,1176)).resize((184,184),Image.Resampling.LANCZOS)
    rim_detail = ImageDraw.Draw(hoop)
    for i in range(3):
        rim_detail.arc((11,11,173,173),i*120+7,i*120+21,(56,31,22),8)
        rim_detail.arc((11,11,173,173),i*120+9,i*120+19,(210,142,71),3)
    # Use the full standing pose, with all hooves planted on the road.
    horse = sheet.crop((382,610,1254,1214)).resize((224,155),Image.Resampling.LANCZOS)
    left,g = 1388,GROUND
    frame = Image.new("RGBA",(W,H))
    pen = ImageDraw.Draw(frame)
    def shadow(x,y,w,h):
        pen.ellipse((x-w,y-h,x+w,y+h),(22,8,6,204))

    shadow(left+162,g,152,9)
    shadow(left+472,g-6,116,10)
    for (x,y),_,_,_ in GUARDS.values():
        shadow(x,y,30,5)
    frame = frame.filter(ImageFilter.GaussianBlur(1.5))
    d = ImageDraw.Draw(frame)
    for offset,depth,art in [(46,-11,grade(horse,(.69,.66,.68))),(0,0,horse)]:
        x,y = left+338+offset,g+depth
        frame.alpha_composite(art,(x,y-155))
        shaft = (left+272,g-55,x+164,y-86)
        d.line(shaft,(23,11,8),6)
        d.line(shaft,(132,67,32),3)
        d.line((shaft[0],shaft[1]-1,shaft[2],shaft[3]-1),(214,134,57),1)
        reins(frame,(left+298,g-120 if depth else g-112),(x+208,y-108),22)
    d.rectangle((left+36,g-54,left+270,g-38),(47,24,14),(20,8,6),3)
    d.line((left+60,g-38,left+256,g-38),(126,65,31),3)
    frame.alpha_composite(cart,(left,g-188))
    for axle,r in [(62,43),(260,37)]:
        rim = hoop.resize((2*r+2,2*r+2),Image.Resampling.LANCZOS)
        frame.alpha_composite(rim,(left+axle-r-1,g-2*r-1))
    return frame


def idle_frames(role):
    (x,y),scale,flip,_ = GUARDS[role]
    folder = OUT/"militia"/role
    doc = json.loads((folder/"atlas.json").read_text(encoding="utf8"))
    meta = doc["meta"]
    # The captain uses the nested atlas schema without a pivot. Anchor at
    # the midpoint of his stance and the common sole line of the 25 frames.
    pivot = meta.get("pivot",{"x":380/768,"y":646/768})
    frames = []
    with Image.open(folder/"spritesheet.png") as sheet:
        for i in range(meta.get("loopStart",0),meta.get("loopEnd",len(doc["frames"])-1)+1):
            f = doc["frames"][str(i)]
            f = f.get("frame",f)
            left,top,w,h = (f[k] for k in ("x","y","w","h"))
            size = round(w*scale),round(h*scale)
            sprite = sheet.crop((left,top,left+w,top+h)).convert("RGBA")
            sprite = sprite.resize(size,Image.Resampling.LANCZOS)
            if flip:
                sprite = sprite.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            px = 1-pivot["x"] if flip else pivot["x"]
            box = sprite.getbbox()
            dest = x-round(px*size[0])+box[0],y-round(pivot["y"]*size[1])+box[1]
            frames.append((match_hero_ink_and_tone(sprite.crop(box),(1,.92,.84),highlight_boost=1.26,shadow_depth=0.84),dest))
    return frames


def standing_party():
    parked = wagon()
    actors = [(idle_frames(role),spec[3]) for role,spec in GUARDS.items()]
    def render(t):
        result = parked.copy()
        for frames,phase in actors:
            sprite,dest = frames[int(((3*t+phase)%1)*len(frames))]
            result.alpha_composite(sprite,dest)
        return result
    return render


# Flame roots at gaps in the roofs, tree crowns and horizon, in source coordinates.
FIRES = [(222,291,12,30),(267,268,22,50),(313,276,26,27),(369,270,23,42),
         (395,259,22,47),(451,256,22,30),(475,241,14,39),(578,277,17,39),
         (654,289,24,32),(705,308,22,25),(814,174,17,32),(859,136,11,25),
         (940,298,19,41),(969,250,23,35),(988,239,15,28),(1020,255,17,31),
         (1104,214,28,37),(1154,207,17,34),(1202,235,17,39),(1248,253,21,44),
         (1306,264,24,42),(1346,275,24,32),(1381,284,21,24),(1418,341,39,26),
         (1466,333,23,33),(1513,318,13,31),(1655,297,15,32),(1729,279,15,39),
         (1820,244,14,33),(2015,242,18,38),(2043,226,23,43),(2076,206,19,41),
         (2120,119,15,38),(2153,178,14,35)]


def wildfire(src):
    rng = Random(37)
    tongues,sparks = [],[]
    for x,y,w,h in FIRES:
        for i in range(1+w//6):
            tongues.append((x+rng.uniform(-w,w)*.49,y+rng.uniform(-4,3),
                            h*rng.uniform(.6,1.25),rng.uniform(2,4.2),rng.random(),rng.randint(7,14)))
        for i in range(12):
            sparks.append((x+rng.uniform(-w,w),y,rng.random(),rng.randrange(3,8),
                           rng.uniform(33,147),rng.uniform(10,69),rng.uniform(.65,1.7)))
    fire = mask("distant-forest-fire")
    heat = np.asarray(fire.filter(ImageFilter.GaussianBlur(11)))[:len(src)]
    red,green,blue = src.astype(int).transpose(2,0,1)
    hot = (heat>25)&(red>136)&(green>blue*1.35)&(red>green*1.25)
    y,x = np.nonzero(hot)
    yf,xf = y.astype("f"),x.astype("f")
    gy,gx = np.nonzero(heat>17)
    energy = heat[gy,gx].astype("f")/255
    def paint(buf,a):
        slow = np.sin(gx*.025-gy*.047+a*5)+.6*np.cos(gx*.09+gy*.06+8*a)
        buf[gy,gx] = byte(src[gy,gx]+(energy*slow)[:,None]*[21,7,2])
        rise = np.sin(.15*yf+.064*xf+10*a+.9*np.sin(xf*.081+3*a))
        curl = np.cos(.19*xf-.24*yf-13*a+rise)
        glow = np.sin(.046*xf-.014*yf+a*5)
        dx = np.rint(2.4*rise+1.4*curl+1.2*glow).astype(int)
        dy = np.rint(4.5*glow+4*rise+2*curl).astype(int)
        u,v = (x+dx).clip(0,W-1),y+dy
        k = .61*hot[v,u,None]
        buf[y,x] = byte((buf[y,x]*(1-k)+src[v,u]*k)*(1+.14*rise+.10*curl+.13*glow)[:,None]
                        + np.maximum(0,rise+glow)[:,None]*[4,17,1])
    return paint,(tongues,sparks,[])


def haze(src):
    blockers = np.asarray(mask("foreground-oak","left-rim-trees","right-rim-firs-and-oaks",
                               "blood-moon","distant-village"))
    clouds = [vapor_sprite(164+16*i,120+11*i,84+i,False) for i in range(5)]
    mist = [grade(vapor_sprite(218,52,140+i,False),(1,1,1),[71,29,17]) for i in range(4)]
    flows = []
    for name,dx,dy in [("rising-smoke",46,31),("drifting-ground-smoke",-54,4)]:
        m = mask(name)
        valid = np.asarray(m)>0
        y,x = np.nonzero(valid)
        weight = np.asarray(m.filter(ImageFilter.GaussianBlur(9)))[y,x,None].astype("f")/255
        flows.append((x,y,weight,valid,dx,dy))
    def paint(buf,t):
        # Two staggered advection passes crossfade as the source texture wraps.
        for x,y,weight,valid,dx,dy in flows:
            mix = np.zeros_like(src[y,x],dtype="f")
            for offset in (0,.5):
                u = (t*3+offset)%1
                xx = (x+np.rint((u-.5)*dx+4*np.sin(.051*y+tau*t*3)).astype(int)).clip(0,W-1)
                yy = (y+np.rint((u-.5)*dy+3*np.cos(.04*x+tau*t*2)).astype(int)).clip(0,len(src)-1)
                k = valid[yy,xx,None] * sin(pi*u)**2
                mix += k*(src[yy,xx].astype("f")-src[y,x])
            buf[y,x] = byte(buf[y,x]+weight*mix+.5)
    def volume(frame,t):
        for i,(x,y,dx,dy) in enumerate([(1213,233,-301,264),(1348,270,-345,257),
                                        (1144,207,-213,237),(406,253,-104,183),(2038,228,-179,190)]):
            for j,p in enumerate(clouds):
                u = (t+.2*j+.39*i)%1
                scale = (.55+.82*u)*(.67 if i>=3 else 1)
                puff = p.resize((round(p.width*scale),round(p.height*scale)),Image.Resampling.BILINEAR)
                blend_sprite(frame,puff,x+dx*u+14*sin(tau*u+i),y-dy*u+9*cos(10*u+j),
                             .73*fade_lifetime(u,.31),blockers)
        for i,start in enumerate([750,920,1135,1570,1710,1910]):
            for j,p in enumerate(mist):
                u = (t+j/4+.67*i)%1
                blend_sprite(frame,p,start+245*u,351-14*u+7*sin(6*u+i),
                             .45*fade_lifetime(u,.26))
    return paint,volume


def build():
    original = Image.open(SCENE/"background.png")
    art = layer().crop((0,0,W,original.height))
    art.paste(original.crop((0,SEAM,W,original.height)),(0,SEAM))
    src = np.array(art.convert("RGB"))
    floor = road()
    project = framing(art)
    fixed = mask("low-stone-wall","wall-posts","foreground-oak","roadside-vegetation-and-stones")
    wind = grain_renderer(src,mask("windswept-meadow"),fixed,COUNT)
    fire,particles = wildfire(src)
    smoke,puffs = haze(src)
    party = standing_party()

    def render(i):
        t = (i%COUNT)/COUNT
        buf = src.copy()
        wind(buf,i%COUNT)
        fire(buf,tau*t)
        smoke(buf,t)
        sky = Image.fromarray(buf)
        effects(sky,particles,t)
        sky = sky.convert("RGBA")
        puffs(sky,t)
        bg = project(sky.convert("RGB"))
        frame = Image.new("RGBA",(W,H))
        frame.alpha_composite(bg)
        frame.alpha_composite(floor,(0,FLOOR))
        convoy = party(t)
        frame.alpha_composite(convoy)
        return frame.convert("RGB"),bg,convoy
    return render,floor


def encoder(first):
    # Fixed palette and a reserved transparency slot for compressed frame deltas.
    sample = Image.new("RGB",(W,H+162))
    sample.paste(first)
    for j,(x,y) in enumerate([(1350,0),(1090,323),(1230,321),(1765,319),(370,82),(1370,292)]):
        sample.paste(first.crop((x,y,x+362,y+162)),(j*362,H))
    palette = sample.quantize(colors=255,method=Image.Quantize.MEDIANCUT).getpalette()[:765]
    colors = np.asarray(palette).reshape(-1,3).astype("f")
    table = np.empty(64**3,dtype="uint8")
    for left in range(0,len(table),4096):
        n = np.arange(left,left+4096)
        points = np.stack([n>>12,n>>6 & 63,n & 63],axis=1).astype("f")*4+1.5
        dist = sum((points[:,j,None]-colors[:,j])**2 for j in range(3))
        table[left:left+4096] = dist.argmin(1)
    def encode(frame):
        r,g,b = np.asarray(frame).astype(np.uint32).transpose(2,0,1)>>2
        result = Image.fromarray(table[(r<<12)+(g<<6)+b])
        result.putpalette(palette+[0,0,0])
        return result
    return encode


def main():
    render,floor = build()
    first,bg,convoy = render(0)
    bg.save(OUT/"background.png")
    floor.save(OUT/"floor.png")
    box = convoy.getbbox()
    convoy.crop(box).save(OUT/"convoy.png")
    walk = [490,layout["walkYSource"][1]]
    world_scale = round(540 / H, 6)
    metadata = {k:layout[k] for k in ("id","canvas")}
    metadata.update(worldOrigin=[0,0],
                    worldPixelsPerSourcePixel=world_scale,
                    background={"file":"background.png","offset":[0,0]},
                    floor={"file":"floor.png","offset":[0,FLOOR]},
                    backdrop={"file":"convoy.png","offset":list(box[:2]),"layer":"background"},
                    seam=[[x,y-LIFT] for x,y in layout["seam"]],
                    walkYSource=walk,walkYWorld=[round(world_scale*y,2) for y in walk],
                    preview={"file":NAME+".gif","frames":COUNT,"frameMs":MS,"loop":True})
    (OUT/"layout.json").write_text(json.dumps(metadata,indent=2)+"\n",encoding="utf8")
    encode = encoder(first)
    frames = [encode(first)]
    for i in range(1,COUNT):
        frames.append(encode(render(i)[0]))
        if i%25==0:
            print("Frame",i,flush=True)
    frames[0].save(OUT/(NAME+".gif"),save_all=True,append_images=frames[1:],
                   duration=MS,loop=0,disposal=1,transparency=255,optimize=True)


if __name__ == "__main__":
    main()
