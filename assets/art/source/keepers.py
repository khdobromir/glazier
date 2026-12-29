"""District encounters and grounded work gestures; the final keeper is a faceless machine."""
from forge import *
from cast import Rig,opencup,dome,sickle,stem,wheel
def collector():
    r=Rig(.85);n=r.b;r.legs(.14,.49,'bronze');lancet(n,'jade_cast',(.02,-.20),(-.21,.70),.26,0,.06,.24)
    hd=r.node('head','body',-.24,.62,.03);lens(hd,'amber_cast',(0,.10,0),.21,.17,.14,-.38)
    lens(hd,'honey',(-.143,.12,.08),.068,.060,.036)
    box=r.node('cabinet','body',.28,.05,-.10)
    plate(box,'bronze',[(-.10,-.15),(.57,-.03),(.74,1.05),(.29,1.19),(-.12,.96)],0,.37,.075)
    for i in range(5):
        y=.07+i*.193
        lancet(box,('amber_cast','jade_cast','opal','cobalt_cast','honey')[i],(-.09,y),(.68,y+.11),.090,.209,.016,.047)
        tube(box,'brass',[(-.06,y-.02,.222),(.58,y+.056,.222)],.021,7)
        lens(box,'bronze',(.34,y+.051,.251),.057,.029,.021)
    sh=r.node('shield','body',-.41,.27,.15)
    plate(sh,'amber_deep',[(-.10,.66),(.14,.58),(.24,.18),(.19,-.37),(-.03,-.64),(-.34,-.32),(-.37,.32)],0,.25,.085)
    for i in (0,1,2):stem(sh,'brass',(-.16,-.45),(-.03+i*.05,.03),(-.24+i*.15,.50),.03,.15)
    arm,e=r.appendage('rake','body',(-.18,.36,-.06),(-.39,.18),(-.59,-.34),.091,'viridian','brass',-.02)
    for j in range(3):sickle(arm,'brass',(e[0]-.04*j,e[1]+.05*j),-.26,.22+.04*j,.047)
    return r.s
def gardener():
    r=Rig(1.05);n=r.b
    lancet(n,'viridian',(.12,-.33),(-.07,.59),.221,0,.08,.19)
    for i,d in enumerate((-1,1)):
        nd,e=r.appendage('leg_'+str(i),'body',(d*.12,-.20,d*.065),(d*.34,.02),(d*.68,-.81),.105,'brass','jade_cast',.062)
        stem(nd,'brass',e,(e[0]-.05,e[1]-.02),(e[0]-.24,e[1]-.035),.044)
    h=r.node('head','body',-.085,.53,.01);lancet(h,'jade_cast',(-.12,-.037),(.095,.32),.153,0,.022,.13)
    for i in range(5):
        a=.37+i*.59;lancet(h,'peridot',(.008,.20),(.46*cos(a),.24+.42*sin(a)),.067,.01,.036,.053)
    lens(h,'honey',(-.104,.13,.115),.052,.067,.033,.15)
    for i,(tag,dx,dy,z) in enumerate([('sickle_L',-.98,.77,-.085),('sickle_R',-.77,.24,.135),('sickle_crown',.76,.81,-.12)]):
        arm,e=r.appendage(tag,'body',(0,.41-i*.074,z),(dx*.60,dy),(dx,dy*.45),.10,'brass','ruby_cast',.03)
        sickle(arm,'carmine',e,-.95,.43,(.0),-1 if dx<0 else 1)
        for k in range(3):
            lancet(arm,'ruby_cast',(e[0]-.035*k,e[1]-.12*k),(e[0]-.13-.05*k,e[1]-.16*k),.029,.026,.008,.021)
    return r.s
