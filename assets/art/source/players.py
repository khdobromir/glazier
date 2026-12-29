"""Silhouette study: a journeyman of blown glass and a ruby pruning insect.
Rigid casts attach to named local pivots. A bare form still has limbs, fire and a tool.
"""
from forge import *

def hero():
    s=Scene()
    def N(a,b,x=0,y=0,z=0):return s.node(a,b,(x,y,z))
    p=N('pelvis','root',-.045,.51,0)
    lens(p,'bronze',(0,0,0),.15,.095,.102)
    ch=N('chest','pelvis',.033,.30,.015)
    # The asymmetric cage and fire still read with all but one of the shell petals off.
    curve(ch,'brass',(-.12,-.27,-.015),(-.32,.08,-.03),(-.16,.22,-.045),(.10,.24,-.02),.026)
    curve(ch,'bronze',(.12,-.23,-.025),(.23,-.06,-.045),(.22,.15,-.04),(.09,.24,-.02),.028)
    lens(ch,'ember',(.015,.006,0),.159,.206,.11,-.21,26,12)
    lens(ch,'flame',(.001,.043,.095),.084,.13,.025,-.18)
    curve(ch,'flame',(-.032,.094,.1),(-.083,.16,.085),(-.008,.209,.06),(-.018,.243,.05),[.038*(1-i/15)+.003 for i in range(16)],8,15)
    for i in range(8):
        a=tau*i/8+.15;u,v=cos(a),sin(a);x=.166*u+.012;y=.19*v+.015
        nd=N('plate_'+str(i),'chest',x,y,.046)
        w=.067+(.012 if i in (0,3) else 0)
        q=(u*.78-v*.38,v*.78+u*.38)
        lancet(nd,('amber_cast','jade_cast','honey','viridian','amber_deep','jade_cast','amber_cast','cobalt_cast')[i],(-q[0]*.105,-q[1]*.105),(q[0]*.127,q[1]*.127),w,.045,.02,.062)
        lens(nd,'brass',(-q[0]*.078,-q[1]*.078,.084),.018,.018,.012,0,8,4)
        tube(nd,'honey',[(q[0]*k+v*.014,q[1]*k-u*.014,.096-.026*abs(k)/.088) for k in (-.04,.00,.052,.09)],.005,6)
    head=N('head','chest',.087,.312,.006)
    lens(head,'amber_deep',(0,.112,0),.125,.17,.10,-.31)
    # Blow-wound crown is a curled off-axis wick, not a helmet or copied mask.
    lancet(head,'amber_cast',(-.085,.087),(.106,.256),.115,.05,-.008,.080)
    curve(head,'ember',(-.018,.20,0),(.098,.31,0),(-.085,.34,0),(-.038,.434,0),[.079*(1-i/15)**1.11+.002 for i in range(16)],10,15)
    curve(head,'flame',(.017,.168,.075),(-.052,.24,.055),(.048,.293,.038),(-.01,.359,.018),[.033*(1-i/13)+.002 for i in range(14)],8,13)
    lens(head,'brass',(.091,.118,.074),.036,.025,.022,.27)
    for side,dy,dz in [('L',-.02,-.092),('R',.014,.077)]:
        near=side=='R'
        x=.092 if near else -.108
        arm=N('shoulder_'+side,'chest',x,.135+dy,dz)
        v=(.181,-.060) if near else (-.192,-.12)
        lancet(arm,'jade_cast',(0,0),v,.052,0,.005,.054)
        lens(arm,'brass',(0,0,0),.051,.051,.041)
        el=N('elbow_'+side,'shoulder_'+side,*v)
        v2=(.177,.075) if near else (.16,-.113)
        lancet(el,'honey' if near else 'viridian',(0,0),v2,.038,0,.01,.038)
        lens(el,'brass',(0,0,.007),.04,.04,.034)
        h=N('hand_'+side,'elbow_'+side,*v2)
        lens(h,'brass',(0,0,0),.051,.060,.047,-.36)
        if near:
            pi=N('pipe','hand_R',0,0,.012)
            tube(pi,'brass',[(-.28,-.022,0),(-.21,-.016,0),(.01,.004,0),(.54,.034,0),(.61,.04,0)],[.017,.020,.025,.019,.028],12)
            lens(pi,'honey',(.62,.041,0),.039,.034,.031,0,14,6)
        hp=N('hip_'+side,'pelvis',.082 if near else -.087,0,.01 if near else -.055)
        v3=(.125,-.205) if near else (-.143,-.21);v4=(-.033,-.239) if near else (-.13,-.238)
        lancet(hp,'jade_cast',(0,0),v3,.067,0,.005,.059)
        kn=N('knee_'+side,'hip_'+side,*v3)
        lens(kn,'brass',(0,0,0),.050,.047,.045);lancet(kn,'honey' if near else 'viridian',(0,0),v4,.045,0,.004,.046)
        ft=N('foot_'+side,'knee_'+side,*v4)
        plate(ft,'brass',[(-.045,-.06),(.107,-.057),(.146,-.029),(.08,.001),(.00,.051),(-.04,.038)],.012,.077,.014)
    return s
