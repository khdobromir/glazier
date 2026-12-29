"""Architectural vocabulary, separate from gameplay geometry. Every room kit composes a
different craft: annealing, grafting leaves, plumbing, lead-light singing or silvering.
Variants pane, work and horizon have independent roots so rooms need not repeat a vista.
"""
from forge import *
from greenhouse import floor,fern,arcade
REGION=['copper','garden','tide','cathedral','foundry']
def plinth(n,m,x,y,w,h,z=-4):
    plate(n,m,[(x-w/2,y),(x+w/2,y),(x+w/2,y+h-.07),(x+w*.43,y+h),(x-w*.44,y+h),(x-w/2,y+h-.09)],z,.29,.03)
def col(n,m,x,lo,hi,z,r):
    tube(n,m,[(x,lo,z),(x,lo+.14,z),(x,lo+.21,z),(x,hi-.11,z),(x,hi-.04,z),(x,hi,z)],[r*1.35,r*1.35,r,r*.79,r*1.05,r*1.05],12)
def eye(n,m,x,y,rx,ry,z):
    ring(n,'bronze',(x,y,z),rx,ry,.043,38,7);lens(n,m,(x,y,z-.050),rx*.94,ry*.93,.13,.0,18,8)
def furnace(n,x,y,z,sc=1):
    q=[(-1.3,0),(1.3,0),(1.26,.39),(.96,.55),(.8,2.4),(.45,3.06),(.34,3.40),(-.33,3.4),(-.47,3.04),(-.91,2.37),(-1.03,.52),(-1.27,.37)]
    plate(n,'bronze',[(x+sc*a,y+sc*b) for a,b in q],z,.79*sc,.10*sc)
    eye(n,'amber_deep',x,y+1.23*sc,.76*sc,.85*sc,z+.405*sc)
    for k in range(-2,3):
        h=sqrt(max(0,1-(k/3)**2))
        col(n,'char',x+k*.22*sc,y+(1.23-.67*h)*sc,y+(1.23+.72*h)*sc,z+.56*sc,.028*sc)
    for k in (0,1):ring(n,'brass',(x,y+(1.23+.015*k)*sc,z+.50*sc),(.76+.07*k)*sc,(.85+.08*k)*sc,.038*sc)
def workshop(n,x,y,z,sc):
    plinth(n,'fog_mid',x,y,2.75*sc,1.56*sc,z);plate(n,'fog_far',[(x-1.6*sc,y+1.50*sc),(x-.66*sc,y+2.35*sc),(x+.18*sc,y+2.19*sc),(x+.88*sc,y+1.92*sc),(x+1.58*sc,y+1.50*sc)],z,.38*sc,.05)
    for j in range(3):eye(n,'canopy',x+(-.8+j*.8)*sc,y+.88*sc,.19*sc,.37*sc,z+.18)
    col(n,'fog_far',x+.81*sc,y+1.74*sc,y+2.85*sc,z-.1,.18*sc)
def lightbasket(n,x,y,z,sc):
    for j in (-1,1):
        col(n,'bronze',x+j*.48*sc,y+.24*sc,y+1.46*sc,z,.037*sc)
        curve(n,'brass',(x+j*.50*sc,y+1.46*sc,z),(x+j*.31*sc,y+1.66*sc,z),(x+j*.12*sc,y+1.8*sc,z),(x,y+1.8*sc,z),.045*sc,7)
    for i in range(-2,3):
        col(n,'brass',x+i*.20*sc,y+.10*sc,y+.62*sc,z+.05,.027*sc)
    plinth(n,'viridian',x,y,1.18*sc,.20*sc,z)
    tube(n,'brass',[(x-.53*sc,y+.60*sc,z),(x+.53*sc,y+.60*sc,z)],.042*sc)
def organ(n,x,y,z,ct=7,sc=1):
    for i in range(ct):
        px=x+i*.31*sc;h=(2.08+abs((ct-1)*.52-i)*.51+.16*sin(i*1.83))*sc
        col(n,'amethyst' if i%3 else 'cerise',px,y,y+h,z,.112*sc)
        # Oblique lip, black mouth, a lead seam circumscribing the lower body.
        plate(n,'char',[(px-.065*sc,y+h-.23*sc),(px+.074*sc,y+h-.16*sc),(px+.064*sc,y+h-.055*sc),(px-.07*sc,y+h-.11*sc)],z+.107*sc,.03*sc,.012)
        for t in (.20,.58):lens(n,'bronze',(px,y+h*t,z),.134*sc,.044*sc,.128*sc,0,12,4)
        if i%2:curve(n,'brass',(px,y+.23*sc,z+.07),(px-.16*sc,y+.43*sc,z+.074),(px+.21*sc,y+.75*sc,z+.068),(px,y+.93*sc,z+.079),.019*sc,6)
