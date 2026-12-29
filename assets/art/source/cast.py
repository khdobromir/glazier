"""Sixteen distinct enemies, six keeper encounters and three district workers.
The creatures are descendants of local glass trades; silhouettes encode their threat.
Root = contact/ground; body = weight shift; moving implements are named local pivots.
"""
from forge import *
from players import mantis
IDS=['sweeper','hopper','bearer','spitter','mantis','weaver','moth','snail','lens','strider','anchorite','siphon','bellman','singers','welder','duelist']
BOSS=['collector','gardener','ferryman','choir','restorer','last_form']
class Rig:
    def __init__(self,h):
        self.s=Scene();self.h=h;self.b=self.node('body','root',0,h,0)
    def node(self,key,parent,x=0,y=0,z=0):return self.s.node(key,parent,(x,y,z))
    def appendage(self,key,parent,org,joint,end,width,mat,mat2=None,bend=.0,zsign=1,claw=False):
        a=self.node(key,parent,*org);lancet(a,mat,(0,0),joint,width,0,bend,width*.84);lens(a,'bronze',(0,0,.01*zsign),width*.77,width*.77,width*.71,0,10,5)
        b=self.node(('claw_' if claw else 'end_')+key,key,*joint)
        segment=sub(end,joint)
        lancet(b,mat2 or mat,(0,0),segment,width*.75,0,-bend*.5,width*.58)
        lens(b,'brass',(0,0,.01*zsign),width*.60,width*.60,width*.59,0,9,5)
        return b,segment
    def legs(self,width=.05,spread=.32,color='bronze',long=False):
        for i,k in enumerate((-1,1)):
            toe=k*spread-.085;hp=.13*k;ky=-self.h*(.50+.1*i)
            nd,end=self.appendage('leg_'+('L' if i==0 else 'R'),'body',(hp,-.02,-.05+i*.13),((.12 if long else -.065)*k,ky),(toe-hp,-self.h+.055),width,color,'viridian' if color=='brass' else color,.012)
            plate(nd,'bronze',[(end[0]-.111,end[1]-.036),(end[0]+.052,end[1]-.036),(end[0]+.04,end[1]+.018),(end[0]-.031,end[1]+.039)],.006,.079,.011)
    def eye(self,x,y,size,z=.12,material='honey',angle=-.35):
        lens(self.b,'lead',(x,y,z),size*1.14,size*.85,size*.57,angle,16,6)
        lens(self.b,material,(x-.013,y+.009,z+.015),size,size*.63,size*.50,angle,16,6)
def dome(n,m,x,y,w,h,z):
    poly=[(x-w,y-.02),(x-w*.93,y+h*.32),(x-w*.65,y+h*.78),(x-w*.22,y+h),(x+w*.37,y+h*.93),(x+w*.80,y+h*.63),(x+w,y+.12),(x+w*.8,y-.05)]
    plate(n,m,poly,z,w*.55,min(.07,w*.16))
def sickle(n,m,origin,h,w,z,sgn=-1):
    x,y=origin
    p=bez((x,y,z),(x+sgn*.27*w,y+h*.45,z),(x+sgn*w,y+h*.63,z),(x+sgn*w,y-h*.20,z),20)
    tube(n,m,p,[.012+w*.09*sin(pi*(.17+.83*i/20)) for i in range(21)],8)
def stem(n,m,a,b,c,r=.035,z=0):
    curve(n,m,(a[0],a[1],z),(b[0],b[1],z),(b[0],b[1],z),(c[0],c[1],z),r,8)
def opencup(n,m,x,y,w,h,z=.0):
    q=[(-1,.98),(-.83,.41),(-.44,.14),(-.15,.04),(-.11,-.043),(.12,-.043),(.17,.04),(.44,.14),(.84,.41),(1,.98),(.89,1.04),(-.88,1.04)]
    plate(n,m,[(x+a*w,y+b*h) for a,b in q],z,w*.47,min(.067,.10*w))
    tube(n,'brass',[(x-w,y+h,z+.19*w),(x,y+h*1.015,z+.31*w),(x+w,y+h,z+.19*w)],.036)
def wheel(n,m,x,y,r,z=0):
    ring(n,m,(x,y,z),r,r,r*.13,28,8)
    for i in range(5):
        a=tau*i/5
        tube(n,'brass',[(x,y,z),(x+cos(a)*r,y+sin(a)*r,z)],r*.055,6)
    lens(n,'honey',(x,y,z+.016),r*.25,r*.25,r*.12,0,10,5)
