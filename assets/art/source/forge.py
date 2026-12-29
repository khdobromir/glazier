"""Small offline foundry: 3D rounded casting, swept lead/copper ribs and hand-profiled solids.
Coordinates are in metres, +Y up, +Z toward the viewer. Geometry is indexed CCW.
All dimensions are independent of a game engine or output image size.
"""
from math import *
from pathlib import Path
import struct,json
from collections import defaultdict

# Hex is the artist's sRGB base swatch (no lighting baked); shader linearises once.
MATS={
'iris_gold':('ffc226',.17,.07,.45),'iris_lit':('ffdc73',.18,.05,.30),'iris_tea':('e6a51a',.19,.12,.20),
'canopy':('4d8991',.56,.07,0),'quarry':('245158',.72,.05,0),'haze_blue':('496f7d',.79,.02,0),
'jade_cast':('138674',.22,.13,0),'viridian':('155f59',.21,.17,0),
'peridot':('abc549',.19,.12,0),'honey':('fcbe44',.19,.11,0),
'amber_cast':('f59b27',.17,.12,0),'amber_deep':('a94e12',.22,.12,0),
'cobalt_cast':('18678a',.19,.17,0),'azure':('39a1ad',.2,.12,0),
'seed_blue':('72c2bf',.22,.08,0),'cobalt_deep':('235379',.21,.16,0),
'ruby_cast':('bb272f',.17,.15,0),'garnet':('730f32',.23,.14,0),
'carmine':('e6453b',.18,.16,0),'opal':('b8d7ce',.28,.05,0),
'flame':('ffc24d',.25,0,.7),'ember':('ff7b13',.22,.08,.55),
'rosemary':('f6aece',.25,.04,.48),'brass':('c29044',.26,.78,0),
'bronze':('6b5b3e',.32,.72,0),'ash':('28454b',.43,.47,0),
'lead':('304e51',.37,.64,0),'fog_far':('285361',.8,.04,0),
'fog_mid':('315e66',.68,.06,0),'fog_edge':('466d71',.55,.13,0),
'char':('353737',.52,.5,0),'pearl':('e1dad0',.29,.1,0),
'amethyst':('795180',.23,.12,0),'cerise':('a54f69',.22,.14,0),
}
OUT=Path(__file__).resolve().parents[1]/'generated'
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,s):return tuple(x*s for x in a)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def unit(a):
    d=sqrt(max(1.e-24,dot(a,a)))
    return mul(a,1/d)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def mix(a,b,t):return add(mul(a,1-t),mul(b,t))
def xy(x,y,z=0):return (x,y,z)
def area(p):return sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,p[1:]+p[:1]))*.5
def turn(a,b,c):return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
def tess(poly):
    remain=list(range(len(poly))); result=[]
    while len(remain)>2:
        for i,j in enumerate(remain):
            h,k=remain[i-1],remain[(i+1)%len(remain)]
            a,b,c=poly[h],poly[j],poly[k]
            if turn(a,b,c)<1.e-10:continue
            if any(min(turn(a,b,poly[t]),turn(b,c,poly[t]),turn(c,a,poly[t]))>=-1.e-9 for t in remain if t not in (h,j,k)):continue
            result.append((h,j,k));remain.pop(i);break
        else: raise ValueError(f'not simple silhouette {poly}')
    return result
class Mesh:
    def __init__(self):self.v=[];self.n=[];self.t=[];self.idx=[]
    def geo(self,pos,nrm,fac,idx):
        n=len(self.v); self.v.extend(pos);self.n.extend(nrm);self.t.extend(fac)
        self.idx.extend(i+n for i in idx)
class Node:
    def __init__(self,name,parent,loc):self.name=name;self.parent=parent;self.loc=loc;self.p=defaultdict(Mesh)
class Scene:
    def __init__(self):self.nodes=[];self.byname={};self.node('root')
    def node(self,name,parent=None,loc=(0,0,0)):
        if name in self.byname:return self.byname[name]
        n=Node(name,-1 if parent is None else self.nodes.index(self.byname[parent]),loc)
        self.nodes.append(n);self.byname[name]=n;return n
def surf(node,mat,p,f,t):
    norm=[[0.,0.,0.] for _ in p];idx=[]
    for a,b,c in f:
        v=cross(sub(p[b],p[a]),sub(p[c],p[a]))
        if dot(v,v)<1.e-22:continue
        for i in (a,b,c):
            for j in range(3):norm[i][j]+=v[j]
        idx.extend((a,b,c))
    node.p[mat].geo(p,[unit(n) for n in norm],t,idx)
