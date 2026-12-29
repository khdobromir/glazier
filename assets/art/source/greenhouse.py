"""Iris Conservatory: a far aqueduct and receding stairs under the curved lead-light roof.
Every visible ornament is made of cast material: no scene images, decals or camera cards.
"""
from forge import *
def floor(n,a,b,material='viridian',z=0,top=3):
    cen=(a+b)/2;r=(b-a)/2;v=[];faces=[];th=[];N=52
    outline=[(copysign(abs(cos(t))**.45,cos(t)),copysign(abs(sin(t))**.60,sin(t))) for t in (tau*i/N for i in range(N))]
    for f,dy,tone in [(.976,-.38,.83),(.993,-.35,.96),(1,-.28,.97),(1,-.18,.85),(.997,-.11,.65),(.983,-.07,.25),(.957,-.055,.16)]:
        for x,e in outline:v.append((cen+r*f*x,top+dy-.135*e,z+e*.48*f));th.append(tone)
    for k in range(6):
        for i in range(N):
            j=(i+1)%N;aa=k*N+i;bb=k*N+j
            faces.extend(((aa,aa+N,bb),(bb,aa+N,bb+N)))
    v.append((cen,top+.032,z));th.append(.41)
    for i in range(N): faces.append((6*N+(i+1)%N,6*N+i,len(v)-1))
    v.append((cen,top-.39,z));th.append(.76)
    for i in range(N):faces.append((i,(i+1)%N,len(v)-1))
    center=(cen,top-.19,z)
    for i,t in enumerate(faces):
        aa,bb,cc=[v[j] for j in t]; d=cross(sub(bb,aa),sub(cc,aa))
        if dot(d,sub(mul(add(add(aa,bb),cc),1/3),center))<0:faces[i]=(t[0],t[2],t[1])
    surf(n,material,v,faces,th)
    for dep,dy,rad,mat in [(1.003,-.31,.026,'brass'),(.99,-.122,.013,'opal')]:
        pts=[(cen+r*dep*x,top+dy-.135*zz,z+zz*.48*dep) for x,zz in outline];tube(n,mat,pts+[pts[0]],rad,7)
    for i in range(7):
        x=cen+r*(-.80+.26*i);t=sin(i*1.7)
        lancet(n,'honey' if i in (0,3) else 'seed_blue',(x-.15,top-.25),(x+.18,top-.24+.02*t),.013,z+.466,-.006,.007,7)
def arcade(n,x,y,size,z,m='fog_mid'):
    w=1.28*size;spring=y+1.50*size;crest=spring+.70*size;floorY=-1.1
    for side in (-1,1):
        cx=x+w*side
        plate(n,m,[(cx-.16*size,floorY),(cx+.17*size,floorY),(cx+.17*size,spring),(cx-.16*size,spring)],z,.24*size,.03*size)
        plate(n,'fog_edge',[(cx-.22*size,spring-.08*size),(cx+.22*size,spring-.08*size),(cx+.20*size,spring+.05*size),(cx-.20*size,spring+.05*size)],z+.04*size,.27*size,.014*size)
    arch=[(x+w*cos(pi*j/22),spring+.75*size*sin(pi*j/22),z) for j in range(23)]
    tube(n,m,arch,.16*size,9)
    tube(n,'fog_edge',[(a,b+.05*size,c+.075*size) for a,b,c in arch],.028*size,6)
    plate(n,m,[(x-w-.18*size,crest),(x+w+.18*size,crest),(x+w+.21*size,crest+.19*size),(x-w-.19*size,crest+.19*size)],z,.31*size,.03*size)
