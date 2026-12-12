"""Articulated grain for the prologue fields. Geometry is in the source panorama's pixels."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# The existing masks follow the broken wall rather loosely. Stay above the tops
# of the individual capstones, the posts, the verge and the loose boulders.
EDGE = [(0,350),(240,350),(272,396),(301,410),(335,437),(375,447),(406,452),
        (446,462),(456,476),(490,476),(499,470),(552,470),(560,496),(630,496),
        (643,515),(669,517),(722,526),(794,533),(865,525),(913,516),(979,531),
        (1055,537),(1290,539),(1356,512),(1410,521),(1512,537),(1620,527),
        (1760,514),(1910,531),(2020,512),(2171,500)]
TOP, BOTTOM = 366, 542
AA = 3

# Center, horizontal spread, typical stalk length, count and sunlight.
# Follow the existing sweep of silver tufts, leaving the dark hollows between rows.
CLUMPS = [
    (328,394,65,32,19,.59),(554,384,67,27,24,.52),
    (727,389,100,33,46,.57),(850,392,75,33,44,.75),
    (976,385,75,26,32,.58),(1117,385,98,30,47,.63),
    (1230,391,96,35,50,.79),(1376,388,95,31,33,.55),
    (1524,382,86,27,35,.54),(1709,379,93,24,33,.58),
    (1894,375,116,23,37,.49),(2116,378,78,25,34,.53),
    (389,412,59,49,14,.67),(479,409,74,61,21,.89),
    (553,419,55,68,15,1.0),(636,437,78,64,17,.89),
    (738,446,86,51,18,.74),(847,437,48,44,8,.51),
    (1386,433,103,57,39,.86),(1470,433,84,54,32,.94),
    (1587,412,73,38,28,.67),(1815,405,88,44,38,.85),
    (1904,397,72,40,26,.71),(2117,413,78,42,23,.74),
    (858,497,57,81,14,.83),(945,494,69,79,13,.82),
    (1038,488,72,93,22,1.0),(1105,475,62,99,19,1.04),
    (1175,494,62,83,15,.89),(1274,497,68,89,17,1.0),
    (1496,475,73,74,14,.73),(1639,469,91,72,25,.83),
    (1740,453,69,78,21,.94),(1915,451,73,74,15,.89),
    (2011,444,67,83,20,.94),(2104,437,70,85,20,1.03),
]


def field_mask(field, fixed):
    y,x = np.mgrid[TOP:BOTTOM,:field.width]
    border = np.interp(x, *zip(*EDGE))
    safe = (np.asarray(field)[TOP:BOTTOM]>0) & (y<border)
    safe &= np.asarray(fixed.filter(ImageFilter.MaxFilter(17)))[TOP:BOTTOM]==0
    # Keep flowers at the foot of the wall and around the second post intact.
    safe &= ~(((x-492)/29)**2+((y-480)/32)**2 < 1)
    safe &= ~(((x-763)/40)**2+((y-510)/44)**2 < 1)
    return safe


def stalks(rng, clumps=CLUMPS, horizon=372):
    """Set the root once, by tracing back from each seed head at rest."""
    rows = []
    for cx,cy,spread,size,n,light in clumps:
        clusters = round(n*(.70 if size>54 else .78))
        for j in range(clusters):
            x = cx + spread*(2*(j+rng.random())/clusters-1)
            length = size*rng.uniform(.74,1.23)
            y = cy + rng.normal(0,size*.095) - .13*(x-cx) - .30*(length-size)
            y = max(horizon,y)
            lean = rng.uniform(.13,.42) + .31*(size<48)
            curve = rng.uniform(1.08,1.38)
            shade = light*rng.uniform(.68,1.1)
            rows.append((x,y,length,lean,curve,shade,True))
    # Long, narrow red leaves partly hide the lower parts of the stems.
    for cx,cy,spread,size,n,light in clumps:
        for j in range(n):
            x = cx + rng.uniform(-spread-16,spread+16)
            y = cy + rng.uniform(.10,.57)*size
            rows.append((x,y,size*rng.uniform(.39,.91),rng.uniform(.01,.46),
                         rng.uniform(.62,1.32),light*rng.uniform(.35,1.1),False))
    return np.array(sorted(rows,key=lambda r:r[1]+.36*r[2])).T


def wind_response(rng, x, y, length, count):
    """Drive damped springs with short and long gusts moving through the rows.
    Settle over several periods so the velocity also matches at the loop seam.
    """
    t = np.arange(count)[:,None]/count
    delay = .00044*x + .0012*y + .017*np.sin(.038*x+.024*y)
    load = np.zeros((count,len(x)))
    for when,strength,spread,speed in [(.08,1,.066,1),(.32,.54,.042,2),
                                       (.57,1.27,.080,1),(.78,.62,.047,2)]:
        dt = (t-when-speed*delay+.5)%1-.5
        load += strength*np.exp(-.5*(dt/spread)**2)
    phase = rng.uniform(0,2*np.pi,len(x))
    load -= load.mean(0)
    load += .11*np.sin(2*np.pi*5*t-.043*x+.055*y)
    load += .055*np.sin(2*np.pi*7*t+phase)
    load *= rng.uniform(.20,.34,len(x))*(.70+.0035*length)
    freq = rng.uniform(9,14,len(x))*np.sqrt(73/length)
    drag = rng.uniform(.30,.52,len(x))
    bend = np.zeros(len(x))
    velocity = bend.copy()
    out = np.empty_like(load)
    dt = 7/count/3
    for i in range(3*count):
        force = load[i%count]
        for _ in range(3):
            velocity += dt*(freq**2*(force-bend)-2*drag*freq*velocity)
            bend += dt*velocity
        out[i%count] = bend
    return out


def grain_renderer(src, field, fixed, count):
    safe = field_mask(field,fixed)
    return render_stalks(src, safe, count, TOP, CLUMPS)


def render_stalks(src, safe, count, top, clumps, *, depth_range=72,
                  straw=(253,158,112), leaves=(204,57,25), wind_strength=1):
    """Render a seven-second loop with a scene-specific palette and planting map."""
    bottom = top + len(safe)
    rng = np.random.default_rng(819)
    x,y,length,lean,curve,lit,ear = stalks(rng, clumps, top+6)
    ears = np.flatnonzero(ear)
    s = (np.arange(16)+.5)/16
    rest = lean[:,None] + curve[:,None]*s + .35*np.maximum(0,s-.74)*ear[:,None]
    step = length[:,None]/16
    root_x = x - (np.sin(rest[:,:13])*step).sum(1)
    root_y = y + (np.cos(rest[:,:13])*step).sum(1)
    spring = wind_strength * wind_response(rng,root_x,root_y,length,count)
    # On the original painting, dim only the bright straw that is replaced
    # by live geometry. The dark field is a stationary, unresampled underlayer.
    base = src[top:bottom].copy()
    strength = np.asarray(Image.fromarray(safe.astype('uint8')*255).filter(ImageFilter.GaussianBlur(4)))/255
    depth = np.clip((np.arange(top,bottom)-top-4)/depth_range,0,1)[:,None]
    amount = safe*strength*np.clip((base[:,:,1].astype(float)-39)/42,0,.94)*(.59+.41*depth)
    under = np.asarray(Image.fromarray(base).filter(ImageFilter.RankFilter(7,16))
                       .filter(ImageFilter.GaussianBlur(1.2)))
    base = (base+(under.astype(float)-base)*amount[:,:,None]).astype('uint8')
    height,width = safe.shape
    size = width*AA,height*AA
    # Use a separate transparent buffer, so antialiasing never blurs the plate.
    coverage = np.clip(.39+.65*depth,0,1)[:,:,None]*strength[:,:,None]
    # Spikelets branch off alternating sides, with heavier grains nearer the base.
    glumes = rng.uniform(.74,1.29,(len(ears),7))
    fan = rng.uniform(.67,1.15,(len(ears),7))*np.array([.34,-.43,.33,-.38,.37,-.29,.06])
    colors = np.clip(lit[:,None]*np.where(ear[:,None],straw,leaves),0,255)
    tones = [list(map(tuple,(colors*f).clip(0,255).astype(int).tolist())) for f in (.32,.65,1.10)]
    thick = np.select([length<46,length<76],[2,3],default=4)
    def paint(buf,i):
        # Integrate tangent angles, not offsets. Segment lengths never change.
        flex = spring[i,:,None]*s + spring[(i-2)%count,:,None]*s**2*.57
        angle = rest+flex
        dx,dy = np.sin(angle),-np.cos(angle)
        px = root_x[:,None] + np.cumsum(step*dx,axis=1)
        py = root_y[:,None] + np.cumsum(step*dy,axis=1)
        def coords(x,y):
            return np.rint(AA*np.stack((x,y-top),axis=-1)).astype('i')
        path = coords(np.column_stack((root_x,px)),np.column_stack((root_y,py)))
        point = path.reshape(len(x),-1).tolist()
        tangent = angle[ears,9:] + fan
        tangent += spring[(i-3)%count,ears,None]*.37
        reach = glumes*step[ears]*np.linspace(1.48,.70,7)
        mid_x = px[ears,8:15]+reach*.60*np.sin(tangent-.12)
        mid_y = py[ears,8:15]-reach*.60*np.cos(tangent-.12)
        tips = coords(mid_x+reach*.56*np.sin(tangent+.19),mid_y-reach*.56*np.cos(tangent+.19))
        grains = np.concatenate((path[ears,9:16],coords(mid_x,mid_y),tips),axis=2).tolist()
        canvas = Image.new("RGBa",size)
        pen = ImageDraw.Draw(canvas)
        m = 0
        for j,p in enumerate(point):
            w = int(thick[j])
            if not ear[j]:
                pen.line(p[6:],tones[1][j]+(255,),w)
                pen.line(p[14:],tones[2][j]+(255,),2)
                continue
            pen.line(p,tones[0][j]+(255,),2)
            pen.line(p[10:],tones[1][j]+(255,),2)
            pen.line(p[18:],tones[2][j]+(255,),w-1)
            for grain in grains[m]:
                pen.line(grain,tones[1][j]+(255,),w+1)
                pen.line(grain[:4],tones[2][j]+(255,),w)
                pen.line(grain[2:],tones[2][j]+(255,),w-1)
            m += 1
        patch = np.asarray(canvas.resize((width,height),Image.Resampling.BICUBIC))
        composite = base*(1-coverage*patch[:,:,3:]/255)+coverage*patch[:,:,:3]
        buf[top:bottom][safe] = composite[safe].clip(0,255).round().astype('uint8')
    return paint

