"""Render the layered riverside panorama. Run with Python, Pillow and NumPy."""
import json
from math import sin, cos, pi, tau
from pathlib import Path
from random import Random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from prologue_dirt_detail import enhance_dirt_floor

ROOT = Path(__file__).resolve().parents[1]
LAYERS = ROOT / "output/prologue-maps-v3-forest-layers"
NAME = "08-riverside-escape"
SCENE = LAYERS / NAME
OUT = SCENE / "animation"
COUNT, MS = 140, 50
LIFT = 96


def lookup(file):
    data = json.loads((LAYERS / file).read_text(encoding="utf8"))
    return next(s for s in data["scenes"] if s["id"] == NAME)


layout = lookup("layout.json")
elements = lookup("element-layout.json")
W, H = layout["canvas"]


def layer(*names):
    im = Image.new("RGBA", (W, H))
    for item in elements["layers"]:
        if not names or item["id"] in names:
            im.alpha_composite(Image.open(LAYERS / item["file"]), tuple(item["offset"]))
    return im


def mask(*names):
    return layer(*names).getchannel("A")


def byte(a):
    return np.clip(a, 0, 255).astype("uint8")


def extend_road(floor):
    """Join staggered samples of open dirt along minimum-error seams."""
    src = np.array(floor.convert("RGB"))
    road = src[:48].copy()
    for k, offset in enumerate([681, -756, 1156, 0]):
        strip = np.roll(src[13:67] if offset else src[46:], offset, axis=1)
        if offset:
            # Blend across the join between the two ends of the panorama.
            join = offset % W
            fade = np.hanning(78)[20:58]
            fade = np.minimum(1, (fade-.5)*3)[None,:,None]
            region = strip[:,join-19:join+19]
            region[:] = byte(region*(1-fade) + src[16:70,864:902]*fade)
        if k == 1:
            strip = strip[:, ::-1]
        overlap = len(road) + len(strip) - len(src) - LIFT if k == 3 else 17
        diff = road[-overlap:].astype(float) - strip[:overlap]
        cost = np.sum(diff**2, axis=2)
        previous = np.zeros_like(cost, dtype=int)
        for i in range(1, W):
            v = np.pad(cost[:, i-1], 1, constant_values=np.inf)
            candidates = np.stack([v[:-2], v[1:-1]-80, v[2:]])
            previous[:, i] = candidates.argmin(0)-1
            cost[:, i] += candidates.min(0)
        cut = [cost[:, -1].argmin()]
        for i in range(W-1, 0, -1):
            cut.append(cut[-1] + previous[cut[-1], i])
        alpha = np.clip((np.arange(overlap)[:, None] - cut[::-1]) * .42 + .5, 0, 1)
        road[-overlap:] = byte(road[-overlap:] + alpha[..., None] * -diff)
        road = np.concatenate([road, strip[overlap:]])
    y, x = np.mgrid[:len(road), :W]
    shade = np.clip((y-25)/205, 0, 1)
    road = byte(road * (1 - .16 * shade + .038 * np.sin(.009*x+.016*y)*shade)[..., None])
    result = Image.fromarray(road).convert("RGBA")
    result.paste(floor.crop((0, 0, W, 25)))
    return enhance_dirt_floor(result, seed=808, bottom_keep=24, top_keep=20)


# The cloth starts below the fixed suspension loops. Trace each individual tear.
FLAGS = [
    (182, 225, 21, [(142,182),(227,182),(228,260),(227,284),(226,343),(217,314),
                    (215,376),(206,340),(199,381),(198,364),(194,397),(184,417),
                    (180,372),(174,392),(170,362),(169,337),(165,329),(161,348),
                    (159,343),(154,357),(152,354),(146,376),(144,318),(143,245)]),
    (321, 132, 13, [(908,321),(955,321),(955,379),(954,444),(948,415),(945,431),
                    (943,419),(939,444),(937,438),(935,455),(931,435),(928,439),
                    (924,418),(920,428),(918,408),(914,416),(909,438)]),
    (207, 181, 18, [(2078,207),(2155,207),(2154,301),(2153,374),(2147,349),
                    (2144,359),(2141,330),(2137,355),(2136,348),(2133,358),
                    (2129,371),(2126,365),(2123,392),(2119,379),(2116,356),
                    (2111,365),(2108,331),(2100,351),(2096,334),(2080,365)]),
]
RIDGE = [(972,380),(1001,375),(1028,372),(1054,368),(1083,363),(1111,358),
         (1135,356),(1165,353),(1185,352),(1225,350),(1260,351),(1289,353),
         (1310,355),(1335,359),(1355,363),(1371,366),(1395,372),(1410,375),
         (1437,384),(1460,394),(1491,398),(1514,394),(1544,384),(1590,377)]
