"""Small working objects and traces of inhabitants. Not colliders; callers can animate
distinct bodies/hinges separately. Placement is an authored room ledger in dressing.json.
"""
from forge import *
from cast import opencup,wheel,sickle,stem
from districts import col,plinth,eye,crucible,furnace,lightbasket,channel,organ
def tongs(n,x,y,z,s):
    for d in (-1,1):
        p=[(x-d*.14*s,y,z),(x+d*.031*s,y+.43*s,z),(x+d*.18*s,y+.66*s,z),(x+d*.11*s,y+.77*s,z)]
        tube(n,'bronze' if d==1 else 'brass',p,[.028*s,.043*s,.031*s,.017*s],8)
    lens(n,'brass',(x,y+.42*s,z+.026*s),.051*s,.048*s,.029*s)
def clip(n,x,y,z,s):
    for d in (-1,1):plate(n,'amber_deep',[(x+d*a*s,y+b*s) for a,b in [(.012,0),(.096,.015),(.064,.31),(.088,.44),(.031,.48),(.011,.32),(.023,.15)]],z,.07*s,.012*s)
    lens(n,'brass',(x,y+.25*s,z+.06*s),.068*s,.028*s,.024*s)
def bench(n,mat='bronze',w=.99):
    plinth(n,mat,0,.60,2*w,.16,-.02)
    for d in (-1,1):
        tube(n,'bronze',[(d*.78*w,.67,-.05),(d*.81*w,.30,-.04),(d*.87*w,.015,0)],[.085,.054,.072],8)
    tube(n,'brass',[(-.85*w,.15,-.06),(.85*w,.15,-.06)],.033,7)
def weighing(n,x=0,y=0,z=.0,s=1):
    r=.12*s;col(n,'bronze',x,y,y+1.5*s,z,.06*s)
    tube(n,'brass',[(x-.77*s,y+1.44*s,z),(x,y+1.53*s,z),(x+.77*s,y+1.43*s,z)],.037*s)
    for d in (-1,1):
        ax=x+d*.69*s
        pts=[(ax,y+1.47*s,z),(ax-.28*s,y+.68*s,z),(ax+.28*s,y+.68*s,z),(ax,y+1.47*s,z)]
        tube(n,'bronze',pts,.017*s,6)
        opencup(n,'amber_deep' if d<0 else 'jade_cast',ax,y+.54*s,.30*s,.14*s,z)
def lattice(n,x=0,y=0,z=0,s=1):
    for d in (-1,1):col(n,'bronze',x+d*.68*s,y,y+1.97*s,z,.038*s)
    for j in range(5):tube(n,'brass',[(x-.73*s,y+j*.4*s+.14*s,z),(x+.70*s,y+j*.4*s+.22*s,z)],.018*s,6)
    for j in range(6):
        k=j*.30*s;g=(-.31+.30*cos(j*1.6))*s
        lancet(n,'jade_cast' if j%2 else 'peridot',(x+g,y+.2*s+k),(x+g+(-1)**j*.47*s,y+.67*s+k),.097*s,z+.036,(-1)**j*.084*s,.055*s)
def screen(n,key,shape,height,width,z):
    poly=[(a*width,b*height) for a,b in shape]
    plate(n,key,poly,z,.16,.036)
def sheet(n,m,x,y,z,w,h,lean=0):
    # A warped linen sheet on a shallow grid with proper normals; drape, not a rigid sign.
    v=[];tr=[];th=[];nx=13;ny=8
    for j in range(ny+1):
        vv=j/ny
        for i in range(nx+1):
            u=i/nx;g=sin(pi*u);fold=sin(tau*2.7*u+.28*vv)
            v.append((x+w*(u-.5)+lean*vv+.053*fold*(1-vv),y+h*(vv-.1*(1-vv)*g+.05*sin(u*13)*(1-vv)),z+.069*fold+.043*g));th.append(.32)
            if i and j:
                a=(j-1)*(nx+1)+i-1;b=a+1;c=a+nx+1;d=c+1;tr.extend(((a,b,c),(b,d,c)))
    surf(n,m,v,tr,th)