def sweeper():
    r=Rig(.37);n=r.b
    for i,x in enumerate((-.31,.29)):
        w=r.node('wheel_'+str(i),'body',x,-.154,.06);wheel(w,'brass',0,0,.207)
    dome(n,'viridian',0,-.05,.51,.47,0);r.eye(-.39,.12,.099,.156)
    # A swivelling rake pulls the fallen glass into the hoop basket.
    brush=r.node('rake','body',-.32,.13,.115)
    stem(brush,'bronze',(0,0),(-.24,.07),(-.37,-.28),.039)
    for j in range(6):
        x=-.40-.050*j;stem(brush,'brass',(-.34,-.16),(x,-.27),(x-.08,-.42+.013*j),.014)
    for j in range(4):ring(n,'brass',(.08+j*.073,.24,.0),.17,.23,.015,18,6)
    return r.s
def hopper():
    r=Rig(.48);n=r.b
    lancet(n,'peridot',(-.40,.12),(.45,.32),.153,0,-.07,.116)
    dome(n,'jade_cast',-.31,.12,.18,.27,.005);r.eye(-.39,.28,.078)
    for j,d in enumerate((-1,1)):
        kk='leg_'+('L' if j==0 else 'R');org=(.16-.06*j,.15,-.045+.135*j)
        nd,end=r.appendage(kk,'body',org,(.34+.055*j,.49-.07*j),(.19+.10*j,-.58),.089,'jade_cast','brass',.04)
        tube(nd,'brass',[(end[0],end[1],0),(end[0]-.20,end[1]-.01,0)],.014,6)
        r.appendage('feeler_'+str(j),'body',(-.30,.25,.02),(-.13-.03*j,.22),(-.25-.09*j,.32+.1*j),.019,'bronze')
    return r.s
def bearer():
    r=Rig(.56);r.legs(.084,.38,'bronze');n=r.b
    dome(n,'viridian',.08,-.01,.36,.63,0);r.eye(-.18,.40,.09,.13)
    sh=r.node('shield','body',-.33,.21,.17)
    plate(sh,'amber_deep',[(-.10,.54),(.16,.42),(.18,.09),(.12,-.28),(-.03,-.57),(-.28,-.38),(-.37,.17),(-.28,.49)],0,.15,.059)
    stem(sh,'brass',(-.20,.46),(-.36,.10),(-.10,-.45),.034,.095)
    for i in (-1,1):lancet(sh,'honey',(-.1,-.28),(i*.13-.09,.35),.043,.093,.027,.037)
    return r.s
def spitter():
    r=Rig(.33);n=r.b;r.legs(.042,.29,'brass')
    opencup(n,'amber_deep',.12,-.10,.34,.54);lens(n,'ember',(.11,.29,.12),.18,.19,.09)
    nd=r.node('nozzle','body',-.04,.34,.04)
    curve(nd,'bronze',(0,0,0),(-.20,.31,0),(-.42,.30,0),(-.52,.17,0),[.055+.065*i/14 for i in range(15)],10,14)
    ring(nd,'brass',(-.51,.18,.047),.111,.088,.022,20,7)
    r.eye(-.067,.32,.067,.145);return r.s
def weaver():
    r=Rig(.60);n=r.b
    lancet(n,'viridian',(-.17,.09),(.39,.29),.14,0,.025,.135)
    for j in range(4):
        x=.07+j*.054;ring(n,'brass',(x,.21,-.055),.11,.22,.022,20,7)
    lens(n,'jade_cast',(-.20,.11,.015),.15,.13,.10);r.eye(-.27,.14,.062)
    for i,(tag,dx,z) in enumerate([('fore',-.55,.09),('rear',.53,.03),('foreback',-.35,-.055),('rearback',.36,-.04)]):
        r.appendage(tag,'body',(0,.10,z),(dx*.57,.27 if i<2 else .16),(dx,-.66),.036,'brass','viridian',-.03)
    stem(n,'opal',(.24,.26),(.41,.44),(.38,.57),.013,-.012)
    filament=r.node('filament','body',.38,.57,-.011)
    tube(filament,'opal',[(0,0,0),(.035,.49,0),(0,1.30,0)],[.016,.010,.008],6)
    lens(filament,'opal',(0,.10,.003),.028,.051,.023)
    return r.s