def ferryman():
    r=Rig(.84);n=r.b;r.legs(.104,.42,'cobalt_cast')
    lancet(n,'cobalt_cast',(.12,-.15),(-.34,.49),.25,-.01,.07,.17)
    boat=r.node('keel','body',.10,.38,-.045)
    p=[(-1.06,.02),(-.78,.30),(-.38,.49),(.13,.54),(.72,.42),(1.05,.17),(1.28,-.06),(.74,.04),(.24,.02),(-.43,-.04),(-.82,-.15)]
    plate(boat,'opal',p,0,.25,.062)
    tube(boat,'brass',[(-1.08,.025,.13),(-.79,.265,.14),(-.34,.43,.14),(.24,.48,.14),(.79,.33,.14),(1.24,-.019,.13)],.037,8)
    for j in range(5):
        x=-.59+j*.31;lancet(boat,'cobalt_cast',(x,.055),(x+.10,.35-.11*abs(x)),.039,.14,.012,.030)
    head=r.node('head','body',-.38,.35,.075);lens(head,'opal',(0,0,0),.16,.14,.12)
    lens(head,'cobalt_cast',(-.075,.026,.104),.082,.041,.023)
    pole=r.node('oar','body',-.34,.17,.16)
    tube(pole,'brass',[(-.55,-.83,0),(-.38,-.60,0),(.62,1.01,0)],.034,9)
    lancet(pole,'cobalt_cast',(-.68,-1.03),(-.36,-.51),.112,0,-.045,.066)
    lens(pole,'jade_cast',(.17,.30,-.025),.092,.078,.073,.3)
    return r.s
def choir():
    r=Rig(.44);n=r.b
    for i,(side,sc,h) in enumerate([(-1,1.02,.52),(1,.83,.72)]):
        x=side*.57;v=r.node('bowl_'+str(i),'body',x,h,-.04+i*.089)
        opencup(v,'amethyst' if i==0 else 'cerise',0,-.27*sc,.46*sc,.63*sc)
        opencup(v,'cerise' if i==0 else 'amethyst',side*.021,.10*sc,.35*sc,.37*sc,-.068)
        lens(v,'opal',(0,.35*sc,-.11),.132*sc,.112*sc,.12*sc)
        for j in (-1,0,1):
            stem(v,'brass',(j*.27*sc,.30*sc),(j*.38*sc,.015),(j*.052*sc,-.21*sc),.016,.134)
        col=[(x,-r.h+.015,-.09),(x+.07*side,-.11,-.09),(x,.42,-.09)]
        tube(n,'bronze',col,[.13,.061,.079],10)
    ring(n,'brass',(0,.71,-.25),.315,.73,.058,35,8)
    tube(n,'bronze',[(-1.05,.19,-.08),(0,.12,-.08),(1.04,.22,-.08)],.054,8)
    for j in range(6):
        x=-.33+j*.133;h=.41+.092*abs(2-j)
        tube(n,'garnet',[(x,-.28,0),(x,-.23+.01*j,0),(x,h,0)],[.046,.067,.046],8)
    return r.s
def restorer():
    r=Rig(.75);n=r.b
    bench=r.node('bench','body',0,0,0)
    plate(bench,'bronze',[(-.88,-.04),(.95,-.04),(1.02,.07),(.90,.20),(-.79,.18),(-.94,.09)],0,.40,.06)
    for i,d in enumerate((-1,1)):
        q,e=r.appendage('trestle_'+str(i),'body',(d*.59,-.03,(-1+i*2)*.08),(d*.084,-.28),(d*.24,-.68),.091,'bronze','opal',.032)
        tube(q,'bronze',[(e[0]-.11,e[1],0),(e[0]+.12,e[1],0)],.035,7)
    for i,(ox,dx,dy) in enumerate([(-.72,-.53,.61),(-.37,-.35,1.03),(.03,.13,1.35),(.45,.51,.98),(.74,.61,.53)]):
        q,e=r.appendage('sleeve_'+str(i),'body',(ox,.15,-.06+.03*i),(dx*.61,dy*.70),(dx,dy),.072,'amethyst' if i%2 else 'viridian','brass',.046)
        if i==2:ring(q,'bronze',(*e,0),.091,.102,.017,18,6)
        else:
            for d in (-1,1):stem(q,'brass',e,(e[0]+d*.14,e[1]+.12),(e[0]+d*.06,e[1]+.20),.025,.01)
    wheel(bench,'brass',-.34,.18,.153,.14)
    return r.s