ridge = np.interp(np.arange(W), *zip(*RIDGE))


def cloth_layers(base):
    cloth = []
    for i, (top, length, strength, outline) in enumerate(FLAGS):
        cut = Image.new("L", base.size)
        ImageDraw.Draw(cut).polygon(outline, 255)
        left, _, right, bottom = cut.getbbox()
        box = left-36, top, right+44, bottom+14
        patch = base.crop(box)
        alpha = cut.crop(box)
        # Restore shaded wall and timbers behind the moving silhouette.
        y, x = np.indices((patch.height, patch.width))
        edge = 36 + (right-left)
        donor = np.where(x < (edge+36)*.5, 31-(36-x)%24, edge+4+(x-edge)%26)
        if i == 2:
            donor = 31-(36-x)%29
        wall = np.asarray(base)[top+y, np.clip(box[0]+donor, 0, W-1)]
        shadow = .58 + .22*np.clip(abs(x-(36+edge)*.5)/(edge-36)*2,0,1)
        base.paste(Image.fromarray(byte(wall*shadow[...,None])), box, alpha)
        patch.putalpha(alpha)
        cloth.append((box, np.array(patch), y/length, x.astype(float), strength))
    return cloth


def fly(frame, cloth, a):
    for i, (box, src, h, x, power) in enumerate(cloth):
        u = a*3 - 6.1*h + .85*i
        gust = a*5 - 9*h - x*.042 + i
        wave = np.sin(2*u + .071*x)
        amp = np.minimum(1, h)**1.22
        bias = -.06 if i == 2 else .39
        dx = amp * power * (bias + .78*np.sin(u) + .32*np.sin(gust) + .12*wave)
        dy = amp * power * (.20*np.cos(gust) + .16*wave - .26*(dx/power)**2)
        yy = np.arange(src.shape[0])[:, None]
        sx = np.rint(x-dx).astype(int).clip(0,src.shape[1]-1)
        sy = np.rint(yy-dy).astype(int).clip(0,src.shape[0]-1)
        flag = src[sy,sx]
        light = 1 + np.minimum(h*3,1)*(.16*wave+.10*np.cos(gust*2)+.07*np.sin(u))
        flag[:,:,:3] = byte(flag[:,:,:3]*light[...,None])
        piece = Image.fromarray(flag)
        frame.paste(piece,box,piece)


def empty_bridge(base):
    # The extracted layer is a coarse matte. Include the outlines and feet.
    matte = mask("bridge-villagers")
    pen = ImageDraw.Draw(matte)
    for poly in [
        [(1130,358),(1143,346),(1134,344),(1150,322),(1167,327),(1166,351),(1145,355)],
        [(1206,353),(1221,325),(1239,320),(1253,352)],
        [(1283,356),(1302,327),(1316,320),(1317,340),(1323,358)],
    ]:
        pen.polygon(poly,255)
    cut = matte.crop((1116,286,1338,362)).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(2))
    y,x = np.mgrid[286:362,1116:1338]
    alpha = np.asarray(cut).copy()
    alpha[y>=np.rint(ridge[x])] = 0
    src = np.asarray(base)
    patch = src[y-65,x-7].astype(float)
    patch += np.clip((y-295)/60,0,1)[...,None]*[27,4,0]
    base.paste(Image.fromarray(byte(patch)), (1116,286), Image.fromarray(alpha))