def mantis():
    s=Scene()
    def N(a,b,x=0,y=0,z=0):return s.node(a,b,(x,y,z))
    th=N('thorax','root',-.04,1.08,0)
    lancet(th,'ruby_cast',(.02,-.04),(-.43,.68),.14,0,.07,.155)
    lancet(th,'garnet',(.10,.01),(-.335,.63),.082,-.082,.04,.10)
    ab=N('abdomen','thorax',.01,.05,-.035)
    lancet(ab,'garnet',(-.03,.04),(1.24,-.63),.243,0,.10,.21)
    for i,k in enumerate([.06,.36,.67]):
        lancet(ab,['ruby_cast','carmine','ruby_cast'][i],(k,.12-k*.40),(1.36,-.59),.111-i*.017,.067+i*.036,.113-i*.023,.09)
    hd=N('head','thorax',-.41,.62,.025)
    plate(hd,'ruby_cast',[(-.36,.055),(-.265,.215),(-.077,.238),(.074,.10),(.006,-.078),(-.219,-.19),(-.36,-.086)],0,.17,.064)
    for x,z in [(-.29,.092),(-.103,-.063)]:
        lens(hd,'carmine',(x,.115,z),.106,.151,.078,-.69)
        lens(hd,'honey',(x-.045,.139,z+.054),.038,.068,.018,-.53)
    for i in (0,1):
        a=(-.20+i*.1,.18+i*.033,-.005-i*.036)
        curve(hd,'garnet',a,(a[0]+.10,.47,a[2]),(.13+i*.08,.64-i*.09,-.02),(.34+i*.18,.73-i*.13,-.04),[.019*(1-k/18)+.004 for k in range(19)],7,18)
    for side,pr in [('L',0),('R',1)]:
        back=not pr;dx=.13 if back else 0;z=-.13 if back else .135
        ar=N('upper_'+side,'thorax',-.25+dx,.41-(.10 if back else 0),z)
        v=(-.40+dx,.24 if pr else .075)
        lancet(ar,'ruby_cast',(0,0),v,.071,0,.014,.068);lens(ar,'brass',(0,0,0),.045,.04,.033)
        cl=N('claw_'+side,'upper_'+side,*v)
        end=(-.49,.0) if back else (-.58,-.54)
        mid=(end[0]*.61,end[1]*.53-.04)
        lancet(cl,'carmine',(0,0),mid,.077,.0,.013,.055)
        lancet(cl,'ruby_cast',mid,(end[0]-.07,end[1]-.29),.060,.002,-.033,.045)
        for t in (.20,.41,.62):
            x=mid[0]+(end[0]-.07-mid[0])*t;y=mid[1]+(end[1]-.29-mid[1])*t
            lancet(cl,'ruby_cast',(x,y),(x+.045,y-.105),.023,.022,.009,.018,6)
        hp=N('hip_'+side,'thorax',.20+dx,-.02,z*.64)
        v3=(.38+dx,.035 if pr else -.08);v4=(.385,-.88 if pr else -.77)
        lancet(hp,'garnet',(0,0),v3,.076,0,.006,.064)
        tib=N('tibia_'+side,'hip_'+side,*v3)
        lancet(tib,'ruby_cast',(0,0),v4,.047,0,-.015,.043)
        foot=(v4[0]+.10,v4[1]-.18);tube(tib,'garnet',[(v4[0],v4[1],0),(foot[0],foot[1]+.025,0),(foot[0]+.10,foot[1],.015)],[.04,.033,.01],7)
        # Stabilizing middle leg, sharply different projected angle from the hind tibia.
        x0=-.02 if pr else .12; k=(-.31-dx,-.15 if pr else -.20); toe=(-.56-dx,-1.035)
        lancet(th,'ruby_cast',(x0,0),k,.049,z,-.012,.04)
        lancet(th,'garnet',k,toe,.033,z,.010,.034)
        tube(th,'ruby_cast',[(toe[0],toe[1],z),(toe[0]-.07,toe[1]-.035,z),(toe[0]-.15,toe[1]-.035,z)],[.033,.021,.009])
    return s
def shard():
    s=Scene();n=s.node('came','root')
    p=[(-.47,.007),(-.29,.081),(.19,.084),(.48,.015),(.31,-.041),(-.19,-.09),(-.39,-.051)]
    plate(n,'amber_cast',p,0,.15,.033)
    lancet(n,'honey',(-.35,.005),(.335,.027),.030,.073,-.015,.028)
    tube(n,'amber_deep',[(-.21,-.044,.076),(-.117,-.005,.09),(.06,.018,.094)],.009,6)
    return s
if __name__=='__main__':
    for name in ('hero','mantis','shard'):emit(globals()[name](),name)