def tube(n,m,pts,r=.04,sides=8):
    """Variable radius tubes, parallel transported frames, beveled terminals."""
    if len(pts)<2:return
    radii=[r]*len(pts) if isinstance(r,(int,float)) else r
    v=[];ns=[];idx=[];th=[];prev=None
    for i,c in enumerate(pts):
        d=unit(sub(pts[min(i+1,len(pts)-1)],pts[max(0,i-1)]))
        if prev is None: prev=(0,0,1) if abs(d[2])<.9 else (0,1,0)
        e=unit(sub(prev,mul(d,dot(prev,d))));f=cross(d,e);prev=e
        for j in range(sides):
            a=tau*j/sides;normal=add(mul(e,cos(a)),mul(f,sin(a)))
            v.append(add(c,mul(normal,radii[i])));ns.append(normal);th.append(.24+.54*(1-abs(cos(a))))
        if i:
            for j in range(sides):
                a=(i-1)*sides+j;b=(i-1)*sides+(j+1)%sides
                idx.extend((a,b,a+sides,b,b+sides,a+sides))
    for j in range(1,sides-1):
        idx.extend((0,j+1,j,(len(pts)-1)*sides,(len(pts)-1)*sides+j,(len(pts)-1)*sides+j+1))
    n.p[m].geo(v,ns,th,idx)
def bez(a,b,c,d,steps=14):
    return [tuple((1-t)**3*x+3*(1-t)**2*t*y+3*(1-t)*t*t*z+t**3*w for x,y,z,w in zip(a,b,c,d)) for t in [i/steps for i in range(steps+1)]]
def curve(n,m,a,b,c,d,r,sides=8,steps=16):tube(n,m,bez(a,b,c,d,steps),r,sides)
def ring(n,m,c,rx,ry,r=.03,seg=48,sides=8):
    tube(n,m,[(c[0]+rx*cos(tau*i/seg),c[1]+ry*sin(tau*i/seg),c[2]) for i in range(seg+1)],r,sides)
def plate(n,m,poly,z,depth,bevel=.04):
    """Watertight bevel with bisector offset; real thickness, not a textured card."""
    poly=list(poly)
    if area(poly)<0:poly.reverse()
    if len(poly)<3:return
    tris=tess(poly);p=[];f=[];th=[];N=len(poly);inward=[]
    for i,b in enumerate(poly):
        a,c=poly[i-1],poly[(i+1)%N];d=unit(sub(b,a));e=unit(sub(c,b))
        miter=unit((-d[1]-e[1],d[0]+e[0]));scale=min(2.5,1/max(.35,dot(miter,(-e[1],e[0]))))
        inward.append(mul(miter, min(bevel,min(hypot(*sub(a,b)),hypot(*sub(c,b)))*.32)*scale))
    for j,(k,d,v) in enumerate([(1,-.5,.84),(.3,-.48,.93),(0,-.31,.94),(0,.31,.89),(.3,.48,.56),(1,.5,.24)]):
        p.extend((a[0]+v0[0]*k,a[1]+v0[1]*k,z+d*depth) for a,v0 in zip(poly,inward));th.extend([v]*N)
        if j:
            for i in range(N):
                a=(j-1)*N+i;b=(j-1)*N+(i+1)%N
                f.extend(((a,b,a+N),(b,b+N,a+N)))
    f.extend((c,b,a) for a,b,c in tris);f.extend((a+N*5,b+N*5,c+N*5) for a,b,c in tris)
    surf(n,m,p,f,th)
def lens(n,m,c,rx,ry,rz,angle=0,seg=20,bands=8):
    """Ellipsoidal bead or warm-pulled droplet, exact ellipsoidal normals."""
    p=[];ns=[];th=[];idx=[];ca,sa=cos(angle),sin(angle)
    for i in range(bands+1):
        v=pi*i/bands;ss=sin(v);cc=cos(v)
        for j in range(seg):
            u=tau*j/seg;x=ss*cos(u);y=cc;z=ss*sin(u)
            p.append((c[0]+rx*x*ca-ry*y*sa,c[1]+rx*x*sa+ry*y*ca,c[2]+rz*z));nx=x/rx;ny=y/ry
            ns.append(unit((nx*ca-ny*sa,nx*sa+ny*ca,z/rz)));th.append(.2+.78*(1-abs(z)))
        if i:
            for j in range(seg):
                a=(i-1)*seg+j;b=(i-1)*seg+(j+1)%seg
                if i>1:idx.extend((a,b,a+seg))
                if i<bands:idx.extend((b,b+seg,a+seg))
    n.p[m].geo(p,ns,th,idx)
def lancet(n,m,a,b,width,z,bend=0,depth=.12,seg=12):
    """A pulled leaf, petal or blade with an off-axis cambered spine and rolled dorsal vein."""
    dx=b[0]-a[0];dy=b[1]-a[1];l=hypot(dx,dy);ex=-dy/l;ey=dx/l
    p=[];ns=[];th=[];faces=[];crossN=8
    for i in range(seg+1):
        t=i/seg;s=max(.014,sin(pi*t)**.79);cx=a[0]+dx*t+ex*bend*sin(pi*t);cy=a[1]+dy*t+ey*bend*sin(pi*t)
        for j in range(crossN):
            u=tau*j/crossN;ox=width*s*cos(u);cz=depth*s*sin(u)
            p.append((cx+ex*ox,cy+ey*ox,z+cz+depth*.28*sin(pi*t)));th.append(.18+.65*(1-abs(cos(u)))*s)
        if i:
            for j in range(crossN):
                k=(i-1)*crossN+j;h=(i-1)*crossN+(j+1)%crossN
                faces.extend(((k,h,k+crossN),(h,h+crossN,k+crossN)))
    surf(n,m,p,faces,th)