def last_form():
    r=Rig(1.23);n=r.b
    # Open rectangular matrix with two guided stamping pads; no head/eyes/personality.
    for i,d in enumerate((-1,1)):
        x=d*.80
        tube(n,'char',[(x,-1.18,0),(x,-1.03,0),(x,.93,0),(x,.99,0)],[.11,.072,.062,.105],10)
        tube(n,'opal',[(x+d*.16,-1.17,-.08),(x+d*.16,1.07,-.08)],.050,9)
        pl=[(x-.21,-1.23),(x+.22,-1.23),(x+.16,-1.10),(x-.16,-1.10)]
        plate(n,'char',pl,0,.26,.032)
        p=r.node('hand_'+('L' if i==0 else 'R'),'body',x,.26-i*.48,.055)
        plate(p,'opal',[(-.125,-.24),(.124,-.24),(.151,.17),(.08,.27),(-.13,.17)],0,.22,.038)
        for j in range(4):
            hs=.03+j*.059
            lancet(p,'pearl',(-d*.06,hs),(-d*(.25+.064*sin(j)),hs+.11+.021*j),.032,.04,.026,.024)
        lens(p,'bronze',(d*.053,-.12,.11),.058,.064,.035)
    plate(n,'opal',[(-.97,.91),(-.77,1.19),(-.31,1.30),(0,1.36),(.59,1.24),(.90,1.15),(.97,.91),(.64,.99),(0,1.06),(-.52,1.00)],0,.26,.047)
    tube(n,'bronze',[(-.84,-.88,-.09),(-.43,-1.02,-.09),(.43,-1.02,-.09),(.83,-.89,-.09)],.046,8)
    for j in range(6):lens(n,'pearl',(-.42+j*.162,1.16+.02*sin(j),.13),.056,.036,.022)
    return r.s
def resident(key):
    r=Rig({'ruta':.61,'tari':.66,'ada':.65}[key]);n=r.b;m={'ruta':'amber_deep','tari':'jade_cast','ada':'cobalt_cast'}[key]
    r.legs(.071,.23,'bronze');lancet(n,m,(.055,-.155),(-.066,.36),.175,0,.053,.124)
    h=r.node('head','body',-.066,.38,.01);lens(h,'honey' if key=='ruta' else 'opal',(-.013,.065,0),.141,.163,.115,-.25)
    lens(h,'brass',(-.113,.081,.078),.041,.039,.023)
    if key=='ruta':
        dome(h,'bronze',0,.135,.156,.121,.005)
        arm,e=r.appendage('wrist','body',(-.11,.27,.08),(-.20,-.08),(-.35,.014),.043,'jade_cast','brass',.013)
        lancet(arm,'opal',e,(e[0]-.175,e[1]-.31),.047,0,-.086,.014)
        stem(n,'bronze',(.15,.16),(.30,.01),(.23,-.17),.043,.05)
    elif key=='tari':
        for j in range(4):lancet(h,'viridian',(.045,.15),(.19+j*.03,.25+j*.025),.034,.009,.026,.027)
        ar,e=r.appendage('wrist','body',(-.09,.24,.085),(-.16,-.13),(-.35,-.16),.054,'brass','jade_cast',.021)
        for j in range(3):tube(ar,'brass',[(e[0],e[1]+j*.014,0),(e[0]-.095,e[1]-.035+j*.023,0)],.012,6)
        r.appendage('sleeve','body',(.11,.20,-.03),(.13,-.17),(.22,-.22),.045,'jade_cast','opal')
    else:
        stem(h,'opal',(-.10,.17),(.03,.33),(.16,.18),.034)
        a,e=r.appendage('wrist','body',(-.08,.22,.07),(-.20,-.11),(-.37,.018),.051,'cobalt_cast','brass')
        tube(a,'brass',[(e[0]-.24,e[1]-.49,0),(e[0]+.33,e[1]+.63,0)],.023,8)
        lancet(a,'cobalt_cast',(e[0]-.29,e[1]-.57),(e[0]-.14,e[1]-.26),.072,0,.020,.033)
    return r.s
if __name__=='__main__':
    for name in ['collector','gardener','ferryman','choir','restorer','last_form']:emit(globals()[name](),'boss_'+name)
    for name in ['ruta','tari','ada']:emit(resident(name),'npc_'+name)