def channel(n,x,y,z,sc,tilt):
    pts=bez((x-2.90*sc,y+.41*sc+tilt,z),(x-1.78*sc,y-.30*sc+tilt,z),(x+1.50*sc,y-.22*sc,z),(x+2.90*sc,y+.20*sc,z),24)
    tube(n,'cobalt_cast',pts,[sc*(.21+.047*sin(pi*i/24)) for i in range(25)],12)
    tube(n,'opal',[(a,b+.09*sc,c+.18*sc) for a,b,c in pts],.04*sc,8)
    for j in (3,17):
        px,py,pz=pts[j]
        col(n,'bronze',px,py+.15*sc,py+2.54*sc,z,.022*sc)
        lens(n,'brass',(px,py,pz),.092*sc,.284*sc,.265*sc,-.17,12,6)
def crucible(n,x,y,z,sc):
    shape=[(-1.02,1.42),(-.87,.74),(-.53,.29),(-.23,.12),(-.14,-.07),(.16,-.07),(.24,.12),(.54,.29),(.88,.74),(1.01,1.42),(.91,1.49),(-.94,1.49)]
    plate(n,'opal',[(x+a*sc,y+b*sc) for a,b in shape],z,.42*sc,.07*sc)
    for d in (-1,1):
        curve(n,'char',(x+d*1.12*sc,y+1.45*sc,z+.18),(x+d*1.13*sc,y+.81*sc,z+.22),(x+d*.43*sc,y+.25*sc,z+.22),(x+d*.23*sc,y-.04*sc,z+.19),.056*sc,8)
        col(n,'char',x+d*.76*sc,y-.77*sc,y+.60*sc,z-.27,.081*sc)
    tube(n,'pearl',[(x-1.04*sc,y+1.45*sc,z+.23),(x+1.04*sc,y+1.45*sc,z+.23)],.055*sc)