def iris(n):
    x=0.;y=9.14;z=-3.03;r=2.06
    for k,(lo,hi) in enumerate([(0,.58),(.58,1.30),(1.30,1.82),(1.82,2.01)]):
        pieces=[7,12,16,24][k];shift=[0,.13,.04,0][k]
        for j in range(pieces):
            aa=tau*j/pieces+shift;bb=tau*(j+1)/pieces+shift
            outer=[(x+hi*cos(aa+(bb-aa)*i/4),y+hi*sin(aa+(bb-aa)*i/4)) for i in range(5)]
            inner=[(x+lo*cos(aa+(bb-aa)*i/4),y+lo*sin(aa+(bb-aa)*i/4)) for i in range(4,-1,-1)] if lo else [(x,y)]
            mat=(['cobalt_cast','azure','cobalt_cast','seed_blue','cobalt_deep','azure','cobalt_deep','cobalt_cast'][(j*3+k*7)%8]
                 if k!=3 else ['viridian','honey','azure','cobalt_cast','viridian','opal'][j%6])
            plate(n,mat,outer+inner,z,.10,.018)
            tube(n,'lead',[(outer[0][0],outer[0][1],z+.058),(inner[-1][0],inner[-1][1],z+.058)],.019,6)
        if k:ring(n,'lead',(x,y,z+.064),lo,lo,.022,64,7)
    ring(n,'viridian',(x,y,z+.02),r,r,.118,70,10)
    ring(n,'brass',(x,y,z+.118),r+.028,r+.028,.034,74,8)
    ring(n,'brass',(x,y,z+.123),r-.095,r-.095,.022,68,6)
    cx=0.;cy=y-.23
    paths=[
        (((0,.015),(-.24,.34),(-.63,.88),(-.40,1.19)),((-.40,1.19),(-.35,1.37),(-.11,1.49),(-.01,1.67)),((-.01,1.67),(.29,1.49),(.55,1.27),(.51,.89)),((.51,.89),(.46,.51),(.15,.16),(0,.015))),
        (((-.045,.02),(-.44,.34),(-.94,.76),(-1.28,.59)),((-1.28,.59),(-1.48,.46),(-1.64,.15),(-1.78,.14)),((-1.78,.14),(-1.27,-.11),(-1.14,-.27),(-.90,-.16)),((-.90,-.16),(-.64,-.03),(-.27,.14),(-.045,.02))),
        (((.055,.03),(.50,.29),(.98,.75),(1.31,.52)),((1.31,.52),(1.48,.38),(1.52,.13),(1.76,.11)),((1.76,.11),(1.31,-.18),(1.14,-.25),(.92,-.13)),((.92,-.13),(.67,.02),(.24,.12),(.055,.03))),
    ]
    curve(n,'brass',(-.12,y-1.82,z+.13),(-.15,y-1.31,z+.18),(.05,cy-.46,z+.21),(0,cy+.16,z+.25),.086,9,20)
    for side in (-1,1):
        lancet(n,'jade_cast',(-.08, y-1.86),(side*1.17,y-.49),.22,z+.17,-side*.19,.095,18)
        curve(n,'brass',(-.07,y-1.83,z+.236),(side*.19,y-1.39,z+.258),(side*.61,y-.80,z+.255),(side*1.15,y-.49,z+.183),.022,7)
    # Two shorter inner standards give the flower a lobed crown instead of three flat leaves.
    for side in (-1,1):
        lancet(n,'iris_tea',(0,cy+.11),(side*.64,cy+1.31),.205,z+.20,side*.074,.092,18)
        curve(n,'amber_deep',(side*.03,cy+.17,z+.31),(side*.24,cy+.58,z+.31),(side*.44,cy+1.02,z+.29),(side*.62,cy+1.28,z+.20),.012,7)
    for j,path in enumerate(paths):
        pts=[]
        for a,b,c,d in path:pts.extend(bez(a,b,c,d,8)[:-1])
        q=[(cx+px,cy+py) for px,py in pts];pz=z+.23+j*.034
        plate(n,('iris_gold','iris_tea','iris_tea')[j],q,pz,.19,.035)
        tube(n,'bronze',[(px,py,pz+.100) for px,py in q+[q[0]]],.035,8)
        if j==0:
            curve(n,'amber_deep',(0,cy+.03,pz+.11),(-.20,cy+.71,pz+.117),(.21,cy+1.06,pz+.115),(-.015,cy+1.62,pz+.10),.026,7)
            lancet(n,'iris_lit',(-.10,cy+.36),(-.23,cy+1.18),.055,pz+.105,-.07,.025)
        else:
            d=(-1 if j==1 else 1);curve(n,'amber_deep',(.05*d,cy+.094,pz+.111),(.75*d,cy+.54,pz+.117),(1.22*d,cy+.37,pz+.116),(1.62*d,cy+.16,pz+.104),.022,7)
    # Fine fissions in the colored glass follow the silhouette, not a random grid.
    for side in (-1,1):
        for i in range(3):
            start=.21+i*.23
            curve(n,'iris_lit',(side*start,cy+.11+i*.045,z+.40),(side*(start+.09),cy+.28+i*.035,z+.401),(side*(start+.22),cy+.39+i*.018,z+.40),(side*(start+.28),cy+.43-i*.01,z+.394),.010,6)
    lens(n,'iris_gold',(0,cy+.036,z+.42),.095,.148,.085,-.18)