# Coordinates are in the original painting. Keep the faces and bodices intact.
BODIES = [
    ((1157,328), [(1151,325),(1154,315),(1157,310),(1162,309),(1165,303),(1170,301),
                  (1175,303),(1177,305),(1175,312),(1172,315),(1170,317),(1168,322),(1163,330)]),
    ((1231,331), [(1222,327),(1229,316),(1234,314),(1238,308),(1243,305),
                  (1248,307),(1249,310),(1245,316),(1244,320),(1242,329),(1237,333)]),
    ((1303,338), [(1297,336),(1304,326),(1308,321),(1312,320),(1316,322),
                  (1315,328),(1312,331),(1309,339)]),
]


def costumes(original):
    sprites = []
    for (x,y), contour in BODIES:
        cut = Image.new("L", original.size)
        ImageDraw.Draw(cut).polygon(contour,255)
        part = original.crop((x-12,y-32,x+24,y+5))
        part.putalpha(cut.crop((x-12,y-32,x+24,y+5)))
        sprites.append(part.resize((108,111),Image.Resampling.NEAREST))
    return sprites


def runner(parts, kind, phase, variant):
    """Hip-relative running rig, with a planted foot, push-off and airborne recovery."""
    a = phase*tau
    small = kind == 2
    size = .68 if small else 1
    ink = (24,11,10)
    dark = (51,26,19)
    leather = (103,54,28)
    sleeve = [(149,90,51),(83,39,24),(189,118,71)][kind]
    shine = [(243,177,111),(176,96,53),(255,195,128)][kind]
    if variant:
        sleeve,shine = ((116,45,24),(222,102,49)) if kind != 1 else ((89,69,58),(197,147,102))
    im = Image.new("RGBA",(240,228))
    d = ImageDraw.Draw(im)
    def pos(x,y):
        return round(120+3*size*x),round(102+3*size*y)
    def line(points,c,w):
        q = [pos(*p) for p in points]
        width = round(3*size*w)
        d.line(q,c,width,joint="curve")
        r = width//2
        for x,y in q:
            d.ellipse((x-r,y-r,x+r,y+r),fill=c)
    def poly(points,c):
        d.polygon([pos(*p) for p in points],fill=c)
    def limb(joints,w,c,lit):
        line(joints,ink,w+2.5)
        line(joints,c,w)
        line([(x+.25*w,y-.22*w) for x,y in joints],lit,w*.29)
    def leg(t,near):
        # From contact to toe-off, the planted foot travels back under the hips.
        keys = [(9,30), (3,29), (-3,28), (-9,30), (-15,28), (-21,22),
                (-23,15), (-19,13), (-12,15), (-3,17), (7,20), (12,25),(9,30)]
        u = (t%tau)/tau*12
        i = int(u)
        fx,fy = [p+(q-p)*(u-i) for p,q in zip(keys[i],keys[i+1])]
        reach = (fx*fx+fy*fy)**.5
        bend = max(0,16.4**2-(reach/2)**2)**.5
        knee = fx/2+fy*bend/reach,fy/2-fx*bend/reach
        toe = fx+5,fy+2+(3 if fx<-9 else 0)
        limb([(fx,fy),toe],3,dark,leather)
        limb([knee,(fx,fy)],4,dark,leather if near else dark)
        limb([(0,0),knee],6.3,leather if near else dark,(151,86,47) if near else leather)
    def arm(t,near):
        swing = -cos(t-.16)
        shoulder = (5 if near else 9,-12.5)
        elbow = shoulder[0]-3+10.7*swing, shoulder[1]+11.5-4*swing*swing
        wrist = elbow[0]+9+1.5*swing,elbow[1]-3-6*swing
        limb([elbow,wrist],3.6,sleeve if near else dark,shine if near else leather)
        limb([shoulder,elbow],5.6,sleeve if near else dark,shine if near else leather)
        limb([wrist,(wrist[0]+1.6,wrist[1]-.7)],3.1,(201,124,71),(255,200,136))
    leg(a+pi,False)
    arm(a+pi,False)
    leg(a,True)
    flutter = sin(2*a+.4)
    if kind == 1:
        left = -21 + 4*flutter
        right = 11 + 4*cos(2*a)
        poly([(-6,-4),(7,-1),(right+2,14),(right+4,23),(-7,26),(left-4,21)],ink)
        poly([(-5,-3),(6,0),(right,15),(right+1,21),(-6,24),(left,20)],(118,68,46))
        pale = (222,166,118) if not variant else (155,105,70)
        poly([(-2,0),(6,1),(right,16),(right-1,20),(-7,23),(left+6,20)],pale)
        poly([(3,2),(-2+4*flutter,22),(-10,23)],(139,83,55))
        poly([(3,6),(right-1,14),(right-5,13)],(246,187,131) if not variant else shine)
        line([(-2,5),(-10+flutter,17),(left+7,21)],(184,126,89),1.5)
        line([(3,9),(6+flutter,18),(right-4,21)],(167,105,69),1.6)
        line([(6,2),(right-1,15),(right-4,18)],shine,1.3)
    else:
        hem = -15+3*flutter
        poly([(-6,-5),(7,0),(10,11),(-6,15),(hem-4,12)],ink)
        poly([(-6,-3),(6,1),(8,10),(-6,13),(hem,11)],leather if not variant else sleeve)
        poly([(-3,0),(1,1),(-7,12),(hem+4,11)],(72,31,18))
        line([(-4,0),(-9,6),(hem+2,10)],(130,72,38),1.7)
        line([(-1,10),(1,7),(2,3)],(164,93,46),1.4)
        line([(5,2),(7,9)],shine,1.3)
    if variant or small:
        line([(4,-15),(-7,-11),(-14,-9+flutter*3),(-23,-6+4*cos(2*a))],ink,4)
        line([(4,-15),(-7,-11),(-14,-9+flutter*3),(-23,-6+4*cos(2*a))],(153,42,17),2.5)
    im.alpha_composite(parts[kind],(84,6))
    if variant and kind == 0:
        poly([(6,-20),(10,-26),(16,-27),(20,-24),(13,-23),(9,-18)],(69,30,18))
        line([(9,-22),(12,-25),(17,-25)],(128,64,31),1.6)
    if kind == 1:
        line([(8,-16),(2,-17),(-6,-13+flutter),(-11,-14+2*flutter)],ink,3.5)
        line([(8,-16),(2,-17),(-6,-13+flutter),(-11,-14+2*flutter)],sleeve,2.1)
    line([(-6,-2),(5,1)],ink,2.1)
    line([(4,0),(5,0)],(228,148,72),1.5)
    arm(a,True)
    pixel = np.array(im.resize((80,76),Image.Resampling.LANCZOS))
    # Small-scale mottling matches the broken highlights on the painted torsos.
    y,x = np.indices(pixel.shape[:2])
    light = .96+.11*np.sin(x*.78+y*.37)+.065*np.sin(x*3.72-y*1.34)
    pixel[:,:,:3] = byte(pixel[:,:,:3]*light[...,None])
    return Image.fromarray(pixel)


