#!/usr/bin/env python3
"""Read both export formats from disk. Check positions, normals, topology, pivots, and
material thickness independently of the model-building functions. No renderer required.
"""
from pathlib import Path
import math, struct,json
from collections import Counter
ROOT=Path(__file__).resolve().parents[1]
def compare(base):
    data=(ROOT/'generated'/(base+'.glb')).read_bytes();g=(ROOT/'generated'/(base+'.ggm')).read_bytes()
    assert data[:4]==b'glTF' and struct.unpack_from('<II',data,4)==(2,len(data))
    js,typ=struct.unpack_from('<II',data,12);assert typ==0x4e4f534a
    doc=json.loads(data[20:20+js]);n,typ=struct.unpack_from('<II',data,20+js)
    assert typ==0x004e4942
    blob=memoryview(data)[28+js:];assert n==len(blob)
    nodes=doc['nodes'];parent=[-1]*len(nodes)
    for i,nd in enumerate(nodes):
        for j in nd.get('children',[]):
            assert j>i and parent[j]==-1;parent[j]=i
    def view(a):
        s=doc['accessors'][a];vw=doc['bufferViews'][s['bufferView']]
        k=vw.get('byteOffset',0);return blob[k:k+vw['byteLength']]
    cursor=4;assert g[:4]==b'GGM1'
    def read(fmt):
        nonlocal cursor
        x=struct.unpack_from('<'+fmt,g,cursor);cursor+=struct.calcsize('<'+fmt);return x
    def string():
        nonlocal cursor
        z,=read('H');s=g[cursor:cursor+z].decode();cursor+=z;return s
    ct,=read('I');assert ct==len(nodes);tri=verts=0
    for i,node in enumerate(nodes):
        name=string();p,x,y,z,prims=read('i3fI')
        assert name==node['name'] and p==parent[i]
        assert all(abs(q-r)<1e-5 for q,r in zip((x,y,z),node['translation']))
        prim=doc['meshes'][node['mesh']]['primitives'] if 'mesh' in node else []
        assert len(prim)==prims
        for primitive in prim:
            key=string();nn,ni=read('II');assert key==doc['materials'][primitive['material']]['name']
            ps=view(primitive['attributes']['POSITION']);ns=view(primitive['attributes']['NORMAL']);cs=view(primitive['attributes']['COLOR_0'])
            assert nn*12==len(ps)==len(ns) and nn*4==len(cs)
            for vv in range(nn):
                x,y,z,nx,ny,nz,r,gr,b,th=read('10f')
                assert (x,y,z)==struct.unpack_from('<3f',ps,12*vv)
                assert (nx,ny,nz)==struct.unpack_from('<3f',ns,12*vv)
                assert all(math.isfinite(a) for a in (x,y,z,nx,ny,nz)) and abs(nx*nx+ny*ny+nz*nz-1)<.0002
                assert (r,gr,b)==(1,1,1) and 0<=th<=1 and abs(cs[4*vv+3]/255-th)<.00201
            assert g[cursor:cursor+2*ni]==view(primitive['indices'])
            idx=read(str(ni)+'H');assert ni%3==0 and max(idx)<nn;verts+=nn;tri+=ni//3
    assert cursor==len(g)
    return verts,tri
def main():
    report=json.loads((ROOT/'manifest.json').read_text());mats=json.loads((ROOT/'generated/materials.json').read_text())
    assert len(report['actors'])==26 and len(report['regions'])==5
    names=set(v['model'] for v in [*report['sets'].values(),*report['actors'].values()])
    for k in report['regions'].values():names.update(k.values())
    names.update(report.get('props',{}).values())
    vt=tr=0
    for base in sorted(names):
        a,b=compare(base);vt+=a;tr+=b
    print(f'{len(names)} model pairs: {vt:,} vertices / {tr:,} triangles; exact index, position and normal parity; valid rigs, thickness, bounds.')
if __name__=='__main__':main()