def fern(n,x,y,z,side,sc):
    pts=bez((x,y,z),(x+side*.82*sc,y+.11*sc,z+.04),(x+side*1.45*sc,y-1.07*sc,z+.13),(x+side*1.13*sc,y-2.24*sc,z+.16),24)
    tube(n,'brass',pts,[sc*(.052*(1-k/25)+.01) for k in range(25)],8)
    for i in range(1,11):
        j=2*i;p=pts[j];t=i/11;d=unit(sub(pts[j+1],pts[j-1]));norm=(-d[1],d[0]);w=sc*(.68*sin(pi*t)**.5+.09)
        for k in (-1,1):
            end=(p[0]+k*norm[0]*w+d[0]*(.21+.18*t)*sc,p[1]+k*norm[1]*w+d[1]*(.20+.28*t)*sc)
            lancet(n,['peridot','jade_cast','viridian','honey','peridot'][(i+(k==1)*3)%5],p[:2],end,.15*w,p[2]+k*.016,k*side*.12*w,.055*sc,10)
            if i%2==0:tube(n,'brass',[p,(mix(p[:2],end,.53)[0],mix(p[:2],end,.53)[1],p[2]+.057*sc)],.009*sc,6)
def greenhouse():
    s=Scene()
    f=s.node('far_aqueduct','root')
    for j in range(-4,5):arcade(f,j*2.50,3.8-.17*j,.98,-10.65,'fog_far')
    for x,y,sc in [(-5.7,6.48,.70),(5.16,5.83,.52)]:
        for i in (-1,0,1):tube(f,'fog_mid',[(x+i*.41*sc,y,-9),(x+i*.41*sc,y+.47*sc,-9)],.080*sc,7)
        curve(f,'fog_mid',(x-.65*sc,y+.45*sc,-9),(x-.67*sc,y+1.2*sc,-9),(x+.65*sc,y+1.2*sc,-9),(x+.65*sc,y+.45*sc,-9),.105*sc,8)
        tube(f,'fog_edge',[(x,y+1.06*sc,-9),(x,y+1.33*sc,-9)],[.044,.02],7)
    # A distant second annex descends into mist; castellated silhouette, physically joined.
    distant=s.node('far_clerestory','root')
    for side in (-1,1):
        for k in range(5):
            x=side*(4.8+k*1.14);roof=7.1+.28*k+(0 if side==-1 else .27)
            plate(distant,'haze_blue',[(x-.53,-1.0),(x+.54,-1.0),(x+.54,roof),(x+.39,roof+.07),(x-.45,roof+.07),(x-.53,roof)],-13.18,.54,.04)
            for i in [-.24,0,.24]:
                px=x+i
                plate(distant,'fog_far',[(px-.065,roof-.70),(px+.065,roof-.70),(px+.065,roof-.40),(px,roof-.32),(px-.065,roof-.40)],-12.87,.05,.008)
    stair=s.node('far_processional_stair','root')
    for i in range(34):
        x=-5.4+i*.31;y=5.56-i*.125
        plate(stair,'fog_mid',[(x,y),(x+.38,y),(x+.38,y-.65),(x,y-.65)],-8.20,.40,.025)
        tube(stair,'fog_edge',[(x-.025,y+.027,-7.95),(x+.37,y+.027,-7.95)],.033,7)
        if i%12==0:plate(stair,'fog_far',[(x-.08,y-.23),(x+.22,y-.23),(x+.22,-1),(x-.08,-1)],-8.35,.36,.04)
    # The stair has a load-bearing diagonal stringer, a tiny parapet and arch openings.
    plate(stair,'fog_mid',[(-5.45,5.27),(5.25,.98),(5.25,.69),(-5.45,4.99)],-8.25,.45,.036)
    for i in range(0,30,7):
        x=-5.4+i*.31;y=5.56-i*.125
        tube(stair,'fog_mid',[(x,y,-8.46),(x,y+.23,-8.46)],.041,7)
        tube(stair,'fog_edge',[(x,y+.23,-8.46),(x+.31*7,y+.23-.125*7,-8.46)],.024,6)
    fr=s.node('mid_apparatus','root')
    for j in (-1,1):
        x=7.15*j
        for sign in (-1,1):
            a=(x,2.52,-3.28);b=(x,6.6,-3.3);c=(x+.1*sign,9.3,-3.3);d=(x+sign*3.67,11.86,-3.32)
            curve(fr,'viridian',a,b,c,d,.203,13,28)
            curve(fr,'brass',(a[0]+.095,a[1],a[2]+.1),(b[0]+.095,b[1],b[2]+.1),(c[0]+.085,c[1],c[2]+.1),(d[0]+.065,d[1],d[2]+.1),.033,8,28)
        for y in (2.86,3.02,5.85,5.94):lens(fr,'brass',(x,y,-3.25),.258,.085,.244,0,16,6)
        curve(fr,'jade_cast',(x,5.51,-3.5),(x,8.27,-3.53),(j*3.90,9.11,-3.52),(j*1.72,10.22,-3.53),.086,10,26)
    back=s.node('mid_coldhouse_piers','root')
    for j in (-1,1):
        x=4.52*j
        curve(back,'fog_mid',(x,2.5,-5.7),(x,7.88,-5.7),(x,9.45,-5.7),(j*1.96,11.5,-5.7),.12,9,24)
        tube(back,'fog_edge',[(x-.048,2.5,-5.59),(x-.048,7.1,-5.59)],.018,6)
        for i in range(2):
            x1=8.91*j+i*.45*j;curve(back,'fog_mid',(x1,-.5,-5.49),(x1,7.3,-5.49),(x1-.9*j,9.4,-5.49),(x1-4.1*j,11.7,-5.49),.097,9,20)
    # Leaded clerestory: broad curved panes, bowed horizontal mullions. Most contrast stays overhead.
    raf=s.node('mid_clerestory_leads','root')
    for sign in (-1,1):
        for j in range(3):
            yy=8.50+j*.75
            a=(sign*9.44,yy,-6.18);b=(sign*8.15,yy+.88,-5.90);c=(sign*4.12,yy+1.22,-5.4);d=(sign*1.30,yy+1.13,-4.76)
            curve(raf,'fog_mid',a,b,c,d,.041 if j!=2 else .069,8,26)
            curve(raf,'fog_edge',(a[0],a[1]+.044,a[2]),(b[0],b[1]+.044,b[2]),(c[0],c[1]+.044,c[2]),(d[0],d[1]+.044,d[2]),.014,6,26)
        for k in (3.4,5.55,7.78):
            curve(raf,'fog_mid',(sign*k,8.72,-6.12),(sign*(k-.19),9.35,-5.70),(sign*(k-.55),10.40,-5.09),(sign*(k-.92),11.49,-4.9),.032,8,19)
        # Reeding and filigree between the corner columns. Leaves grow from the frame.
        for j in range(2):
            xx=sign*(9.25+j*.65)
            curve(fr,'viridian',(xx,2.7,-2.8),(xx+sign*.85,3.89,-2.72),(xx-sign*.89,3.43,-2.69),(xx-sign*.20,4.28,-2.70),.047,8,20)
            curve(fr,'brass',(xx,2.7,-2.73),(xx+sign*.80,3.82,-2.64),(xx-sign*.90,3.46,-2.62),(xx-sign*.18,4.28,-2.62),.017,7,20)
    Iris=s.node('mid_iris_window','root');iris(Iris)
    for side in (-1,1):
        label='L' if side<0 else 'R'
        leaves=s.node('garden_fern_'+label,'root');fern(leaves,side*10.08,10.19,.63,-side,.99 if side<0 else 1.13)
        fern(leaves,side*10.56,7.29,-1.05,-side,.72)
        p=s.node('platform_'+label,'root');a,b=(-10.55,-2.5) if side<0 else (2.5,10.55)
        floor(p,a,b,'viridian',0,3)
        # Little drops and solder joints inside the edge read as inclusions at normal scale.
        for i in range(26):
            t=(i+.45)/26;xx=a+(b-a)*t;yy=2.752+.038*sin(i*2.7)
            zz=.39+.082*(1-abs(t-.5)*2)
            if i%4==0:lens(p,'honey',(xx,yy,zz),.077,.018,.009,.22*sin(i),12,4)
            elif i%3==0:lens(p,'opal',(xx,yy+.012,zz),.038,.021,.012,.22*sin(i),9,4)
        def X(v):return side*v
        q=[(X(v),w) for v,w in [(2.69,2.63),(10.53,2.63),(10.54,-.84),(4.13,-.84),(4.06,.53),(3.85,1.29),(3.52,1.89),(3.03,2.24)]]
        plate(p,'cobalt_deep',q,-.12,.52,.064)
        for start,end,wide,mat in [
              ((4.34,-.6),(2.93,2.46),.28,'jade_cast'),((4.48,-.73),(4.84,2.56),.46,'amber_cast'),
              ((4.86,-.76),(6.09,2.57),.48,'jade_cast'),((5.15,-.82),(7.13,2.56),.44,'cobalt_cast'),
              ((6.92,-.58),(8.56,2.59),.42,'honey'),((8.19,-.60),(9.71,2.57),.65,'viridian')]:
            if side>0 and mat=='amber_cast':mat='cobalt_cast'
            g=(X(start[0]),start[1]);h=(X(end[0]),end[1]);lancet(p,mat,g,h,wide,.19,side*.16,.17,19)
        for i,(base,tip) in enumerate([(4.31,2.85),(4.60,5.09),(5.11,6.65),(6.75,8.15),(8.26,9.9)]):
            a=(X(base),-.8,.25);b=(X(base+.09),.8,.29);c=(X(tip-.10),2.20,.35);d=(X(tip),2.56,.34)
            curve(p,'brass',a,b,c,d,.048 if i%2 else .066,8,17)
            curve(p,'viridian',(a[0]+side*.07,a[1],.22),(b[0]+side*.07,b[1],.22),(c[0]+side*.08,c[1],.26),(d[0]+side*.10,d[1],.27),.096,8,17)
        for i in range(5):
            s1=3.56+i*1.32
            curve(p,'brass',(X(s1),2.52,.40),(X(s1+.32),2.21,.43),(X(s1+.08),1.96,.41),(X(s1-.092),2.18,.405),.026,7,14)
            lancet(p,'jade_cast',(X(s1+.11),2.46),(X(s1+.57),2.12),.068,.39,side*.07,.062,9)
        curve(p,'brass',(X(2.75),2.61,.14),(X(3.79),2.41,.2),(X(4.29),.72,.24),(X(4.12),-.48,.26),.080,10,22)
        curve(p,'brass',(X(3.10),2.50,.27),(X(3.78),2.37,.3),(X(3.94),1.81,.32),(X(3.65),1.83,.34),.043,8)
    crack=s.node('crack','root')
    pts=[(5.58,2.54,.414),(5.37,2.25,.426),(5.41,2.08,.433),(5.12,1.81,.428),(5.25,1.71,.425),(4.91,1.30,.42),(4.96,1.13,.42),(4.69,.75,.41)]
    tube(crack,'rosemary',pts,[.014,.025,.014,.026,.015,.020,.013,.003],7)
    tube(crack,'rosemary',[pts[3],(4.95,1.85,.424),(4.74,1.67,.42)],[.012,.011,.002],6)
    return s
if __name__=='__main__':emit(greenhouse(),'greenhouse')