# Stagger families, entrances, stride lengths and timing. Travel one procession per loop.
CROWD = [(0,0,13,0),(75,1,14,0),(141,2,17,0),(343,0,14,1),(400,2,18,1),
         (475,1,13,1),(557,0,12,0),(639,0,14,1),(699,1,14,0),(783,2,17,0)]


def cross_bridge(frame, runners, phase):
    box = (950,264,1590,416)
    people = Image.new("RGBA",(640,152))
    for j,(spacing,kind,cycles,variant) in enumerate(CROWD):
        x = round(855 + (300 + 924*phase + spacing)%924)
        if x<940 or x>1590:
            continue
        step = (phase*cycles + j*.37)%1
        lift = 1.85*cos(2*tau*step-1.1)
        path = ridge[min(x,1400)] + max(x-1400,0)*.59
        y = round(path - [24,20,16][kind] - lift + (j%3-1)*2)
        sprite = runners[kind,variant,round(step*40)%40]
        people.alpha_composite(sprite,(x-990,y-298))
    y,x = np.mgrid[264:416,950:1590]
    lip = np.minimum(ridge[x], np.interp(x,[950,973,978,984,986,991,997,1003,1007,1014,1019,1030,1044,1055],
                                         [255,272,319,312,321,318,330,327,341,339,358,352,360,385]))
    lip = np.minimum(lip,np.interp(x,[1398,1407,1420,1447,1468,1487,1525,1589],
                                   [390,367,370,373,373,397,385,365]))
    alpha = np.asarray(people.getchannel("A")).copy()
    alpha[y>=np.rint(lip)] = 0
    frame.paste(people,box,Image.fromarray(alpha))