def disk(n,m,c,rx,ry,depth=.10,count=32):
    plate(n,m,[(c[0]+rx*cos(tau*i/count),c[1]+ry*sin(tau*i/count)) for i in range(count)],c[2],depth,min(rx,ry)*.12)
def rope(n,m,pts,r,steps=10):
    for a,b,c,d in zip(pts[::3],pts[1::3],pts[2::3],pts[3::3]):curve(n,m,a,b,c,d,r,8,steps)
def linear(x):x=int(x,16)/255;return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
def emit(scene,name):
    OUT.mkdir(exist_ok=True,parents=True);buf=bytearray();views=[];access=[];meshes=[];nodes=[];gg=bytearray(b'GGM1'+struct.pack('<I',len(scene.nodes)));keys=list(MATS)
    def st(s):b=s.encode();return struct.pack('<H',len(b))+b
    def acc(data,k,ty,sz,ct,bound=None):
        while len(buf)%4:buf.append(0)
        off=len(buf);buf.extend(data);views.append({'buffer':0,'byteOffset':off,'byteLength':len(data),'target':34963 if ty=='SCALAR' else 34962})
        a={'bufferView':len(views)-1,'componentType':ct,'count':k,'type':ty}
        if bound:a['min'],a['max']=bound
        access.append(a);return len(access)-1
    for no,nd in enumerate(scene.nodes):
        gg+=st(nd.name)+struct.pack('<i3fI',nd.parent,*nd.loc,len(nd.p))
        out={'name':nd.name,'translation':nd.loc};children=[i for i,n in enumerate(scene.nodes) if n.parent==no]
        if children:out['children']=children
        prim=[]
        for key,o in nd.p.items():
            assert len(o.v)<=65535,(name,nd.name,key,len(o.v))
            assert key in keys and all(isfinite(x) for v in o.v for x in v)
            gg+=st(key)+struct.pack('<II',len(o.v),len(o.idx))
            coords=bytearray();norm=bytearray();colors=bytearray();ix=struct.pack('<%dH'%len(o.idx),*o.idx)
            for v,n,t in zip(o.v,o.n,o.t):
                coords+=struct.pack('<3f',*v);norm+=struct.pack('<3f',*n);colors+=struct.pack('<4B',255,255,255,round(t*255));gg+=struct.pack('<10f',*v,*n,1,1,1,t)
            gg+=ix
            pos=acc(coords,len(o.v),'VEC3',3,5126,([min(vals) for vals in zip(*o.v)],[max(vals) for vals in zip(*o.v)]));nr=acc(norm,len(o.n),'VEC3',3,5126);co=acc(colors,len(o.t),'VEC4',4,5121);access[co]['normalized']=True
            ind=acc(ix,len(o.idx),'SCALAR',1,5123)
            prim.append({'attributes':{'POSITION':pos,'NORMAL':nr,'COLOR_0':co},'indices':ind,'material':keys.index(key)})
        if prim:out['mesh']=len(meshes);meshes.append({'name':nd.name,'primitives':prim})
        nodes.append(out)
    mats=[];meta={}
    for k,(h,r,m,e) in MATS.items():
        rgb=[linear(h[i:i+2]) for i in (0,2,4)];mo={'name':k,'pbrMetallicRoughness':{'baseColorFactor':rgb+[1],'roughnessFactor':r,'metallicFactor':m},'doubleSided':False}
        if e:mo['emissiveFactor']=[i*e for i in rgb]
        mats.append(mo);meta[k]={'srgb':'#'+h,'roughness':r,'metallic':m,'emission':e}
    doc={'asset':{'version':'2.0','generator':'GLAZIER | offline casting bench'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':nodes,'meshes':meshes,'buffers':[{'byteLength':len(buf)}],'materials':mats,'bufferViews':views,'accessors':access}
    js=json.dumps(doc,separators=(',',':'),ensure_ascii=True).encode();js+=b' '*(-len(js)%4);buf+=b'\0'*(-len(buf)%4)
    for ext,b in [('glb',b'glTF'+struct.pack('<II',2,28+len(js)+len(buf))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(buf),0x004e4942)+buf),('ggm',gg)]:
        path=OUT/(name+'.'+ext);tmp=path.with_suffix('.tmp');tmp.write_bytes(b);tmp.replace(path)
    (OUT/'materials.json').write_text(json.dumps(meta,indent=2)+'\n')
    print(name,len(scene.nodes),'nodes',sum(len(m.v) for n in scene.nodes for m in n.p.values()),'verts')
