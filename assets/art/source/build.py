#!/usr/bin/env python3
"""Regenerate the original art, validate semantic bindings, and record posing metadata."""
from forge import *
from greenhouse import greenhouse
from players import hero,mantis,shard
from cast import IDS,BOSS,enemy
import keepers,districts,relics
REG={'court':'copper','garden':'garden','tide':'tide','choir':'cathedral','white':'foundry'}
BIND={
 'hero':('chest','elbow_R','pipe'),'mantis':('thorax','upper_R','claw_R'),
 'sweeper':('body','rake','rake'),'hopper':('body','leg_R','end_leg_R'),'bearer':('body','shield','shield'),
 'spitter':('body','nozzle','nozzle'),'weaver':('body','fore','filament'),'moth':('body','wing_L','wing_R'),
 'snail':('body','shell','shell'),'lens':('body','optic','optic'),'strider':('body','leg_1','end_leg_0'),
 'anchorite':('body','hook','hook'),'siphon':('body','throat','throat'),'bellman':('body','hammer','bell'),
 'singers':('body','voice_0','voice_1'),'welder':('body','electrode','torch'),'duelist':('body','upper_R','claw_upper_R'),
 'collector':('body','cabinet','shield'),'gardener':('body','sickle_crown','sickle_R'),'ferryman':('body','keel','oar'),
 'choir':('body','bowl_0','bowl_1'),'restorer':('body','sleeve_1','end_sleeve_4'),'last_form':('body','hand_L','hand_R'),
 'ruta':('body','wrist','end_wrist'),'tari':('body','wrist','end_wrist'),'ada':('body','wrist','end_wrist'),
}
def xyzbounds(s):
    lo=[inf]*3;hi=[-inf]*3;offset=[]
    for node in s.nodes:
        loc=add(node.loc,offset[node.parent]) if node.parent>=0 else node.loc;offset.append(loc)
        for mesh in node.p.values():
            if not mesh.v or not mesh.idx or len(mesh.idx)%3 or max(mesh.idx)>=len(mesh.v):raise ValueError(node.name)
            for i,coords in enumerate(zip(*mesh.v)):
                lo[i]=min(lo[i],min(coords)+loc[i]);hi[i]=max(hi[i],max(coords)+loc[i])
            if any(not(sqrt(dot(n,n))>.999 and sqrt(dot(n,n))<1.001) for n in mesh.n):raise ValueError('invalid normals '+node.name)
    return [[round(x,4) for x in lo],[round(x,4) for x in hi]]
def main():
    report={'schema':1,'coordinates':'metres +Y up, +Z toward viewer; actor root = feet; local rotation +Z = screen-counter-clockwise','actors':{},'regions':{},'sets':{}}
    def record(s,name):
        emit(s,name);lo,hi=xyzbounds(s);return {'model':name,'bounds':[lo,hi],'vertices':sum(len(m.v) for n in s.nodes for m in n.p.values())}
    def actor(id,cat,scene,model):
        required=BIND[id]; assert all(k in scene.byname for k in required),(id,required)
        report['actors'][id]=dict(record(scene,model),category=cat,facing=(1 if id=='hero' else -1),**dict(zip(('weight','anticipate','contact'),required)))
    actor('hero','player',hero(),'hero')
    for id in IDS:actor(id,'enemy',enemy(id),('mantis' if id=='mantis' else 'actor_'+id))
    for id in BOSS:actor(id,'boss',getattr(keepers,id)(),'boss_'+id)
    for id in ('ruta','tari','ada'):actor(id,'resident',keepers.resident(id),'npc_'+id)
    for id,art in REG.items():
        report['regions'][id]={'backdrop':record(districts.kit(art),'kit_'+art)['model'],'tread':record(districts.tread(art),'tread_'+art)['model']}
    for id,s in [('greenhouse',greenhouse()),('shard',shard())]:report['sets'][id]=record(s,id)
    report['props']={id:record(relics.relic(id),'prop_'+id)['model'] for id in relics.PROPIDS}
    (OUT.parent/'manifest.json').write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
if __name__=='__main__':main()