def pixels(*names):
    y,x = np.nonzero(np.asarray(mask(*names)))
    return y.astype("i"),x.astype("i")


def light_and_water(src):
    fire = mask("bank-and-roof-flames","interior-and-brazier-flames")
    burn = np.asarray(fire.filter(ImageFilter.MaxFilter(7)))>0
    red,green,blue = np.moveaxis(src.astype("i"),-1,0)
    hot = burn & (red>95) & (red>green*1.25) & (green>blue*1.35)
    y,x = np.nonzero(hot)
    glow = np.asarray(fire.filter(ImageFilter.GaussianBlur(14)))
    gy,gx = np.nonzero((glow>14) & (red>48))
    river = pixels("river","river-reflections")
    sy,sx = pixels("smoke-plumes")
    mist = np.asarray(mask("smoke-plumes").filter(ImageFilter.GaussianBlur(8)))[sy,sx,None]/255

    def render(a):
        buf = src.copy()
        m = (1.2*np.sin(.03*gx+4*a)+np.sin(.068*gy+.05*gx-7*a))
        light = m*glow[gy,gx]/255
        buf[gy,gx] = byte(src[gy,gx]+light[:,None]*[14,5,1])
        up = np.sin(.13*y+9*a+.041*x+np.sin(.10*x+a*4))
        eddy = np.sin(.24*y+13*a-.21*x+1.2*up)
        pulse = np.sin(.058*x-.031*y+5*a)
        tx = np.clip(x+2.65*up+1.1*eddy+1.6*pulse,0,W-2)
        ty = np.maximum(0,y+5*pulse+3.8*eddy+2*up)
        ix,iy = tx.astype(int),ty.astype(int)
        fx,fy = tx-ix,ty-iy
        fixed = buf[y,x].astype("f")
        shaded = fixed.copy()
        for dx,dy,weight in [(0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),(0,1,(1-fx)*fy),(1,1,fx*fy)]:
            mix = .76 * weight * hot[iy+dy,ix+dx]
            shaded += mix[:,None]*(src[iy+dy,ix+dx]-fixed)
        buf[y,x] = byte(shaded * (1 + .115*up+.08*eddy+.125*pulse)[:,None]
                        + np.maximum(0,up+pulse)[:,None]*[5,12,1])
        dy = np.rint(3*np.sin(sx*.033+2*a)+2*np.cos(.05*sy+3*a)).astype(int)
        dx = np.rint(6*np.sin(sy*.041+2*a)-4*np.cos(.033*sx-a)).astype(int)
        buf[sy,sx] = byte(src[sy,sx]*(1-mist)+src[np.maximum(0,sy+dy),sx+dx]*mist)
        ry,rx = river
        ripples = np.sin(ry*.63+rx*.034+6*a)+.53*np.sin(ry*1.72-rx*.071+10*a)
        xx = np.rint(rx+5*ripples+2*np.cos(ry*.32+4*a)).astype(int)
        yy = np.rint(ry+1.5*np.sin(ry*.41+rx*.022+4*a)).astype(int)
        buf[ry,rx] = byte((.18*src[ry,rx] + .82*src[yy,xx])*
                          (1+.20*ripples+.11*np.sin(.11*rx+6*a))[:,None])
        return Image.fromarray(buf)
    return render


# (base x, base y, spread, height). Tongues originate at the roof line, between
# trunks or inside the brazier. Render in local strips, leaving the beams intact.
HEARTHS = [
    (536,44,29,55),(571,56,32,48),(621,71,26,44),(668,87,22,39),
    (693,126,16,55),(709,146,24,46),(753,149,22,51),(957,161,20,38),
    (1064,312,12,35),(1084,324,11,31),(1117,343,16,35),(1194,346,12,29),
    (1217,181,21,47),(1239,163,16,45),(1354,320,15,30),(1461,293,14,39),
    (1483,341,24,45),(1512,331,21,34),(1636,327,15,40),(1647,253,22,31),
    (1691,54,45,55),(1759,292,31,41),(1792,273,21,57),(1801,215,18,35),
    (1851,42,28,55),(1918,27,27,50),(1979,105,17,60),(2016,115,25,54),
    (2043,118,16,46),(1893,300,30,54),(296,444,10,28),(75,62,11,25),
]