def moth():
    r=Rig(.47);n=r.b
    lancet(n,'amber_deep',(-.18,.04),(.22,.38),.09,0,-.031,.076);r.eye(-.15,.13,.052)
    for j,(d,z) in enumerate([(-1,-.07),(1,.03)]):
        w=r.node('wing_'+('L' if j==0 else 'R'),'body',-.01,.24,z)
        lancet(w,'peridot',(0,0),(d*.71,.76),.23,0,d*.08,.084,17)
        lancet(w,'opal',(d*.015,-.03),(d*.56,-.11),.144,.017,d*.044,.052)
        lens(w,'cobalt_deep',(d*.43,.46,.076),.084,.071,.023,d*.82)
        lens(w,'honey',(d*.43,.47,.091),.041,.039,.013)
        for k in range(3):stem(w,'brass',(0,.02),(d*.32,.24+k*.07),(d*(.43+.1*k),.52+k*.07),.011,.089)
    for i,d in enumerate((-1,1)):stem(n,'brass',(-.145,.145),(-.27,.28+d*.05),(-.35,.32+d*.05),.015,.045)
    return r.s
def snail():
    r=Rig(.17);n=r.b
    lancet(n,'jade_cast',(-.64,.05),(.60,-.04),.16,0,.043,.125)
    sh=r.node('shell','body',.13,.37,-.007);lens(sh,'cobalt_cast',(0,0,0),.35,.35,.20,-.16,22,10)
    path=[(.027+.018*t*cos(t),-.024+.018*t*sin(t),.215-.009*t+.018*sin(t*.4)) for t in (i*.22 for i in range(70))]
    tube(sh,'brass',path,[.014+.00025*i for i in range(70)],7)
    for i,k in enumerate((.76,1)):
        stem(n,'jade_cast',(-.36,.063),(-.48,.20),(-.58*k,.36*k),.023,.024+i*.052);lens(n,'peridot',(-.58*k,.36*k,.024+i*.052),.035,.035,.038)
    return r.s
def lensman():
    r=Rig(.58);n=r.b;r.legs(.048,.22,'lead')
    lancet(n,'opal',(.10,-.06),(.17,.72),.14,-.013,.064,.108)
    lens(n,'seed_blue',(.17,.68,0),.12,.13,.10)
    scope=r.node('optic','body',-.23,.27,.072);lens(scope,'opal',(0,0,.016),.312,.372,.106,-.24,24,10)
    ring(scope,'brass',(0,0,.098),.31,.37,.036,32)
    tube(scope,'brass',[(.08,-.32,0),(.21,-.59,0)],.031,8)
    r.eye(.093,.70,.050,.094);return r.s
def strider():
    r=Rig(.43);n=r.b
    lancet(n,'cobalt_cast',(-.57,.14),(.42,.05),.107,0,.043,.081);r.eye(-.45,.17,.052,.09)
    for j,(dx,z) in enumerate([(-.70,.052),(.69,-.032),(-.55,-.055),(.52,.087)]):
        nd,end=r.appendage('leg_'+str(j),'body',(-.01+j*.018,.08,z),(dx*.69,.21-j*.022),(dx,-.49),.028,'bronze','opal',.016)
        lens(nd,'seed_blue',(*end,0),.13,.024,.048)
    return r.s
def anchorite():
    r=Rig(.47);n=r.b
    lancet(n,'viridian',(.06,-.27),(.02,.50),.15,0,-.054,.116);r.eye(-.072,.38,.064)
    hook=r.node('hook','body',-.067,.26,.08)
    sickle(hook,'brass',(0,0),.80,.60,0)
    wheel(n,'bronze',.16,.19,.20,.085)
    plate(n,'cobalt_deep',[(.20,.52),(.38,.68),(.62,.10),(.17,.18)],-.064,.17,.047)
    for i,d in enumerate((-1,1)):
        nd,e=r.appendage('leg_'+str(i),'body',(0,-.02,i*.065),(d*.22,-.24),(d*.26,-.40),.06,'cobalt_cast','brass',.017)
        sickle(nd,'brass',e,-.15,.11,0,1)
    return r.s
def siphon():
    r=Rig(.24);n=r.b
    opencup(n,'cobalt_cast',.08,-.16,.26,.45);eye=r.node('throat','body',0,.19,0)
    pts=bez((0,0,0),(.45,.70,0),(-.49,.72,0),(-.56,.36,0),20)
    tube(eye,'cobalt_cast',pts,[.108+.09*(i/20)**3 for i in range(21)],14)
    ring(eye,'opal',(-.56,.38,.04),.17,.13,.030,26)
    r.eye(.14,.20,.051,.104)
    for j in (-1,1):stem(n,'brass',(j*.16,-.02),(j*.24,-.14),(j*.31,-.17),.036,.05)
    return r.s