def kit(name):
    s=Scene()
    far=s.node('far_horizon','root');mid=s.node('mid_landmark','root');side=s.node('mid_workshop','root');edge=s.node('garden_side_detail','root')
    if name=='copper':
        for j in range(6):
            x=-9+j*3.48;workshop(far,x,4.1+.44*cos(j*1.9),-9.08,.94+.15*(j%3))
            plinth(far,'fog_far',x,0,2.85,4.59+.42*cos(j*1.9),-9.38)
        furnace(mid,-4.75,2.16,-5.20,1.57);furnace(mid,7.63,2.54,-6.14,1.04)
        for i in (-1,1):
            x=4.2+i*.64
            col(side,'bronze',x,.4,10.76,-4.15,.067)
            eye(side,'ash',x,9.78,.31,.31,-4.07)
        lightbasket(side,4.20,5.25,-3.95,1.12)
        for k in range(3):
            x=-8.88+k*.57
            curve(edge,'viridian',(x,2.78,-1.2),(x-.31,3.17,-1.22),(x-.15,3.47,-1.22),(x,3.60+k*.12,-1.22),.087,8)
            lens(edge,'honey',(x,3.66+k*.12,-1.23),.102,.165,.11,-.15)
    elif name=='garden':
        for j in range(-3,4):arcade(far,j*3.18,3.65+.25*cos(j),1.25,-9.6,'fog_far')
        for d in (-1,1):
            for j in (0,1):
                x=d*(6.85+j*2.00)
                curve(mid,'viridian',(x,.65,-5.08),(x,6.51,-5.08),(x,8.85,-5.08),(d*(1.12+j*2.32),11.29,-5.08),.154,12,27)
            fern(side,d*8.15,8.37,-3.70,-d,.90);fern(edge,d*10.1,8.92,-1.88,-d,.77)
        for j in range(3):
            x=-2.30+j*2.07
            eye(mid,'seed_blue',x,8.75+.29*(j%2),.27,.48,-4.91)
            for d in (-1,1):lancet(mid,'peridot',(x,8.24),(x+d*.43,8.73),.081,-4.82,.07,.040)
    elif name=='tide':
        for j in range(-3,4):
            x=j*3.23;col(far,'fog_far',x,0,6.65+.38*cos(j*2.15),-10,.20)
            channel(far,x+1.15,5.46+.33*cos(j*2.15),-9.65,.58,.21)
        for j,(x,y,sc,tilt) in enumerate([(-6.60,6.45,1.21,.86),(-.48,5.96,.98,-.38),(6.47,6.72,1.22,-.92)]):channel(mid,x,y,-5.9-.3*j,sc,tilt)
        for x,y,r in [(-6.63,8.23,.75),(5.9,8.61,1.04)]:
            eye(side,'opal',x,y,r,r*.74,-4.96)
            ring(side,'cobalt_deep',(x,y,-4.80),r*1.12,r*.82,.072)
            curve(side,'brass',(x-r-1,y-.49,-4.91),(x-r-.49,y+.58,-4.96),(x+r*.41,y+1.46,-4.91),(x+r+.62,y+.19,-4.91),.046,8)
        for j in range(4):lancet(edge,'opal',(9.05+j*.25,1.54),(8.73+j*.36,3.84+j*.18),.081,-1.88,-.08,.055)
    elif name=='cathedral':
        for k in (-1,1):
            x=k*6.70;organ(far,x-1.65,4.35,-9.6,9,1.31)
            for j in (0,1):
                xx=x+j*.68
                curve(mid,'garnet',(xx,1.12,-6.05),(xx,7.65,-6.05),(xx-.75*k,8.88,-6.05),(.22*k,10.65-j*.91,-6.05),.125 if not j else .063,10,26)
            organ(mid,x-.66,2.51,-5.0,5,.96)
        for r in (.71,1.00,1.37):ring(side,'bronze',(0,8.35,-4.85),r,r,.040)
        for j in range(8):
            t=tau*j/8
            lancet(side,'cerise' if j%2 else 'amethyst',(.22*cos(t),8.35+.22*sin(t)),(1.31*cos(t),8.35+1.31*sin(t)),.19,-4.86,.08,.096)
        for j in range(3):col(edge,'cerise',-9.75+.36*j,2.24,4.25+.41*j,-1.34,.1)
    else:
        for i in range(7):
            x=-10+i*3.15;y=5.56+sin(i*1.9)*.39
            plinth(far,'haze_blue',x,.30,.62,y,-9.80)
            plate(far,'fog_edge',[(x-.48,y),(x+.48,y),(x+1.96,y+2.18),(x+1.38,y+2.58)],-9.80,.55,.09)
        for i,(x,y,sc) in enumerate([(-6.26,4.95,1.23),(.3,5.94,1.70),(6.75,4.37,1.20)]):
            crucible(mid,x,y,-5.27,sc)
            for d in (-1,1):col(mid,'char',x+d*.92*sc,y+1.49*sc,11.38,-5.41,.039*sc)
        for j in range(4):
            x=-8.14+j*.42
            lancet(side,'pearl',(x,1.74),(x-.24,4.50+j*.45),.10,-3.27,-.12,.070)
        for j in (0,1):curve(edge,'char',(9.85-j*.27,2.35,-1.54),(9.77-j*.27,3.74,-1.54),(8.95-j*.27,4.20,-1.54),(9.11-j*.27,5.4,-1.54),.056,8)
    return s
def tread(region):
    s=Scene();n=s.node('platform_tread','root');m={'copper':'amber_deep','garden':'viridian','tide':'cobalt_cast','cathedral':'amethyst','foundry':'opal'}[region]
    floor(n,-1.,1.,m,0.,0)
    # Under-lips are complementary tile-specific brackets, not collision hulls.
    if region=='copper':
        for x in (-.68,.68):
            plate(n,'bronze',[(x-.10,-.31),(x+.1,-.31),(x-.19,-.93),(x-.24,-.93)],-.04,.24,.028)
            lens(n,'brass',(x,-.39,.14),.070,.070,.040)
    elif region=='garden':
        for d in (-1,1):lancet(n,'jade_cast',(d*.18,-1.02),(d*.86,-.30),.14,-.07,-d*.13,.09)
    elif region=='tide':
        tube(n,'opal',[(-.92,-.34,.07),(-.60,-.54,.07),(.54,-.54,.07),(.92,-.35,.07)],.065,8)
    elif region=='cathedral':
        for x in (-.6,0,.58):lancet(n,'garnet',(x,-.31),(x-.05,-.76-.12*cos(x*4)),.11,0.,-.08,.074)
    else:
        for x in (-.55,.55):
            plate(n,'char',[(x-.15,-.34),(x+.11,-.34),(x+.045,-.70),(x-.045,-.70)],-.01,.25,.028)
    return s
if __name__=='__main__':
    for reg in REGION:emit(kit(reg),'kit_'+reg);emit(tread(reg),'tread_'+reg)