def particles():
    rng = Random(81)
    tongues, sparks, drops = [],[],[]
    for x,y,width,h in HEARTHS:
        for j in range(1+width//5):
            tongues.append((x+rng.uniform(-.52,.52)*width, y+rng.uniform(-4,2),
                            rng.uniform(.55,1.17)*h, rng.uniform(2.1,5.1),rng.random(),rng.randint(8,15)))
        for j in range(6+width//2):
            sparks.append((x+rng.uniform(-width,width),y,rng.random(),rng.randint(3,9),
                           rng.uniform(36,147),rng.uniform(10,83),rng.uniform(.55,1.9)))
    for x,y,end,w in [(527,250,332,14),(492,283,334,9),(469,347,404,9),
                      (522,344,407,11),(456,414,535,25),(513,419,483,22)]:
        for j in range(w):
            drops.append((x+rng.uniform(-w/2,w/2),y,end,rng.random(),rng.randint(11,20)))
    return tongues,sparks,drops


def effects(frame,items,t):
    tongues,sparks,drops = items
    draw = ImageDraw.Draw(frame,"RGBA")
    for x,y,h,w,seed,rate in tongues:
        u = (t*rate+seed)%1
        life = sin(pi*u)**.8
        height = h*life
        if height < 3:
            continue
        def tongue(f,color):
            left,right = [],[]
            for k in range(9):
                r = k/8
                z = r*f
                bend = z*(.14*h + 5*sin(tau*(u-z+seed)) + 3*sin(11*z-9*u))
                width = w * (.28+.72*life)*f**.5*(1-r)**.77*(1+.28*sin(z*15+8*u))
                base = 2.6*(1-r)**4
                left.append((round(x+bend-width),round(y-z*height-base)))
                right.append((round(x+bend+width),round(y-z*height-.5*base)))
            draw.polygon([(round(x),round(y+1))]+left+right[::-1], (*color, round(189*life)))
        tongue(1,(255,68,2))
        tongue(.72,(255,141,4))
        tongue(.41,(255,223,56))
    for x,y,seed,rate,rise,drift,r in sparks:
        u = (t*rate+seed)%1
        py = y - rise*u
        if py<0:
            continue
        px = x+drift*u+7*sin(9*u+seed*tau)+3*sin(22*u)
        intensity = sin(pi*u)**.7*(.82+.18*sin(24*u+seed*50))
        if r>1.28:
            draw.ellipse((px-3,py-3,px+3,py+3),(255,65,1,round(42*intensity)))
        draw.line((px,py,px+1,py-r*1.6),(255,round(99+r*58),34,round(250*intensity)),round(r))
    # Only the mill scene has falling water and splashes below it.
    if not drops:
        return
    for x,y,end,seed,rate in drops:
        u = (seed+t*rate)%1
        py = y+(end-y)*(.42*u+.58*u*u)
        px = x + 1.7*sin(u*4+seed*12)
        draw.line((px,py,px,min(end,py+3+u*11)),(244,218,189,round(128*sin(pi*u))))
    for i in range(58):
        u = (t*(12+i%5)+i*.618)%1
        x = [452,531,618,819][i%4]+24*sin(i*13)+u*27*cos(i*7)
        y = 541-(12+i%19)*4*u*(1-u)
        if 461<x<539 and y<536:
            continue
        draw.line((x,y,x+1,y+1),(248,219,178,round(179*sin(pi*u))))


def framing():
    # Preserve the bridge figures at native scale and the round silhouette of the moon.
    y,x = np.mgrid[:605-LIFT,:W]
    source = np.interp(y,[0,105,211,307,375,450,475,508],
                      [0,138,272,368,456,546,571,604])
    moon = np.clip((110-np.hypot(x-1518,y-66))/42,0,1)
    source += moon*(y+10-source)
    sy = source.astype(int)
    f = (source-sy).astype("f")[...,None]
    def sample(frame):
        a = np.asarray(frame)
        return Image.fromarray(byte(a[sy,x]*(1-f)+a[sy+1,x]*f+.5))
    return sample


def build():
    art = layer()
    # Use the cleaned background patch where the static mill-hound was removed.
    with Image.open(SCENE/"background.png") as cleaned_bg:
        art.paste(cleaned_bg.crop((444, 476, 548, 546)), (444, 476))
        overlap = layout["floor"]["offset"][1]
        art.paste(cleaned_bg.crop((0,overlap,W,605)),(0,overlap))
    floor = extend_road(Image.open(SCENE/"floor.png"))
    floor_y = layout["floor"]["offset"][1]-LIFT
    parts = costumes(art)
    runners = {(k,v,j):runner(parts,k,j/40,v)
               for k in range(3) for v in range(2) for j in range(40)}
    base = art.convert("RGB")
    cloth = cloth_layers(base)
    empty_bridge(base)
    environment = light_and_water(np.array(base))
    items = particles()
    project = framing()
    alpha = art.getchannel("A").crop((0,LIFT,W,605))

    def render(i):
        t = i/COUNT
        frame = environment(tau*t)
        effects(frame,items,t)
        fly(frame,cloth,tau*t)
        cross_bridge(frame,runners,t)
        bg = project(frame)
        bg.putalpha(alpha)
        final = Image.new("RGB",(W,H))
        final.paste(bg,(0,0))
        final.paste(floor,(0,floor_y),floor)
        return final,bg
    return render,floor


def gif_encoder(first):
    # Reserve shades for the relatively small bright areas. Use a single
    # colour lookup for the loop so unchanged pixels stay completely still.
    training = Image.new("RGB",(W,H+120))
    training.paste(first)
    for i in range(12):
        x,y = [(1432,4),(492,0),(1150,0),(1860,154)][i%4]
        training.paste(first.crop((x,y,x+181,y+120)),(181*i,H))
    # Index 255 represents unchanged pixels after the first frame.
    palette = training.quantize(colors=255, method=Image.Quantize.MEDIANCUT)
    colors = np.asarray(palette.getpalette()[:765]).reshape((-1,3)).astype("f")
    table = np.empty(64**3,dtype="uint8")
    for i in range(0,len(table),4096):
        indices = np.arange(i,i+4096)
        points = np.stack([indices>>12,indices>>6 & 63,indices & 63],axis=1).astype("f")*4+1.5
        distance = sum((points[:,c,None]-colors[:,c])**2 for c in range(3))
        table[i:i+4096] = distance.argmin(axis=1)
    def encode(frame):
        r,g,b = np.asarray(frame).astype(np.uint32).transpose(2,0,1)>>2
        result = Image.fromarray(table[(r<<12)+(g<<6)+b])
        result.putpalette(palette.getpalette()[:765]+[0,0,0])
        return result
    return encode


def main():
    render,floor = build()
    first,bg = render(0)
    assert np.array_equal(first,render(COUNT)[0])
    OUT.mkdir(exist_ok=True)
    bg.save(OUT/"background.png")
    floor.save(OUT/"floor.png")
    world_scale = round(540 / H, 6)
    metadata = {k:layout[k] for k in ("id","canvas")}
    metadata.update(worldOrigin=[0,0],
                    worldPixelsPerSourcePixel=world_scale,
                    background={"file":"background.png","offset":[0,0]},
                    floor={"file":"floor.png","offset":[0,H-floor.height]},
                    seam=[[x,y-LIFT] for x,y in layout["seam"]],
                    walkYSource=[layout["walkYSource"][0]-LIFT,layout["walkYSource"][1]],
                    preview={"file":NAME+".gif","frames":COUNT,"frameMs":MS,"loop":True})
    metadata["walkYWorld"] = [round(y*world_scale,2) for y in metadata["walkYSource"]]
    (OUT/"layout.json").write_text(json.dumps(metadata,indent=2)+"\n",encoding="utf8")
    encode = gif_encoder(first)
    frames = []
    for i in range(COUNT):
        frame = render(i)[0] if i else first
        frames.append(encode(frame))
        if i%20==0:
            print("Frame",i,flush=True)
    frames[0].save(OUT/(NAME+".gif"),save_all=True,append_images=frames[1:],
                   duration=MS,loop=0,disposal=1,transparency=255,optimize=True)


if __name__ == "__main__":
    main()
