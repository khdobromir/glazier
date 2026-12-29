#!/usr/bin/env python3
"""Independent verifier for closed, post-transaction ledger snapshots (QA, not runtime)."""
from __future__ import annotations
import json
import math
import sys
from pathlib import Path

FLAGS = {'return_cut','weld','draw','conduct','transfer'}
SLOTTED = {'body','weapon'}
ACTIVE = SLOTTED | {'flight','return'}
OTHERS = {'loose','lodged','support','fixture','collector','carried'}

def need(test, why):
    if not test: raise ValueError(why)

def integer(n, lo, hi=None):
    return type(n) is int and n >= lo and (hi is None or n <= hi)

def vec(v):
    return isinstance(v,list) and len(v)==2 and all(type(x) in (float,int) and math.isfinite(x) for x in v)

def unique(pairs):
    d={}
    for k,v in pairs:
        need(k not in d, f'duplicate JSON key: {k}'); d[k]=v
    return d

def check(manifest, s):
    need(integer(s['tick'],0) and integer(s['heat'],0,100) and s['room'], 'invalid world header')
    a=set(s['abilities']); need(len(a)==len(s['abilities']) and a<=FLAGS, 'bad ability set')
    need(not (a & {'weld','draw'}) or 'return_cut' in a, 'middle branch before first skill')
    need('conduct' not in a or {'draw','weld'}<=a, 'conduct before both middle branches')
    need('transfer' not in a or 'conduct' in a, 'transfer before conduct')
    p=s['plates']; need(p.keys()==manifest.keys(), 'minted or lost plate')
    slots=set(); sockets=set(); body=weapon=0
    for i,rec in p.items():
        desc=manifest[i]
        need(all(isinstance(desc.get(k),str) and desc[k] for k in ('origin','mark','voice','glass')), f'{i}: no identity')
        t=rec['tag']; need(t in ACTIVE|OTHERS, f'{i}: unknown location')
        need(rec.get('claim') in {'player','world'} and integer(rec.get('ready',0),0), f'{i}: bad claim/cooldown')
        if t in ACTIVE: need(rec['claim']=='player', f'{i}: unclaimed active pane')
        if t in SLOTTED:
            n=rec['slot']; need(integer(n,0,7) and n not in slots, f'{i}: invalid/occupied slot')
            slots.add(n); body+=t=='body'; weapon+=t=='weapon'
            continue
        need(rec.get('room') and vec(rec.get('xy')), f'{i}: no room/position')
        if t in {'flight','return'}:
            need(rec['room']==s['room'] and integer(rec.get('pass'),1), f'{i}: orphaned flight')
        if t=='flight': need(vec(rec.get('velocity')), f'{i}: no launch vector')
        if t=='return':
            h=rec.get('hit',[]); need(isinstance(h,list) and len(h)==len(set(h)), f'{i}: repeat hit')
        if t in {'lodged','support','fixture'}: need(rec.get('anchor'), f'{i}: no anchor')
        if t in {'support','fixture'}:
            key=(rec['room'],rec['anchor']); need(key not in sockets,f'{i}: occupied socket'); sockets.add(key)
        if t=='carried': need(rec.get('carrier') and rec.get('mode') in {'held','embedded'}, f'{i}: orphaned cargo')
    need(body>=1 and weapon<=2 and len(slots)<=8, 'invalid protection or blade capacity')
    need(weapon==0 or 'draw' in a, 'blade before skill')

def audit(doc):
    m=doc['manifest']; b=doc['initial']; check(m,b)
    for idx, step in enumerate(doc['steps']):
        n=step['after']; op=step['op']
        try:
            check(m,n)
            delta={i for i in m if n['plates'][i]!=b['plates'][i]}
            if op=='rollback': need(n==step['safe'], 'mixed checkpoint generations')
            else: need(n['tick']>=b['tick'],'clock reversed without rollback')
            if op=='reject': need(not delta and all(n[k]==b[k] for k in ('room','abilities','heat')), 'rejection mutated world')
            elif op=='swap':
                i,j=step['incoming'],step['outgoing']; src=b['plates'][i]; old=b['plates'][j]
                inc=n['plates'][i]; out=n['plates'][j]
                need(delta=={i,j} and old['tag']==inc['tag']=='body' and inc['slot']==old['slot'], 'non-atomic swap')
                need(src['tag'] in OTHERS and out['tag'] in OTHERS and src['room']==out['room']==b['room']
                     and src['xy']==out['xy'] and out['claim']=='world', 'swap lost or recalled outgoing')
            elif op=='recall':
                need(delta and 'return_cut' in b['abilities'], 'empty or unlearned return')
                for i in delta:
                    src=b['plates'][i]; dst=n['plates'][i]
                    free=src['tag'] in {'loose','lodged','collector'} or (src['tag']=='carried' and src['mode']=='embedded')
                    need(free and src['claim']=='player' and src['room']==b['room'] and b['tick']>=src.get('ready',0)
                         and dst['tag']=='return' and not dst.get('hit'), f'{i}: invalid return start')
            elif op=='transfer':
                i=step['to']; old={x for x,p in b['plates'].items() if p['tag'] in SLOTTED}
                target=b['plates'][i]
                need('transfer' in b['abilities'] and target['tag'] in {'loose','lodged','support'} and
                     target['claim']=='player' and target['room']==b['room'] and delta==old|{i} and
                     n['plates'][i]['tag']=='body', 'invalid flame destination')
                need(all(n['plates'][x]['tag']=='loose' and n['plates'][x]['xy']==step['source_xy'] and
                         n['plates'][x]['room']==b['room'] for x in old), 'fire carried former body')
            elif op=='wait': need(not delta and n['heat']>=b['heat'], 'heat dripped or glass moved while idle')
            elif op=='exit':
                need(n['room']!=b['room'], 'room unchanged')
                for i,p in b['plates'].items():
                    d=n['plates'][i]
                    if p['tag'] in {'flight','return','carried'} and p.get('room')==b['room']:
                        need(d['tag'] in {'loose','lodged','collector'} and d['room']==b['room'], 'escaped cargo')
                    elif p['tag']=='weapon': need(d['tag']=='body' and d['slot']==p['slot'], 'stolen weapon slot')
                    else: need(p==d, 'door moved settled glass')
            elif op not in {'rollback','snapshot'}: raise ValueError(f'unknown audit op {op}')
        except (ValueError,TypeError,KeyError) as e:
            raise ValueError(f'step {idx} ({op}): {e}') from e
        b=n

if __name__=='__main__':
    try: audit(json.loads(Path(sys.argv[1]).read_text(),object_pairs_hook=unique))
    except (OSError,ValueError,KeyError,TypeError,IndexError) as exc: sys.exit(f'FAIL: {exc}')
    print('PASS: observed ledger trace')