def bellman():
    r=Rig(.70);n=r.b;r.legs(.069,.27,'garnet')
    lancet(n,'amethyst',(.05,-.10),(.10,.47),.13,0,.018,.104);lens(n,'bronze',(.09,.54,0),.14,.13,.115,-.24);r.eye(.01,.56,.052)
    bell=r.node('bell','body',-.31,.27,.06)
    q=[(-.21,-.35),(.22,-.35),(.19,-.25),(.10,-.17),(.07,.07),(.03,.14),(-.04,.14),(-.10,.07),(-.13,-.17),(-.18,-.24)]
    plate(bell,'cerise',q,0,.23,.037);lens(bell,'brass',(0,-.35,0),.076,.084,.066)
    stem(n,'bronze',(.035,.31),(-.13,.43),(-.31,.36),.047,.07)
    mal=r.node('hammer','body',.16,.33,.10);tube(mal,'brass',[(0,0,0),(.31,.28,0)],.028);lens(mal,'amber_deep',(.31,.28,0),.093,.099,.065)
    return r.s
def singers():
    r=Rig(.52);n=r.b
    # Two cups, one open and one mute; transfer is legible even with no sound and no hue.
    for j,(x,h,m) in enumerate([(-.26,.17,'amethyst'),(.23,-.05,'cerise')]):
        q=r.node('voice_'+str(j),'body',x,h,(-.045+.10*j))
        opencup(q,m,0,-.26,.203,.39);lens(q,'opal',(0,.19,.03),.109,.141,.083,-.18)
        ring(q,'brass',(-.052,.168,.104),.037,.050,.011,14,6)
        stem(q,'bronze',(0,-.22),(x*.33,-.40),(-.10,-r.h-h+.028),.039)
    tube(n,'brass',[(-.23,-.05,-.048),(.24,-.084,-.048)],.022)
    return r.s
def welder():
    r=Rig(.48);n=r.b;r.legs(.067,.28,'bronze')
    dome(n,'char',.03,-.065,.32,.44,.0);plate(n,'opal',[(-.24,.16),(-.20,.41),(.10,.50),(.23,.39),(.19,.27),(-.05,.16)],.117,.077,.032)
    r.eye(-.095,.277,.084,.186,'ember',.18)
    t=r.node('torch','body',-.27,.14,.09)
    tube(t,'brass',[(0,0,0),(-.23,.045,0),(-.37,.13,0)],[.065,.042,.030],10);lancet(t,'flame',(-.36,.13),(-.53,.18),.037,0,.013,.028)
    stem(n,'bronze',(.27,-.015),(.61,.47),(.20,.49),.045)
    p=r.node('electrode','body',-.18,-.045,.055)
    stem(p,'bronze',(0,0),(-.33,-.105),(-.45,.17),.029)
    lancet(p,'ember',(-.45,.16),(-.48,.29),.032,0,.014,.028)
    return r.s
def duelist():
    r=Rig(.75);n=r.b;r.legs(.054,.31,'opal')
    lancet(n,'opal',(.02,-.08),(-.09,.49),.13,-.01,.048,.095)
    lancet(n,'pearl',(-.07,.38),(-.16,.71),.097,0,-.021,.067);r.eye(-.15,.53,.051,.063,'seed_blue')
    nd,e=r.appendage('upper_R','body',(-.04,.36,.06),(-.17,-.04),(-.37,.11),.051,'opal','char',.021,claw=True)
    lancet(nd,'pearl',e,(e[0]-.61,e[1]+.11),.036,.0,-.014,.028)
    ring(nd,'brass',(e[0],e[1],.0),.048,.10,.018,20,7)
    for z in (.054,.074):
        tube(nd,'pearl',[(0,.013,z),(e[0]*.63,e[1]*.65,z),(e[0],e[1],z)],.010,6)
    r.appendage('upper_L','body',(.08,.27,-.06),(.23,-.12),(.36,-.04),.048,'opal','opal',.025)
    return r.s
def enemy(key):
    return {'lens':lensman,'mantis':mantis}.get(key,globals()[key] if key in globals() else None)()
if __name__=='__main__':
    for key in IDS:
        if key!='mantis':emit(enemy(key),'actor_'+key)