def relic(key):
    s=Scene();n=s.node('casting','root')
    if key=='hearth':furnace(n,0,0,0,.65)
    elif key=='bench':
        bench(n);eye(n,'viridian',-.53,.92,.16,.12,.19)
        tube(n,'brass',[(-.49,1.05,.17),(.67,.84,.17)],.021,8)
        tongs(n,.33,.79,.07,.63)
        for j in range(4):lens(n,'honey',(-.18+j*.09,.82,.22),.043,.031,.023,.24*j)
    elif key=='scale':weighing(n);wheel(n,'brass',.15,.22,.14,.12)
    elif key=='basket':lightbasket(n,0,0,0,1.06);col(n,'bronze',0,1.83,3.54,0,.034)
    elif key=='bellows':
        bench(n,'bronze',1.05)
        for j in range(5):
            y=.81+j*.11;plate(n,'viridian' if j%2 else 'amber_deep',[(-.63,y),(-.49,y+.063),(.64,y+.09),(.86,y+.019)],.028,.24,.028)
        arm=s.node('cheek','root',(-.53,.86,.06))
        tube(arm,'brass',[(0,0,0),(.44,.55,0),(1.05,.76,0)],[.047,.042,.033],8)
        lens(arm,'brass',(0,0,.10),.12,.12,.063)
    elif key in ('nursery','graft'):
        opencup(n,'viridian',0,.055,.59,.48)
        for j,i in enumerate((-.34,0,.36)):
            f=1 if key=='graft' else .71;h=(.65+j*.123)*f
            stem(n,'brass',(i*.74,.43),(i, .70+h*.25),(i+.12,h+.50),.024)
            for d in (-1,1):lancet(n,'peridot' if j%2 else 'jade_cast',(i,.72),(i+d*.21,.92+h*.30),.093,0,d*.037,.046)
            if key=='graft':
                ring(n,'opal',(i,.80,0),.074,.042,.017,16,6)
                lancet(n,'honey',(i+.11,.98),(i+.06,h+.69),.096,.01,.047,.070)
    elif key=='trellis':lattice(n)
    elif key=='pollen':
        ring(n,'brass',(0,1.10,0),.48,.78,.062,34)
        for j in range(-2,3):
            g=sqrt(1-(j/2.5)**2);tube(n,'jade_cast',[(j*.17,1.1-.72*g,.015),(j*.17,1.1+.72*g,.015)],.017,6)
        for j in range(8):
            x=.32*sin(j*4.12);y=1.07+.50*cos(j*2.17);lens(n,'honey',(x,y,.04),.048,.042,.033,.29*j)
        col(n,'bronze',0,.04,.47,0,.052)
    elif key=='trough':channel(n,0,.48,0,.43,.24)
    elif key=='gauge':
        col(n,'bronze',0,.02,1.94,.0,.057)
        for j in range(12):
            tube(n,'opal',[(-(.19 if not j%3 else .11),.18+j*.134,.065),(.014,.18+j*.134,.065)],.014,6)
        ring(n,'brass',(0,1.88,.0),.11,.11,.028,21)
        col(n,'opal',.15,.16,1.23,.0,.032)
    elif key=='anchor':
        col(n,'bronze',0,.26,1.43,0,.073);ring(n,'brass',(0,1.55,0),.16,.16,.041,20)
        for d in (-1,1):lancet(n,'cobalt_cast',(0,.30),(d*.49,.66),.132,0,-d*.13,.09);sickle(n,'brass',(d*.30,.47),.30,.16,0,d)
    elif key=='linen':
        for d in (-1,1):col(n,'bronze',d*.92,.02,1.89,0,.029)
        pts=bez((-.92,1.82,.0),(-.30,1.65,.0),(.29,1.66,.0),(.92,1.83,.0),13);tube(n,'bronze',pts,.014,6)
        sheet(n,'opal',-.30,.81,.032,.72,.90,.04);sheet(n,'canopy',.43,1.03,-.007,.46,.66,-.034)
        for x in (-.57,-.03,.29,.58):clip(n,x,1.56,.055,.39)
    elif key=='stops':
        bench(n,'garnet',.87)
        for j in range(7):
            x=-.66+j*.22;h=.94+.15*(j%3);col(n,'bronze',x,.79,h,.03,.046)
            lens(n,'opal' if not j%3 else 'amethyst',(x,h,.055),.073,.056,.055)
    elif key=='pipebank':organ(n,-.77,0,0,6,.99)
    elif key=='bell':
        q=[(-.47,.36),(.47,.36),(.41,.48),(.27,.57),(.16,.88),(.12,1.31),(.0,1.39),(-.13,1.31),(-.19,.88),(-.28,.58),(-.40,.49)]
        plate(n,'cerise',q,0,.39,.066);cl=s.node('clapper','root',(0,1.11,0))
        tube(cl,'bronze',[(0,0,0),(0,-.74,0)],.034);lens(cl,'brass',(0,-.80,0),.087,.13,.083)
        col(n,'bronze',0,1.39,2.1,0,.035)
    elif key=='rack':
        bench(n,'bronze',1.05)
        for j in range(4):
            x=-.53+j*.34;ring(n,'brass',(x,1.13,.0),.202,.294,.029,23)
            plate(n,'amethyst' if j!=2 else 'viridian',[(x-.19,.93),(x-.10,1.35),(x+.12,1.29),(x+.15,.96)],-.025,.083,.024)
    elif key=='crucible':crucible(n,0,.57,0,.67)
    elif key=='tongs':bench(n,'char',.85);tongs(n,-.26,.79,.04,1.11);tongs(n,.26,.78,.02,.71)
    elif key=='guides':
        for d in (-1,1):col(n,'char',d*.53,.04,2.36,0,.041)
        p=s.node('traveller','root',(0,.87,.02))
        plate(p,'opal',[(-.65,.11),(.63,.11),(.62,-.13),(-.64,-.13)],0,.15,.046)
        for d in (-1,1):lens(p,'bronze',(d*.51,0,.080),.061,.06,.045)
    elif key in ('window','veranda'):
        shape=[(-.88,.15),(.88,.15),(.88,1.79),(.62,2.03),(0,2.19),(-.60,2.03),(-.88,1.80)]
        for a,b in zip(shape,shape[1:]+shape[:1]):tube(n,'bronze',[(*a,.0),(*b,.0)],.064,8)
        tube(n,'brass',[(0,.16,.0),(0,2.16,.0)],.029)
        sash=s.node('sash','root',(-.82,.20,.02))
        for a,b in [((0,0),(.68,0)),((.68,0),(.68,1.66)),((.68,1.66),(0,1.52)),((0,1.52),(0,0))]:tube(sash,'brass',[(*a,.0),(*b,.0)],.029)
        plate(sash,'opal',[(.025,.036),(.65,.036),(.65,1.60),(.03,1.47)],-.062,.06,.024)
        if key=='veranda':sheet(n,'opal',.60,.38,.15,.45,.79,.04)
    elif key=='lamp':
        eye(n,'iris_gold',0,.70,.28,.40,.0)
        for d in (-1,1):stem(n,'brass',(d*.17,.26),(d*.47,.65),(d*.21,1.08),.032,.04)
        ring(n,'bronze',(0,1.13,0),.17,.23,.035,22);plinth(n,'char',0,.08,.56,.14,.0)
    else:raise KeyError(key)
    return s
PROPIDS='hearth bench scale basket bellows nursery graft trellis pollen trough gauge anchor linen stops pipebank bell rack crucible tongs guides window veranda lamp'.split()
